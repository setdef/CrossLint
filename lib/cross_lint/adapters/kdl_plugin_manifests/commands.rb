# frozen_string_literal: true

require_relative "../../usage_spec"

module CrossLint
  module Adapters
    class KDLPluginManifests
      class Commands
        def initialize(document)
          @document = document
        end

        def declared(node)
          name = @document.string(node, "command NAME help=TEXT")
          @document.properties(node, ["help"])
          @document.children(node, ["flag"])
          Core::CommandDeclaration.new(name:, help: help(node, "command #{name.dump}"), place: node.place, flags: node.children.map { |child| flag(child) })
        end

        # A flag in the usage spec's syntax: its names, then help=TEXT.
        private def flag(node)
          words = @document.string(node, "flag NAMES help=TEXT")
          @document.properties(node, ["help"])
          @document.children(node, [])
          help = help(node, "flag #{words.dump}")
          short, long, value = UsageSpec.flag_names(words, failing: -> (message) { raise @document.mistake(message, node) })
          Core::CommandFlag.new(short:, long:, value:, help:, place: node.place)
        end

        # An empty help= would leave the command's line in --help blank, so
        # it is refused as a missing one is.
        private def help(node, shown)
          help = @document.string_property(node, "help")
          raise @document.mistake("#{shown} has no help=, its line in --help", node) if help.nil? || help.empty?

          help
        end
      end
    end
  end
end
