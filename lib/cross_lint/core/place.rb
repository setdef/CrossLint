# frozen_string_literal: true

module CrossLint
  module Core
    class Place < Data.define(:file, :line)
      def initialize(file:, line: nil) = super

      def to_s = [file, line].compact.join(":")
    end
  end
end
