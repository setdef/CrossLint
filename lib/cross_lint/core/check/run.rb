# frozen_string_literal: true

require_relative "../artifact_finder"
require_relative "../found_artifacts"
require_relative "../ruby_rule"
require_relative "../started_helpers"
require_relative "../step"
require_relative "policy_run"
require_relative "report"
require_relative "rule_loader"

module CrossLint
  module Core
    class Check
      class Run
        def initialize(project:, output:, project_files:, crosslint_ruby:, helpers:, steps:, debug: nil)
          @project = project
          @output = output
          @project_files = project_files
          @crosslint_ruby = crosslint_ruby
          @helpers = helpers
          @steps = steps
          @debug = debug
          @faults = [] #: Array[Fault]
        end

        def call(command:, flags:, started:)
          project = @project
          policies = enabled_policies
          files = listed_files
          found = find(policies, files)
          # Before any rule runs, since a rule that asks a helper to read a
          # language's files can keep a large project silent for a while.
          started&.call(found.counts) if @output.normal?
          running = policies.select { |plugin, _| running?(plugin) }
          violations = StartedHelpers.around(@helpers, project.root, project.plugins) do |helpers|
            run_rules(running, found, helpers, files.map(&:-@).freeze)
          end
          Report.new(project:, found:, violations:, faults: @faults, steps: run_steps(violations, command, flags), output: @output, command:).result
        end

        # A plugin stops at its first fault, and the other plugins go on.
        private def running?(plugin) = @faults.none? { |fault| fault.plugin == plugin.name }

        private def running_plugins = @project.plugins.select { |plugin| running?(plugin) }

        private def enabled_policies
          project = @project
          project.plugins.flat_map do |plugin|
            plugin.manifest.policies.filter_map do |policy|
              off = project.configuration.policy_setting(plugin.name, policy.name)
              next [plugin, policy] unless off&.off?

              @debug&.write("policy") { "#{plugin.name}/#{policy.name} doesn't run, since it is off in #{off.place}" }
              nil
            end
          end
        end

        private def listed_files
          files = @project_files.files(@project.root)
          @debug&.write("file") { files.sort.join("\n") }
          files
        end

        private def find(policies, files)
          project = @project
          finder = ArtifactFinder.new(project_files: @project_files, root: project.root, files:, debug: @debug)
          kinds = project.plugins.to_h do |plugin|
            [plugin.name, finder.artifacts(plugin)]
          rescue ArtifactFinder::Stopped => error
            @faults << error.fault
            [plugin.name, plugin.manifest.artifacts.to_h { |declaration| [declaration.name, []] }]
          end
          FoundArtifacts.new(kinds:, checked: checked_kinds(policies))
        end

        private def checked_kinds(policies)
          targets = policies.flat_map { |plugin, policy| plugin.targets(policy) }
          kinds = @project.plugins.flat_map do |plugin|
            plugin.manifest.artifacts.map do |declaration|
              [plugin.name, declaration.name] #: [String, String]
            end
          end
          kinds.select { |kind| targets.include?(kind) }
        end

        private def run_rules(policies, found, helpers, files)
          project = @project
          read = -> (path) { @project_files.read(project.root, path) }
          rules, faults = RuleLoader.new(crosslint_ruby: @crosslint_ruby, helpers:, files:, read:, debug: @debug).load(policies)
          @faults.concat(faults)
          run = PolicyRun.new(project:, found:, rules:, read:, debug: @debug)
          running_plugins.flat_map do |plugin|
            policies.select { |owner, _| owner == plugin }.flat_map { |_, policy| run.call(plugin, policy) }
          rescue RubyRule::Stopped => error
            @faults << error.fault
            []
          end
        end

        private def run_steps(violations, command, flags)
          project = @project
          faulted = @faults.map(&:plugin)
          owner, name = command
          results = running_plugins.flat_map do |plugin|
            given = (name if owner == plugin.name)
            plugin.manifest.steps.map do |declaration|
              @steps.fetch(declaration.name).call(StepInput.new(project:, plugin:, violations:, faulted:, command: given, flags: (given ? flags : {})))
            end
          end
          StepResults.new(results:)
        end
      end
    end
  end
end
