# frozen_string_literal: true

require_relative "conditions"

module CrossLint
  module Adapters
    class KDLPluginManifests
      class Policies
        def initialize(document)
          @document = document
          @conditions = Conditions.new(document)
        end

        def declared(node)
          name = @document.string(node, "policy NAME { ... }")
          @document.properties(node, [])
          @document.children(node, %w[applies-to when rule])
          applies_to = @document.optional_child(node, "applies-to")&.then { |child| applies_to(child) }
          condition = @document.optional_child(node, "when")
          rules = node.children.select { |child| child.name == "rule" }
          raise @document.mistake("policy #{name.dump} has no rule", node) if rules.empty?

          Core::Policy.new(name:, applies_to:, condition: condition && @conditions.stated(condition), rules: rules.map { |rule| rule(rule) },
            place: node.place)
        end

        private def applies_to(node)
          artifact = @document.string(node, "applies-to ARTIFACT")
          @document.properties(node, [])
          @document.children(node, [])
          Core::AppliesTo.new(artifact:, place: node.place)
        end

        private def rule(node)
          name = @document.string(node, "rule RULE")
          @document.children(node, [])
          severity = @document.string_property(node, "severity")
          Core::PolicyRule.new(name:, arguments: node.properties.except("severity"),
            severity: severity && @document.choice(node, "severity", severity, SEVERITIES), place: node.place)
        end
      end
    end
  end
end
