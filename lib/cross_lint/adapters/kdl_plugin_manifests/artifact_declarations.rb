# frozen_string_literal: true

module CrossLint
  module Adapters
    class KDLPluginManifests
      class ArtifactDeclarations
        def initialize(document)
          @document = document
        end

        def declared(node)
          name = @document.string(node, "artifact NAME { ... }")
          @document.properties(node, [])
          @document.children(node, %w[primary name piece])
          declared = primary(node, name)
          name_pattern = @document.optional_child(node, "name")&.then { |child| name_pattern(child, declared) }
          declared.with(name_pattern:, pieces: node.children.select { |child| child.name == "piece" }.map { |child| piece(child, declared) })
        end

        private def primary(artifact, name)
          node = @document.required_child(artifact, "primary")
          primary = pattern(node, @document.string(node, "primary PATTERN"))
          @document.properties(node, ["regex"])
          @document.children(node, [])
          Core::ArtifactDeclaration.new(name:, primary:, pieces: [], place: artifact.place, regex: primary_regex(node, primary))
        end

        private def primary_regex(node, primary)
          regex = regex(node, primary.placeholders)
          taken = regex&.captures.to_a & Core::PathPattern::PLACEHOLDERS
          raise @document.mistake("regex captures (?<#{taken.first}>...), which has the name of a placeholder; name it otherwise", node) if taken.any?

          regex
        end

        private def piece(node, declared)
          words = @document.strings(node, "piece NAME PATTERN", 2)
          @document.properties(node, ["regex"])
          @document.children(node, [])
          Core::PieceDeclaration.new(name: words.first, pattern: pattern(node, words.last, declared.captures), place: node.place,
            regex: regex(node, declared.placeholders))
        end

        private def name_pattern(node, declared)
          named = pattern(node, @document.string(node, "name PATTERN"), declared.captures)
          @document.properties(node, [])
          @document.children(node, [])
          extra = named.placeholders - declared.placeholders
          return named if extra.empty?

          raise @document.mistake("name #{named.source.dump} #{declared.lacking(extra.first)}", node)
        end

        private def regex(node, known)
          source = @document.string_property(node, "regex")
          return unless source

          problem = Core::Regex.problem(source, known)
          raise @document.mistake(problem, node) if problem

          Core::Regex.new(source:)
        end

        private def pattern(node, source, captures = [])
          problem = Core::PathPattern.problem(source, Core::PathPattern::PLACEHOLDERS + captures)
          raise @document.mistake(problem, node) if problem

          Core::PathPattern.new(source:, captures:)
        end
      end
    end
  end
end
