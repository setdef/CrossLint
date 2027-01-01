# frozen_string_literal: true

require_relative "artifact_declaration"
require_relative "core/manifest"
require_relative "core/fault"
require_relative "core/path_pattern"
require_relative "mistake"

module CrossLint
  class Artifacts
    def declare(_settings)
      raise Core::PluginError, "has no declare method"
    end

    def artifact(name, primary:, pieces: {}, key: nil, optional: false, dotfiles: true)
      raise Core::PluginError, "declared an artifact named #{name.inspect}, which is no string" unless name.is_a?(String)

      refuse = -> (what) { raise Core::PluginError, "declared artifact #{name.dump} with #{what}" }
      refuse.call("pieces #{pieces.inspect}, which is no hash") unless pieces.is_a?(Hash)
      { "optional" => optional, "dotfiles" => dotfiles }.each do |option, value|
        refuse.call("#{option}: #{value.inspect}, which is neither true nor false") unless [true, false].include?(value)
      end
      place = @crosslint_place.inside("artifact #{name.dump}")
      declared = pieces.map do |piece, pattern|
        refuse.call("a piece named #{piece.inspect}, which is no string") unless piece.is_a?(String)
        Core::PieceDeclaration.new(name: piece, pattern: Core::PathPattern.declared(name, pattern), place: place.inside("piece #{piece.dump}"))
      end
      ArtifactDeclaration.new(name:, primary: Core::PathPattern.declared(name, primary), pieces: declared, place:,
        key: key && Core::PathPattern.declared(name, key), optional:, dotfiles:)
    end

    def mistake(message, setting) = Mistake.new(message, place: setting.place.outermost)
  end
end
