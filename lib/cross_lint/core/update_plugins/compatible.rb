# frozen_string_literal: true

module CrossLint
  module Core
    class UpdatePlugins
      class Compatible < Data.define(:current)
        def reachable(versions) = versions.compatible_with(current)

        def newer(versions) = versions.newer_incompatible(current).tags.map(&:text)

        def target(versions) = versions.compatible_update(current)

        def above(version)
          return "is above #{current.text} and compatible with it, so update may move to it" if current.version.compatible_with?(version)

          "is above #{current.text} but not compatible with it, so update leaves it; --latest allows it"
        end
      end
    end
  end
end
