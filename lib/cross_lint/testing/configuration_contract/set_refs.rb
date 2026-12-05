# frozen_string_literal: true

module CrossLint
  module Testing
    module ConfigurationContract
      module SetRefs
        def test_sets_the_ref_of_a_plugin
          assert_equal ["v1.3.0", nil, nil], example_with_refs({ ["https://github.com/OWNER/REPO", nil] => "v1.3.0" }).plugins.map(&:ref)
        end

        def test_changes_nothing_but_the_ref_it_sets
          before = example_configuration_port.read(folder("example"))
          after = example_with_refs({ ["https://github.com/OWNER/REPO", nil] => "v1.3.0" })

          assert_equal before.with(plugins: [before.plugins.first.with(ref: "v1.3.0"), *before.plugins.drop(1)]), after
        end

        def test_changes_nothing_when_it_is_given_no_ref
          before = example_configuration_port.read(folder("example"))

          assert_equal before, example_with_refs({})
        end

        def test_changes_nothing_when_it_is_given_a_ref_for_a_plugin_the_configuration_doesnt_list
          before = example_configuration_port.read(folder("example"))

          assert_equal before, example_with_refs({ ["https://github.com/OWNER/OTHER", nil] => "v2.0.0" })
        end

        def test_names_the_file_when_the_project_it_sets_refs_in_has_no_configuration
          port = configuration_port({ "app" => ["one"] })
          mistake = assert_raises(Core::Mistake) { port.set_refs(folder("elsewhere"), { ["one", nil] => "v1.0.0" }) }

          assert_equal port.file, mistake.file
        end

        # The example's configuration, read after `refs` are set in it.
        private def example_with_refs(refs)
          port = example_configuration_port
          root = folder("example")
          port.set_refs(root, refs)
          port.read(root)
        end
      end
    end
  end
end
