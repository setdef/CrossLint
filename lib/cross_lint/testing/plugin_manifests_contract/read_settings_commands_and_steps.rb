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

        def test_gives_each_declaration_after_the_policies_a_later_line_than_the_one_before
          lines = declarations_after_the_policies(steps_manifest).map { |declaration| declaration.place.line }

          assert_equal lines.sort, lines.uniq
        end

        def test_gives_the_declarations_after_the_policies_later_lines_than_the_policies
          manifest = steps_manifest

          assert_operator declarations_after_the_policies(manifest).fetch(0).place.line, :>, manifest.policies.fetch(-1).place.line
        end

        # The example's manifest in "plugins/signatures".
        private def steps_manifest
          manifests_port(example: ["plugins/signatures"]).read(base, "plugins/signatures") || raise(Minitest::Assertion, "plugins/signatures has no manifest")
        end

        # The policies a step reports, the settings, the commands, and the
        # steps of `manifest`, in that order.
        private def declarations_after_the_policies(manifest) = [*manifest.step_policies, *manifest.settings, *manifest.commands, *manifest.steps]
      end
    end
  end
end
