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
          @document.allowed_nodes(NODES)

          Core::Configuration.new(file: @document.file, plugins: @document.nodes_called("plugin").map { |node| plugin(node) },
            policies: @document.nodes_called("policy").map { |node| policy(node) },
            warnings: mode("warnings", WARNINGS), verbosity: mode("verbosity", VERBOSITIES))
        end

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
          raise node.mistake("changes nothing; give it enabled=#false or severity=") if enabled.nil? && severity.nil?

          Core::PolicySetting.new(name:, enabled:, severity: severity && node.choice("severity", severity, SEVERITIES),
            place: node.place)
        end

        private def mode(name, choices)
          node = @document.only_node(name)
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
