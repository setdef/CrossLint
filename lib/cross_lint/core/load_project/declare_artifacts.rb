# frozen_string_literal: true

require_relative "../artifacts"
require_relative "../fault"
require_relative "../helper_exchange"
require_relative "../mistake"
require_relative "../place"
require_relative "../ruby_rule"

module CrossLint
  module Core
    class LoadProject
      class DeclareArtifacts
        DECLARER = :Artifacts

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

        def initialize(root:, file:, crosslint_ruby:, helpers:, debug: nil)
          @root = root
          @file = file
          @crosslint_ruby = crosslint_ruby
          @helpers = helpers
          @debug = debug
        end

        def call(plugin)
          manifest = plugin.manifest
          declared = declared(plugin)
          declared ? plugin.with(manifest: manifest.with(artifacts: manifest.artifacts + declared)) : plugin
        end

        private def declared(plugin)
          manifest = plugin.manifest
          ruby = manifest.artifacts_ruby
          return in_ruby(plugin, ruby) if ruby

          helper = manifest.artifacts_helper
          by_helper(plugin, helper) if helper
        end

        # Whatever the Ruby raises but a mistake stops CrossLint the same
        # way, since no check can run without the plugin's artifacts.
        private def in_ruby(plugin, ruby)
          place = ruby.place
          declarer = declarer(declaring(plugin, ruby), place)
          declarer.__send__(:initialize)
          declared = declarer.declare(plugin.listing.settings)
          unless declared.instance_of?(Array) && declared.all?(ArtifactDeclaration)
            raise PluginError, "returned #{declared.class} from declare, where declare returns an array of artifacts"
          end

          declared
        rescue Mistake
          raise
        rescue *RubyRule::FAULTS => error
          raise Mistake.new("fault in plugin #{plugin.name}: #{ruby.ruby} #{Fault.describe(error, plugin.folder)}", place:)
        end

        private def declaring(plugin, ruby)
          namespace = Module.new
          @crosslint_ruby.load(plugin, ruby.ruby, ruby.place, namespace)
          found = namespace.const_get(DECLARER) if namespace.const_defined?(DECLARER, false)
          raise PluginError, "defines no class Artifacts" unless found.instance_of?(Class)
          raise PluginError, "has a class Artifacts that doesn't inherit from CrossLint::Artifacts" unless found < Artifacts

          found
        end

        # The place is set before the declarer's own initialize runs, so
        # that nothing a plugin's class does can leave it unset.
        private def declarer(declaring, place)
          declarer = declaring.allocate
          declarer.instance_variable_set(:@crosslint_place, place)
          declarer
        end

        private def by_helper(plugin, declaration)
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
          running = @helpers.start(@root, [plugin])
          begin
            input = { "settings" => plugin.listing.settings.map { |setting| DeclareArtifacts.described(setting) } }
            HelperExchange.said(@debug, "#{plugin.name}/#{name}", input) { running.call(plugin, name, input) }
          ensure
            running.stop
          end
        end

        private def from_answer(answer, name, place)
          found = answered(answer, name) if answer.is_a?(Hash)
          raise PluginError, "helper #{name.dump} #{ANSWER}" unless found.is_a?(Array)

          declarer = declarer(Artifacts, place)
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
