# frozen_string_literal: true

module CrossLint
  module Testing
    module PluginManifestsContract
      def test_reads_the_artifacts_rules_and_helpers_a_manifest_declares
        port = manifests_port(example: ["plugins/signatures"])
        manifest = read_manifest(port, "plugins/signatures")
        artifact = manifest.artifacts.fetch(0)

        assert_equal "plugins/signatures/#{port.file}", manifest.file
        assert_equal ["ruby-file", "lib/{path}.rb", [["signature", "sig/{path}.rbs"], ["test", "test/{path}_test.rb"]]],
          [artifact.name, artifact.primary.source, artifact.pieces.map { |piece| [piece.name, piece.pattern.source] }]
        assert_equal [["names-class", "rules/names_class.rb"]], manifest.rules.map { |rule| [rule.name, rule.ruby] }
        assert_equal [["members", "node", "helpers/members.mjs"]],
          manifest.helpers.map { |helper| [helper.name, helper.command, helper.file] }
      end

      def test_reads_what_each_policy_applies_to_and_runs
        policies = signatures_manifest.policies

        assert_equal ["has-signature", "names-match", "covered", "either"], policies.map(&:name)
        assert_equal ["ruby-file"] * 4, policies.filter_map(&:applies_to).map(&:artifact)
        rules = policies.map { |policy| policy.rules.fetch(0) }

        assert_equal [1, 1, 1, 1], policies.map { |policy| policy.rules.size }
        assert_equal %w[piece-exists names-class piece-exists piece-absent], rules.map(&:name)
        assert_equal ["piece=signature", "", "piece=test", "piece=signature"],
          rules.map { |rule| rule.arguments.map { |key, value| "#{key}=#{value}" }.join(" ") }
      end

      def test_reads_the_when_condition_of_a_policy
        conditions = Testing.placeless(signatures_manifest.policies.map(&:condition))
        signature = exists("signature")
        test = exists("test")
        not_test = Core::Condition::Not.new(condition: test, place: NOWHERE)

        assert_equal [
          nil,
          not_test,
          Core::Condition::All.new(conditions: [signature, test], place: NOWHERE),
          Core::Condition::Any.new(conditions: [signature, not_test], place: NOWHERE),
], conditions
      end

      def test_reads_the_severity_of_a_rule_line_when_it_has_one
        severities = signatures_manifest.policies.map { |policy| policy.rules.map(&:severity) }

        assert_equal [[:warning], [nil], [:error], [nil]], severities
      end

      def test_reads_the_settings_commands_and_steps_a_manifest_declares
        manifest = signatures_manifest
        names = [manifest.step_policies, manifest.settings, manifest.commands, manifest.steps].map { |each| each.map(&:name) }
        lines = [manifest.step_policies, manifest.settings, manifest.commands, manifest.steps].flat_map { |each| each.map { |declaration| declaration.place.line } }

        assert_equal [["has-debt"], ["file", "report-entries"], ["update"], ["track-debt"]], names
        assert_equal ["Rewrite the debt file to list the current violations"], manifest.commands.map(&:help)
        assert_equal lines.sort, lines.uniq
        assert_operator lines.first, :>, manifest.policies.last.place.line
      end

      def test_reads_the_manifest_of_the_root_folder_itself
        port = manifests_port(example: [""])

        assert_equal port.file, read_manifest(port, "").file
      end

      def test_reads_nothing_from_a_folder_with_no_manifest
        assert_nil manifests_port(example: ["plugins/signatures"]).read(base, "plugins/other")
      end

      def test_reads_the_minimum_version_of_a_manifest_before_its_other_lines
        port = manifests_port(example: ["plugins/signatures"], minimum: { "plugins/signatures" => "1.2" })
        found = port.minimum(base, "plugins/signatures") || raise(Minitest::Assertion, "plugins/signatures has no minimum version")

        assert_equal ["plugins/signatures/#{port.file}", "1.2", [1, 2, 0]], [found.place.file, found.text, found.version.numbers]
        assert_operator found.place.line, :<, read_manifest(port, "plugins/signatures").artifacts.first.place.line
      end

      def test_reads_no_minimum_version_from_a_manifest_that_has_none_or_a_folder_with_no_manifest
        port = manifests_port(example: ["plugins/signatures"])

        assert_equal [nil, nil], [port.minimum(base, "plugins/signatures"), port.minimum(base, "plugins/other")]
      end

      def test_reads_the_minimum_version_of_a_manifest_without_reading_the_other_lines
        port = manifests_port(broken: ["plugins/broken"], minimum: { "plugins/broken" => "9" })

        assert_equal ["9"], [port.minimum(base, "plugins/broken")].compact.map(&:text)
        assert_raises(Core::Mistake) { port.read(base, "plugins/broken") }
      end

      def test_names_the_file_and_line_of_a_mistake
        port = manifests_port(broken: ["plugins/broken"])
        mistake = assert_raises(Core::Mistake) { port.read(base, "plugins/broken") }

        assert_equal ["plugins/broken/#{port.file}", 2], [mistake.file, mistake.line]
      end

      private def read_manifest(port, folder) = port.read(base, folder) || raise(Minitest::Assertion, "#{folder} has no manifest")

      private def signatures_manifest = read_manifest(manifests_port(example: ["plugins/signatures"]), "plugins/signatures")

      private def exists(piece) = Core::Condition::PieceExists.new(piece:, place: NOWHERE)
    end
  end
end
