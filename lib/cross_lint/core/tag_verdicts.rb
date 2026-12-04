# frozen_string_literal: true

module CrossLint
  module Core
    class TagVerdicts < Data.define(:shown, :reach)
      def lines(texts) = texts.map { |text| "#{shown}: lists #{text}, which #{verdict(VersionTag.parse(text))}" }

      private def verdict(tag)
        return "isn't a version tag, vX.Y.Z or X.Y.Z, so update ignores it" unless tag

        current = reach.current
        version = tag.version
        return reach.above(version) if version > current.version

        "isn't above #{current.text}, so update ignores it"
      end
    end
  end
end
