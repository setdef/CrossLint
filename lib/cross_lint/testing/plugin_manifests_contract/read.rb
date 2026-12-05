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

        def test_names_the_file_and_line_of_a_mistake
          port = manifests_port(broken: ["plugins/broken"])
          mistake = assert_raises(Core::Mistake) { port.read(base, "plugins/broken") }

          assert_equal ["plugins/broken/#{port.file}", 2], [mistake.file, mistake.line]
        end

        private def read_manifest(port, folder) = port.read(base, folder) || raise(Minitest::Assertion, "#{folder} has no manifest")

        private def signatures_manifest = read_manifest(manifests_port(example: ["plugins/signatures"]), "plugins/signatures")
      end
    end
  end
end
