# frozen_string_literal: true

require_relative "../kdl_document"
require_relative "artifact_declarations"
require_relative "conditions"
require_relative "helpers"

module CrossLint
  module Adapters
    class KDLPluginManifests
      class Reader
        def initialize(document)
          @document = document
          @helpers = Helpers.new(document)
          @conditions = Conditions.new(document)
          @artifacts = ArtifactDeclarations.new(document)
        end

        def manifest
          blockless, policies = @document.nodes.select { |node| node.name == "policy" }.partition { |node| node.children.empty? }
          Core::Manifest.new(file: @document.file, artifacts: nodes("artifact") { |node| @artifacts.declared(node) },
            policies: policies.map { |node| policy(node) },
            rules: nodes("rule") { |node| rule(node) },
            helpers: @helpers.programs,
            step_policies: blockless.map { |node| Core::StepPolicy.new(name: named(node, "policy NAME { ... }"), place: node.place) },
            settings: named_nodes("setting") { |name, place| Core::SettingDeclaration.new(name:, place:) },
            commands: nodes("command") { |node| command(node) },
            steps: named_nodes("step") { |name, place| Core::StepDeclaration.new(name:, place:) },
            **artifacts)
        end

        private def nodes(name, &read) = @document.nodes.select { |node| node.name == name }.map(&read)

        private def named_nodes(name)
          nodes(name) { |node| yield named(node, "#{name} NAME"), node.place }
        end

        # The name of a node that takes nothing else.
        private def named(node, usage)
          name = @document.string(node, usage)
          no_more(node)
          name
        end

        private def policy(node)
          name = @document.string(node, "policy NAME { ... }")
          @document.properties(node, [])
          @document.children(node, %w[applies-to when rule])
          applies_to = @document.optional_child(node, "applies-to")&.then do |child|
            artifact = @document.string(child, "applies-to ARTIFACT")
            no_more(child)
            Core::AppliesTo.new(artifact:, place: child.place)
          end
          condition = @document.optional_child(node, "when")
          rules = node.children.select { |child| child.name == "rule" }
          raise @document.mistake("policy #{name.dump} has no rule", node) if rules.empty?

          Core::Policy.new(name:, applies_to:,
            condition: condition && @conditions.stated(condition), rules: rules.map { |rule| policy_rule(rule) },
            place: node.place)
        end

        private def policy_rule(node)
          name = @document.string(node, "rule RULE")
          no_children(node)
          severity = @document.string_property(node, "severity")
          Core::PolicyRule.new(name:, arguments: node.properties.except("severity"),
            severity: severity && @document.choice(node, "severity", severity, SEVERITIES), place: node.place)
        end

        private def rule(node)
          name = @document.string(node, "rule NAME helper=HELPER")
          raise @document.mistake(format(GONE, "rule #{name.dump}"), node) if node.properties.key?("ruby")

          @document.properties(node, %w[helper])
          no_children(node)
          helper = @document.string_property(node, "helper")
          raise @document.mistake("rule #{name.dump} has no helper=, the helper that runs it", node) unless helper

          @helpers.rule(name, helper, node.place)
        end

        private def artifacts
          first, again = @document.nodes.select { |node| node.name == "artifacts" }
          return {} unless first
          raise @document.mistake("artifacts is declared twice; the first is on line #{first.place.line}", again) if again
          raise @document.mistake(format(GONE, "artifacts"), first) if first.properties.key?("ruby")

          @document.arguments(first, "artifacts helper=HELPER", 0)
          @document.properties(first, %w[helper])
          no_children(first)
          helper = @document.string_property(first, "helper")
          raise @document.mistake("artifacts has no helper=, the helper that declares them", first) unless helper

          @helpers.artifacts(helper, first.place)
        end

        private def command(node)
          name = @document.string(node, "command NAME help=TEXT")
          @document.properties(node, ["help"])
          @document.children(node, ["flag"])
          help = @document.string_property(node, "help")
          raise @document.mistake("command #{name.dump} has no help=, its line in --help", node) if help.nil? || help.empty?

          flags = node.children.map { |child| command_flag(child) }
          Core::CommandDeclaration.new(name:, help:, place: node.place, flags:)
        end

        # A flag in the usage spec's syntax: its names, then help=TEXT.
        private def command_flag(node)
          usage = "flag NAMES help=TEXT"
          words = @document.string(node, usage)
          @document.properties(node, ["help"])
          no_children(node)
          help = @document.string_property(node, "help")
          raise @document.mistake("flag #{words.dump} has no help=, its line in --help", node) if help.nil? || help.empty?

          short, long, value = UsageSpec.flag_names(words, failing: -> (message) { raise @document.mistake(message, node) })
          Core::CommandFlag.new(short:, long:, value:, help:, place: node.place)
        end

        private def no_more(node)
          @document.properties(node, [])
          no_children(node)
        end

        private def no_children(node) = @document.children(node, [])
      end
    end
  end
end
