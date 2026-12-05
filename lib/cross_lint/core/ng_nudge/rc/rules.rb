# frozen_string_literal: true

require "json"
require_relative "../../configuration"
require_relative "../../spelling"
require_relative "with_comment"

module CrossLint
  module Core
    module NgNudge
      class Rc
        class Rules
          RULES = %w[spec-exists stub-exists interface-exists stub-matches-component interface-matches-component prefer-css-over-scss].freeze

          DEBT_RULE = "has-debt"

          SEVERITIES = %w[error warning].freeze

          def initialize(reading)
            @reading = reading
          end

          def read(data)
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
        end
      end
    end
  end
end
