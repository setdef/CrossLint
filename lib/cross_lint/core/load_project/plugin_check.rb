# frozen_string_literal: true

require_relative "../artifact"
require_relative "../built_in_rule"
require_relative "../spelling"
require_relative "checking"
require_relative "policy_check"

module CrossLint
  module Core
    class LoadProject
      class PluginCheck
        include Checking

        PRIMARY_NAME = "has the name of the artifact's primary piece, which is always called \"primary\"; name the piece something else"

        def initialize(plugin:, plugins:, steps:, commands:)
          @plugin = plugin
          @manifest = plugin.manifest
          @plugins = plugins
          @steps = steps
          @commands = commands
        end

        def call
          manifest = @manifest
          check_artifacts
          check_rules
          once(manifest.helpers)
          check_policies
          once(manifest.settings)
          once(manifest.commands)
          once(manifest.steps)
          check_steps
          @commands.call(@plugin)
          check_settings
        end

        private def check_artifacts
          artifacts = @manifest.artifacts
          once(artifacts)
          artifacts.each { |artifact| check_artifact(artifact) }
        end

        private def check_artifact(artifact)
          pieces = artifact.pieces
          once(pieces)
          pieces.each do |piece|
            name = piece.name
            fail_at(piece, PRIMARY_NAME) if name == Piece::PRIMARY
            extra = piece.pattern.placeholders - artifact.placeholders
            fail_at(piece, artifact.lacking(extra.first)) unless extra.empty?
          end
        end

        private def check_rules
          rules = @manifest.rules
          once(rules)
          rules.each { |rule| check_rule(rule) }
        end

        private def check_rule(rule)
          fail_at(rule, "has the name of a built-in rule; name it something else") if BuiltInRule.named(rule.name)
          helper = rule.helper
          return if helper.nil? || @manifest.helper?(helper)

          fail_at(rule, "is run by helper #{helper.dump}, which plugin #{@plugin.name} doesn't declare")
        end

        private def check_policies
          manifest = @manifest
          policies = manifest.policies
          once(policies + manifest.step_policies)
          policies.each { |policy| PolicyCheck.new(plugin: @plugin, plugins: @plugins, policy:).call }
        end

        private def check_steps
          step_policies = @manifest.step_policies
          declared = step_policies.map(&:name)
          reported = @manifest.steps.flat_map { |step| reported(step, declared) }
          step_policies.each do |policy|
            name = policy.name
            fail_at(policy, "has no applies-to, and no step of the plugin reports it") unless reported.include?(name)
          end
        end

        private def reported(declaration, declared)
          name = declaration.name
          step = @steps.fetch(name) { fail_at(declaration, Spelling.unknown("step", name, @steps.keys, none: "this CrossLint has none")) }
          step.policies.each do |policy|
            next if declared.include?(policy)

            fail_at(declaration, "reports policy #{policy.dump}; declare it as policy #{policy.dump}, with no block")
          end
        end

        private def check_settings
          settings = @plugin.listing.settings
          @manifest.steps.each { |declaration| @steps.fetch(declaration.name).check_settings(settings) }
        end
      end
    end
  end
end
