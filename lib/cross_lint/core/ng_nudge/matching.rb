# frozen_string_literal: true

module CrossLint
  module Core
    module NgNudge
      class Matching < Data.define(:key, :source, :translated)
        def disagreement(entries)
          ruby = Regexp.new(translated)
          answers = yield entries.map(&:comment)
          entries.zip(answers).find { |entry, javascript| ruby.match?(entry.comment) != javascript } #: [DebtEntry, bool]?
        end
      end
    end
  end
end
