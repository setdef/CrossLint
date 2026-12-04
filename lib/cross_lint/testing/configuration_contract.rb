# frozen_string_literal: true

module CrossLint
  module Testing
    module ConfigurationContract
      def test_finds_the_root_in_the_folder_it_starts_from
        port = configuration_port({ "app" => ["one"] })

        assert_equal folder("app"), port.find_root(folder("app"))
      end

      def test_finds_the_nearest_root_above_the_folder_it_starts_from
        port = configuration_port({ "app" => ["one"], "app/inner" => ["two"] })

        assert_equal folder("app/inner"), port.find_root(folder("app/inner/deep/er"))
        assert_equal folder("app"), port.find_root(folder("app/other"))
      end

      def test_finds_no_root_when_no_folder_above_has_a_configuration
        root = configuration_port({ "app" => ["one"] }).find_root(folder("elsewhere"))

        assert_equal [root_outside], [root]
      end

      def test_reads_the_plugins_in_the_order_they_are_listed
        port = configuration_port({ "app" => ["one", ".config/two", "three"] })
        configuration = port.read(folder("app"))
        lines = configuration.plugins.map { |plugin| plugin.place.line }

        assert_equal [port.file, ["one", ".config/two", "three"]], [configuration.file, configuration.plugins.map(&:name)]
        assert_equal lines.sort, lines.uniq
        assert_operator lines.fetch(0), :>=, 1
        assert_equal [nil, nil, nil], configuration.plugins.map(&:ref)
        assert_empty configuration.plugins.flat_map(&:settings)
        assert_empty configuration.policies
        assert_nil configuration.warnings
        assert_nil configuration.verbosity
      end

      def test_reads_the_ref_and_kind_of_each_plugin
        plugins = example_configuration.plugins

        assert_equal [
          ["https://github.com/OWNER/REPO", "v1.2.0", :shared],
          ["angular", nil, :built_in],
          [".config/crosslint/signatures", nil, :local],
], plugins.map { |plugin| [plugin.name, plugin.ref, plugin.kind] }
      end

      def test_reads_the_settings_block_of_a_plugin
        settings = example_configuration.plugins.fetch(1).settings
        source = settings.fetch(0)
        role = settings.fetch(1)
        expects = role.children.fetch(0)

        assert_equal [["src-dir", ["src"]], ["role", ["store"]], ["expects", ["spec"]]],
          [source, role, expects].map { |setting| [setting.name, setting.arguments] }
        assert_equal({ "files" => "{path}.store.ts" }, role.properties)
        assert_empty source.properties
        assert_empty source.children
        assert_empty expects.properties
        assert_empty expects.children
      end

      def test_reads_what_a_policy_line_changes
        policies = example_configuration.policies
        lines = policies.map { |policy| policy.place.line }

        assert_equal [["angular/prefer-css-over-scss", nil, :error], ["angular/spec-exists", nil, :warning], ["signatures/has-test", false, nil]],
          policies.map { |policy| [policy.name, policy.enabled, policy.severity] }
        assert_equal lines.sort, lines.uniq
      end

      def test_reads_warnings_and_verbosity
        configuration = example_configuration

        assert_equal [:error, :silent], [configuration.warnings, configuration.verbosity]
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

      def test_reads_the_minimum_version_of_a_configuration_before_its_other_lines
        port = configuration_port({ "app" => ["one"] }, minimum: { "app" => "1.2" })
        found = port.minimum(folder("app")) || raise(Minitest::Assertion, "app has no minimum version")

        assert_equal [port.file, "1.2", [1, 2, 0]], [found.place.file, found.text, found.version.numbers]
        assert_operator found.place.line, :<, port.read(folder("app")).plugins.first.place.line
      end

      def test_reads_no_minimum_version_from_a_configuration_that_has_none
        assert_nil configuration_port({ "app" => ["one"] }).minimum(folder("app"))
      end

      def test_reads_the_minimum_version_without_reading_the_other_lines
        port = configuration_port({}, broken: "app", minimum: { "app" => "9" })

        assert_equal ["9"], [port.minimum(folder("app"))].compact.map(&:text)
        assert_raises(Core::Mistake) { port.read(folder("app")) }
      end

      def test_names_the_file_when_the_project_it_reads_the_minimum_version_of_has_no_configuration
        port = configuration_port({ "app" => ["one"] })
        mistake = assert_raises(Core::Mistake) { port.minimum(folder("elsewhere")) }

        assert_equal port.file, mistake.file
      end

      def test_sets_the_ref_of_a_plugin_and_changes_nothing_else
        port = example_configuration_port
        before = port.read(folder("example"))
        port.set_refs(folder("example"), { ["https://github.com/OWNER/REPO", nil] => "v1.3.0" })
        after = port.read(folder("example"))

        assert_equal ["v1.3.0", nil, nil], after.plugins.map(&:ref)
        assert_equal before.with(plugins: [before.plugins.first.with(ref: "v1.3.0"), *before.plugins.drop(1)]), after
      end

      def test_changes_nothing_when_it_is_given_no_ref_or_one_for_a_plugin_the_configuration_doesnt_list
        port = example_configuration_port
        before = port.read(folder("example"))
        port.set_refs(folder("example"), {})
        port.set_refs(folder("example"), { ["https://github.com/OWNER/OTHER", nil] => "v2.0.0" })

        assert_equal before, port.read(folder("example"))
      end

      def test_names_the_file_when_the_project_it_sets_refs_in_has_no_configuration
        port = configuration_port({ "app" => ["one"] })
        mistake = assert_raises(Core::Mistake) { port.set_refs(folder("elsewhere"), { ["one", nil] => "v1.0.0" }) }

        assert_equal port.file, mistake.file
      end

      def test_says_whether_a_project_has_a_configuration_in_the_folder_itself
        port = configuration_port({ "app" => ["one"] })

        assert port.exist?(folder("app"))
        refute port.exist?(folder("app/inner"))
        refute port.exist?(folder("elsewhere"))
      end

      def test_writes_a_configuration_that_reads_back_as_it_was_written
        port = configuration_port({})
        root = folder("fresh")
        written = written_configuration(port.file)
        port.write(root, written)

        assert port.exist?(root)
        assert_equal root, port.find_root(folder("fresh/inner"))
        assert_equal Testing.placeless(written), Testing.placeless(port.read(root))
      end

      def test_replaces_the_configuration_it_has_whole
        port = configuration_port({ "app" => ["one", "two"] })
        written = written_configuration(port.file).with(plugins: [], policies: [], warnings: nil, verbosity: nil)
        port.write(folder("app"), written)

        assert_equal Testing.placeless(written), Testing.placeless(port.read(folder("app")))
      end

      def test_puts_back_the_configuration_a_write_replaced
        port = configuration_port({ "app" => ["one", "two"] })
        restore = port.restore_point(folder("app"))
        port.write(folder("app"), written_configuration(port.file))
        restore.call

        assert_equal ["one", "two"], port.read(folder("app")).plugins.map(&:name)
      end

      def test_takes_away_the_configuration_a_write_made_where_there_was_none
        port = configuration_port({ "app" => ["one"] })
        restore = port.restore_point(folder("fresh"))
        port.write(folder("fresh"), written_configuration(port.file))
        restore.call

        refute port.exist?(folder("fresh"))
        assert_equal ["one"], port.read(folder("app")).plugins.map(&:name)
      end

      def test_writes_the_configuration_of_one_project_and_no_other
        port = configuration_port({ "app" => ["one"] })
        port.write(folder("other"), written_configuration(port.file))

        assert_equal ["one"], port.read(folder("app")).plugins.map(&:name)
      end

      private def example_configuration = example_configuration_port.read(folder("example"))

      # A configuration with every kind of line, and strings that need
      # escapes to be written.
      private def written_configuration(file)
        place = Core::Place.new(file:, line: 0)
        plugin = -> (name, ref, settings) { Core::ListedPlugin.new(name:, ref:, settings:, place:) }
        setting = -> (name, arguments, properties, children) { Core::Setting.new(name:, arguments:, properties:, children:, place:) }
        angular = plugin.call("angular", nil, [
          setting.call("src-dir", ["a \"b\"\\c\td\ne\u0001f\u2028g é"], {}, []),
          setting.call("role", ["store"], { "files" => "{path}.store.ts" }, [setting.call("expects", [], {}, [])]),
        ])
        debt = plugin.call("debt", nil, [setting.call("report-entries", [], { "commented" => "warning", "matching" => "^\\d+$" }, [])])
        Core::Configuration.new(file:, plugins: [plugin.call("https://github.com/OWNER/REPO", "v1.2.0", []), angular, debt],
          policies: [
            Core::PolicySetting.new(name: "angular/spec-exists", enabled: false, severity: :warning, place:),
            Core::PolicySetting.new(name: "debt/has-debt", enabled: nil, severity: :error, place:),
],
          warnings: :none, verbosity: :quiet)
      end
    end
  end
end
