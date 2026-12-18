# frozen_string_literal: true

require "test_helper"

class CommandLineFlagsTest < Minitest::Test
  Flags = CrossLint::CommandLine::Flags

  PLACE = CrossLint::Core::Place.new(file: "plugin.kdl", line: 1)

  def test_a_flag_a_plugins_command_declares_is_a_flag_of_the_spec
    flag = Flags.of(CrossLint::Core::CommandFlag.new(short: "s", long: "since", value: "rev", help: "From a revision", place: PLACE))

    assert_equal [["s"], ["since"], "since", "From a revision", nil, "rev", "-s --since <rev>"], [flag.short, flag.long, flag.name, flag.help, flag.help_long, flag.arg&.name, flag.usage]
  end

  def test_a_flag_with_no_short_name_or_value_has_neither
    flag = Flags.of(CrossLint::Core::CommandFlag.new(short: nil, long: "dry-run", value: nil, help: "Write nothing", place: PLACE))

    assert_equal [[], nil, "--dry-run"], [flag.short, flag.arg, flag.usage]
  end

  def test_carries_the_long_help_choices_and_default_of_a_declared_flag
    flag = Flags.of(CrossLint::Core::CommandFlag.new(short: nil, long: "mode", value: "m", help: "H", place: PLACE, long_help: "Long", choices: %w[a b], default: "a"))

    assert_equal ["Long", %w[a b], ["a"]], [flag.help_long, flag.arg&.choices&.choices, flag.default]
  end

  def test_leaves_out_the_choices_of_a_flag_that_takes_no_value
    assert_nil Flags.of(CrossLint::Core::CommandFlag.new(short: nil, long: "all", value: nil, help: "H", place: PLACE, choices: %w[a b])).arg
  end
end
