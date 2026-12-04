# frozen_string_literal: true

require_relative "../fetch_error"
require_relative "../mistake"
require_relative "../shared_plugin"
require_relative "../spelling"

module CrossLint
  module Core
    class LoadProject
      module PluginSource
        def self.for(listing, root:, built_in:, shared_plugins:, fetching:)
          return SharedSource.new(listing:, shared_plugins:, fetching:) if listing.shared?(shared_plugins)
          return LocalSource.new(listing:, root:) if listing.kind == :local

          BuiltInSource.new(listing:, built_in:)
        end

        def fail_at(message) = raise(Mistake.new(message, place: listing.place))

        def where(folder) = folder.empty? ? "the project's root" : folder

        def built_in? = false

        private def refuse_ref_and_path
          fail_at("only a shared plugin takes ref=") if listing.ref
          fail_at("only a shared plugin takes path=") if listing.path
        end
      end

      class LocalSource < Data.define(:listing, :root)
        include PluginSource

        # A name that starts with / is relative to the root too, as the
        # configuration reference says of every local plugin.
        def base_and_folder
          refuse_ref_and_path
          cleaned = Pathname.new(listing.name.sub(%r{\A/+}, "")).cleanpath.to_s
          [root, (cleaned == ".") ? "" : cleaned]
        end

        def described = "a local plugin"
      end

      class BuiltInSource < Data.define(:listing, :built_in)
        include PluginSource

        def base_and_folder
          refuse_ref_and_path
          name = listing.name
          folder = built_in.fetch(name) { fail_at(Spelling.unknown("built-in plugin", name, built_in.keys, none: "this CrossLint has none")) }
          [File.dirname(folder), File.basename(folder)]
        end

        def described = "a built-in plugin"

        def built_in? = true
      end

      # The shared plugin's folder in the user's cache is the base, so that
      # the plugin's name is the name of that folder, as for any plugin.
      class SharedSource < Data.define(:listing, :shared_plugins, :fetching)
        include PluginSource

        def base_and_folder
          url, path = listing.name, listing.path
          ref = listing.ref || fail_at("shared plugin #{url.dump} needs ref=, a tag or a full commit SHA")
          refusal = SharedPlugin.path_refusal(url, ref, path)
          fail_at(refusal) if refusal
          SharedPlugin.plugin_name(url) || fail_at("can't name a plugin from #{url.dump}, whose last path segment has other characters " \
            "than letters, digits, and . _ -; a plugin's name is its repository's name")

          folder = begin
            fetching ? shared_plugins.fetch(url, ref) : shared_plugins.cached(url, ref)
          rescue FetchError => error
            fail_at("couldn't fetch shared plugin #{listing.plugin_name} from #{url} at #{ref}: " + error.message)
          end
          [folder, path || ""] if folder
        end

        def where(_folder)
          url, ref, path = listing.name, listing.ref, listing.path
          path ? "folder #{path.dump} of #{url} at #{ref}" : "the root of #{url} at #{ref}"
        end

        def described
          path = listing.path
          "a shared plugin from #{listing.name} at #{listing.ref}#{" (#{path})" if path}"
        end
      end
    end
  end
end
