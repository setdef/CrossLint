# frozen_string_literal: true

require_relative "artifact"
require_relative "helper_exchange"
require_relative "artifact_finder"
require_relative "check_result"
require_relative "found_artifacts"
require_relative "ruby_rule"
require_relative "helper_rule"
require_relative "step"

module CrossLint
  module Core
    class Check
      class Output < Data.define(:warnings, :verbosity, :all)
        def warnings_shown? = warnings != :none

        def warnings_fail? = warnings == :error

        def normal? = verbosity == :normal

        def silent? = verbosity == :silent

        def shows?(violation) = warnings_shown? || violation.severity == :error

        def fails?(violation) = violation.severity == :error || warnings_fail?

        def findings(shown) = (verbosity == :quiet) ? shown.select { |violation| fails?(violation) } : shown

        def lists_passed? = all && normal?

        # Every notice is a warning, so --quiet reports one only when it
        # fails the check.
        def shows_notices? = warnings_shown? && (normal? || (verbosity == :quiet && warnings_fail?))

        # A step's warnings never fail the check.
        def shows_step_notices? = warnings_shown? && normal?
      end

      def initialize(project_files:, crosslint_ruby:, helpers:, steps:, debug: nil)
        @project_files = project_files
        @crosslint_ruby = crosslint_ruby
        @helpers = helpers
        @steps = steps
        @debug = debug
      end

      def call(project, warnings: nil, verbosity: nil, all: false, command: nil, flags: {}, started: nil)
        output = Output.new(warnings: warnings || project.configuration.warnings, verbosity: verbosity || project.configuration.verbosity || :normal, all:)
        policies = enabled_policies(project)
        files = @project_files.files(project.root)
        @debug&.write("file") { files.sort.join("\n") }
        finder = ArtifactFinder.new(project_files: @project_files, root: project.root, files:, debug: @debug)
        stopped = [] #: Array[Fault]
        kinds = project.plugins.to_h do |plugin|
          [plugin.name, finder.artifacts(plugin)]
        rescue ArtifactFinder::Stopped => error
          stopped << error.fault
          [plugin.name, plugin.manifest.artifacts.to_h { |declaration| [declaration.name, []] }]
        end
        found = FoundArtifacts.new(kinds:, checked: checked_kinds(project, policies))
        # Before any rule runs, since a rule that asks a helper to read a
        # language's files can keep a large project silent for a while.
        started&.call(found.counts) if output.normal?
        helpers = @helpers.start(project.root, project.plugins)
        begin
          running = policies.reject { |plugin, _| stopped.any? { |fault| fault.plugin == plugin.name } }
          violations, faults = run_plugins(project, running, found, helpers, files.map(&:-@).freeze)
          faults = stopped + faults
        rescue Interrupt
          # Before stop, which waits for each helper to finish.
          helpers.kill
          raise
        ensure
          helpers.stop
        end
        steps = run_steps(project, violations, faults, command, flags)
        report(project, found, violations, faults, steps, output, command)
      end

      private def enabled_policies(project)
        project.plugins.flat_map do |plugin|
          plugin.manifest.policies.filter_map do |policy|
            off = project.configuration.policy_setting(plugin.name, policy.name)
            next [plugin, policy] unless off&.off?

            @debug&.write("policy") { "#{plugin.name}/#{policy.name} doesn't run, since it is off in #{off.place}" }
            nil
          end
        end
      end

      private def run_plugins(project, policies, found, helpers, files)
        read = -> (path) { @project_files.read(project.root, path) }
        rules, faults = load_rules(policies, helpers, files, read)
        stopped = faults.map(&:plugin)
        violations = project.plugins.reject { |plugin| stopped.include?(plugin.name) }.flat_map do |plugin|
          policies.select { |owner, _| owner == plugin }.flat_map { |_, policy| run(project, plugin, policy, found, rules, read) }
        rescue RubyRule::Stopped => error
          faults << error.fault
          []
        end
        [violations, faults]
      end

      # Each plugin's files run in a namespace of the plugin's own, and a
      # plugin stops at its first fault.
      private def load_rules(policies, helpers, files, read)
        loaded = {} #: Hash[[String, String], RubyRule | HelperRule]
        faults = [] #: Array[Fault]
        policies.group_by(&:first).each do |plugin, owned|
          namespace = Module.new
          declarations = plugin.manifest.rules.to_h { |rule| [rule.name, rule] }
          names = owned.flat_map { |_, policy| policy.rules.map(&:name) }.uniq.reject { |name| BuiltInRule.named(name) }
          call = -> (name, input) { call_helper(helpers, plugin, name, input) }
          names.each do |name|
            declaration = declarations.fetch(name)
            loaded[[plugin.name, name]] = if declaration.helper
              HelperRule.new(plugin:, name:, helper: declaration.helper, call:)
            else
              RubyRule.load(@crosslint_ruby, plugin, declaration, namespace, call, files, read)
            end
          end
        rescue RubyRule::Stopped => error
          faults << error.fault
        end
        [loaded, faults]
      end

      private def call_helper(helpers, plugin, name, input)
        unless plugin.manifest.helpers.any? { |helper| helper.name == name }
          raise PluginError, "called helper #{name.inspect}, which plugin #{plugin.name} doesn't declare"
        end

        HelperExchange.said(@debug, "#{plugin.name}/#{name}", input) { helpers.call(plugin, name, input) }
      end

      private def checked_kinds(project, policies)
        targets = policies.flat_map { |plugin, policy| plugin.targets(policy) }
        kinds = project.plugins.flat_map do |plugin|
          plugin.manifest.artifacts.map do |declaration|
            [plugin.name, declaration.name] #: [String, String]
          end
        end
        kinds.select { |kind| targets.include?(kind) }
      end

      private def run(project, plugin, policy, found, rules, read)
        override = project.configuration.policy_setting(plugin.name, policy.name)&.severity
        name = "#{plugin.name}/#{policy.name}"
        targets = plugin.targets(policy)
        artifacts = targets.flat_map { |owner, role| found.artifacts(owner, role) }
        @debug&.write("policy") { "#{name} applies to #{Spelling.list(targets.map { |kind| kind.join('/') }, 'and')}: #{Spelling.count(artifacts.size, 'artifact')}" }
        artifacts.flat_map do |artifact|
          next [] unless applies?(name, policy.condition, artifact)

          policy.rules.flat_map do |rule|
            built_in = BuiltInRule.named(rule.name)
            checker = built_in || rules.fetch([plugin.name, rule.name])
            violations = checker.results(artifact, rule.arguments, read).map do |result|
              Violation.new(plugin: plugin.name, policy: policy.name, artifact: artifact.name, path: result.path, role: result.role,
                message: result.message, severity: override || rule.severity || checker.severity, detail: result.detail, key: artifact.key,
                line: artifact.line, built_in: !built_in.nil?)
            end
            @debug&.write("rule") { found(rule, name, artifact, violations) }
            violations
          end
        end
      end

      private def applies?(name, condition, artifact)
        holds = condition.nil? || condition.holds?(artifact)
        @debug&.write("policy") do
          since = ", since its when #{holds ? 'holds' : 'fails'}: #{condition.explanation(artifact)}" if condition
          "#{name} #{holds ? 'runs on' : 'skips'} #{artifact.reference}#{since}"
        end
        holds
      end

      private def found(rule, policy, artifact, violations)
        said = "#{rule.explanation} of #{policy} on #{artifact.reference}: "
        return "#{said}no violation" if violations.empty?

        violations.map { |violation| said + violation.explanation }.join("\n")
      end

      # Each step of each plugin that didn't stop, run on every violation.
      private def run_steps(project, violations, faults, command, flags)
        faulted = faults.map(&:plugin)
        owner, name = command
        results = project.plugins.reject { |plugin| faulted.include?(plugin.name) }.flat_map do |plugin|
          given = (name if owner == plugin.name)
          plugin.manifest.steps.map do |declaration|
            @steps.fetch(declaration.name).call(StepInput.new(project:, plugin:, violations:, faulted:, command: given, flags: (given ? flags : {})))
          end
        end
        StepResults.new(results:)
      end

      private def report(project, found, violations, faults, steps, output, command)
        excused = steps.excused
        left, accepted = violations.partition { |violation| !excused.include?(violation) }
        shown = (left + steps.added(project.configuration)).select { |violation| output.shows?(violation) }
        paid_off = steps.paid_off
        notices = notices(project, found)
        # A command is not a judgment of the check: it did what it was asked.
        failed = command.nil? && (shown.any? { |violation| output.fails?(violation) } || !paid_off.empty? || (output.warnings_fail? && !notices.empty?))
        findings = output.findings(shown)
        findings += found.passed(left) if output.lists_passed?
        notices = notices.select { output.shows_notices? } + steps.notices.select { output.shows_step_notices? }
        summary = summary(found, shown, output.warnings_shown?, faults.size).with(paid_off: paid_off.size, excused: accepted.size, steps: steps.summary(violations))
        CheckResult.new(notices:, findings: sort((findings + paid_off).reject { output.silent? }), summary:, verbosity: output.verbosity, failed:,
          faults:, wrote: steps.wrote.reject { output.silent? })
      end

      private def notices(project, found)
        project.unused_rules.map do |plugin, rule|
          Notice.new(place: rule.place, message: "no policy runs rule #{rule.name.dump}, so CrossLint doesn't load it")
        end + project.plugins.sum([]) { |plugin| found.unmatched(plugin) }
      end

      private def summary(found, shown, warnings_shown, faults)
        Summary.new(kinds: found.counts, faults:, errors: shown.count { |violation| violation.severity == :error },
          warnings: shown.count { |violation| violation.severity == :warning }, warnings_shown:)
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
