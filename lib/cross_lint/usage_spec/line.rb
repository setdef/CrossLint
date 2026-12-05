# frozen_string_literal: true

module CrossLint
  class UsageSpec
    class Line
      def initialize(node)
        @node = node
      end

      def name = @node.name

      def argument = arguments(1).first

      def arguments(count)
        values = @node.arguments
        return values if count.nil? || values.size == count

        raise Error, "#{name} has #{values.size} arguments, and CrossLint reads #{count}"
      end

      def properties(allowed)
        values = @node.properties
        unknown = values.keys - allowed
        raise Error, "#{name} has #{unknown.first}=, which CrossLint doesn't read" unless unknown.empty?

        values
      end

      def children(allowed)
        lines = @node.children.map { |child| Line.new(child) }
        lines.each { |line| line.refuse unless allowed.include?(line.name) }
        allowed.to_h { |each| [each, lines.select { |line| line.name == each }] }
      end

      def no_children = @node.children.first&.then { |child| Line.new(child).refuse }

      def only(count = nil)
        properties([])
        no_children
        arguments(count)
      end

      def text = only(1).first

      def help(properties) = properties.fetch("help") { raise Error, "#{name} #{argument.dump} has no help=, which the help shows" }

      def refuse = raise(Error, "#{name} is a node CrossLint doesn't read")
    end
  end
end
