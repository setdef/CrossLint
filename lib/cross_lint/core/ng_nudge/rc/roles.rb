# frozen_string_literal: true

require "json"
require_relative "../glob"

module CrossLint
  module Core
    module NgNudge
      class Rc
        class Roles
          BUILT_IN = %w[component directive pipe service guard resolver interceptor].freeze

          ROLE = /\A[A-Za-z0-9_-]+\z/

          EXPECTS = [Array.new, %w[spec]].freeze

          def initialize(reading)
            @reading = reading
            @globs = {} #: Hash[String, String]
          end

          def read(data)
            reading = @reading
            given = reading.attempt { reading.object(data.fetch("artifacts", NONE), "artifacts") } || NONE
            given.filter_map { |name, entry| role(name, entry) }
          end

          def found
            BUILT_IN.to_h { |role| [role, "**/*.#{role}.ts"] }.merge(@globs).map { |name, glob| Role.new(name:, glob:, files: Glob.convert(glob)) }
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
            Rc.setting("role", [name], properties, given.slice("expects").filter_map { |_, value| reading.attempt { expects("#{key}.expects", value) } })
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
            Rc.setting("expects", given)
          end
        end
      end
    end
  end
end
