# frozen_string_literal: true

require_relative "shared_plugin"

module CrossLint
  module Core
    class ReadConfiguration < Data.define(:configuration, :crosslint)
      def call(root)
        # A configuration this CrossLint is too old for is never read, since
        # its other lines may mean what this CrossLint can't know.
        configuration.minimum(root)&.check(crosslint)
        # Everything that reads a listing may print its URL in a mistake, so
        # a URL with a secret is refused before any of it does.
        configuration.read(root).tap { |read| SharedPlugin.refuse_secrets(read) }
      end
    end
  end
end
