# frozen_string_literal: true

require_relative "artifact"
require_relative "fault"
require_relative "mistake"

module CrossLint
  module Core
    class PieceDeclaration < Data.define(:name, :pattern, :place, :regex)
      def initialize(regex: nil, **declared) = super
    end

    class ArtifactDeclaration < Data.define(:name, :primary, :pieces, :place, :key, :optional, :dotfiles, :name_pattern, :regex)
      def initialize(key: nil, optional: false, dotfiles: true, name_pattern: nil, regex: nil, **fields) = super

      def placeholders = primary.placeholders + captures

      def captures = regex&.captures.to_a

      def explanation = "from primary #{primary.source.dump}#{" with regex #{regex.source.dump}" if regex}"

      def lacking(placeholder)
        return "uses {#{placeholder}}, which the primary pattern #{primary.source.dump} doesn't have" unless regex

        "uses {#{placeholder}}, which neither the primary pattern #{primary.source.dump} has nor its regex captures"
      end

      def used_captures
        used = ([name_pattern] + pieces.map(&:pattern)).compact.flat_map(&:placeholders) + pieces.filter_map(&:regex).flat_map(&:placeholders)
        captures & used
      end

      def piece(name) = pieces.find { |piece| piece.name == name }

      def leaves_out?(match) = !dotfiles && match.values.any? { |value| value.split("/").any? { |segment| segment.start_with?(".") } }

      def empty_capture(captures) = used_captures.find { |capture| captures[capture].to_s.empty? }

      def artifact(plugin, path:, match:, pieces:, line:)
        Artifact.new(plugin:, role: name, path:, match:, pieces:, key: key&.expand(match), name: name_pattern&.expand(match) || path, line:)
      end

      def fault(plugin, message) = Fault.new(plugin:, role: name, artifact: nil, trace: [], message:)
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
