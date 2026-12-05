# frozen_string_literal: true

module CrossLint
  module Core
    class LoadProject
      class DeclareArtifacts
        class InRuby
          DECLARER = :Artifacts

          def initialize(crosslint_ruby:)
            @crosslint_ruby = crosslint_ruby
          end

          def call(plugin, ruby)
            place = ruby.place
            declarer = DeclareArtifacts.declarer(declaring(plugin, ruby), place)
            declarer.__send__(:initialize)
            declared = declarer.declare(plugin.listing.settings)
            unless declared.instance_of?(Array) && declared.all?(ArtifactDeclaration)
              raise PluginError, "returned #{declared.class} from declare, where declare returns an array of artifacts"
            end

            declared
          rescue Mistake
            raise
          rescue *RubyRule::FAULTS => error
            # Whatever the Ruby raises but a mistake stops CrossLint the same
            # way, since no check can run without the plugin's artifacts.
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
        end
      end
    end
  end
end
