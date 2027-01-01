# frozen_string_literal: true

require "test_helper"

module CrossLint
  # The process tree a helper runs in on this system, with the system's own
  # processes: a job object on Windows, and a process group on macOS and
  # Linux. ProcessHelpersTest runs helpers in it; these are the cases no
  # helper reaches.
  class ProcessTreeTest < Minitest::Test
    TREE = Adapters::ProcessHelpers::TREE

    # What each tree says of a process it can't hold.
    UNHOLDABLE = {
      Adapters::JobObject => /\Acouldn't be put in a job object: OpenProcess failed with Windows error \d+\z/,
      Adapters::ProcessGroup => /\Awasn't put in a process group of its own\z/,
    }.fetch(TREE)

    # What spawn needs to start a process the tree can hold, as popen3 does.
    HOLDABLE = { Adapters::JobObject => {}, Adapters::ProcessGroup => { pgroup: true } }.fetch(TREE)

    # The longest a test waits for an event, in seconds. A test that waits
    # for one fails when it hasn't come by then, and nothing else decides how
    # long a test takes.
    EVENT_LIMIT = 30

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

      refute_nil wait.join(EVENT_LIMIT)
    end

    def test_holds_and_ends_a_process_that_spawn_started
      pid = TREE.spawn(["sh", sleeper], {}, File.join(@base, "log"))
      TREE.new(pid).kill

      refute_nil Timeout.timeout(EVENT_LIMIT) { Process.wait2(pid) }
    end

    def test_holds_a_process_and_ends_it_with_the_tree
      _, _, _, wait = TREE.popen3(["sh", sleeper], @base, {})
      TREE.hold(wait).kill

      refute_nil wait.join(EVENT_LIMIT)
    end

    def test_ends_and_waits_for_a_process_it_cant_hold_and_says_why
      _, _, _, wait = TREE.popen3(["sh", sleeper], @base, {})
      error = assert_raises(Core::PluginError) { unholding.hold(wait) }

      assert_equal ["couldn't be put in a tree", false], [error.message, wait.alive?]
    end

    def test_says_why_it_cant_hold_a_process_that_has_exited_already
      _, _, _, wait = TREE.popen3(["sh", "-c", "exit 0"], @base, {})
      wait.join
      error = assert_raises(Core::PluginError) { unholding.hold(wait) }

      assert_equal "couldn't be put in a tree", error.message
    end

    # Windows rounds a process's creation time down to its clock's tick, so
    # a child that popen3 started is held however soon it is asked about.
    def test_holds_a_process_popen3_started_a_moment_before
      _, _, _, wait = TREE.popen3(["sh", starter], @base, {})
      wait_for_file(File.join(@base, "started"))
      TREE.new(wait.pid).kill

      refute_nil wait.join(EVENT_LIMIT)
    end

    # No process has pid 0 on Windows, and on macOS and Linux it names the
    # process that asks, which is in the group the tests run in.
    def test_stops_at_a_process_it_cant_hold
      error = assert_raises(Core::PluginError) { TREE.new(0) }

      assert_match UNHOLDABLE, error.message
    end

    def test_has_nothing_to_hold_of_a_process_that_has_exited_and_been_reaped
      _, _, _, wait = TREE.popen3(["sh", "-c", "exit 0"], @base, {})
      wait.join
      TREE.new(wait.pid).kill

      assert_equal 0, wait.value.exitstatus
    end

    # Ruby keeps the handle of a process until it is reaped, so Windows
    # opens one that has exited, and refuses to put it in a job with error 5.
    def test_has_nothing_to_hold_of_a_process_that_has_exited_and_has_not_been_reaped
      output, input = IO.pipe
      pid = Process.spawn("sh", "-c", "exit 0", out: input, **HOLDABLE)
      input.close
      # The pipe reaches its end when the process closes its output as it
      # exits, which is when it has nothing left to run.
      Timeout.timeout(EVENT_LIMIT) { output.read }
      assert_silent { TREE.new(pid).kill }
    ensure
      Process.wait(pid) if pid
      output&.close
      input&.close
    end

    # Outlasts EVENT_LIMIT, so that a process nobody ended is still running
    # when a test gives up waiting for it.
    private def sleeper = write(@base, "sleeps.sh", "sleep 60\n")

    # Writes `started` in the folder popen3 runs it in, once it is running.
    private def starter = write(@base, "starts.sh", "echo > started\nsleep 60\n")

    # Returns once `file` exists, and fails after EVENT_LIMIT seconds.
    private def wait_for_file(file)
      deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + EVENT_LIMIT
      sleep 0.01 until File.exist?(file) || Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

      assert_path_exists file
    end

    # This system's tree, which can hold no process.
    private def unholding
      Class.new(TREE) do
        define_method(:initialize) { |_pid| raise Core::PluginError, "couldn't be put in a tree" }
      end
    end
  end
end
