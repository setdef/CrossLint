# frozen_string_literal: true

require_relative "../project"
require_relative "plugin_source"

module CrossLint
  module Core
    class LoadProject
      class PluginFinder
        def initialize(root:, configuration:, manifests:, shared_plugins:, built_in:, crosslint:, fetching:)
          @root = root
          @configuration = configuration
          @manifests = manifests
          @shared_plugins = shared_plugins
          @built_in = built_in
          @crosslint = crosslint
          @fetching = fetching
        end

        def plugin(index, loaded)
          listings = @configuration.plugins
          listing = listings.fetch(index)
          source = source(listing)
          path = listing.path
          again = listings.take(index).any? { |other| other.name == listing.name && other.path == path }
          raise Mistake.twice("is listed", again: listing, having: path && "path=#{path.dump}") if again

          found = source.base_and_folder
          return unless found

          base, folder = found
          expanded = File.expand_path(folder, base)
          name = File.basename(expanded)
          repository = source.repository
          @manifests.minimum(base, folder, repository:)&.check(@crosslint, of: "plugin #{name}")
          manifest = @manifests.read(base, folder, repository:) || source.fail_at("no #{@manifests.file} in #{source.where(folder)}")
          check_name(source, name, loaded)
          Plugin.new(name:, folder: expanded, listing:, manifest:)
        end

        def from(plugin) = "#{plugin.name}, #{source(plugin.listing).described}, in #{plugin.folder}"

        private def source(listing) = PluginSource.for(listing, root: @root, built_in: @built_in, shared_plugins: @shared_plugins, fetching: @fetching)

        private def check_name(source, name, loaded)
          if !source.built_in? && @built_in.key?(name)
            source.fail_at("is named #{name.dump}, the name of a built-in plugin, which no local or shared plugin " \
              "can have; rename the plugin's folder, since a plugin's name is its folder's name")
          end
          same = loaded.find { |plugin| plugin.name == name }
          return unless same

          source.fail_at("is named #{name.dump}, as plugin #{same.listing.shown.dump} is, since a plugin's name is its folder's name")
        end
      end
    end
  end
end
