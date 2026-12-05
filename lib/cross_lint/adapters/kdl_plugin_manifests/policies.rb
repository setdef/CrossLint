# frozen_string_literal: true

require_relative "conditions"

module CrossLint
  module Adapters
    class KDLPluginManifests
      class Policies
        def initialize
          @conditions = Conditions.new
        end

        def declared(node)
          name = node.string("policy NAME { ... }")
          node.allowed_properties([])
          node.allowed_children(%w[applies-to when rule])
          applies_to = node.optional_child("applies-to")&.then { |child| applies_to(child) }
          condition = node.optional_child("when")
          rules = node.children.select { |child| child.name == "rule" }
          raise node.mistake("policy #{name.dump} has no rule") if rules.empty?

          Core::Policy.new(name:, applies_to:, condition: condition && @conditions.stated(condition), rules: rules.map { |rule| rule(rule) },
            place: node.place)
        end

        private def applies_to(node)
          artifact = node.string("applies-to ARTIFACT")
          node.allowed_properties([])
          node.allowed_children([])
          Core::AppliesTo.new(artifact:, place: node.place)
        end

        private def rule(node)
          name = node.string("rule RULE")
          node.allowed_children([])
          severity = node.string_property("severity")
          Core::PolicyRule.new(name:, arguments: node.properties.except("severity"),
            severity: severity && node.choice("severity", severity, SEVERITIES), place: node.place)
        end
      end
    end
  end
end
