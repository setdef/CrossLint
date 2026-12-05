# frozen_string_literal: true

require_relative "../../usage_spec"

module CrossLint
  module Adapters
    class KDLPluginManifests
      class Commands
        def declared(node)
          name = node.string("command NAME help=TEXT")
          node.allowed_properties(["help"])
          node.allowed_children(["flag"])
          Core::CommandDeclaration.new(name:, help: help(node, "command #{name.dump}"), place: node.place, flags: node.children.map { |child| flag(child) })
        end

        # A flag in the usage spec's syntax: its names, then help=TEXT.
        private def flag(node)
          words = node.string("flag NAMES help=TEXT")
          node.allowed_properties(["help"])
          node.allowed_children([])
          help = help(node, "flag #{words.dump}")
          short, long, value = UsageSpec.flag_names(words, failing: -> (message) { raise node.mistake(message) })
          Core::CommandFlag.new(short:, long:, value:, help:, place: node.place)
        end

        # An empty help= would leave the command's line in --help blank, so
        # it is refused as a missing one is.
        private def help(node, shown)
          help = node.string_property("help")
          raise node.mistake("#{shown} has no help=, its line in --help") if help.nil? || help.empty?

          help
        end
      end
    end
  end
end
