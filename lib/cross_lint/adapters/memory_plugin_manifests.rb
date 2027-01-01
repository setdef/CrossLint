# frozen_string_literal: true

require_relative "../core"

module CrossLint
  module Adapters
    class MemoryPluginManifests
      attr_reader :file

      def initialize(folders = {}, file: "plugin.kdl", minimums: {})
        @folders = folders
        @file = file
        @minimums = minimums
      end

      def exist?(root, folder) = @folders.key?(File.expand_path(folder, root))

      def minimum(root, folder, repository: nil)
        found = @minimums[File.expand_path(folder, root)]
        return found unless found && repository

        Core::MinimumVersion.parse(found.text, place: placed(found.place, repository))
      end

      def read(root, folder, repository: nil)
        manifest = @folders[File.expand_path(folder, root)]
        raise repository ? placed(manifest, repository) : manifest if manifest.is_a?(Mistake)

        repository ? placed(manifest, repository) : manifest
      end

      private def placed(held, repository)
        case held
        when Core::Place then held.with(repository:)
        when Mistake then Mistake.new(held.message, place: placed(held.place, repository))
        when Data then held.with(**held.to_h.transform_values { |value| placed(value, repository) })
        when Array then held.map { |value| placed(value, repository) }
        else held
        end
      end
    end
  end
end
