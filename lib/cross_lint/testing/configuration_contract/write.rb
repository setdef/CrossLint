# frozen_string_literal: true

module CrossLint
  module Testing
    module ConfigurationContract
      module Write
        def test_says_a_project_has_a_configuration_in_its_root
          assert configuration_port({ "app" => ["one"] }).exist?(folder("app"))
        end

        def test_says_a_folder_inside_a_project_has_no_configuration_of_its_own
          refute configuration_port({ "app" => ["one"] }).exist?(folder("app/inner"))
        end

        def test_says_a_folder_outside_every_project_has_no_configuration
          refute configuration_port({ "app" => ["one"] }).exist?(folder("elsewhere"))
        end

        def test_writes_a_configuration_that_reads_back_as_it_was_written
          port = configuration_port({})
          root = folder("fresh")
          written = written_configuration(port.file)
          port.write(root, written)

          assert_equal Testing.placeless(written), Testing.placeless(port.read(root))
        end

        def test_says_a_project_has_the_configuration_it_wrote
          assert fresh_port.exist?(folder("fresh"))
        end

        def test_finds_the_root_of_the_configuration_it_wrote
          root = folder("fresh")

          assert_equal root, fresh_port.find_root(folder("fresh/inner"))
        end

        def test_replaces_the_configuration_it_has_whole
          port = configuration_port({ "app" => ["one", "two"] })
          root = folder("app")
          written = written_configuration(port.file).with(plugins: [], policies: [], warnings: nil, verbosity: nil)
          port.write(root, written)

          assert_equal Testing.placeless(written), Testing.placeless(port.read(root))
        end

        def test_puts_back_the_configuration_a_write_replaced
          port = configuration_port({ "app" => ["one", "two"] })
          root = folder("app")
          restore = port.restore_point(root)
          port.write(root, written_configuration(port.file))
          restore.call

          assert_equal ["one", "two"], port.read(root).plugins.map(&:name)
        end

        def test_takes_away_the_configuration_a_write_made_where_there_was_none
          refute restored_fresh_port.exist?(folder("fresh"))
        end

        def test_keeps_every_other_configuration_when_it_takes_one_away
          assert_equal ["one"], restored_fresh_port.read(folder("app")).plugins.map(&:name)
        end

        def test_writes_the_configuration_of_one_project_and_no_other
          port = configuration_port({ "app" => ["one"] })
          port.write(folder("other"), written_configuration(port.file))

          assert_equal ["one"], port.read(folder("app")).plugins.map(&:name)
        end

        # A port that has written a configuration in `folder("fresh")`,
        # where there was none.
        private def fresh_port
          port = configuration_port({})
          port.write(folder("fresh"), written_configuration(port.file))
          port
        end

        # A port that has written a configuration in `folder("fresh")`,
        # where there was none, beside a project in `folder("app")`, and
        # then put back what was there.
        private def restored_fresh_port
          port = configuration_port({ "app" => ["one"] })
          root = folder("fresh")
          restore = port.restore_point(root)
          port.write(root, written_configuration(port.file))
          restore.call
          port
        end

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
end
