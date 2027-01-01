# frozen_string_literal: true

module CrossLint
  module Core
    class Place < Data.define(:file, :line, :repository)
      def initialize(file:, line: nil, repository: nil) = super

      def to_s = [repository, [file, line].compact.join(":")].compact.join(": ")
    end
  end
end
