# frozen_string_literal: true

require_relative "../mistake"
require_relative "configuration"
require_relative "place"

module CrossLint
  module Core
    class ReadConfiguration < Data.define(:configuration, :manifests, :crosslint)
      # A URL can hold a password before an "@", and a token after a "?" or "#".
      MAY_HOLD_SECRET = /[@?#]/

      def call(root)
        # A configuration this CrossLint is too old for is never read, since
        # its other lines may mean what this CrossLint can't know.
        configuration.minimum(root)&.check(crosslint)
        # A mistake in the rest of the configuration names the plugin it is
        # about, so a name that may hold a secret is refused first.
        refuse_secrets(root)
        configuration.read(root)
      end

      private def refuse_secrets(root)
        refused = configuration.plugin_names(root).any? { |name| name.match?(MAY_HOLD_SECRET) && !local_plugin?(root, name) }
        raise Mistake.secret_in_name(Place.new(file: configuration.file).inside("plugin")) if refused
      end

      private def local_plugin?(root, name)
        # No folder's name has a NUL, and Ruby raises on a path with one.
        ListedPlugin.local?(name) && !name.include?("\0") && manifests.exist?(root, ListedPlugin.folder_of(name))
      end
    end
  end
end
