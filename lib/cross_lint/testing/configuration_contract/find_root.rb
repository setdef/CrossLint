# frozen_string_literal: true

module CrossLint
  module Testing
    module ConfigurationContract
      module FindRoot
        def test_finds_the_root_in_the_folder_it_starts_from
          root = folder("app")

          assert_equal root, configuration_port({ "app" => ["one"] }).find_root(root)
        end

        def test_finds_the_nearest_root_above_the_folder_it_starts_from
          assert_equal folder("app/inner"), nested_port.find_root(folder("app/inner/deep/er"))
        end

        def test_finds_the_root_above_a_folder_beside_a_project_inside_it
          assert_equal folder("app"), nested_port.find_root(folder("app/other"))
        end

        def test_finds_no_root_when_no_folder_above_has_a_configuration
          root = configuration_port({ "app" => ["one"] }).find_root(folder("elsewhere"))

          assert_equal [root_outside], [root]
        end

        # A port with a project in `folder("app")` and another inside it,
        # in `folder("app/inner")`.
        private def nested_port = configuration_port({ "app" => ["one"], "app/inner" => ["two"] })
      end
    end
  end
end
