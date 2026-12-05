# frozen_string_literal: true

module CrossLint
  module Adapters
    class KDLConfiguration
      class Renderer
        # What a string can't hold as it is. KDL has a short escape for some,
        # and writes any other as \u{HEX}.
        ESCAPED = /[\\"\p{Cc}\p{Zl}\p{Zp}]/

        ESCAPES = { "\\" => "\\\\", "\"" => "\\\"", "\n" => "\\n", "\r" => "\\r", "\t" => "\\t" }.freeze

        class Line < Data.define(:name, :arguments, :properties, :children); end

        def initialize(configuration)
          @configuration = configuration
        end

        def text = [plugins, policies, modes].reject(&:empty?).map { |lines| lines.map { |line| node(line, "") }.join }.join("\n")

        private def plugins
          @configuration.plugins.map do |listed|
            Line.new(name: "plugin", arguments: [listed.name], properties: { "ref" => listed.ref, "path" => listed.path }.compact,
              children: listed.settings)
          end
        end

        private def policies
          @configuration.policies.map do |policy|
            Line.new(name: "policy", arguments: [policy.name], properties: { "enabled" => policy.enabled, "severity" => policy.severity&.to_s }.compact,
              children: [])
          end
        end

        private def modes
          { "warnings" => @configuration.warnings, "verbosity" => @configuration.verbosity }.filter_map do |name, mode|
            Line.new(name:, arguments: [mode.to_s], properties: {}, children: []) if mode
          end
        end

        private def node(line, indent)
          head = [line.name, *line.arguments.map { |each| value(each) }, *line.properties.map { |key, each| "#{key}=#{value(each)}" }].join(" ")
          children = line.children
          return "#{indent}#{head}\n" if children.empty?

          "#{indent}#{head} {\n#{children.map { |child| node(child, "#{indent}  ") }.join}#{indent}}\n"
        end

        private def value(each)
          case each
          when String then %("#{each.gsub(ESCAPED) { |char| ESCAPES.fetch(char) { format('\\u{%x}', char.ord) } }}")
          when true then "#true"
          when false then "#false"
          when nil then "#null"
          else raise(ArgumentError, "can't write #{each.inspect} as a KDL value")
          end
        end
      end
    end
  end
end
