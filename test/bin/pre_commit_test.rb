# frozen_string_literal: true

require "test_helper"
require_relative "../../tasks/setup"

# bin/pre-commit, and the pre-commit hook that tasks/setup.rb installs, in
# a clone that these tests make, with a mise that records how it was called
# and stands in for the gates.
class PreCommitTest < Minitest::Test
  BIN = File.expand_path("../../bin", __dir__)
  SCRIPTS = %w[pre-commit bundle-path].freeze
  GATES = "mise exec -- bundle exec rake check:pre_commit"

  def setup
    @base = Dir.mktmpdir("pre-commit")
    @clone = File.join(@base, "clone")
    @tools = File.join(@base, "tools")
    @home = File.join(@base, "home")
    @log = File.join(@base, "log")
    FileUtils.mkdir_p([File.join(@clone, "bin"), @tools, @home])
    SCRIPTS.each { |script| FileUtils.cp(File.join(BIN, script), File.join(@clone, "bin", script)) }
    File.binwrite(File.join(@tools, "mise"), <<~MISE)
      #!/usr/bin/env bash
      echo "mise $* [BUNDLE_PATH=${BUNDLE_PATH-unset}] [GIT_DIR=${GIT_DIR-unset}]" >> "$FAKE_LOG"
      exit "${FAKE_GATES_STATUS:-0}"
    MISE
    File.chmod(0o755, File.join(@tools, "mise"))
    git("init", "-q")
    # After a commit, git detaches a background `git maintenance run --auto`
    # that takes and removes .git/objects/maintenance.lock, and that can run
    # while teardown deletes the clone.
    git("config", "maintenance.auto", "false")
  end

  def teardown
    FileUtils.remove_entry(@base)
  end

  def test_runs_the_gates_before_each_commit_and_no_verify_skips_them
    install_hook

    assert_equal 0, commit("one").exitstatus
    assert_equal [GATES], words

    File.truncate(@log, 0)

    assert_equal 0, commit("two", "--no-verify").exitstatus
    assert_empty words
  end

  def test_starts_no_background_maintenance_after_a_commit
    trace = File.join(@base, "trace")
    commit("one", "GIT_TRACE2_EVENT" => trace)

    refute_includes File.readlines(trace).grep(/"child_start"/).join, "maintenance"
  end

  def test_refuses_a_commit_when_the_gates_fail
    install_hook

    assert_equal 1, commit("one", "FAKE_GATES_STATUS" => "1").exitstatus
    refute git("rev-parse", "--verify", "-q", "HEAD").last.success?
  end

  def test_runs_the_gates_with_the_same_gem_folder_and_none_of_gits_repository_variables
    _, _, status = Open3.capture3(env("GIT_DIR" => File.join(@clone, ".git")), "bash", File.join(@clone, "bin/pre-commit"), chdir: @clone)

    assert_predicate status, :success?
    assert_equal [GATES], words
    assert_equal [File.join(@home, ".cache/crosslint/bundle")], gem_folders
    assert_includes calls.first, "[GIT_DIR=unset]"
  end

  private def install_hook
    Setup::Hook.new(root: @clone, env: {}, shell: Setup::Shell.new).install
  end

  private def env(extra = {})
    {
      "HOME" => @home,
      "PATH" => [@tools, ENV.fetch("PATH")].join(File::PATH_SEPARATOR),
      "FAKE_LOG" => @log,
      "BUNDLE_PATH" => nil,
      "GIT_DIR" => nil,
      "GIT_INDEX_FILE" => nil,
      "GIT_WORK_TREE" => nil,
    }.merge(extra)
  end

  private def calls
    File.exist?(@log) ? File.readlines(@log, chomp: true) : []
  end

  # What the calls to mise were, without the settings each one logged.
  private def words
    calls.map { |call| call.sub(/ \[BUNDLE_PATH.*/, "") }
  end

  private def gem_folders
    # Git's bash on Windows writes C:/ as /c/.
    calls.map { |call| call[/\[BUNDLE_PATH=([^\]]*)\]/, 1].sub(%r{\A/([a-z])/}) { "#{$1.upcase}:/" } }.uniq
  end

  private def git(*, extra: {})
    out, err, status = Open3.capture3(env(extra), "git", *, chdir: @clone)
    [out, err, status]
  end

  private def commit(message, *options, **extra)
    git("commit", "--allow-empty", "-q", "-m", message, *options, extra: extra.transform_keys(&:to_s)).last
  end
end
