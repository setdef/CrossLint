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
          raise @document.mistake(Core::Spelling.unknown("node", stray.name, NODES), stray) if stray

          Core::Configuration.new(file: @document.file, plugins: nodes("plugin").map { |node| plugin(node) },
            policies: nodes("policy").map { |node| policy(node) },
            warnings: mode("warnings", WARNINGS), verbosity: mode("verbosity", VERBOSITIES))
        end

        private def nodes(name) = @document.nodes.select { |node| node.name == name }

        private def plugin(node)
          name = @document.string(node, "plugin NAME { ... }")
          @document.properties(node, %w[ref path])
          Core::ListedPlugin.new(name:, ref: @document.string_property(node, "ref"), path: @document.string_property(node, "path"),
            settings: node.children.map { |child| setting(child) }, place: node.place)
        end

        private def setting(node)
          Core::Setting.new(name: node.name, arguments: node.arguments, properties: node.properties,
            children: node.children.map { |child| setting(child) }, place: node.place)
        end

        private def policy(node)
          name = @document.string(node, "policy PLUGIN/POLICY enabled=#false")
          @document.properties(node, %w[enabled severity])
          @document.children(node, [])
          enabled = @document.boolean_property(node, "enabled")
          severity = @document.string_property(node, "severity")
          raise @document.mistake("policy #{name.dump} changes nothing; give it enabled=#false or severity=", node) if enabled.nil? && severity.nil?

          Core::PolicySetting.new(name:, enabled:, severity: severity && @document.choice(node, "severity", severity, SEVERITIES),
            place: node.place)
        end

        private def mode(name, choices)
          found = nodes(name)
          again = found.at(1)
          raise @document.mistake("#{name} is set twice; the first is on line #{found.fetch(0).place.line}", again) if again

          node = found.first
          return unless node

          value = @document.string(node, "#{name} MODE")
          @document.properties(node, [])
          @document.children(node, [])
          @document.choice(node, name, value, choices)
        end
      end
    end
  end
end
