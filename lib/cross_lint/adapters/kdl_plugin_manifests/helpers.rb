# frozen_string_literal: true

module CrossLint
  module Adapters
    class KDLPluginManifests
      class Helpers
        attr_reader :programs

        def initialize(document)
          declared = document.nodes.select { |node| node.name == "helper" }.map { |node| helper(node) }
          once(declared)
          @carried = []
          @programs = []
          declared.each { |helper| helper.is_a?(Carried) ? @carried << helper : @programs << helper }
        end

        def rule(name, helper, place)
          ruby = ruby(helper)
          ruby ? Core::RuleDeclaration.new(name:, ruby:, place:) : Core::RuleDeclaration.new(name:, helper:, place:)
        end

        def artifacts(helper, place)
          ruby = ruby(helper)
          return { artifacts_ruby: Core::ArtifactsRuby.new(ruby:, place:) } if ruby

          { artifacts_helper: Core::ArtifactsHelper.new(helper:, place:) }
        end

        private def ruby(helper) = @carried.find { |each| each.name == helper }&.file

        private def helper(node)
          name = node.string(HELPER)
          node.allowed_properties(%w[command file])
          node.allowed_children(%w[command])
          file = node.string_property("file")
          raise node.mistake("helper #{name.dump} has no file=, the program's file in the plugin") unless file

          given = node.properties["command"]
          block = node.optional_child("command")
          raise node.mistake("helper #{name.dump} has both command= and a command node; write one") if given && block
          return carried(node, name, given, file) if given.is_a?(KDLDocument::Typed)

          words = block ? command_words(block) : [given].compact
          program, *arguments = words.map { |word| word.is_a?(String) ? word : raise(node.mistake("command= takes a string, not #{word.inspect}")) }
          raise node.mistake("helper #{name.dump} has no command=, the program it runs on") unless program

          Core::HelperDeclaration.new(name:, command: program, arguments:, file:, place: node.place)
        end

        private def carried(node, name, given, file)
          unless CARRIED.include?(given.value)
            raise node.mistake("command=(crosslint) names a runtime CrossLint runs on, and #{CARRIED.map(&:dump).join(' and ')} is the only one; " \
              "#{given.value.inspect} isn't")
          end

          Carried.new(name:, file:, place: node.place)
        end

        private def command_words(node)
          node.allowed_properties([])
          node.allowed_children([])
          words = node.arguments
          raise node.mistake("command has no words; write it as command PROGRAM ARGUMENT ...") if words.empty?
          raise node.mistake("command takes strings, as in command \"bundle\" \"exec\" \"ruby\"") unless words.all?(String)

          words
        end

        private def once(helpers)
          helpers.each_with_index do |helper, index|
            first = helpers.take(index).find { |other| other.name == helper.name }
            next unless first

            raise Core::Mistake.new("helper #{helper.name.dump} is declared twice; the first is on line #{first.place.line}", place: helper.place)
          end
        end

        class Carried < Data.define(:name, :file, :place); end
      end
    end
  end
end
