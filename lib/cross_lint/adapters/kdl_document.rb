# frozen_string_literal: true

require_relative "../core"
require_relative "kdl_document/text"

module CrossLint
  module Adapters
    class KDLDocument
      class Node < Data.define(:name, :place, :arguments, :properties, :children, :property_spans); end

      # A property's value with the one type annotation its document allows there.
      class Typed < Data.define(:type, :value); end

      CROSSLINT = "crosslint"

      CROSSLINT_USAGE = %(crosslint min="1.2")

      attr_reader :file, :nodes

      # Read as bytes and taken as UTF-8, so a file reads the same whatever
      # the system's default encoding.
      def self.source(path) = File.binread(path).force_encoding(Encoding::UTF_8)

      def self.load(path, file, typed: {}) = new(source(path), file, typed:)

      # A newer CrossLint may write KDL that this one can't parse, so when
      # it can't, the fewest lines before the mistake that parse into a
      # node are read alone, for a crosslint line there.
      def self.minimum(source, file, typed: {})
        new(source, file, typed:).minimum
      rescue Core::Mistake => mistake
        before = source.lines.take((mistake.line || 1) - 1)
        first = (1..(before.size)).lazy.filter_map { |count| first_nodes(before.take(count).join, file, typed) }.first
        first&.minimum || raise(mistake)
      end

      def self.first_nodes(source, file, typed)
        document = new(source, file, typed:)
        document unless document.nodes.empty?
      rescue Core::Mistake
        nil
      end
      private_class_method :first_nodes

      def initialize(source, file, typed: {})
        @file = file
        raise Core::Mistake.new("isn't valid UTF-8", place: Core::Place.new(file:)) unless source.valid_encoding?

        @text = Text.new(source, file, typed)
        @nodes = @text.nodes
      end

      def plain_string(node, name) = @text.plain_string(node, name)

      def mistake(message, node) = Core::Mistake.new(message, place: node.place)

      # Only the line's min= is read, so that a newer CrossLint can add
      # other properties to the line and still have an older one name the
      # version it needs.
      def minimum
        first, again = nodes.select { |node| node.name == CROSSLINT }
        return unless first
        raise mistake("crosslint is set twice; the first is on line #{first.place.line}", again) if again

        top = nodes.fetch(0)
        unless top.equal?(first)
          raise mistake("crosslint comes after #{top.name} on line #{top.place.line}; write it as the first line, so that a CrossLint too old " \
            "for the file says so before it reads any other", first)
        end
        raise mistake("crosslint has no min=; write it as #{CROSSLINT_USAGE}", first) unless first.properties.key?("min")

        text = first.properties.fetch("min")
        found = Core::MinimumVersion.parse(text, place: first.place) if text.is_a?(String)
        found || raise(mistake("crosslint min= takes a version of one to three numbers in a string, with no operator or pre-release part, " \
          "such as min=\"1.2\", not #{text.inspect}", first))
      end

      # The minimum, once the rest of its line is checked too.
      def whole_minimum
        found = minimum
        return unless found

        line = nodes.fetch(0)
        arguments(line, CROSSLINT_USAGE, 0)
        properties(line, ["min"])
        children(line, [])
        found
      end

      def arguments(node, usage, count)
        values = node.arguments
        return values if values.size == count

        raise mistake("#{node.name} has #{values.size} #{(values.size == 1) ? 'argument' : 'arguments'}; write it as #{usage}", node)
      end

      def strings(node, usage, count)
        arguments(node, usage, count).each do |value|
          raise mistake("#{node.name} has #{value.inspect} where a string goes; write it as #{usage}", node) unless value.is_a?(String)
        end
      end

      def string(node, usage)
        strings(node, usage, 1)
        node.arguments.first
      end

      def properties(node, allowed)
        unknown = node.properties.keys - allowed
        return node.properties if unknown.empty?

        raise mistake(Core::Spelling.unknown("property", unknown.first, allowed, none: "#{node.name} takes none"), node)
      end

      def children(node, allowed)
        node.children.each do |child|
          next if allowed.include?(child.name)

          raise mistake(Core::Spelling.unknown("node", child.name, allowed, none: "#{node.name} takes no children"), child)
        end
      end

      def string_property(node, name)
        return unless node.properties.key?(name)

        value = node.properties.fetch(name)
        return value if value.is_a?(String)

        raise mistake("#{name}= takes a string, not #{value.inspect}", node)
      end

      def boolean_property(node, name)
        return unless node.properties.key?(name)

        value = node.properties.fetch(name)
        return value if [true, false].include?(value)

        raise mistake("#{name}= takes #true or #false, not #{value.inspect}", node)
      end

      def choice(node, name, value, choices)
        return value.to_sym if choices.include?(value)

        raise mistake(Core::Spelling.unknown(name, value, choices), node)
      end

      def optional_child(node, name)
        found = node.children.select { |child| child.name == name }
        again = found.at(1)
        raise mistake("#{node.name} has #{name} twice; the first is on line #{found.fetch(0).place.line}", again) if again

        found.first
      end

      def required_child(node, name)
        optional_child(node, name) || raise(mistake("#{node.name} #{node.arguments.first.dump} has no #{name}", node))
      end
    end
  end
end
