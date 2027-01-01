# frozen_string_literal: true

require_relative "../../mistake"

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

        def unreadable(url, tag, path) = unread(@shared_plugins.fetch(url, tag), path)

        private def unread(folder, path)
          # No repository: the line this is said on starts with the URL and
          # names the tag.
          minimum = @manifests.minimum(folder, path)
          minimum.requirement unless minimum.nil? || minimum.met_by?(@crosslint)
        # A tag whose manifest has a mistake that hides its minimum version
        # is one this CrossLint can't read, and not a reason to stop the
        # update of every other plugin.
        rescue Mistake => mistake
          "has a #{@manifests.file} this CrossLint can't read: #{mistake.text}"
        end
      end
    end
  end
end
