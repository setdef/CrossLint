# frozen_string_literal: true

module CrossLint
  module Testing
    module ConfigurationContract
      module Minimum
        def test_reads_the_minimum_version_of_a_configuration
          assert_equal "1.2", minimum_of(minimum_port).text
        end

        def test_reads_the_minimum_version_of_a_configuration_as_its_numbers
          assert_equal [1, 2, 0], minimum_of(minimum_port).version.numbers
        end

        def test_names_the_configurations_file_as_the_place_of_its_minimum_version
          port = minimum_port

          assert_equal port.file, minimum_of(port).place.file
        end

        def test_reads_the_minimum_version_of_a_configuration_before_its_other_lines
          port = minimum_port

          assert_operator minimum_of(port).place.line, :<, port.read(folder("app")).plugins.first.place.line
        end

        def test_reads_no_minimum_version_from_a_configuration_that_has_none
          assert_nil configuration_port({ "app" => ["one"] }).minimum(folder("app"))
        end

        def test_reads_the_minimum_version_without_reading_the_other_lines
          assert_equal "9", minimum_of(broken_port).text
        end

        def test_still_refuses_a_configuration_whose_minimum_version_it_reads
          port = broken_port

          assert_raises(Core::Mistake) { port.read(folder("app")) }
        end

        def test_names_the_file_when_the_project_it_reads_the_minimum_version_of_has_no_configuration
          port = configuration_port({ "app" => ["one"] })
          mistake = assert_raises(Core::Mistake) { port.minimum(folder("elsewhere")) }

          assert_equal port.file, mistake.file
        end

        # A port whose project in `folder("app")` has the minimum version
        # 1.2.
        private def minimum_port = configuration_port({ "app" => ["one"] }, minimum: { "app" => "1.2" })

        # A port whose project in `folder("app")` has the minimum version 9
        # and a mistake on line 2.
        private def broken_port = configuration_port({}, broken: "app", minimum: { "app" => "9" })

        private def minimum_of(port) = port.minimum(folder("app")) || raise(Minitest::Assertion, "app has no minimum version")
      end
    end
  end
end
