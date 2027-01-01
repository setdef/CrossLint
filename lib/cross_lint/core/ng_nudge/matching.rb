# frozen_string_literal: true

require_relative "../javascript_error"
require_relative "../../mistake"
require_relative "files"

module CrossLint
  module Core
    module NgNudge
      class Matching < Data.define(:key, :source, :translated)
        def agree(debt)
          entries = (debt&.entries || []).reject { |entry| entry.comment.empty? }.uniq(&:comment)
          entry, javascript = disagreement(entries) { |comments| yield source, comments }
          return unless entry

          raise mistake("JavaScript #{javascript ? 'matches' : "doesn't match"} the comment #{entry.comment.dump} of line #{entry.line} " \
            "of the debt file, and its translation, #{translated.dump}, #{javascript ? "doesn't" : 'does'}; write the expression another way, or remove it")
        rescue InvalidExpression => error
          raise mistake("is #{source.dump}, which JavaScript refuses: #{error.message}; write it another way, or remove it")
        rescue JavaScriptError => error
          raise mistake("CrossLint tests the expression, #{source.dump}, with JavaScript on each comment of the debt file, and #{error.message}")
        end

        private def disagreement(entries)
          ruby = Regexp.new(translated)
          answers = yield entries.map(&:comment)
          entries.zip(answers).find { |entry, javascript| ruby.match?(entry.comment) != javascript } #: [DebtEntry, bool]?
        end

        private def mistake(message) = Mistake.new("#{key}: #{message}", place: Place.new(file: SETTINGS_FILE))
      end
    end
  end
end
