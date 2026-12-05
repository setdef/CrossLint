# frozen_string_literal: true

require "test_helper"
require "rbconfig"
require_relative "../../tasks/setup"

# tasks/setup.rb in a clone that these tests make, with a mise that
# records how it was called and stands in for the tools, the gems, and the
# gates. Git and every other program start for real; Git starts only in
# the tests of the hook, since it is slow to start on Windows.
class SetupTaskTest < Minitest::Test
  LISTING = <<~LISTING
    ruby        4.1.0-preview1  ~/clone/mise.toml  4.1.0-preview1
    node        26.13.1         ~/clone/mise.toml  26.13.1

    ruby        4.1.0-preview1  ~/parent/mise.toml  4.1.0-preview1
    pipx:reuse  6.2.0           ~/clone/mise.toml  6.2.0
  LISTING
  LIST = "ls --no-global --no-header"
  INSTALLED = "tasks/setup.rb: the pre-commit hook is installed: git commit runs the quality gates, and --no-verify skips them"
  GATES_HOOK_COMMENT = "# Installed by CrossLint's tasks/setup.rb"

  # What mise was asked, and what it was told: where Bundler puts the
  # gems, which tools it may use, and which Git repository it was pointed at.
  Call = Data.define(:words, :settings)

  # Stands in for mise, which it never starts, and starts every other
  # program for real.
  class FakeMise < Setup::Shell
    attr_reader :calls

    # `old` is a mise that lacks the newer flag, `missing` has no mise,
    # and `failing` maps what mise was asked to the status it ends with.
    def initialize(old: false, missing: false, failing: {})
      super()
      @calls = []
      @old = old
      @missing = missing
      @failing = failing
    end

    def run(env, *command, chdir:)
      return super unless command.first == "mise"

      words = record(env, command)
      @missing ? nil : @failing.fetch(words, 0)
    end

    def capture(env, *command, chdir:)
      return super unless command.first == "mise"

      words = record(env, command)
      listed = !(@old && words == LIST) && !@failing.key?(words)
      [listed ? LISTING : "", listed]
    end

    private def record(env, command)
      words = command.drop(1).join(" ")
      @calls << Call.new(words, env.values_at("BUNDLE_PATH", "MISE_ENABLE_TOOLS", "GIT_DIR"))
      words
    end
  end

  def setup
    @base = Dir.mktmpdir("setup")
    @clone = File.join(@base, "clone")
    @home = File.join(@base, "home")
    @hook = File.join(@clone, ".git/hooks/pre-commit")
    FileUtils.mkdir_p([@clone, @home])
  end

  def teardown
    FileUtils.remove_entry(@base)
  end

  def test_installs_the_tools_the_gems_and_the_fixtures_packages_in_that_order
    status, out, = set_up

    assert_equal 0, status
    assert_equal ["trust -q mise.toml", LIST, "install", "exec -- ruby tasks/release_gems.rb", "exec -- bundle install --no-cache", "exec -- bundle exec rake fixtures"], words
    assert_equal ["tasks/setup.rb: installing the tools mise.toml pins", "tasks/setup.rb: installing the gems into #{gem_folders.first}", "tasks/setup.rb: installing the packages the tests lock"], out.lines(chomp: true).first(3)
    assert_equal "tasks/setup.rb: done", out.lines(chomp: true).last
  end

  def test_enables_only_the_tools_mise_toml_pins_for_every_call_after_listing_them
    set_up

    assert_equal [nil, nil], tool_settings.first(2)
    assert_equal ["ruby,node,pipx:reuse"], tool_settings.drop(2).uniq
  end

  def test_lists_the_tools_with_the_older_flag_when_mise_does_not_know_the_newer_one
    status, = set_up(shell: FakeMise.new(old: true))

    assert_equal 0, status
    assert_equal ["trust -q mise.toml", LIST, "ls --local --no-header", "install", "exec -- ruby tasks/release_gems.rb", "exec -- bundle install --no-cache", "exec -- bundle exec rake fixtures"], words
    assert_equal "ruby,node,pipx:reuse", tool_settings[3]
  end

  def test_stops_when_mise_can_list_the_tools_with_neither_flag
    status, out, err = set_up(shell: FakeMise.new(old: true, failing: { "ls --local --no-header" => 1 }))

    assert_equal 1, status
    assert_equal ["trust -q mise.toml", LIST, "ls --local --no-header"], words
    refute_includes out, "done"
    assert_empty err
  end

  def test_leaves_the_tools_a_caller_enables_as_they_are
    set_up(env: { "MISE_ENABLE_TOOLS" => "ruby,node" })

    assert_equal ["trust -q mise.toml", "install", "exec -- ruby tasks/release_gems.rb", "exec -- bundle install --no-cache", "exec -- bundle exec rake fixtures"], words
    assert_equal ["ruby,node"], tool_settings.uniq
  end

  def test_leaves_the_tools_as_they_are_when_a_caller_enables_none
    set_up(env: { "MISE_ENABLE_TOOLS" => "" })

    assert_equal [""], tool_settings.uniq
  end

  def test_puts_the_gems_in_a_folder_under_home_unless_bundle_path_is_set
    set_up

    assert_equal [File.join(@home, ".cache/crosslint/bundle")], gem_folders

    set_up(env: { "BUNDLE_PATH" => File.join(@base, "gems") })

    assert_equal [File.join(@base, "gems")], gem_folders
  end

  def test_puts_the_gems_in_the_folder_under_home_when_bundle_path_is_empty
    set_up(env: { "BUNDLE_PATH" => "" })

    assert_equal [File.join(@home, ".cache/crosslint/bundle")], gem_folders
  end

  def test_puts_the_gems_in_a_folder_under_the_users_home_when_home_is_not_set
    set_up(env: { "HOME" => nil })

    assert_equal [File.join(Dir.home, ".cache/crosslint/bundle")], gem_folders
  end

  def test_puts_the_gems_where_bin_bundle_path_does
    set_up
    sourced, = Open3.capture3({ "HOME" => @home, "BUNDLE_PATH" => nil }, bash, "-c", ". bin/bundle-path; echo $BUNDLE_PATH", chdir: ROOT)

    # Git's bash on Windows writes C:/ as /c/.
    assert_equal gem_folders, [sourced.chomp.sub(%r{\A/([a-z])/}) { "#{$1.upcase}:/" }]
  end

  def test_stops_with_the_status_of_the_command_that_failed_and_runs_nothing_after_it
    status, out, err = set_up(shell: FakeMise.new(failing: { "install" => 3 }))

    assert_equal 3, status
    assert_equal ["trust -q mise.toml", LIST, "install"], words
    refute_includes out, "done"
    assert_empty err
  end

  def test_stops_and_says_where_to_install_mise_when_there_is_none
    status, out, err = set_up(shell: FakeMise.new(missing: true))

    assert_equal [1, "tasks/setup.rb: installing the tools mise.toml pins\n"], [status, out]
    assert_equal "tasks/setup.rb: mise isn't installed. Install it from https://mise.jdx.dev/installing-mise.html, and run mise x -- ruby tasks/setup.rb again.\n", err
    assert_equal ["trust -q mise.toml"], words
  end

  def test_installs_a_hook_that_runs_the_gates
    clone
    set_up

    assert_equal 0o755, File.stat(@hook).mode & 0o777 unless Gem.win_platform?
    assert_includes File.binread(@hook), GATES_HOOK_COMMENT
    assert_includes File.binread(@hook), "exec bash \"$script\"\n"
  end

  def test_leaves_a_pre_commit_hook_it_did_not_write_as_it_is_and_says_so
    clone
    FileUtils.mkdir_p(File.dirname(@hook))
    File.binwrite(@hook, "#!/bin/sh\necho theirs\n")

    status, out, = set_up

    assert_equal 0, status
    assert_includes out, "tasks/setup.rb: left .git/hooks/pre-commit as it is, since tasks/setup.rb didn't write it. To run the quality gates before each commit, make it run bin/pre-commit."
    assert_equal "#!/bin/sh\necho theirs\n", File.binread(@hook)
  end

  def test_runs_again_with_nothing_to_change
    clone
    set_up
    written = File.binread(@hook)

    status, out, = set_up

    assert_equal 0, status
    assert_equal written, File.binread(@hook)
    assert_includes out, INSTALLED
  end

  def test_writes_a_hook_of_its_own_again_when_it_differs
    clone
    set_up
    written = File.binread(@hook)
    File.binwrite(@hook, written.sub("runs the quality gates", "runs something else"))

    set_up

    assert_equal written, File.binread(@hook)
  end

  def test_writes_a_hook_that_bin_setup_wrote_again
    clone
    set_up
    written = File.binread(@hook)
    File.binwrite(@hook, written.sub("tasks/setup.rb", "bin/setup"))

    _, out, = set_up

    assert_equal written, File.binread(@hook)
    assert_includes out, "tasks/setup.rb: installed the pre-commit hook"
  end

  def test_installs_no_hook_on_a_ci_runner
    clone
    status, out, = set_up(env: { "CI" => "true" })

    assert_equal 0, status
    assert_includes out, "tasks/setup.rb: CI is set, so no pre-commit hook"
    refute_path_exists @hook
  end

  def test_installs_a_hook_when_ci_is_empty
    clone
    set_up(env: { "CI" => "" })

    assert_path_exists @hook
  end

  def test_installs_no_hook_when_git_reads_its_hooks_from_a_folder_elsewhere
    clone
    git("config", "core.hooksPath", "../shared-hooks")

    status, out, = set_up

    assert_equal 0, status
    assert_includes out, "tasks/setup.rb: core.hooksPath is ../shared-hooks, so Git reads hooks from there and not from this clone, and no pre-commit hook is installed. " \
      "To run the quality gates before each commit, make a pre-commit hook in that folder run bin/pre-commit."
    refute_path_exists @hook
  end

  def test_installs_no_hook_outside_a_git_clone
    status, out, = set_up(env: { "GIT_CEILING_DIRECTORIES" => @base, "CI" => nil })

    assert_equal 0, status
    assert_includes out, "tasks/setup.rb: this isn't a Git clone, so no pre-commit hook"
  end

  def test_installs_the_hook_in_the_hooks_folder_every_worktree_of_the_clone_shares
    clone
    git("commit", "--allow-empty", "-q", "-m", "one")
    worktree = File.join(@base, "worktree")
    git("worktree", "add", "-q", worktree)

    Setup.new(root: worktree, env: { "HOME" => @home }, shell: FakeMise.new, out: StringIO.new, err: StringIO.new).call

    assert_path_exists @hook
    refute_path_exists File.join(worktree, ".git/hooks/pre-commit")
  end

  def test_the_shell_gives_the_status_a_program_ends_with
    assert_equal 0, shell.run({}, RbConfig.ruby, "-e", "exit 0", chdir: @base)
    assert_equal 3, shell.run({}, RbConfig.ruby, "-e", "exit 3", chdir: @base)
  end

  def test_the_shell_gives_nil_for_a_program_that_does_not_exist
    assert_nil shell.run({}, File.join(@base, "none"), chdir: @base)
  end

  def test_the_shell_starts_a_program_in_the_folder_with_the_environment_it_is_given
    out, ran = shell.capture({ "SETUP_TEST" => "set" }, RbConfig.ruby, "-e", "print ENV.fetch('SETUP_TEST'), ' ', Dir.pwd", chdir: @base)
    set, folder = out.split(" ", 2)

    assert ran
    assert_equal ["set", File.realpath(@base)], [set, File.realpath(folder)]
  end

  def test_the_shell_says_a_program_that_failed_or_does_not_exist_did_not_succeed
    assert_equal ["", false], shell.capture({}, RbConfig.ruby, "-e", "exit 1", chdir: @base)
    assert_equal ["", false], shell.capture({}, File.join(@base, "none"), chdir: @base)
  end

  def test_runs_as_a_script_in_the_folder_it_is_in_and_flushes_what_it_says_before_it_stops
    FileUtils.mkdir_p(File.join(@clone, "tasks"))
    FileUtils.cp(File.join(ROOT, "tasks/setup.rb"), File.join(@clone, "tasks/setup.rb"))
    without_mise = ENV.fetch("PATH").split(File::PATH_SEPARATOR).reject { |folder| Dir.glob("mise{,.exe,.cmd,.bat}", base: folder).any? }

    out, err, status = Open3.capture3({ "PATH" => without_mise.join(File::PATH_SEPARATOR), "HOME" => @home }, RbConfig.ruby, "tasks/setup.rb", chdir: @clone)

    assert_equal 1, status.exitstatus
    assert_equal "tasks/setup.rb: installing the tools mise.toml pins\n", out
    assert_includes err, "tasks/setup.rb: mise isn't installed."
  end

  # Runs the script's setup in the clone, and gives its exit status, what
  # it said, and what it said as a complaint. A test of the hook makes the
  # clone a Git repository first; any other test runs as on a CI runner,
  # where the script asks Git nothing, unless it sets CI itself.
  private def set_up(env: {}, shell: FakeMise.new)
    @shell = shell
    out = StringIO.new
    err = StringIO.new
    ci = { "CI" => ("true" unless File.directory?(File.join(@clone, ".git"))) }
    status = Setup.new(root: @clone, env: { "HOME" => @home }.merge(ci, env).compact, shell:, out:, err:).call
    [status, out.string, err.string]
  end

  # Makes the folder the script runs in a Git repository, for a test of
  # the hook.
  private def clone = git("init", "-q")

  private def shell = Setup::Shell.new

  private def words = @shell.calls.map(&:words)

  private def tool_settings = @shell.calls.map { |call| call.settings[1] }

  private def gem_folders = @shell.calls.map { |call| call.settings[0] }.uniq

  private def git(*)
    _, error, status = Open3.capture3("git", *, chdir: @clone)
    raise error unless status.success?
  end

  private def bash
    ENV.fetch("PATH").split(File::PATH_SEPARATOR).flat_map { |folder| [File.join(folder, "bash"), File.join(folder, "bash.exe")] }.find { |path| File.file?(path) }
  end
end
