# frozen_string_literal: true

require "test_helper"

# bin/setup, which is a shell over tasks/setup.rb, in a clone
# that these tests make, with a mise that records how it was called and
# from where. tasks/setup.rb has tests of its own.
class SetupTest < Minitest::Test
  BIN = File.expand_path("../../bin", __dir__)

  def setup
    @base = Dir.mktmpdir("setup")
    @clone = File.join(@base, "clone")
    @tools = File.join(@base, "tools")
    @elsewhere = File.join(@base, "elsewhere")
    @log = File.join(@base, "log")
    FileUtils.mkdir_p([File.join(@clone, "bin"), @tools, @elsewhere])
    FileUtils.cp(File.join(BIN, "setup"), File.join(@clone, "bin", "setup"))
    File.binwrite(File.join(@tools, "mise"), <<~MISE)
      #!/usr/bin/env bash
      echo "mise $*${MISE_ENABLE_TOOLS:+ (tools: $MISE_ENABLE_TOOLS)} [$(pwd -P)]" >> "$FAKE_LOG"
      if [ "$1" = install ]; then exit "${FAKE_INSTALL_STATUS:-0}"; fi
      if [ "$1" = x ]; then exit "${FAKE_SETUP_STATUS:-0}"; fi
    MISE
    File.chmod(0o755, File.join(@tools, "mise"))
  end

  def teardown
    FileUtils.remove_entry(@base)
  end

  def test_trusts_mise_toml_and_runs_the_script_on_the_ruby_it_pins
    status, = run_setup

    assert_equal 0, status.exitstatus
    assert_equal ["mise trust -q mise.toml", "mise install (tools: ruby)", "mise x ruby -- ruby tasks/setup.rb"], calls.map { |call| call.sub(/ \[.*/, "") }
  end

  # mise x runs its command on whatever Ruby it finds, and exits with 0,
  # when it can't fetch the pinned one.
  def test_stops_and_says_what_to_do_when_mise_cannot_install_the_pinned_ruby
    status, _, err = run_setup(settings: { "FAKE_INSTALL_STATUS" => "1" })

    assert_equal 1, status.exitstatus
    assert_equal "bin/setup: mise couldn't install the Ruby that mise.toml pins. Read mise's error, which is often a network problem, and run bin/setup again.\n", err
    assert_empty calls.grep(/\Amise x /)
  end

  def test_runs_in_the_clone_whatever_folder_it_starts_in
    run_setup(chdir: @elsewhere)

    assert_equal [File.realpath(@clone)] * 3, calls.map { |call| call[/\[(.*)\]/, 1].sub(%r{\A/([a-z])/}) { "#{$1.upcase}:/" } }
  end

  def test_ends_with_the_status_of_the_script
    status, = run_setup(settings: { "FAKE_SETUP_STATUS" => "3" })

    assert_equal 3, status.exitstatus
  end

  def test_stops_and_says_where_to_install_mise_when_there_is_none
    out, err, status = Open3.capture3(env({ "PATH" => @elsewhere }), bash, File.join(@clone, "bin/setup"), chdir: @clone)

    assert_equal [1, ""], [status.exitstatus, out]
    assert_equal "bin/setup: mise isn't installed. Install it from https://mise.jdx.dev/installing-mise.html, and run bin/setup again.\n", err
    refute_path_exists @log
  end

  private def run_setup(settings: {}, chdir: @clone)
    out, err, status = Open3.capture3(env(settings), "bash", File.join(@clone, "bin/setup"), chdir:)
    [status, out, err]
  end

  private def env(extra)
    { "PATH" => [@tools, ENV.fetch("PATH")].join(File::PATH_SEPARATOR), "FAKE_LOG" => @log, "MISE_ENABLE_TOOLS" => nil }.merge(extra)
  end

  private def calls
    File.exist?(@log) ? File.readlines(@log, chomp: true) : []
  end

  private def bash
    ENV.fetch("PATH").split(File::PATH_SEPARATOR).flat_map { |folder| [File.join(folder, "bash"), File.join(folder, "bash.exe")] }.find { |path| File.file?(path) }
  end
end
