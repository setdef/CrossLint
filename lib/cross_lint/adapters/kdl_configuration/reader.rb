# frozen_string_literal: true

require_relative "../kdl_document"

module CrossLint
  module Adapters
    class KDLConfiguration
      class Reader
        NODES = %w[plugin policy warnings verbosity crosslint].freeze

        WARNINGS = %w[all none error].freeze

        VERBOSITIES = %w[normal quiet silent].freeze

        SEVERITIES = %w[error warning].freeze

        def initialize(document)
          @document = document
        end

        def configuration
          @document.whole_minimum
          stray = @document.nodes.find { |node| !NODES.include?(node.name) }
          raise stray.mistake(Core::Spelling.unknown("node", stray.name, NODES)) if stray

          Core::Configuration.new(file: @document.file, plugins: nodes("plugin").map { |node| plugin(node) },
            policies: nodes("policy").map { |node| policy(node) },
            warnings: mode("warnings", WARNINGS), verbosity: mode("verbosity", VERBOSITIES))
        end

        private def nodes(name) = @document.nodes.select { |node| node.name == name }

        private def plugin(node)
          name = node.string("plugin NAME { ... }")
          node.allowed_properties(%w[ref path])
          Core::ListedPlugin.new(name:, ref: node.string_property("ref"), path: node.string_property("path"),
            settings: node.children.map { |child| setting(child) }, place: node.place)
        end

        private def setting(node)
          Core::Setting.new(name: node.name, arguments: node.arguments, properties: node.properties,
            children: node.children.map { |child| setting(child) }, place: node.place)
        end

        private def policy(node)
          name = node.string("policy PLUGIN/POLICY enabled=#false")
          node.allowed_properties(%w[enabled severity])
          node.allowed_children([])
          enabled = node.boolean_property("enabled")
          severity = node.string_property("severity")
          raise node.mistake("policy #{name.dump} changes nothing; give it enabled=#false or severity=") if enabled.nil? && severity.nil?

          Core::PolicySetting.new(name:, enabled:, severity: severity && node.choice("severity", severity, SEVERITIES),
            place: node.place)
        end

        private def mode(name, choices)
          found = nodes(name)
          again = found.at(1)
          raise again.mistake("#{name} is set twice; the first is on line #{found.fetch(0).place.line}") if again

          node = found.first
          return unless node

          value = node.string("#{name} MODE")
          node.allowed_properties([])
          node.allowed_children([])
          node.choice(name, value, choices)
        end
      end
    end
  end
end
