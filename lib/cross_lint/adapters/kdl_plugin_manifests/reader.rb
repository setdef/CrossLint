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
          @artifacts = ArtifactDeclarations.new
          @policies = Policies.new
          @commands = Commands.new
        end

        def manifest
          @document.whole_minimum
          check_nodes
          helpers = Helpers.new(@document)
          blockless, policies = @document.nodes_called("policy").partition { |node| node.children.empty? }
          Core::Manifest.new(file: @document.file, artifacts: @document.nodes_called("artifact").map { |node| @artifacts.declared(node) },
            policies: policies.map { |node| @policies.declared(node) },
            rules: @document.nodes_called("rule").map { |node| rule(node, helpers) },
            helpers: helpers.programs,
            step_policies: blockless.map { |node| Core::StepPolicy.new(name: named(node, "policy NAME { ... }"), place: node.place) },
            settings: named_nodes("setting") { |name, place| Core::SettingDeclaration.new(name:, place:) },
            commands: @document.nodes_called("command").map { |node| @commands.declared(node) },
            steps: named_nodes("step") { |name, place| Core::StepDeclaration.new(name:, place:) },
            **artifacts(helpers))
        end

        private def check_nodes
          @document.nodes.each do |node|
            next if NODES.include?(node.name)
            raise node.mistake(FLAG_MISTAKE) if node.name == "flag"

            raise node.mistake(Core::Spelling.unknown("node", node.name, NODES))
          end
        end

        private def named_nodes(name)
          @document.nodes_called(name).map { |node| yield named(node, "#{name} NAME"), node.place }
        end

        private def named(node, usage)
          name = node.string(usage)
          node.allowed_properties([])
          no_children(node)
          name
        end

        private def rule(node, helpers)
          name = node.string("rule NAME helper=HELPER")
          raise node.mistake(format(GONE, "rule #{name.dump}")) if node.properties.key?("ruby")

          node.allowed_properties(%w[helper])
          no_children(node)
          helper = node.string_property("helper")
          raise node.mistake("rule #{name.dump} has no helper=, the helper that runs it") unless helper

          helpers.rule(name, helper, node.place)
        end

        private def artifacts(helpers)
          first, again = @document.nodes_called("artifacts")
          return {} unless first
          raise Core::Mistake.twice("artifacts is declared", again:, first:) if again
          raise first.mistake(format(GONE, "artifacts")) if first.properties.key?("ruby")

          first.counted_arguments("artifacts helper=HELPER", 0)
          first.allowed_properties(%w[helper])
          no_children(first)
          helper = first.string_property("helper")
          raise first.mistake("artifacts has no helper=, the helper that declares them") unless helper

          helpers.artifacts(helper, first.place)
        end

        private def no_children(node) = node.allowed_children([])
      end
    end
  end
end
