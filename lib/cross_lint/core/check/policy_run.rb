# frozen_string_literal: true

require_relative "../built_in_rule"
require_relative "../spelling"

module CrossLint
  module Core
    class Check
      class PolicyRun
        def initialize(project:, found:, rules:, read:, debug: nil)
          @project = project
          @found = found
          @rules = rules
          @read = read
          @debug = debug
        end

        def call(plugin, policy)
          name = "#{plugin.name}/#{policy.name}"
          targets = plugin.targets(policy)
          artifacts = targets.flat_map { |owner, role| @found.artifacts(owner, role) }
          @debug&.write("policy") { "#{name} applies to #{Spelling.list(targets.map { |kind| kind.join('/') }, 'and')}: #{Spelling.count(artifacts.size, 'artifact')}" }
          override = @project.configuration.policy_setting(plugin.name, policy.name)&.severity
          artifacts.flat_map do |artifact|
            next [] unless applies?(name, policy.condition, artifact)

            policy.rules.flat_map { |rule| violations(plugin, policy, rule, artifact, override) }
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

        private def violations(plugin, policy, rule, artifact, override)
          built_in = BuiltInRule.named(rule.name)
          checker = built_in || @rules.fetch([plugin.name, rule.name])
          violations = checker.results(artifact, rule.arguments, @read).map do |result|
            Violation.new(plugin: plugin.name, policy: policy.name, artifact: artifact.name, path: result.path, role: result.role,
              message: result.message, severity: override || rule.severity || checker.severity, detail: result.detail, key: artifact.key,
              line: artifact.line, built_in: !built_in.nil?)
          end
          @debug&.write("rule") { said(rule, "#{plugin.name}/#{policy.name}", artifact, violations) }
          violations
        end

        private def said(rule, policy, artifact, violations)
          said = "#{rule.explanation} of #{policy} on #{artifact.reference}: "
          return "#{said}no violation" if violations.empty?

          violations.map { |violation| said + violation.explanation }.join("\n")
        end
      end
    end
  end
end
