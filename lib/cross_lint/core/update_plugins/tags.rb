# frozen_string_literal: true

require_relative "../../mistake"
require_relative "skipped_tag"

module CrossLint
  module Core
    class UpdatePlugins
      class Tags
        attr_reader :crosslint

        def initialize(shared_plugins:, manifests:, crosslint:)
          @shared_plugins = shared_plugins
          @manifests = manifests
          @crosslint = crosslint
          # Plugins listed from folders of one repository share its tags.
          @listed = {} #: Hash[String, Array[String]]
        end

        def listed(url) = @listed[url] ||= @shared_plugins.tags(url)

        def unreadable(url, tag, path) = unread(tag, @shared_plugins.fetch(url, tag), path)

        private def unread(tag, folder, path)
          # No repository: the line this is said on starts with the URL and
          # names the tag.
          minimum = @manifests.minimum(folder, path)
          SkippedTag.new(tag:, why: minimum.requirement, needs_newer: true) unless minimum.nil? || minimum.met_by?(@crosslint)
        # A tag whose manifest has a mistake that hides its minimum version
        # can't be taken, and is not a reason to stop the update of every
        # other plugin.
        rescue Mistake => mistake
          SkippedTag.new(tag:, why: "has a mistake: #{mistake.text}", needs_newer: false)
        end
      end
    end
  end
end
