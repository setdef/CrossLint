# frozen_string_literal: true

module CrossLint
  module Adapters
    class KDLPluginManifests
      class Conditions
        GROUPS = { "all" => Core::Condition::All, "any" => Core::Condition::Any }.freeze

        KEYWORDS = ["piece-exists", "not", *GROUPS.keys].freeze

        def initialize(document)
          @document = document
        end

        def stated(node)
          keyword, *rest = node.arguments
          raise @document.mistake("when has no condition; write it as when piece-exists PIECE", node) unless keyword

          condition(node.with(name: keyword.to_s, arguments: rest))
        end

        private def condition(node)
          @document.properties(node, [])
          case node.name
          when "piece-exists" then piece_exists(node)
          when "not" then negation(node)
          when *GROUPS.keys then group(node)
          else raise @document.mistake(Core::Spelling.unknown("condition", node.name, KEYWORDS), node)
          end
        end

        private def piece_exists(node)
          piece = @document.string(node, "piece-exists PIECE")
          @document.children(node, [])
          Core::Condition::PieceExists.new(piece:, place: node.place)
        end

        private def negation(node)
          usage = "not { CONDITION }"
          inner = inside(node, usage)
          raise @document.mistake("not has #{inner.size} conditions; write it as #{usage}", node) unless inner.size == 1

          Core::Condition::Not.new(condition: inner.fetch(0), place: node.place)
        end

        private def group(node)
          keyword = node.name
          usage = "#{keyword} { CONDITION ... }"
          inner = inside(node, usage)
          raise @document.mistake("#{keyword} has no condition; write it as #{usage}", node) if inner.empty?

          GROUPS.fetch(keyword).new(conditions: inner, place: node.place)
        end

        private def inside(node, usage)
          @document.arguments(node, usage, 0)
          node.children.map { |child| condition(child) }
        end
      end
    end
  end
end
