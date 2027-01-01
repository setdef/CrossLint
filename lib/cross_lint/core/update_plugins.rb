# frozen_string_literal: true

require_relative "read_configuration"
require_relative "update_plugins/compatible"
require_relative "update_plugins/latest"
require_relative "update_plugins/search"
require_relative "update_plugins/tags"

module CrossLint
  module Core
    class Update < Data.define(:listing, :newest, :newer, :skipped)
      def initialize(listing:, newest:, newer: [], skipped: [])
        super
      end

      def current? = newest == listing.ref

      def untagged? = newest.nil? && !pinned?

      def pinned? = VersionTag.parse(listing.ref.to_s).nil?

      def line(dry_run:, crosslint:) = "#{listing.shown}: #{what(dry_run)}#{skips(crosslint)}#{incompatible}"

      private def what(dry_run)
        ref = listing.ref
        if pinned?
          "is at #{ref}, which isn't a plain version tag, vX.Y.Z or X.Y.Z, so update leaves it alone"
        elsif untagged?
          "has no tag that is a version, vX.Y.Z or X.Y.Z, so it stays at #{ref}"
        elsif current? && skipped.any?
          "stays at #{ref}"
        elsif current?
          "is at its newest #{'compatible ' if newer.any?}tag, #{ref}"
        else
          "#{dry_run ? 'would move' : 'moved'} from #{ref} to #{newest}"
        end
      end

      private def skips(crosslint)
        # Tags next to each other share the reason the clause ends with.
        clauses = skipped.chunk(&:needs_newer).map { |_, tags| "; skipped #{tags.map(&:listed).join(', and ')}#{tags.first.because(crosslint)}" }
        clauses.join
      end

      private def incompatible
        return "" if newer.empty?

        # No update fetches these versions, so the line can't say whether
        # the highest one is a tag this CrossLint reads.
        highest = newer.last
        "; newer incompatible versions: #{newer.join(', ')}; crosslint update --latest moves to #{highest}, " \
          "or, when #{highest} needs a newer CrossLint, to the newest tag below it that this CrossLint reads"
      end
    end

    class UpdateResult < Data.define(:updates, :dry_run, :crosslint)
      def changes = updates.reject { |update| update.pinned? || update.current? || update.untagged? }

      def lines = updates.map { |update| update.line(dry_run:, crosslint:) }

      def refs
        changes.to_h do |change|
          # A change always has a newest tag: a plugin with none is untagged.
          newest = change.newest #: String
          listing = change.listing
          key = [listing.name, listing.path] #: [String, String?]
          [key, newest]
        end
      end

      def written(file)
        changes = self.changes
        set, left = dry_run ? ["would set", "would leave"] : ["set", "left"]
        return "#{file}: #{left} it as it is, since no plugin moves" if changes.empty?

        changes.map { |change| "#{file}: #{set} ref=#{change.newest} of #{change.listing.shown}, where it was #{change.listing.ref}" }.join("\n")
      end
    end

    class UpdatePlugins
      def initialize(configuration:, shared_plugins:, manifests:, crosslint:, debug: nil)
        @configuration = configuration
        @shared_plugins = shared_plugins
        @manifests = manifests
        @crosslint = crosslint
        @debug = debug
      end

      def call(start, dry_run: false, latest: false)
        root = @configuration.find_root(start) || raise(Mistake.no_configuration(@configuration.file, start))
        configuration = ReadConfiguration.new(configuration: @configuration, manifests: @manifests, crosslint: @crosslint).call(root)
        result = UpdateResult.new(updates: updates(configuration, latest ? Latest : Compatible), dry_run:, crosslint: @crosslint)
        @configuration.set_refs(root, result.refs) unless dry_run || result.changes.empty?
        @debug&.write("write") { result.written(configuration.file) }
        result
      end

      private def updates(configuration, reach)
        tags = Tags.new(shared_plugins: @shared_plugins, manifests: @manifests, crosslint: @crosslint)
        shared = configuration.plugins.select { |listing| listing.shared?(@shared_plugins) }
        shared.map { |listing| Search.new(listing:, tags:, reach:, debug: @debug).call }
      end
    end
  end
end
