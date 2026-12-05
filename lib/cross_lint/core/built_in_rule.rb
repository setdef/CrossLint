# frozen_string_literal: true

require_relative "artifact"
require_relative "spelling"

module CrossLint
  module Core
    class BuiltInRule < Data.define(:name, :arguments, :severity)
      ALL = [
        new(name: "piece-exists", arguments: ["piece"], severity: :error),
        new(name: "piece-absent", arguments: ["piece"], severity: :error),
      ].freeze

      def self.named(name) = ALL.find { |rule| rule.name == name }

      def refusal(given)
        names = given.keys
        unknown = names - arguments
        return "#{Spelling.unknown('argument', unknown.first, arguments)} for rule #{name.dump}" unless unknown.empty?

        missing = arguments - names
        return "rule #{name.dump} needs #{missing.first}=NAME" unless missing.empty?

        "piece= takes the name of a piece, as a string" unless given.fetch("piece").is_a?(String)
      end

      def results(artifact, arguments, _read)
        detail = arguments.fetch("piece")
        messages(artifact, arguments).map { |message| RuleResult.new(path: artifact.path, role: artifact.role, message:, detail:) }
      end

      def messages(artifact, arguments)
        piece = artifact.piece(arguments.fetch("piece"))
        return [] if piece.exist? == (name == "piece-exists")

        [message(piece)]
      end

      def message(piece)
        return "#{piece.name} at #{piece.path}:#{piece.lines.join(', ')}" if piece.exist? && piece.line
        return "#{piece.name} file exists at #{piece.path}" if piece.exist?
        return "no #{piece.name} file at #{piece.path}" if piece.readable.nil?

        "no #{piece.name} in #{piece.path}#{", which isn't a file" unless piece.readable}"
      end
    end
  end
end
