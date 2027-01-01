# frozen_string_literal: true

module CrossLint
  module Testing
    module PluginManifestsContract
      module Minimum
        def test_reads_the_minimum_version_of_a_manifest
          assert_equal "1.2", minimum_of(minimum_port).text
        end

        def test_reads_the_minimum_version_of_a_manifest_as_its_numbers
          assert_equal [1, 2, 0], minimum_of(minimum_port).version.numbers
        end

        def test_names_the_manifests_file_as_the_place_of_its_minimum_version
          port = minimum_port

          assert_equal "plugins/signatures/#{port.file}", minimum_of(port).place.file
        end

        def test_names_the_repository_it_is_given_in_the_place_of_the_minimum_version
          assert_equal "URL at v1", minimum_of(minimum_port, repository: "URL at v1").place.repository
        end

        def test_reads_the_minimum_version_of_a_manifest_before_its_other_lines
          port = minimum_port

          manifest = port.read(base, "plugins/signatures") || raise(Minitest::Assertion, "plugins/signatures has no manifest")

          assert_operator minimum_of(port).place.line, :<, manifest.artifacts.fetch(0).place.line
        end

        def test_reads_no_minimum_version_from_a_manifest_that_has_none
          assert_nil manifests_port(example: ["plugins/signatures"]).minimum(base, "plugins/signatures")
        end

        def test_reads_no_minimum_version_from_a_folder_with_no_manifest
          assert_nil manifests_port(example: ["plugins/signatures"]).minimum(base, "plugins/other")
        end

        def test_reads_the_minimum_version_of_a_manifest_without_reading_the_other_lines
          assert_equal ["9"], [broken_port.minimum(base, "plugins/broken")].compact.map(&:text)
        end

        def test_still_refuses_a_manifest_whose_minimum_version_it_reads
          port = broken_port

          assert_raises(Core::Mistake) { port.read(base, "plugins/broken") }
        end

        private def minimum_port = manifests_port(example: ["plugins/signatures"], minimum: { "plugins/signatures" => "1.2" })

        private def broken_port = manifests_port(broken: ["plugins/broken"], minimum: { "plugins/broken" => "9" })

        private def minimum_of(port, **)
          port.minimum(base, "plugins/signatures", **) || raise(Minitest::Assertion, "plugins/signatures has no minimum version")
        end
      end
    end
  end
end
