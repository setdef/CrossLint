# frozen_string_literal: true

module CrossLint
  module Testing
    module PluginManifestsContract
      module ReadPolicies
        def test_reads_the_policies_a_manifest_declares_in_order
          assert_equal ["has-signature", "names-match", "covered", "either"], signatures_policies.map(&:name)
        end

        def test_reads_what_each_policy_applies_to
          assert_equal ["ruby-file"] * 4, signatures_policies.filter_map(&:applies_to).map(&:artifact)
        end

        def test_reads_the_rule_each_policy_runs
          assert_equal [["piece-exists"], ["names-class"], ["piece-exists"], ["piece-absent"]], policy_rules.map { |rules| rules.map(&:name) }
        end

        def test_reads_the_arguments_of_each_rule_line
          none = {} #: Hash[String, untyped]

          assert_equal [[{ "piece" => "signature" }], [none], [{ "piece" => "test" }], [{ "piece" => "signature" }]], policy_rules.map { |rules| rules.map(&:arguments) }
        end

        def test_reads_the_when_condition_of_a_policy
          conditions = Testing.placeless(signatures_policies.map(&:condition))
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
          assert_equal [[:warning], [nil], [:error], [nil]], policy_rules.map { |rules| rules.map(&:severity) }
        end

        # The policies of the example's manifest in "plugins/signatures".
        private def signatures_policies
          (manifests_port(example: ["plugins/signatures"]).read(base, "plugins/signatures") || raise(Minitest::Assertion, "plugins/signatures has no manifest")).policies
        end

        # The rule lines of each policy of the example, in order.
        private def policy_rules = signatures_policies.map(&:rules)

        private def exists(piece) = Core::Condition::PieceExists.new(piece:, place: NOWHERE)
      end
    end
  end
end
