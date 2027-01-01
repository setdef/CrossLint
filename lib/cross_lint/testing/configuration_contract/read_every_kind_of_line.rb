# frozen_string_literal: true

module CrossLint
  module Testing
    module ConfigurationContract
      module ReadEveryKindOfLine
        def test_reads_the_ref_of_each_plugin
          assert_equal [["https://github.com/OWNER/REPO", "v1.2.0"], ["angular", nil], [".config/crosslint/signatures", nil]],
            example_configuration.plugins.map { |plugin| [plugin.name, plugin.ref] }
        end

        def test_reads_the_kind_of_each_plugin
          assert_equal %i[shared built_in local], example_configuration.plugins.map(&:kind)
        end

        def test_reads_the_name_and_arguments_of_each_setting_of_a_plugin
          assert_equal [["src-dir", ["src"]], ["role", ["store"]]], angular_settings.map { |setting| [setting.name, setting.arguments] }
        end

        def test_reads_the_settings_inside_a_setting
          assert_equal [["expects", ["spec"]]], role_setting.children.map { |setting| [setting.name, setting.arguments] }
        end

        def test_reads_the_properties_of_a_setting
          assert_equal({ "files" => "{path}.store.ts" }, role_setting.properties)
        end

        def test_reads_no_properties_for_a_setting_with_none
          none = {} #: Hash[String, untyped]

          assert_equal [none, none], settings_with_none.map(&:properties)
        end

        def test_reads_no_settings_inside_a_setting_with_no_block
          none = [] #: Array[Core::Setting]

          assert_equal [none, none], settings_with_none.map(&:children)
        end

        def test_reads_the_policy_lines_in_order
          assert_equal ["angular/prefer-css-over-scss", "angular/spec-exists", "signatures/has-test"], example_configuration.policies.map(&:name)
        end

        def test_reads_whether_a_policy_line_enables_or_disables_its_policy
          assert_equal [nil, nil, false], example_configuration.policies.map(&:enabled)
        end

        def test_reads_the_severity_a_policy_line_gives
          assert_equal [:error, :warning, nil], example_configuration.policies.map(&:severity)
        end

        def test_names_the_nodes_a_setting_is_inside_in_its_place
          assert_equal [%(plugin "angular"), %(role "store"), %(expects "spec")], role_setting.children.fetch(0).place.nodes
        end

        def test_names_each_policys_node_as_its_place
          assert_equal [[%(policy "angular/prefer-css-over-scss")], [%(policy "angular/spec-exists")], [%(policy "signatures/has-test")]],
            example_configuration.policies.map { |policy| policy.place.nodes }
        end

        def test_reads_the_warnings_mode
          assert_equal :error, example_configuration.warnings
        end

        def test_reads_the_verbosity_mode
          assert_equal :silent, example_configuration.verbosity
        end

        private def example_configuration = example_configuration_port.read(folder("example"))

        private def angular_settings = example_configuration.plugins.fetch(1).settings

        private def role_setting = angular_settings.fetch(1)

        private def settings_with_none = [angular_settings.fetch(0), role_setting.children.fetch(0)]
      end
    end
  end
end
