# frozen_string_literal: true

require_relative "../core"
require_relative "kdl_document/text"

module CrossLint
  module Adapters
    class KDLDocument
      class Node < Data.define(:name, :place, :arguments, :properties, :children, :property_spans)
        def mistake(message) = Core::Mistake.new(message, place:)

        def counted_arguments(usage, count)
          return arguments if arguments.size == count

          raise mistake("#{name} has #{arguments.size} #{(arguments.size == 1) ? 'argument' : 'arguments'}; write it as #{usage}")
        end

        def strings(usage, count)
          counted_arguments(usage, count).each do |value|
            raise mistake("#{name} has #{value.inspect} where a string goes; write it as #{usage}") unless value.is_a?(String)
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
          children.each do |child|
            next if allowed.include?(child.name)

            raise child.mistake(Core::Spelling.unknown("node", child.name, allowed, none: "#{name} takes no children"))
          end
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

        def optional_child(child_name)
          found = children.select { |child| child.name == child_name }
          again = found.at(1)
          raise again.mistake("#{name} has #{child_name} twice; the first is on line #{found.fetch(0).place.line}") if again

          found.first
        end

        def required_child(child_name)
          optional_child(child_name) || raise(mistake("#{name} #{arguments.first.dump} has no #{child_name}"))
        end
      end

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

      def nodes_called(name) = nodes.select { |node| node.name == name }

      # Only the line's min= is read, so that a newer CrossLint can add
      # other properties to the line and still have an older one name the
      # version it needs.
      def minimum
        first, again = nodes_called(CROSSLINT)
        return unless first
        raise again.mistake("crosslint is set twice; the first is on line #{first.place.line}") if again

        top = nodes.fetch(0)
        unless top.equal?(first)
          raise first.mistake("crosslint comes after #{top.name} on line #{top.place.line}; write it as the first line, so that a CrossLint too old " \
            "for the file says so before it reads any other")
        end
        raise first.mistake("crosslint has no min=; write it as #{CROSSLINT_USAGE}") unless first.properties.key?("min")

        text = first.properties.fetch("min")
        found = Core::MinimumVersion.parse(text, place: first.place) if text.is_a?(String)
        found || raise(first.mistake("crosslint min= takes a version of one to three numbers in a string, with no operator or pre-release part, " \
          "such as min=\"1.2\", not #{text.inspect}"))
      end

      # The minimum, once the rest of its line is checked too.
      def whole_minimum
        found = minimum
        return unless found

        line = nodes.fetch(0)
        line.counted_arguments(CROSSLINT_USAGE, 0)
        line.allowed_properties(["min"])
        line.allowed_children([])
        found
      end
    end
  end
end
