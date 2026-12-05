# frozen_string_literal: true

module CrossLint
  module Adapters
    class KDLPluginManifests
      class ArtifactDeclarations
        def declared(node)
          name = node.string("artifact NAME { ... }")
          node.allowed_properties([])
          node.allowed_children(%w[primary name piece])
          declared = primary(node, name)
          name_pattern = node.optional_child("name")&.then { |child| name_pattern(child, declared) }
          declared.with(name_pattern:, pieces: node.children.select { |child| child.name == "piece" }.map { |child| piece(child, declared) })
        end

        private def primary(artifact, name)
          node = artifact.required_child("primary")
          primary = pattern(node, node.string("primary PATTERN"))
          node.allowed_properties(["regex"])
          node.allowed_children([])
          Core::ArtifactDeclaration.new(name:, primary:, pieces: [], place: artifact.place, regex: primary_regex(node, primary))
        end

        private def primary_regex(node, primary)
          regex = regex(node, primary.placeholders)
          taken = regex&.captures.to_a & Core::PathPattern::PLACEHOLDERS
          raise node.mistake("regex captures (?<#{taken.first}>...), which has the name of a placeholder; name it otherwise") if taken.any?

          regex
        end

        private def piece(node, declared)
          words = node.strings("piece NAME PATTERN", 2)
          node.allowed_properties(["regex"])
          node.allowed_children([])
          Core::PieceDeclaration.new(name: words.first, pattern: pattern(node, words.last, declared.captures), place: node.place,
            regex: regex(node, declared.placeholders))
        end

        private def name_pattern(node, declared)
          named = pattern(node, node.string("name PATTERN"), declared.captures)
          node.allowed_properties([])
          node.allowed_children([])
          extra = named.placeholders - declared.placeholders
          return named if extra.empty?

          raise node.mistake("name #{named.source.dump} #{declared.lacking(extra.first)}")
        end

        private def regex(node, known)
          source = node.string_property("regex")
          return unless source

          problem = Core::Regex.problem(source, known)
          raise node.mistake(problem) if problem

          Core::Regex.new(source:)
        end

        private def pattern(node, source, captures = [])
          problem = Core::PathPattern.problem(source, Core::PathPattern::PLACEHOLDERS + captures)
          raise node.mistake(problem) if problem

          Core::PathPattern.new(source:, captures:)
        end
      end
    end
  end
end
