# frozen_string_literal: true

require_relative "artifact"
require_relative "fault"
require_relative "../artifact_declaration"
require_relative "../mistake"

module CrossLint
  module Core
    class PieceDeclaration < Data.define(:name, :pattern, :place, :regex)
      def initialize(regex: nil, **declared) = super
    end

    class AppliesTo < Data.define(:artifact, :place)
      def target(plugin)
        owner, slash, name = artifact.partition("/")
        slash.empty? ? [plugin, owner] : [owner, name]
      end
    end

    class PolicyRule < Data.define(:name, :arguments, :severity, :place)
      def explanation = name + written_arguments

      def written_arguments = arguments.map { |argument, value| " #{argument}=#{value.to_s.dump}" }.join
    end

    class Policy < Data.define(:name, :applies_to, :condition, :rules, :place)
      def pieces
        # Only a built-in rule takes arguments, and piece= is its only one.
        ((condition&.piece_conditions || []).map(&:piece) + rules.filter_map { |rule| rule.arguments["piece"] }).uniq
      end
    end

    class RuleDeclaration < Data.define(:name, :ruby, :helper, :place)
      def initialize(ruby: nil, helper: nil, **declared) = super
    end

    class HelperDeclaration < Data.define(:name, :command, :file, :place, :arguments)
      def initialize(arguments: [], **declared) = super

      def missing_command(plugin)
        Mistake.new("plugin #{plugin.name} needs #{command} on the PATH for its helper #{name.dump}, and there is none",
          place:)
      end
    end

    class StepPolicy < Data.define(:name, :place); end

    class SettingDeclaration < Data.define(:name, :place); end

    class CommandFlag < Data.define(:short, :long, :value, :help, :place, :long_help, :choices, :default)
      def initialize(long_help: nil, choices: nil, default: nil, **given) = super

      def usage = value ? "--#{long} <#{value}>" : "--#{long}"

      def names = ["--#{long}", ("-#{short}" if short)].compact
    end

    class CommandDeclaration < Data.define(:name, :help, :place, :flags)
      def initialize(flags: [], **declared) = super
    end

    class StepDeclaration < Data.define(:name, :place); end

    class ArtifactsRuby < Data.define(:ruby, :place); end

    class ArtifactsHelper < Data.define(:helper, :place); end

    class Manifest < Data.define(:file, :artifacts, :policies, :rules, :helpers, :step_policies, :settings, :commands, :steps, :artifacts_ruby,
      :artifacts_helper)
      def initialize(step_policies: [], settings: [], commands: [], steps: [], artifacts_ruby: nil, artifacts_helper: nil, **declared) = super

      def helper?(name) = helpers.any? { |helper| helper.name == name }

      def declared_by_helper? = !!(artifacts_ruby || artifacts_helper)
    end
  end
end
