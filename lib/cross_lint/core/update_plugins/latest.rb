# frozen_string_literal: true

module CrossLint
  module Core
    class UpdatePlugins
      class Latest < Data.define(:current)
        def reachable(versions) = versions

        # No version is out of reach, so none is named as incompatible.
        def newer(_versions) = []

        def target(versions) = versions.newest(keep: current)

        def above(_version) = "is above #{current.text}, so update may move to it"
      end
    end
  end
end
