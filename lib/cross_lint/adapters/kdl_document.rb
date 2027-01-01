# frozen_string_literal: true

require_relative "../core"
require_relative "kdl_document/text"

module CrossLint
  module Adapters
    class KDLDocument
      class Node < Data.define(:name, :place, :arguments, :properties, :children, :property_spans)
        def mistake(message) = Mistake.new(message, place:)

        def counted_arguments(usage, count)
          return arguments if arguments.size == count

          raise mistake("has #{arguments.size} #{(arguments.size == 1) ? 'argument' : 'arguments'}; write it as #{usage}")
        end

        def strings(usage, count)
          counted_arguments(usage, count).each do |value|
            raise mistake("has #{value.inspect} where a string goes; write it as #{usage}") unless value.is_a?(String)
          end
        end

        def string(usage)
          strings(usage, 1)
          arguments.first
        end

        def allowed_properties(allowed)
          unknown = properties.keys - allowed
          return properties if unknown.empty?

          raise mistake(Core::Spelling.unknown("property", unknown.first, allowed, none: "#{name} takes none"))
        end

        def allowed_children(allowed)
          KDLDocument.allowed(children, allowed, place, none: "#{name} takes no children")
        end

        def string_property(property)
          return unless properties.key?(property)

          value = properties.fetch(property)
          return value if value.is_a?(String)

          raise mistake("#{property}= takes a string, not #{value.inspect}")
        end

        def boolean_property(property)
          return unless properties.key?(property)

          value = properties.fetch(property)
          return value if [true, false].include?(value)

          raise mistake("#{property}= takes #true or #false, not #{value.inspect}")
        end

        def choice(property, value, choices)
          return value.to_sym if choices.include?(value)

          raise mistake(Core::Spelling.unknown(property, value, choices))
        end

        def optional_child(child_name) = KDLDocument.only(children, child_name, place)

        def required_child(child_name)
          optional_child(child_name) || raise(mistake("has no #{child_name}"))
        end
      end

      class Typed < Data.define(:type, :value); end

      CROSSLINT = "crosslint"

      CROSSLINT_USAGE = %(crosslint min="1.2")

      def self.allowed(nodes, names, holder, none: "there are none")
        stray = nodes.find { |node| !names.include?(node.name) }
        raise Mistake.new(Core::Spelling.unknown("node", stray.name, names, none:), place: holder) if stray
      end

      def self.only(nodes, name, holder)
        first, again = nodes.select { |node| node.name == name }
        raise Mistake.new("has #{name} twice; keep one", place: holder) if again

        first
      end

      attr_reader :file

      def self.source(path) = File.binread(path).force_encoding(Encoding::UTF_8)

      def self.load(path, file, typed: {}, repository: nil) = new(source(path), file, typed:, repository:)

      def initialize(source, file, typed: {}, repository: nil)
        @file = file
        @place = Core::Place.new(file:, repository:)
        raise Mistake.new("isn't valid UTF-8", place: @place) unless source.valid_encoding?

        @text = Text.new(source, @place, typed)
      end

      def nodes = @nodes ||= @text.nodes

      def plain_string(node, name) = @text.plain_string(node, name)

      def first_strings(name) = @text.first_strings(name)

      def nodes_called(name) = nodes.select { |node| node.name == name }

      def only_node(name) = KDLDocument.only(nodes, name, @place)

      def allowed_nodes(names) = KDLDocument.allowed(nodes, names, @place)

      def minimum
        line = @text.first_called(CROSSLINT, "min")
        return unless line

        before = @text.first_name
        unless before == CROSSLINT
          raise line.mistake("comes after #{before}; write it before every other node, so that a CrossLint too old for the file says so " \
            "before it reads any other")
        end
        raise line.mistake("has no min=; write it as #{CROSSLINT_USAGE}") unless line.properties.key?("min")

        text = line.properties.fetch("min")
        found = Core::MinimumVersion.parse(text, place: line.place) if text.is_a?(String)
        found || raise(line.mistake("min= takes a version of one to three numbers in a string, with no operator or pre-release part, " \
          "such as min=\"1.2\", not #{text.inspect}"))
      end

      def whole_minimum
        found = minimum
        line = only_node(CROSSLINT)
        return unless line

        line.counted_arguments(CROSSLINT_USAGE, 0)
        line.allowed_properties(["min"])
        line.allowed_children([])
        found
      end
    end
  end
end
