# frozen_string_literal: true

module CrossLint
  module Core
    class UpdatePlugins
      class SkippedTag < Data.define(:tag, :why, :needs_newer)
        def listed = "#{tag}, which #{why}"

        def because(crosslint) = needs_newer ? ", as this is CrossLint #{crosslint}" : ""
      end
    end
  end
end
