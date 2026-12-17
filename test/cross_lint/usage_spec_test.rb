# frozen_string_literal: true

require "test_helper"

class UsageSpecTest < Minitest::Test
  Spec = CrossLint::UsageSpec

  def test_reads_the_spec_it_ships_once_and_hands_out_that_one_each_time
    assert_same Spec.shipped, Spec.shipped
    assert_equal Spec.load.version, Spec.shipped.version
  end

  def test_loads_the_spec_beside_lib_by_default
    assert_equal File.join(ROOT, "crosslint.usage.kdl"), Spec::PATH
    assert_equal "crosslint", shipped_spec.bin
  end

  def test_the_shipped_spec_has_the_version_the_gemspec_reads
    assert_equal File.read(Spec::PATH)[/^version "([^"]+)"$/, 1], shipped_spec.version
    assert_equal Gem::Specification.load(File.join(ROOT, "cross_lint.gemspec")).version.to_s, shipped_spec.version
  end

  def test_the_shipped_spec_has_four_commands_and_global_flags
    spec = shipped_spec

    assert_equal %w[check init update help], spec.cmd.subcommands.keys
    assert_equal ["command"], spec.cmd.subcommands.fetch("help").args.map(&:name)
    assert_equal %w[quiet silent no-color debug project version], spec.cmd.flags.select(&:global).map(&:name)
    assert_equal [0, 1, 2, 130, 143], spec.exit_codes.map(&:code)
  end

  def test_the_shipped_spec_gives_the_help_each_text_it_shows
    spec = shipped_spec
    commands = spec.cmd.subcommands.values
    flags = spec.cmd.flags + commands.flat_map(&:flags)
    texts = [
      spec.name,
      spec.version,
      spec.about,
      *commands.map(&:help),
      *flags.map(&:help),
      *commands.flat_map(&:args).map(&:help),
      *spec.exit_codes.map(&:help),
    ]

    assert_empty texts.grep_v(String)
    assert_empty texts.select(&:empty?)
  end
end
