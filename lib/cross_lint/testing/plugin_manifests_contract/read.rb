# frozen_string_literal: true

module CrossLint
  module Testing
    module PluginManifestsContract
      module Read
        def test_names_a_manifest_by_its_folder_and_the_ports_file
          port = manifests_port(example: ["plugins/signatures"])

          assert_equal "plugins/signatures/#{port.file}", read_manifest(port, "plugins/signatures").file
        end

        def test_reads_the_name_and_primary_pattern_of_each_artifact_a_manifest_declares
          assert_equal [["ruby-file", "lib/{path}.rb"]], signatures_manifest.artifacts.map { |artifact| [artifact.name, artifact.primary.source] }
        end

        def test_reads_the_pieces_of_an_artifact
          pieces = signatures_manifest.artifacts.fetch(0).pieces

          assert_equal [["signature", "sig/{path}.rbs"], ["test", "test/{path}_test.rb"]], pieces.map { |piece| [piece.name, piece.pattern.source] }
        end

        def test_reads_the_rules_a_manifest_declares
          assert_equal [["names-class", "rules/names_class.rb"]], signatures_manifest.rules.map { |rule| [rule.name, rule.ruby] }
        end

        def test_reads_the_helpers_a_manifest_declares
          assert_equal [["members", "node", "helpers/members.mjs"]], signatures_manifest.helpers.map { |helper| [helper.name, helper.command, helper.file] }
        end

        def test_reads_the_manifest_of_the_root_folder_itself
          port = manifests_port(example: [""])

          assert_equal port.file, read_manifest(port, "").file
        end

        def test_reads_nothing_from_a_folder_with_no_manifest
          assert_nil manifests_port(example: ["plugins/signatures"]).read(base, "plugins/other")
        end

        def test_names_the_file_of_a_mistake_and_no_line
          port = manifests_port(broken: ["plugins/broken"])
          mistake = assert_raises(Core::Mistake) { port.read(base, "plugins/broken") }

          assert_equal ["plugins/broken/#{port.file}", nil], [mistake.file, mistake.line]
        end

        def test_names_the_nodes_a_declaration_is_inside_in_its_place
          manifest = signatures_manifest
          policy = manifest.policies.fetch(1)
          condition = policy.condition #: Core::Condition::Not

          assert_equal [
            [%(artifact "ruby-file"), %(piece "signature")],
            [%(policy "names-match"), "when not", %(piece-exists "test")],
            [%(policy "names-match"), %(rule "names-class")],
], [manifest.artifacts.fetch(0).pieces.fetch(0), condition.condition, policy.rules.fetch(0)].map { |declared| declared.place.nodes }
        end

        def test_names_the_repository_it_is_given_in_the_place_of_each_declaration
          port = manifests_port(example: ["plugins/signatures"])
          manifest = read_manifest(port, "plugins/signatures", repository: "URL at v1")
          policy = manifest.policies.fetch(0)
          kinds = %i[artifacts policies rules helpers step_policies settings commands steps]
          declared = kinds.map { |kind| manifest.public_send(kind).fetch(0) }
          within = [manifest.artifacts.fetch(0).pieces.fetch(0), policy.rules.fetch(0), *policy.applies_to]
          places = (declared + within).map(&:place)

          assert_equal [["URL at v1", "plugins/signatures/#{port.file}"]], places.map { |place| [place.repository, manifest.file] }.uniq
        end

        def test_names_no_repository_in_a_place_when_it_is_given_none
          assert_nil signatures_manifest.artifacts.fetch(0).place.repository
        end

        def test_names_the_repository_it_is_given_in_the_place_of_a_mistake
          port = manifests_port(broken: ["plugins/broken"])
          mistake = assert_raises(Core::Mistake) { port.read(base, "plugins/broken", repository: "URL at v1") }

          places = [mistake.place].compact.map { |place| [place.repository, place.file] }

          assert_equal [["URL at v1", "plugins/broken/#{port.file}"]], places
        end

        private def read_manifest(port, folder, **) = port.read(base, folder, **) || raise(Minitest::Assertion, "#{folder} has no manifest")

        private def signatures_manifest = read_manifest(manifests_port(example: ["plugins/signatures"]), "plugins/signatures")
      end
    end
  end
end
