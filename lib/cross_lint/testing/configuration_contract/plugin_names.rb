# frozen_string_literal: true

module CrossLint
  module Testing
    module ConfigurationContract
      module PluginNames
        def test_gives_the_name_of_each_plugin_a_configuration_lists_in_order
          port = configuration_port({ "app" => ["two", "one"] })

          assert_equal %w[two one], port.plugin_names(folder("app"))
        end

        def test_names_the_file_when_the_project_it_reads_the_plugin_names_of_has_no_configuration
          port = configuration_port({ "app" => ["one"] })
          mistake = assert_raises(Mistake) { port.plugin_names(folder("elsewhere")) }

          assert_equal port.file, mistake.file
        end
      end
    end
  end
end
