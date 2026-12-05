# frozen_string_literal: true

require "json"
require_relative "../../configuration"
require_relative "../expression"
require_relative "../matching"

module CrossLint
  module Core
    module NgNudge
      class Rc
        class WithComment
          CEILINGS = %w[none warning error].freeze

          def initialize(reading)
            @reading = reading
          end

          def report(key, given)
            # ng-nudge reads withComment as a ceiling on the severity of an entry that has a comment,
            # and a ceiling of "error" changes no severity.
            case given
            when true then report_of("warning")
            when false then report_of("error")
            when String then report_of(ceiling(key, given))
            when Hash then object_report(key, given)
            else
              @reading.refuse(key, "is #{JSON.generate(given)}, and it takes true, false, \"none\", \"warning\", \"error\", or an object with maxSeverity and matching")
            end
          end

          private def object_report(key, given)
            reading = @reading
            reading.refuse_unknown(given, %w[maxSeverity matching], "ng-nudge reads only these", within: key)
            maximum = reading.attempt do
              ceiling("#{key}.maxSeverity", given.fetch("maxSeverity") do
                reading.refuse("#{key}.maxSeverity", "is missing, and withComment as an object takes it, as \"none\", \"warning\", or \"error\"")
              end)
            end
            expression = reading.attempt { reading.string(given.fetch("matching", ""), "#{key}.matching", "a JavaScript regular expression as a string") } || ""
            report_of(maximum || "error", reading.attempt { matching_of(maximum, "#{key}.matching", expression) })
          end

          private def ceiling(key, given)
            return given if CEILINGS.include?(given)

            @reading.refuse(key, "is #{JSON.generate(given)}, and it takes \"none\", \"warning\", or \"error\"")
          end

          private def report_of(ceiling, matching = nil)
            properties = {} #: Hash[String, String]
            properties["commented"] = ceiling unless ceiling == "error"
            properties["matching"] = matching.translated if matching
            Report.new(setting: Setting.new(name: "report-entries", arguments: [], properties:, children: [], place: PLACE), matching:)
          end

          private def matching_of(ceiling, key, expression)
            return if expression.empty?

            if ceiling == "error"
              @reading.note("drop #{key}, which changes nothing with a maxSeverity of \"error\"")
              return
            end
            translate(key, expression)
          end

          private def translate(key, expression)
            translated = @reading.converted(key, expression, "matching") { |source| Expression.translate(source) }
            Matching.new(key:, source: expression, translated:)
          rescue Expression::Unsupported => error
            @reading.refuse(key, "is #{expression.dump}, which #{error.message}; write it another way, or remove it")
          end
        end
      end
    end
  end
end
