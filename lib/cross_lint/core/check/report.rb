# frozen_string_literal: true

require_relative "../check_result"

module CrossLint
  module Core
    class Check
      class Report
        def initialize(project:, found:, violations:, faults:, steps:, output:, command:)
          @found = found
          @violations = violations
          @faults = faults
          @steps = steps
          @output = output
          @command = command
          excused = steps.excused
          @left, accepted = violations.partition { |violation| !excused.include?(violation) }
          @excused = accepted.size
          @shown = (@left + steps.added(project.configuration)).select { |violation| output.shows?(violation) }
          @notices = project.unused_rules.map do |_plugin, rule|
            Notice.new(place: rule.place, message: "no policy runs rule #{rule.name.dump}, so CrossLint doesn't load it")
          end + project.plugins.sum([]) { |plugin| found.unmatched(plugin) }
        end

        def result
          output = @output
          silent = output.silent?
          CheckResult.new(notices:, findings: silent ? [] : sort(findings), summary:, verbosity: output.verbosity, failed: failed?,
            faults: @faults, wrote: silent ? [] : @steps.wrote)
        end

        # A command is not a judgment of the check: it did what it was asked.
        private def failed?
          output = @output
          @command.nil? && (@shown.any? { |violation| output.fails?(violation) } || !@steps.paid_off.empty? || (output.warnings_fail? && !@notices.empty?))
        end

        private def findings
          output = @output
          findings = output.findings(@shown)
          findings += @found.passed(@left) if output.lists_passed?
          findings + @steps.paid_off
        end

        private def notices
          output = @output
          @notices.select { output.shows_notices? } + @steps.notices.select { output.shows_step_notices? }
        end

        private def summary
          shown = @shown
          steps = @steps
          Summary.new(kinds: @found.counts, faults: @faults.size, errors: shown.count { |violation| violation.severity == :error },
            warnings: shown.count { |violation| violation.severity == :warning }, warnings_shown: @output.warnings_shown?,
            paid_off: steps.paid_off.size, excused: @excused, steps: steps.summary(@violations))
        end

        private def sort(findings)
          findings.sort_by do |finding|
            case finding
            when Violation then [finding.path, finding.line || 0, finding.artifact, finding.plugin, finding.policy, finding.message, finding.severity]
            when PaidOffEntry then [finding.artifact, 0, finding.artifact, finding.plugin, finding.policy, finding.message]
            else [finding.path, finding.line || 0, finding.name, finding.plugin, "", finding.role]
            end
          end
        end
      end
    end
  end
end
