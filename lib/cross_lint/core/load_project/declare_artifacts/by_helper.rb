# frozen_string_literal: true

module CrossLint
  module Core
    class LoadProject
      class DeclareArtifacts
        class ByHelper
          # What a helper that declares artifacts answers when its answer is
          # neither, and when an artifact in it isn't one.
          ANSWER = %(answered neither {"artifacts": [...]} nor {"mistake": {"message": TEXT, "line": LINE}})
          ARTIFACT = %(declared an artifact that isn't {"name": NAME, "primary": PATTERN, ...})

          # The fields an artifact a helper declares can have.
          FIELDS = %w[name primary pieces key optional dotfiles].freeze

          def self.described(setting)
            {
"name" => setting.name,
"arguments" => setting.arguments,
"properties" => setting.properties,
"children" => setting.children.map { |child| described(child) },
"line" => setting.line,
}
          end

          def initialize(root:, file:, helpers:, debug:)
            @root = root
            @file = file
            @helpers = helpers
            @debug = debug
          end

          def call(plugin, declaration)
            name = declaration.helper
            place = declaration.place
            unless plugin.manifest.helper?(name)
              raise Mistake.new("artifacts are declared by helper #{name.dump}, which plugin #{plugin.name} doesn't declare", place:)
            end

            from_answer(answer(plugin, name), name, place)
          rescue PluginError => error
            raise Mistake.new("fault in plugin #{plugin.name}: #{error.message}", place:)
          end

          # The helper starts for this alone, and stops once it answers.
          private def answer(plugin, name)
            StartedHelpers.around(@helpers, @root, [plugin]) do |running|
              input = { "settings" => plugin.listing.settings.map { |setting| ByHelper.described(setting) } }
              HelperExchange.said(@debug, "#{plugin.name}/#{name}", input) { running.call(plugin, name, input) }
            end
          end

          private def from_answer(answer, name, place)
            found = answered(answer, name) if answer.is_a?(Hash)
            raise PluginError, "helper #{name.dump} #{ANSWER}" unless found.is_a?(Array)

            declarer = DeclareArtifacts.declarer(Artifacts, place)
            found.map { |artifact| artifact(declarer, artifact, name) }
          end

          private def answered(answer, name)
            error = answer["error"]
            raise PluginError, "helper #{name.dump} failed: #{error}" if error.is_a?(String)

            mistake = answer["mistake"]
            if mistake.is_a?(Hash) && mistake["message"].is_a?(String) && mistake["line"].is_a?(Integer)
              raise Mistake.new(mistake.fetch("message"), place: Place.new(file: @file, line: mistake.fetch("line")))
            end

            answer["artifacts"]
          end

          private def artifact(declarer, artifact, name)
            raise PluginError, "helper #{name.dump} #{ARTIFACT}" unless artifact.is_a?(Hash) && (artifact.keys - FIELDS).empty?

            none = {} #: Hash[String, untyped]
            begin
              declarer.artifact(artifact["name"], primary: artifact["primary"], pieces: artifact.fetch("pieces", none), key: artifact["key"],
                optional: artifact.fetch("optional", false), dotfiles: artifact.fetch("dotfiles", true))
            rescue PluginError => error
              raise PluginError, "helper #{name.dump} #{error.message}"
            end
          end
        end
      end
    end
  end
end
