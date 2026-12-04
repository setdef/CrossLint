# frozen_string_literal: true

require_relative "../kdl_document"
require_relative "helpers"

module CrossLint
  module Adapters
    class KDLPluginManifests
      class Reader
        def initialize(document)
          @document = document
          @helpers = Helpers.new(document)
        end

        def manifest
          blockless, policies = @document.nodes.select { |node| node.name == "policy" }.partition { |node| node.children.empty? }
          Core::Manifest.new(file: @document.file, artifacts: nodes("artifact") { |node| artifact(node) },
            policies: policies.map { |node| policy(node) },
            rules: nodes("rule") { |node| rule(node) },
            helpers: @helpers.programs,
            step_policies: blockless.map { |node| Core::StepPolicy.new(name: named(node, "policy NAME { ... }"), place: node.place) },
            settings: named_nodes("setting") { |name, place| Core::SettingDeclaration.new(name:, place:) },
            commands: nodes("command") { |node| command(node) },
            steps: named_nodes("step") { |name, place| Core::StepDeclaration.new(name:, place:) },
            **artifacts)
        end

        private def nodes(name, &read) = @document.nodes.select { |node| node.name == name }.map(&read)

        private def named_nodes(name)
          nodes(name) { |node| yield named(node, "#{name} NAME"), node.place }
        end

        # The name of a node that takes nothing else.
        private def named(node, usage)
          name = @document.string(node, usage)
          no_more(node)
          name
        end

        private def artifact(node)
          name = @document.string(node, "artifact NAME { ... }")
          @document.properties(node, [])
          @document.children(node, %w[primary name piece])
          primary = @document.required_child(node, "primary")
          primary_pattern = pattern(primary, @document.string(primary, "primary PATTERN"))
          @document.properties(primary, ["regex"])
          no_children(primary)
          declared = Core::ArtifactDeclaration.new(name:, primary: primary_pattern, pieces: [], place: node.place,
            regex: primary_regex(primary, primary_pattern))
          name_pattern = @document.optional_child(node, "name")&.then { |child| name_pattern(child, declared) }
          declared.with(name_pattern:, pieces: node.children.select { |child| child.name == "piece" }.map { |child| piece(child, declared) })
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
          no_children(node)
          Core::PieceDeclaration.new(name: words.first, pattern: pattern(node, words.last, declared.captures), place: node.place,
            regex: regex(node, declared.placeholders))
        end

        private def name_pattern(node, declared)
          named = pattern(node, @document.string(node, "name PATTERN"), declared.captures)
          no_more(node)
          extra = named.placeholders - declared.placeholders
          return named if extra.empty?

          raise @document.mistake("name #{named.source.dump} #{declared.lacking(extra.first)}", node)
        end

        # The regex= of `node`, which may use the placeholders in `known`,
        # or nil when it has none.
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

        private def policy(node)
          name = @document.string(node, "policy NAME { ... }")
          @document.properties(node, [])
          @document.children(node, %w[applies-to when rule])
          applies_to = @document.optional_child(node, "applies-to")&.then do |child|
            artifact = @document.string(child, "applies-to ARTIFACT")
            no_more(child)
            Core::AppliesTo.new(artifact:, place: child.place)
          end
          condition = @document.optional_child(node, "when")
          rules = node.children.select { |child| child.name == "rule" }
          raise @document.mistake("policy #{name.dump} has no rule", node) if rules.empty?

          Core::Policy.new(name:, applies_to:,
            condition: condition && when_condition(condition), rules: rules.map { |rule| policy_rule(rule) },
            place: node.place)
        end

        private def when_condition(node)
          kind, *rest = node.arguments
          raise @document.mistake("when has no condition; write it as when piece-exists PIECE", node) unless kind

          condition(KDLDocument::Node.new(name: kind.to_s, place: node.place, arguments: rest,
            properties: node.properties, children: node.children))
        end

        private def condition(node)
          @document.properties(node, [])
          case node.name
          when "piece-exists"
            piece = @document.string(node, "piece-exists PIECE")
            @document.children(node, [])
            Core::Condition::PieceExists.new(piece:, place: node.place)
          when "not"
            inner = conditions(node, "not { CONDITION }")
            raise @document.mistake("not has #{inner.size} conditions; write it as not { CONDITION }", node) unless inner.size == 1

            Core::Condition::Not.new(condition: inner.first, place: node.place)
          when *GROUPS.keys
            GROUPS.fetch(node.name).new(conditions: conditions(node, "#{node.name} { CONDITION ... }", nonempty: true), place: node.place)
          else
            raise @document.mistake(Core::Spelling.unknown("condition", node.name, CONDITIONS), node)
          end
        end

        private def conditions(node, usage, nonempty: false)
          @document.arguments(node, usage, 0)
          raise @document.mistake("#{node.name} has no condition; write it as #{usage}", node) if nonempty && node.children.empty?

          node.children.map { |child| condition(child) }
        end

        private def policy_rule(node)
          name = @document.string(node, "rule RULE")
          no_children(node)
          severity = @document.string_property(node, "severity")
          Core::PolicyRule.new(name:, arguments: node.properties.except("severity"),
            severity: severity && @document.choice(node, "severity", severity, SEVERITIES), place: node.place)
        end

        private def rule(node)
          name = @document.string(node, "rule NAME helper=HELPER")
          raise @document.mistake(format(GONE, "rule #{name.dump}"), node) if node.properties.key?("ruby")

          @document.properties(node, %w[helper])
          no_children(node)
          helper = @document.string_property(node, "helper")
          raise @document.mistake("rule #{name.dump} has no helper=, the helper that runs it", node) unless helper

          @helpers.rule(name, helper, node.place)
        end

        private def artifacts
          first, again = @document.nodes.select { |node| node.name == "artifacts" }
          return {} unless first
          raise @document.mistake("artifacts is declared twice; the first is on line #{first.place.line}", again) if again
          raise @document.mistake(format(GONE, "artifacts"), first) if first.properties.key?("ruby")

          @document.arguments(first, "artifacts helper=HELPER", 0)
          @document.properties(first, %w[helper])
          no_children(first)
          helper = @document.string_property(first, "helper")
          raise @document.mistake("artifacts has no helper=, the helper that declares them", first) unless helper

          @helpers.artifacts(helper, first.place)
        end

        private def command(node)
          name = @document.string(node, "command NAME help=TEXT")
          @document.properties(node, ["help"])
          @document.children(node, ["flag"])
          help = @document.string_property(node, "help")
          raise @document.mistake("command #{name.dump} has no help=, its line in --help", node) if help.nil? || help.empty?

          flags = node.children.map { |child| command_flag(child) }
          Core::CommandDeclaration.new(name:, help:, place: node.place, flags:)
        end

        # A flag in the usage spec's syntax: its names, then help=TEXT.
        private def command_flag(node)
          usage = "flag NAMES help=TEXT"
          words = @document.string(node, usage)
          @document.properties(node, ["help"])
          no_children(node)
          help = @document.string_property(node, "help")
          raise @document.mistake("flag #{words.dump} has no help=, its line in --help", node) if help.nil? || help.empty?

          short, long, value = UsageSpec.flag_names(words, failing: -> (message) { raise @document.mistake(message, node) })
          Core::CommandFlag.new(short:, long:, value:, help:, place: node.place)
        end

        private def no_more(node)
          @document.properties(node, [])
          no_children(node)
        end

        private def no_children(node) = @document.children(node, [])
      end
    end
  end
end
