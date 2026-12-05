# frozen_string_literal: true

require "json"
require_relative "../configuration"
require_relative "../mistake"
require_relative "../spelling"
require_relative "files"
require_relative "glob"
require_relative "rc/reading"
require_relative "rc/with_comment"

module CrossLint
  module Core
    module NgNudge
      class Rc
        class Result < Data.define(:configuration, :changes, :matching, :src_dir, :roles); end

        class Role < Data.define(:name, :glob, :files); end

        class Report < Data.define(:setting, :matching); end

        FILE = ".config/crosslint/config.kdl"

        BUILT_IN = %w[component directive pipe service guard resolver interceptor].freeze

        KEYS = %w[$schema srcDir tsConfig artifacts rules options].freeze

        RULES = %w[spec-exists stub-exists interface-exists stub-matches-component interface-matches-component prefer-css-over-scss].freeze

        DEBT_RULE = "has-debt"

        SEVERITIES = %w[error warning].freeze

        OPTIONS = { "warnings" => %w[all none error], "verbosity" => %w[normal quiet silent] }.freeze

        ROLE = /\A[A-Za-z0-9_-]+\z/

        EXPECTS = [Array.new, %w[spec]].freeze

        PLACE = Place.new(file: FILE, line: 0)

        NONE = Hash.new.freeze

        def initialize(text, file: SETTINGS_FILE)
          @text = text
          @file = file
          @reading = Reading.new(file)
          @globs = {} #: Hash[String, String]
        end

        def call
          data = parse
          case data
          when Hash then convert(data)
          else raise Mistake.new("holds #{JSON.generate(data)}, and it takes one object in braces", place: Place.new(file: @file))
          end
        end

        private def convert(data)
          reading = @reading
          reading.refuse_unknown(data, KEYS, "ng-nudge reads only these keys")
          reading.note("drop $schema, which CrossLint doesn't read") if data.key?("$schema")
          src_dir = reading.attempt { location(data, "srcDir", "src-dir", "src") } || "src"
          tsconfig = reading.attempt { location(data, "tsConfig", "tsconfig", "tsconfig.json") } || "tsconfig.json"
          angular = [folder("src-dir", src_dir, "src"), folder("tsconfig", tsconfig, "tsconfig.json"), *roles(data)].compact
          policies, report = rules(data)
          options = options(data)
          reading.raise_any

          plugins = [plugin("angular", angular), plugin("debt", [report&.setting].compact)]
          Result.new(configuration: Configuration.new(file: FILE, plugins:, policies:, warnings: options["warnings"]&.to_sym, verbosity: options["verbosity"]&.to_sym),
            changes: reading.changes, matching: report&.matching, src_dir:, roles: found_roles)
        end

        private def parse
          JSON.parse(@text)
        rescue JSON::ParserError => error
          raise Mistake.new("isn't valid JSON; fix it, as ng-nudge's schema says: #{error.message}", place: Place.new(file: @file))
        end

        private def plugin(name, settings) = ListedPlugin.new(name:, ref: nil, settings:, place: PLACE)

        private def setting(name, arguments, properties = {}, children = []) = Setting.new(name:, arguments:, properties:, children:, place: PLACE)

        private def location(data, key, name, default)
          reading = @reading
          path = reading.string(data.fetch(key, ""), key, "a path as a string, such as #{default.dump}")
          # ng-nudge reads an empty path as the default.
          return default if path.empty?

          outside = "is #{path.dump}, which is outside the project; write a path inside it, relative to the project's root"
          reading.refuse(key, "is #{path.dump}, which has a \\ or a brace; CrossLint reads neither, so write / between folders and no brace") if path.match?(/[\\{}]/)
          reading.refuse(key, outside) if path.start_with?("/") || path.match?(/\A[A-Za-z]:/)

          cleaned = clean(path) || reading.refuse(key, outside)
          reading.refuse(key, "is #{path.dump}, which is no file; write the path of the tsconfig.json to read") if cleaned.empty? && name == "tsconfig"
          (cleaned == default) ? cleaned : reading.converted(key, path, name) { cleaned }
        end

        private def folder(name, location, default) = (setting(name, [location]) unless location == default)

        private def clean(path)
          kept = [] #: Array[String]
          inside = path.split("/").all? do |segment|
            case segment
            when "", "." then true
            when ".." then kept.pop
            else kept << segment
            end
          end
          kept.join("/") if inside
        end

        private def roles(data)
          reading = @reading
          given = reading.attempt { reading.object(data.fetch("artifacts", NONE), "artifacts") } || NONE
          given.filter_map { |name, entry| role(name, entry) }
        end

        private def role(name, entry)
          reading = @reading
          key = "artifacts.#{name}"
          given = reading.attempt { reading.object(entry, key) }
          return unless given

          reading.add_mistake(key, "has a role name with a character other than a letter, digit, - or _, which a CrossLint role can't have; rename it") unless name.match?(ROLE)
          reading.refuse_unknown(given, %w[pattern expects], "ng-nudge reads only these", within: key)
          pattern = reading.attempt { reading.string(given.fetch("pattern", ""), "#{key}.pattern", "a glob pattern as a string") } || ""
          properties = {} #: Hash[String, untyped]
          converted = reading.attempt { files("#{key}.pattern", pattern) } unless pattern.empty?
          properties["files"] = converted if converted
          @globs[name] = pattern.empty? ? "**/*.#{name}.ts" : pattern
          setting("role", [name], properties, given.slice("expects").filter_map { |_, value| reading.attempt { expects("#{key}.expects", value) } })
        end

        private def found_roles
          BUILT_IN.to_h { |role| [role, "**/*.#{role}.ts"] }.merge(@globs).map { |name, glob| Role.new(name:, glob:, files: Glob.convert(glob)) }
        end

        private def files(key, pattern)
          @reading.converted(key, pattern, "files") { |glob| Glob.convert(glob) }
        rescue Glob::Unsupported => error
          @reading.refuse(key, "is #{pattern.dump}, which " + error.message)
        end

        private def expects(key, given)
          unless EXPECTS.include?(given)
            @reading.refuse(key, "is #{JSON.generate(given)}, and CrossLint's Angular plugin takes [] or [\"spec\"] only; in ng-nudge 0.3.0 any expects list turned the " \
              "role's checks off, so the setting never did what it says. Remove it, or write one of those")
          end
          setting("expects", given)
        end

        private def rules(data)
          reading = @reading
          given = reading.attempt { reading.object(data.fetch("rules", NONE), "rules") } || NONE
          known = RULES + [DEBT_RULE]
          (given.keys - known).each { |unknown| reading.add_mistake("rules.#{unknown}", "#{Spelling.unknown('rule', unknown, known)}; ng-nudge has no other, so remove it") }
          report = nil #: Report?
          policies = given.filter_map do |name, rule|
            key = "rules.#{name}"
            next unless known.include?(name)

            body = reading.attempt { reading.object(rule, key) } || next
            body.slice("withComment").each_value do |with_comment|
              if name == DEBT_RULE
                report = reading.attempt { WithComment.new(reading).report("#{key}.withComment", with_comment) }
              else
                reading.add_mistake("#{key}.withComment", "is a setting of #{DEBT_RULE} only; remove it")
              end
            end
            policy(key, name, body)
          end
          [policies, report]
        end

        private def policy(key, name, body)
          reading = @reading
          reading.refuse_unknown(body, %w[enabled severity withComment], "ng-nudge reads only these", within: key)
          enabled = body.fetch("enabled", true)
          enabled_ok = [true, false].include?(enabled)
          reading.add_mistake("#{key}.enabled", "is #{JSON.generate(enabled)}, and it takes true or false") unless enabled_ok
          severity = body.fetch("severity", nil)
          severity_ok = [nil, *SEVERITIES].include?(severity)
          reading.add_mistake("#{key}.severity", "is #{JSON.generate(severity)}, and it takes \"error\" or \"warning\"") unless severity_ok
          return if !enabled_ok || !severity_ok || (enabled && severity.nil?)

          PolicySetting.new(name: "#{(name == DEBT_RULE) ? 'debt' : 'angular'}/#{name}", enabled: (false unless enabled), severity: severity&.to_sym, place: PLACE)
        end

        private def options(data)
          reading = @reading
          options = reading.attempt { reading.object(data.fetch("options", NONE), "options") } || NONE
          reading.refuse_unknown(options, OPTIONS.keys, "ng-nudge reads only these", within: "options")
          options.slice(*OPTIONS.keys).each do |name, value|
            choices = OPTIONS.fetch(name)
            reading.add_mistake("options.#{name}", "is #{JSON.generate(value)}, and it takes #{Spelling.list(choices.map(&:dump))}") unless choices.include?(value)
          end
        end
      end
    end
  end
end
