# frozen_string_literal: true

require_relative "../built_in_rule"
require_relative "../spelling"
require_relative "checking"

module CrossLint
  module Core
    class LoadProject
      class PolicyCheck
        include Checking

        def initialize(plugin:, plugins:, policy:)
          @plugin = plugin
          @plugins = plugins
          @policy = policy
        end

        def call
          check_repeats
          applies_to = @policy.applies_to
          return check_without_applies_to unless applies_to

          artifact = target(applies_to)
          @policy.condition&.piece_conditions&.each { |exists| check_piece(artifact, exists.piece, exists) }
          @policy.rules.each { |rule| check_rule(artifact, rule) }
        end

        # A repeated rule would report each violation twice, under one
        # identity, which one debt entry excuses.
        private def check_repeats
          rules = @policy.rules
          rules.each_with_index do |rule, index|
            first = rules.take(index).find { |other| other.name == rule.name && other.arguments == rule.arguments }
            next unless first

            fail_at(rule, "rule #{rule.name.dump}#{rule.written_arguments} is declared twice; the first is on line #{first.place.line}")
          end
        end

        private def check_without_applies_to
          policy = @policy
          policy.rules.each { |rule| check_rule(nil, rule) }
          # Artifacts a helper declares, in Ruby or by a program, depend on
          # the settings, which can leave a policy nothing to apply to.
          return unless @plugin.targets(policy).empty? && !@plugin.manifest.declared_by_helper?

          named = policy.pieces.map(&:dump)
          having = named.empty? ? "declares no artifact" : "has no artifact with #{Spelling.list(named, 'and')}, the pieces it names"
          fail_at(policy, "policy #{policy.name.dump} has no applies-to, and plugin #{@plugin.name} #{having}")
        end

        private def target(applies_to)
          owner_name, name = applies_to.target(@plugin.name)
          owner = @plugins.find { |listed| listed.name == owner_name } ||
            fail_at(applies_to, Spelling.unknown("plugin", owner_name, @plugins.map(&:name)))
          artifacts = owner.manifest.artifacts
          artifacts.find { |artifact| artifact.name == name } ||
            fail_at(applies_to, Spelling.unknown("artifact", name, artifacts.map(&:name), none: "#{owner.name} declares none"))
        end

        private def check_rule(artifact, rule)
          built_in = BuiltInRule.named(rule.name)
          return check_helpers_rule(rule) unless built_in

          refusal = built_in.refusal(rule.arguments)
          fail_at(rule, refusal) if refusal
          check_piece(artifact, rule.arguments.fetch("piece"), rule) if artifact
        end

        private def check_helpers_rule(rule)
          name = rule.name
          declared = @plugin.manifest.rules.map(&:name)
          fail_at(rule, Spelling.unknown("rule", name, BuiltInRule::ALL.map(&:name) + declared)) unless declared.include?(name)
          argument = rule.arguments.keys.first
          fail_at(rule, "rule #{name.dump} is run by a helper, and takes no #{argument}=") if argument
        end

        private def check_piece(artifact, name, named_at)
          return if artifact.piece(name)

          fail_at(named_at, Spelling.unknown("piece", name, artifact.pieces.map(&:name), none: "artifact #{artifact.name.dump} declares none"))
        end
      end
    end
  end
end
