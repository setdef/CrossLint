# frozen_string_literal: true

require "test_helper"

module CrossLint
  class CommandLineJoinedTest < Minitest::Test
    PLACE = Core::Place.new(file: "plugin.kdl")

    UPDATE = Core::CommandDeclaration.new(name: "update", help: "Rewrite the debt file", place: PLACE, flags: [
      Core::CommandFlag.new(short: "n", long: "dry-run", value: nil, help: "Write nothing", place: PLACE),
    ])

    def test_adds_each_plugin_as_a_command_with_its_commands_under_it
      spec = joined(plugins: [["debt", [UPDATE]]])
      debt = spec.cmd.subcommands.fetch("debt")

      assert_equal [["check", "init", "update", "debt"], "The commands of the debt plugin"], [spec.cmd.subcommands.keys, debt.help]
      assert_equal [%w[debt update], ["dry-run"]], [debt.subcommands.fetch("update").full_cmd, debt.subcommands.fetch("update").flags.map(&:name)]
      assert_includes help(spec, "debt", "update", "-h"), "Usage: crosslint debt update [-n --dry-run]\n\nFlags:\n  -n, --dry-run        Write nothing\n"
    end

    def test_leaves_the_spec_it_is_given_as_it_was
      joined(plugins: [["debt", [UPDATE]]])

      assert_equal %w[check init update], shipped_spec.cmd.subcommands.keys
    end

    def test_leaves_the_text_the_help_ends_with_as_it_was_without_a_note
      assert_nil joined(placeholders: { "signatures" => "Not fetched" }).after_help
    end

    def test_adds_a_command_that_takes_any_words_and_only_says_why_for_a_placeholder
      spec = joined(placeholders: { "signatures" => "signatures isn't fetched yet" })

      assert_equal ["signatures"], parse(spec, "signatures", "update", "--any").cmds.drop(1).map(&:name)
      assert help(spec, "signatures", "update", "--help").start_with?("signatures isn't fetched yet\n")
    end

    def test_puts_a_note_at_the_end_of_the_programs_help
      spec = joined(note: "Plugin commands aren't shown")

      assert help(spec, "-h").end_with?("\nPlugin commands aren't shown\n")
      assert_includes help(spec, "--help"), "Plugin commands aren't shown"
    end

    def test_ends_the_help_of_a_spec_with_no_closing_text_with_the_note_alone
      spec = CommandLine::Joined.spec(Ferro::UsageLib::Spec.from_str(%(bin "crosslint"\n)), note: "A note")

      assert_equal ["A note", "A note"], [spec.after_help, spec.after_help_long]
    end

    def test_puts_the_note_before_the_text_the_spec_ends_its_help_with
      ends = Ferro::UsageLib::Spec.from_str(%(bin "crosslint"\nafter_help "See the guide"\nafter_long_help "See the whole guide"\n))
      spec = CommandLine::Joined.spec(ends, note: "A note")

      assert_equal ["A note\n\nSee the guide", "A note\n\nSee the whole guide"], [spec.after_help, spec.after_help_long]
    end

    private def joined(**) = CommandLine::Joined.spec(shipped_spec, **)

    private def parse(spec, *argv) = Ferro::UsageLib::Parser.new(spec).explain(["crosslint", *argv])

    private def help(spec, *argv) = parse(spec, *argv).errors.first.message
  end
end
