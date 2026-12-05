# frozen_string_literal: true

require_relative "../fetch_error"
require_relative "../mistake"
require_relative "../shared_plugin"
require_relative "../tag_verdicts"
require_relative "../version_tag"
require_relative "../version_tags"

module CrossLint
  module Core
    class UpdatePlugins
      class Search
        def initialize(listing:, tags:, reach:, debug: nil)
          @listing = listing
          @tags = tags
          @reach = reach
          @debug = debug
        end

        def call
          ref = listed_ref
          # No request for a ref that is no version: a prerelease or a
          # commit is somewhere a person put it.
          current = VersionTag.parse(ref)
          @debug&.write("plugin") { considered(ref, current) }
          current ? moved(@reach.new(current:)) : Update.new(listing: @listing, newest: nil)
        end

        private def listed_ref
          listing = @listing
          ref = listing.ref || raise(mistake("shared plugin #{listing.shown.dump} needs ref=, a tag or a full commit SHA"))
          refusal = SharedPlugin.path_refusal(listing.name, ref, listing.path)
          raise mistake(refusal) if refusal

          ref
        end

        private def considered(ref, current)
          listing = @listing
          place = listing.place
          line = "#{listing.shown}: listed at #{ref} on line #{place.line} of #{place.file}"
          current ? line : "#{line}, which isn't a plain version tag, vX.Y.Z or X.Y.Z, so update asks for no tags"
        end

        private def moved(reach)
          current = reach.current
          versions = versions(reach)
          newer = reach.newer(versions)
          candidates = reach.reachable(versions).above(current)
          return Update.new(listing: @listing, newest: reach.target(versions)&.text, newer:) if candidates.empty?

          newest, skipped = readable(current, candidates)
          Update.new(listing: @listing, newest: newest.text, newer:, skipped:)
        end

        private def versions(reach)
          shown = @listing.shown
          listed = @tags.listed(@listing.name)
          @debug&.write("tag") { TagVerdicts.new(shown:, reach:).lines(listed).join("\n") }
          VersionTags.parse(listed)
        rescue FetchError => error
          raise mistake("couldn't list the tags of shared plugin #{@listing.name}: " + error.message)
        end

        private def readable(current, candidates)
          skipped = [] #: Array[[String, String]]
          found = candidates.find do |tag|
            reason = unreadable(tag)
            skipped << [tag.text, reason] if reason
            @debug&.write("tag") { tried(tag, reason) }
            reason.nil?
          end
          @debug&.write("tag") { "#{@listing.shown}: takes no tag above #{current.text}, so it stays" } unless found
          [found || current, skipped]
        end

        private def tried(tag, reason)
          shown = @listing.shown
          return "#{shown}: takes #{tag.text}, whose manifest this CrossLint reads" unless reason

          "#{shown}: skips #{tag.text}, which #{reason}, as this is CrossLint #{@tags.crosslint}"
        end

        private def unreadable(tag)
          listing = @listing
          @tags.unreadable(listing.name, tag.text, listing.path || "")
        rescue FetchError => error
          raise mistake("couldn't fetch shared plugin #{@listing.plugin_name} from #{@listing.name} at #{tag.text}: " + error.message)
        end

        private def mistake(message) = Mistake.new(message, place: @listing.place)
      end
    end
  end
end
