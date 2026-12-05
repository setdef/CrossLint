# frozen_string_literal: true

require "json"
require_relative "../configuration"
require_relative "../mistake"
require_relative "../spelling"
require_relative "files"
require_relative "rc/reading"
require_relative "rc/roles"
require_relative "rc/rules"

module CrossLint
  module Core
    module NgNudge
      class Rc
        class Result < Data.define(:configuration, :changes, :matching, :src_dir, :roles); end

        class Role < Data.define(:name, :glob, :files); end

        class Report < Data.define(:setting, :matching); end

        FILE = ".config/crosslint/config.kdl"

        KEYS = %w[$schema srcDir tsConfig artifacts rules options].freeze

        OPTIONS = { "warnings" => %w[all none error], "verbosity" => %w[normal quiet silent] }.freeze

        PLACE = Place.new(file: FILE, line: 0)

        NONE = Hash.new.freeze

        def self.setting(name, arguments, properties = {}, children = []) = Setting.new(name:, arguments:, properties:, children:, place: PLACE)

        def initialize(text, file: SETTINGS_FILE)
          @text = text
          @file = file
          @reading = Reading.new(file)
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
          roles = Roles.new(reading)
          angular = [folder("src-dir", src_dir, "src"), folder("tsconfig", tsconfig, "tsconfig.json"), *roles.read(data)].compact
          policies, report = Rules.new(reading).read(data)
          options = options(data)
          reading.raise_any

          plugins = [plugin("angular", angular), plugin("debt", [report&.setting].compact)]
          Result.new(configuration: Configuration.new(file: FILE, plugins:, policies:, warnings: options["warnings"]&.to_sym, verbosity: options["verbosity"]&.to_sym),
            changes: reading.changes, matching: report&.matching, src_dir:, roles: roles.found)
        end

        private def parse
          JSON.parse(@text)
        rescue JSON::ParserError => error
          raise Mistake.new("isn't valid JSON; fix it, as ng-nudge's schema says: #{error.message}", place: Place.new(file: @file))
        end

        private def plugin(name, settings) = ListedPlugin.new(name:, ref: nil, settings:, place: PLACE)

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

        private def folder(name, location, default) = (Rc.setting(name, [location]) unless location == default)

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
