# frozen_string_literal: true

module CrossLint
  module Core
    class Place < Data.define(:file, :line, :nodes, :repository)
      def initialize(file:, line: nil, nodes: [], repository: nil) = super

      def inside(node) = with(nodes: nodes + [node])

      def outermost = with(nodes: nodes.take(1))

      def to_s = [repository, [file, line].compact.join(":"), *nodes].compact.join(": ")
    end
  end
end
