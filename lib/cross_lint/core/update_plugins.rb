# frozen_string_literal: true

module CrossLint
  module Core
    class Update < Data.define(:listing, :newest, :newer, :skipped)
      def initialize(listing:, newest:, newer: [], skipped: [])
        super
      end

      def current? = newest == listing.ref

      def untagged? = newest.nil? && !pinned?

      def pinned? = VersionTag.parse(listing.ref.to_s).nil?
    end

    class UpdateResult < Data.define(:updates, :dry_run, :crosslint)
      def changes = updates.reject { |update| update.pinned? || update.current? || update.untagged? }

      def lines = updates.map { |update| what(update) + skipped(update) + newer(update) }

      private def what(update)
        listing = update.listing
        if update.pinned?
          "#{listing.shown}: is at #{listing.ref}, which isn't a plain version tag, vX.Y.Z or X.Y.Z, so update leaves it alone"
        elsif update.untagged?
          "#{listing.shown}: has no tag that is a version, vX.Y.Z or X.Y.Z, so it stays at #{listing.ref}"
        elsif update.current? && update.skipped.any?
          "#{listing.shown}: stays at #{listing.ref}"
        elsif update.current?
          "#{listing.shown}: is at its newest #{'compatible ' if update.newer.any?}tag, #{listing.ref}"
        else
          "#{listing.shown}: #{dry_run ? 'would move' : 'moved'} from #{listing.ref} to #{update.newest}"
        end
      end

      private def skipped(update)
        return "" if update.skipped.empty?

        tags = update.skipped.map { |tag, reason| "#{tag}, which #{reason}" }
        "; skipped #{tags.join(', and ')}, as this is CrossLint #{crosslint}"
      end

      # Newer incompatible versions are named whether or not the plugin moved.
      # No update fetches them, so the line can't say whether the highest
      # one is a tag this CrossLint reads.
      private def newer(update)
        return "" if update.newer.empty?

        highest = update.newer.last
        "; newer incompatible versions: #{update.newer.join(', ')}; crosslint update --latest moves to #{highest}, " \
          "or, when #{highest} needs a newer CrossLint, to the newest tag below it that this CrossLint reads"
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
        @configuration.minimum(root)&.check(@crosslint)
        configuration = @configuration.read(root)
        SharedPlugin.refuse_secrets(configuration)
        shared = configuration.plugins.select { |listing| listing.shared?(@shared_plugins) }
        # Plugins listed from folders of one repository share its tags.
        tags = {} #: Hash[String, Array[String]]
        result = UpdateResult.new(updates: shared.map { |listing| update(listing, tags, latest) }, dry_run:, crosslint: @crosslint)
        changes = result.changes
        @configuration.set_refs(root, refs(changes)) unless dry_run || changes.empty?
        @debug&.write("write") { writing(configuration.file, changes, dry_run) }
        result
      end

      private def writing(file, changes, dry_run)
        set, left = dry_run ? ["would set", "would leave"] : ["set", "left"]
        return "#{file}: #{left} it as it is, since no plugin moves" if changes.empty?

        changes.map { |change| "#{file}: #{set} ref=#{change.newest} of #{change.listing.shown}, where it was #{change.listing.ref}" }.join("\n")
      end

      private def considered(listing, ref, current)
        place = listing.place
        line = "#{listing.shown}: listed at #{ref} on line #{place.line} of #{place.file}"
        current ? line : "#{line}, which isn't a plain version tag, vX.Y.Z or X.Y.Z, so update asks for no tags"
      end

      # A change always has a newest tag: a plugin with none is untagged.
      private def refs(changes)
        changes.to_h do |change|
          newest = change.newest #: String
          key = [change.listing.name, change.listing.path] #: [String, String?]
          [key, newest]
        end
      end

      private def update(listing, tags, latest)
        ref = ref_of(listing)
        # No request for a ref that is no version: a prerelease or a
        # commit is somewhere a person put it.
        current = VersionTag.parse(ref)
        @debug&.write("plugin") { considered(listing, ref, current) }
        return Update.new(listing:, newest: nil) unless current

        listed = tags[listing.name] ||= @shared_plugins.tags(listing.name)
        @debug&.write("tag") { TagVerdicts.new(shown: listing.shown, current:, latest:).lines(listed).join("\n") }
        versions = VersionTags.parse(listed)
        reachable = latest ? versions : versions.compatible_with(current)
        newer = (latest ? VersionTags.parse([]) : versions.newer_incompatible(current)).tags.map(&:text)
        target = latest ? versions.newest(keep: current) : versions.compatible_update(current)
        return Update.new(listing:, newest: target&.text, newer:) unless target && target.version > current.version

        found, skipped = readable(listing, reachable.above(current))
        @debug&.write("tag") { "#{listing.shown}: takes no tag above #{current.text}, so it stays" } unless found
        Update.new(listing:, newest: (found || current).text, newer:, skipped:)
      rescue FetchError => error
        raise Mistake.new("couldn't list the tags of shared plugin #{listing.name}: " + error.message, place: listing.place)
      end

      # The ref of `listing`, once its ref= and path= are ones a plugin can
      # have, so that no path leads out of the plugin's repository.
      private def ref_of(listing)
        ref = listing.ref || raise(Mistake.new("shared plugin #{listing.shown.dump} needs ref=, a tag or a full commit SHA", place: listing.place))
        refusal = SharedPlugin.path_refusal(listing.name, ref, listing.path)
        raise Mistake.new(refusal, place: listing.place) if refusal

        ref
      end

      # The newest of `candidates`, newest first, whose manifest this
      # CrossLint reads, and each one before it, with why it can't. Each
      # is fetched in turn, so a tag below the one found is never fetched,
      # and the one found is in the cache for the check that follows.
      private def readable(listing, candidates)
        skipped = [] #: Array[[String, String]]
        found = candidates.find do |tag|
          reason = unreadable(listing, tag)
          skipped << [tag.text, reason] if reason
          @debug&.write("tag") { tried(listing, tag, reason) }
          reason.nil?
        end
        [found, skipped]
      end

      private def tried(listing, tag, reason)
        return "#{listing.shown}: takes #{tag.text}, whose manifest this CrossLint reads" unless reason

        "#{listing.shown}: skips #{tag.text}, which #{reason}, as this is CrossLint #{@crosslint}"
      end

      # Why this CrossLint can't read the plugin at `tag`, or nil when it can.
      private def unreadable(listing, tag)
        folder = @shared_plugins.fetch(listing.name, tag.text)
        unread(folder, listing.path || "")
      rescue FetchError => error
        raise Mistake.new("couldn't fetch shared plugin #{listing.plugin_name} from #{listing.name} at #{tag.text}: " + error.message,
          place: listing.place)
      end

      # A tag whose crosslint line is a mistake is one this CrossLint can't
      # read, and not a reason to stop the update of every other plugin.
      private def unread(folder, path)
        minimum = @manifests.minimum(folder, path)
        minimum.requirement unless minimum.nil? || minimum.met_by?(@crosslint)
      rescue Mistake => mistake
        "has a crosslint line this CrossLint can't read: #{mistake.location}: #{mistake.message}"
      end
    end
  end
end
