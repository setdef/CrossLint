# frozen_string_literal: true

require_relative "place"

module CrossLint
  module Core
    class Mistake < StandardError
      attr_reader :place

      def initialize(message, place: nil, file: nil, line: nil)
        super(message)
        @place = place || (Place.new(file:, line:) if file)
      end

      def file = place&.file

      def line = place&.line

      def self.no_configuration(file, start)
        new("no #{file} in #{start} or any folder above it; run crosslint init in the project's root to write one")
      end

      def self.credentials(file, line)
        new("a plugin's URL has a user name or password, which would be in the configuration and on standard error; " \
          "remove it, and give Git the credentials with a Git credential helper (git help credentials)", file:, line:)
      end

      def self.query_or_fragment(file, line)
        new("a plugin's URL has a query or a fragment, which could hold a secret that would be on standard error; " \
          "remove it, and give Git the credentials with a Git credential helper (git help credentials)", file:, line:)
      end

      def location = place.to_s
    end
  end
end
