# frozen_string_literal: true

module CrossLint
  module Testing
    module PluginManifestsContract
      module ReadSettingsCommandsAndSteps
        def test_reads_the_policies_a_step_reports
          assert_equal ["has-debt"], steps_manifest.step_policies.map(&:name)
        end

        def test_reads_the_settings_a_manifest_declares
          assert_equal ["file", "report-entries"], steps_manifest.settings.map(&:name)
        end

        def test_reads_the_commands_a_manifest_declares
          assert_equal ["update"], steps_manifest.commands.map(&:name)
        end

        def test_reads_the_help_of_each_command
          assert_equal ["Rewrite the debt file to list the current violations"], steps_manifest.commands.map(&:help)
        end

        def test_reads_the_steps_a_manifest_declares
          assert_equal ["track-debt"], steps_manifest.steps.map(&:name)
        end

        def test_names_each_declarations_node_as_its_place
          manifest = steps_manifest
          declared = [*manifest.step_policies, *manifest.settings, *manifest.commands, *manifest.steps]

          assert_equal [[%(policy "has-debt")], [%(setting "file")], [%(setting "report-entries")], [%(command "update")], [%(step "track-debt")]],
            declared.map { |declaration| declaration.place.nodes }
        end

        private def steps_manifest
          manifests_port(example: ["plugins/signatures"]).read(base, "plugins/signatures") || raise(Minitest::Assertion, "plugins/signatures has no manifest")
        end
      end
    end
  end
end
