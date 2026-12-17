# frozen_string_literal: true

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

        private def flag(node)
          words = node.string("flag NAMES help=TEXT")
          node.allowed_properties(["help"])
          node.allowed_children([])
          help = help(node, "flag #{words.dump}")
          short, long, value = flag_names(words, node)
          Core::CommandFlag.new(short:, long:, value:, help:, place: node.place)
        end

        private def flag_names(words, node)
          names = words.split.to_h do |word|
            case word
            when /\A-([A-Za-z0-9])\z/ then [:short, $1]
            when /\A--([a-z0-9][a-z0-9-]*)\z/ then [:long, $1]
            when /\A<([a-z][a-z0-9_-]*)>\z/ then [:value, $1]
            else raise node.mistake("flag #{words.dump} has #{word.dump}, which CrossLint doesn't read")
            end
          end
          long = names.fetch(:long) { raise node.mistake("flag #{words.dump} has no long name") }

          [names[:short], long, names[:value]]
        end

        private def help(node, shown)
          help = node.string_property("help")
          # An empty help= would leave the command's line in --help blank, so
          # it is refused as a missing one is.
          raise node.mistake("#{shown} has no help=, its line in --help") if help.nil? || help.empty?

          help
        end
      end
    end
  end
end
