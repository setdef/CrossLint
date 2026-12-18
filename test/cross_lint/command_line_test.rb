# frozen_string_literal: true

require "test_helper"

class CommandLineTest < Minitest::Test
  PLACE = CrossLint::Core::Place.new(file: "plugin.kdl", line: 1)

  UPDATE = CrossLint::Core::CommandDeclaration.new(name: "update", help: "Rewrite the debt file", place: PLACE, flags: [
    CrossLint::Core::CommandFlag.new(short: "s", long: "since", value: "rev", help: "From a revision", place: PLACE),
    CrossLint::Core::CommandFlag.new(short: "d", long: "dry", value: nil, help: "Write nothing", place: PLACE),
  ])

  def test_with_no_words_it_runs_the_program_with_the_defaults
    line = read

    assert_equal [[], { "color" => "auto" }, [], nil, "tool"], [line.path, line.flags, line.given, line.help, line.command.name]
  end

  def test_names_the_command_and_its_flags
    line = read("--verbose", "run", "--out=a=b", "-n")

    assert_equal [["run"], "run"], [line.path, line.command.name]
    assert_equal({ "verbose" => true, "out" => "a=b", "dry-run" => true }, line.flags)
    assert_equal ["a=b", nil, nil], [line.value("out"), line.value("verbose"), line.value("mode")]
  end

  def test_reads_short_flags_alone_together_or_with_a_value_in_the_next_word
    assert_equal({ "verbose" => true, "dry-run" => true }, read("run", "-vn").flags.slice("verbose", "dry-run"))
    assert_equal "x", read("run", "-o", "x").value("out")
  end

  def test_tells_a_flag_given_from_one_with_only_its_default
    assert_equal [false, true, true], [read.given?("color"), read("--color", "auto").given?("color"), read("--verbose").given?("verbose")]
  end

  def test_starts_from_the_project_flag_or_the_working_folder
    assert_equal ["/work", Dir.pwd], [CrossLint::CommandLine.read(shipped_spec, ["-C", "/work"]).start, read.start]
  end

  def test_refuses_with_usage_libs_message
    assert_error "Invalid flag `--bogus`: no such flag", "--bogus"
    assert_error "Invalid choice for option color: red, expected one of auto, never", "--color", "red"
    assert_error "unexpected word: extra", "run", "extra"
    assert_error "unexpected word: check", "--", "check"
  end

  def test_refuses_with_each_mistake_usage_lib_finds_after_reading_the_words
    spec = Ferro::UsageLib::Spec.from_str(%(bin "tool"\ncmd "open" {\n  arg "<thing>"\n  arg "<place>"\n}\n))
    error = assert_raises(CrossLint::CommandLine::Error) { CrossLint::CommandLine.read(spec, ["open"]) }

    assert_equal "Missing required arg: <thing>\nMissing required arg: <place>", error.message
  end

  def test_gives_the_help_page_that_a_help_flag_or_the_help_command_asks_for
    long = read("--help")

    assert_equal [[], true], [long.path, long.help.start_with?("Tool 1.2.3\nDoes things\n")]
    assert_includes read("run", "-h").help, "Usage: tool run"
    assert_equal read("run", "--help").help, read("help", "run").help
  end

  def test_reads_by_the_spec_the_joining_gives_for_what_the_probe_found
    found = []
    joining = -> (probe) { (found << probe) && CrossLint::CommandLine::Joined.spec(shipped_spec, plugins: [["debt", [UPDATE]]]) }
    line = CrossLint::CommandLine.read(shipped_spec, ["debt", "update", "-q", "--since", "x", "-d", "-C", "/work"], joining:)

    assert_equal [%w[debt update], "update"], [line.path, line.command.name]
    assert_equal({ "quiet" => true, "since" => "x", "dry" => true, "project" => "/work" }, line.flags)
    assert_equal [CrossLint::CommandLine::Probe::Found.new(project: "/work", words: %w[debt update x], helping: false)], found
  end

  def test_keeps_what_it_read_as_a_value_that_cant_change
    line = read("run", "-o", "x")

    assert_equal [true, true, true, true], [line.frozen?, line.flags.frozen?, line.given.frozen?, line.path.frozen?]
  end

  def test_leaves_the_words_it_is_given_as_they_were
    assert_equal "x", CrossLint::CommandLine.read(fixture_spec, ["run", "-o", "x"].freeze).value("out")
  end

  def test_quotes_a_word_that_is_not_printable_ascii
    assert_equal ["check", "\"x y\"", "\"v\\u00E9\""], ["check", "x y", "vé"].map { |word| CrossLint::CommandLine.shown(word) }
  end

  def test_the_help_and_version_flags
    assert_equal [["h"], ["help"], nil, "Print help", true], flag_fields(CrossLint::CommandLine::HELP)
    assert_equal [["V"], ["version"], nil, "Print version", true], flag_fields(CrossLint::CommandLine::VERSION)
  end

  def test_takes_the_version_flag_the_spec_declares_in_place_of_its_own
    assert_equal [CrossLint::CommandLine::HELP], CrossLint::CommandLine.built_in_flags(fixture_spec)
    assert_equal %w[verbose version help], CrossLint::CommandLine.global_flags(fixture_spec).map { |flag| flag.long.first }
  end

  private def read(*words) = CrossLint::CommandLine.read(fixture_spec, words)

  private def assert_error(message, *words)
    assert_equal message, assert_raises(CrossLint::CommandLine::Error) { read(*words) }.message
  end

  private def flag_fields(flag) = [flag.short, flag.long, flag.arg&.name, flag.help, flag.global]
end
