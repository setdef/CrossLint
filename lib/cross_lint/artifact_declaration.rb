# frozen_string_literal: true

module CrossLint
  class ArtifactDeclaration < Data.define(:name, :primary, :pieces, :place, :key, :optional, :dotfiles, :name_pattern, :regex)
    def initialize(key: nil, optional: false, dotfiles: true, name_pattern: nil, regex: nil, **fields) = super

    def placeholders = primary.placeholders + captures

    def captures = regex&.captures.to_a

    def explanation = "from primary #{primary.source.dump}#{" with regex #{regex.source.dump}" if regex}"

    def lacking(placeholder)
      return "uses {#{placeholder}}, which the primary pattern #{primary.source.dump} doesn't have" unless regex

      "uses {#{placeholder}}, which neither the primary pattern #{primary.source.dump} has nor its regex captures"
    end

    def used_captures
      used = ([name_pattern] + pieces.map(&:pattern)).compact.flat_map(&:placeholders) + pieces.filter_map(&:regex).flat_map(&:placeholders)
      captures & used
    end

    def piece(name) = pieces.find { |piece| piece.name == name }

    def leaves_out?(match) = !dotfiles && match.values.any? { |value| value.split("/").any? { |segment| segment.start_with?(".") } }

    def empty_capture(captures) = used_captures.find { |capture| captures[capture].to_s.empty? }

    def artifact(plugin, path:, match:, pieces:, line:)
      Core::Artifact.new(plugin:, role: name, path:, match:, pieces:, key: key&.expand(match), name: name_pattern&.expand(match) || path, line:)
    end

    def fault(plugin, message) = Core::Fault.new(plugin:, role: name, artifact: nil, trace: [], message:)
  end
end
