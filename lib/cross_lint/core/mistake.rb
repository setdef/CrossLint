# frozen_string_literal: true

require_relative "place"

module CrossLint
  module Core
    class Mistake < StandardError
      attr_reader :place

      def initialize(message, place: nil)
        super(message)
        @place = place
      end

      def file = place&.file

      def line = place&.line

      def all = [self]

      def self.no_configuration(file, start)
        new("no #{file} in #{start} or any folder above it; run crosslint init in the project's root to write one")
      end

      def self.twice(done, again:, having: nil) = new("#{done} twice#{" with #{having}" if having}; keep one", place: again.place)

      def self.credentials(place)
        new("a plugin's URL has a user name or password, which would be in the configuration and on standard error; " \
          "remove it, and give Git the credentials with a Git credential helper (git help credentials)", place:)
      end

      def self.query_or_fragment(place)
        new("a plugin's URL has a query or a fragment, which could hold a secret that would be on standard error; " \
          "remove it, and give Git the credentials with a Git credential helper (git help credentials)", place:)
      end

      def location = place.to_s

      def text = [location, message].reject(&:empty?).join(": ")
    end
  end
end
