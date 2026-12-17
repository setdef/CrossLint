# frozen_string_literal: true

require "test_helper"

class CommandLineFlagsTest < Minitest::Test
  Flags = CrossLint::CommandLine::Flags

  PLACE = CrossLint::Core::Place.new(file: "plugin.kdl", line: 1)

  def test_reads_what_a_flag_of_the_spec_gives
    project = shipped_spec.cmd.flags.find { |flag| flag.long == ["project"] }
    quiet = shipped_spec.cmd.flags.find { |flag| flag.long == ["quiet"] }
    warnings = shipped_spec.cmd.subcommands.fetch("check").flags.find { |flag| flag.long == ["warnings"] }

    assert_equal ["project", "dir", nil, nil, "--project <dir>"], [Flags.long(project), Flags.value(project), Flags.default(project), Flags.choices(project), Flags.usage(project)]
    assert_equal ["quiet", nil, "--quiet"], [Flags.long(quiet), Flags.value(quiet), Flags.usage(quiet)]
    assert_equal ["mode", "all", %w[all none error]], [Flags.value(warnings), Flags.default(warnings), Flags.choices(warnings)]
  end

  def test_a_flag_a_plugins_command_declares_is_a_flag_of_the_spec
    declared = CrossLint::Core::CommandFlag.new(short: "s", long: "since", value: "rev", help: "From a revision", place: PLACE)
    flag = Flags.of(declared)

    assert_equal [["s"], ["since"], "From a revision", nil], [flag.short, flag.long, flag.help, flag.help_long]
    assert_equal ["rev", nil, nil, "--since <rev>"], [Flags.value(flag), Flags.default(flag), Flags.choices(flag), Flags.usage(flag)]
  end

  def test_a_flag_with_no_short_name_or_value_has_neither
    flag = Flags.of(CrossLint::Core::CommandFlag.new(short: nil, long: "dry-run", value: nil, help: "Write nothing", place: PLACE))

    assert_equal [[], ["dry-run"], nil, "--dry-run"], [flag.short, flag.long, Flags.value(flag), Flags.usage(flag)]
  end

  def test_carries_the_long_help_choices_and_default_of_a_declared_flag
    declared = CrossLint::Core::CommandFlag.new(short: nil, long: "mode", value: "m", help: "H", place: PLACE, long_help: "Long", choices: %w[a b], default: "a")
    flag = Flags.of(declared)

    assert_equal ["Long", %w[a b], "a"], [flag.help_long, Flags.choices(flag), Flags.default(flag)]
  end

  def test_leaves_out_the_choices_of_a_flag_that_takes_no_value
    flag = Flags.of(CrossLint::Core::CommandFlag.new(short: nil, long: "all", value: nil, help: "H", place: PLACE, choices: %w[a b]))

    assert_nil Flags.choices(flag)
  end
end
