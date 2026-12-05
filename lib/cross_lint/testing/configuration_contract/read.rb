# frozen_string_literal: true

module CrossLint
  module Testing
    module ConfigurationContract
      module Read
        def test_reads_the_configuration_as_the_ports_file
          port = listing_port

          assert_equal port.file, port.read(folder("app")).file
        end

        def test_reads_the_plugins_in_the_order_they_are_listed
          assert_equal ["one", ".config/two", "three"], listing.plugins.map(&:name)
        end

        def test_gives_each_plugin_a_later_line_than_the_plugin_before
          lines = listing.plugins.map { |plugin| plugin.place.line }

          assert_equal lines.sort, lines.uniq
        end

        def test_counts_the_lines_of_plugins_from_1
          assert_operator listing.plugins.fetch(0).place.line, :>=, 1
        end

        def test_reads_no_ref_for_a_plugin_listed_without_one
          assert_equal [nil, nil, nil], listing.plugins.map(&:ref)
        end

        def test_reads_no_settings_for_a_plugin_listed_without_a_block
          assert_empty listing.plugins.flat_map(&:settings)
        end

        def test_reads_no_policy_lines_from_a_configuration_with_none
          assert_empty listing.policies
        end

        def test_reads_no_warnings_mode_from_a_configuration_with_none
          assert_nil listing.warnings
        end

        def test_reads_no_verbosity_mode_from_a_configuration_with_none
          assert_nil listing.verbosity
        end

        def test_names_the_file_and_line_of_a_mistake
          port = configuration_port({}, broken: "app")
          mistake = assert_raises(Core::Mistake) { port.read(folder("app")) }

          assert_equal [port.file, 2], [mistake.file, mistake.line]
        end

        def test_names_the_file_when_the_project_has_no_configuration
          port = configuration_port({ "app" => ["one"] })
          mistake = assert_raises(Core::Mistake) { port.read(folder("elsewhere")) }

          assert_equal port.file, mistake.file
        end

        # A port whose project in `folder("app")` lists three plugins, and
        # nothing else.
        private def listing_port = configuration_port({ "app" => ["one", ".config/two", "three"] })

        private def listing = listing_port.read(folder("app"))
      end
    end
  end
end
