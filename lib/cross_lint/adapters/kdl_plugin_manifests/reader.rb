# frozen_string_literal: true

require_relative "../kdl_document"
require_relative "artifact_declarations"
require_relative "commands"
require_relative "helpers"
require_relative "policies"

module CrossLint
  module Adapters
    class KDLPluginManifests
      class Reader
        def initialize(document)
          @document = document
          @helpers = Helpers.new(document)
          @artifacts = ArtifactDeclarations.new(document)
          @policies = Policies.new(document)
          @commands = Commands.new(document)
        end

        def manifest
          blockless, policies = nodes("policy").partition { |node| node.children.empty? }
          Core::Manifest.new(file: @document.file, artifacts: nodes("artifact").map { |node| @artifacts.declared(node) },
            policies: policies.map { |node| @policies.declared(node) },
            rules: nodes("rule").map { |node| rule(node) },
            helpers: @helpers.programs,
            step_policies: blockless.map { |node| Core::StepPolicy.new(name: named(node, "policy NAME { ... }"), place: node.place) },
            settings: named_nodes("setting") { |name, place| Core::SettingDeclaration.new(name:, place:) },
            commands: nodes("command").map { |node| @commands.declared(node) },
            steps: named_nodes("step") { |name, place| Core::StepDeclaration.new(name:, place:) },
            **artifacts)
        end

        private def nodes(name) = @document.nodes.select { |node| node.name == name }

        private def named_nodes(name)
          nodes(name).map { |node| yield named(node, "#{name} NAME"), node.place }
        end

        # The name of a node that takes nothing else.
        private def named(node, usage)
          name = @document.string(node, usage)
          @document.properties(node, [])
          no_children(node)
          name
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
          first, again = nodes("artifacts")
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

        private def no_children(node) = @document.children(node, [])
      end
    end
  end
end
