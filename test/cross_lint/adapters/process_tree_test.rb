# frozen_string_literal: true

require "test_helper"

# The process tree a helper runs in on this system, with the system's own
# processes: a job object on Windows, and a process group on macOS and
# Linux. ProcessHelpersTest runs helpers in it; these are the cases no
# helper reaches.
class ProcessTreeTest < Minitest::Test
  cover "CrossLint::Adapters::JobObject*"
  cover "CrossLint::Adapters::ProcessGroup*"

  Adapters = CrossLint::Adapters

  TREE = Adapters::ProcessHelpers::TREE

  # What each tree says of a process it can't hold.
  UNHOLDABLE = {
    Adapters::JobObject => /\Acouldn't be put in a job object: OpenProcess failed with Windows error \d+\z/,
    Adapters::ProcessGroup => /\Awasn't put in a process group of its own\z/,
  }.fetch(TREE)

  # What spawn needs to start a process the tree can hold, as popen3 does.
  HOLDABLE = { Adapters::JobObject => {}, Adapters::ProcessGroup => { pgroup: true } }.fetch(TREE)

  def setup
    @base = Dir.mktmpdir("crosslint")
  end

  def teardown
    FileUtils.rm_rf(@base)
  end

  def test_ends_its_processes_once
    _, _, _, wait = TREE.popen3(["sh", sleeper], @base, {})
    tree = TREE.new(wait.pid)
    tree.kill
    tree.kill

    refute_nil wait.join(5)
  end

  # Windows rounds a process's creation time down to its clock's tick, so
  # a child that popen3 started is held however soon it is asked about.
  def test_holds_a_process_popen3_started_a_moment_before
    _, _, _, wait = TREE.popen3(["sh", sleeper], @base, {})
    sleep 0.3
    TREE.new(wait.pid).kill

    refute_nil wait.join(5)
  end

  # No process has pid 0 on Windows, and on macOS and Linux it names the
  # process that asks, which is in the group the tests run in.
  def test_stops_at_a_process_it_cant_hold
    error = assert_raises(CrossLint::Core::PluginError) { TREE.new(0) }

    assert_match UNHOLDABLE, error.message
  end

  def test_has_nothing_to_hold_of_a_process_that_has_exited_and_been_reaped
    _, _, _, wait = TREE.popen3(["sh", "-c", "exit 0"], @base, {})
    wait.join
    sleep 0.3
    TREE.new(wait.pid).kill

    assert_equal 0, wait.value.exitstatus
  end

  # Ruby keeps the handle of a process until it is reaped, so Windows
  # opens one that has exited, and refuses to put it in a job with error 5.
  def test_has_nothing_to_hold_of_a_process_that_has_exited_and_has_not_been_reaped
    pid = Process.spawn("sh", "-c", "exit 0", **HOLDABLE)
    sleep 1
    TREE.new(pid).kill
  ensure
    Process.wait(pid) if pid
  end

  private

  def sleeper = write(@base, "sleeps.sh", "sleep 30\n")
end
