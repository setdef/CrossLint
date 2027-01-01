# frozen_string_literal: true

require "test_helper"

module CrossLint
  # A helper's process tree on macOS and Linux, run on every system against
  # process groups as they are kept in memory. ProcessTreeTest runs it
  # against the system's own, on macOS and Linux.
  class ProcessGroupTest < Minitest::Test
    ProcessGroup = Adapters::ProcessGroup

    # The calls of macOS and Linux that a process group makes: the group of
    # each process, by pid, the groups that were sent KILL, and the error
    # that sending it raises, if any. It starts a process, as popen3 does,
    # in the group of the caller.
    class MemoryPosix
      attr_reader :started, :killed

      # `groups` has the group of each process, by pid.
      def initialize(groups = {}, killing: nil)
        @groups = groups
        @killing = killing
        @started = []
        @killed = []
      end

      def popen3(command, root, environment)
        @started << [command, root, environment]
        Open3.popen3(*command, chdir: root)
      end

      def spawn(command, environment, log)
        @started << [command, environment, log]
        Process.spawn(*command, out: [log, "w"])
      end

      def group_of(pid) = @groups.fetch(pid) { raise Errno::ESRCH }

      def kill_group(pid)
        @killed << pid
        raise @killing if @killing
      end
    end

    PID = 4242

    def test_starts_a_process_through_the_system
      posix = MemoryPosix.new
      environment = { "KEPT" => "yes" }
      input, output, error, wait = ProcessGroup.popen3([RbConfig.ruby, "--disable=rubyopt", "-e", "0"], Dir.pwd, environment, posix:)

      assert_equal [[[RbConfig.ruby, "--disable=rubyopt", "-e", "0"], Dir.pwd, environment]], posix.started
      assert_equal 0, wait.value.exitstatus
    ensure
      [input, output, error].each { |pipe| pipe&.close }
    end

    def test_spawns_a_process_through_the_system
      posix = MemoryPosix.new
      log = File.join(Dir.mktmpdir("crosslint"), "log")
      environment = { "KEPT" => "yes" }
      command = [RbConfig.ruby, "--disable=rubyopt", "-e", "0"]
      Process.wait(ProcessGroup.spawn(command, environment, log, posix:))

      assert_equal [[command, environment, log]], posix.started
    ensure
      FileUtils.rm_rf(File.dirname(log)) if log
    end

    def test_closes_the_input_of_a_helper
      reader, writer = IO.pipe
      ProcessGroup.close_input(writer)

      assert_predicate writer, :closed?
    ensure
      reader&.close
    end

    def test_ends_the_group_of_a_process_that_leads_it
      posix = MemoryPosix.new({ PID => PID })
      ProcessGroup.new(PID, posix:).kill

      assert_equal [PID], posix.killed
    end

    def test_stops_at_a_process_that_is_in_another_group
      error = assert_raises(Core::PluginError) { ProcessGroup.new(PID, posix: MemoryPosix.new({ PID => 1 })) }

      assert_equal "wasn't put in a process group of its own", error.message
    end

    def test_has_nothing_to_hold_of_a_process_that_has_exited
      posix = MemoryPosix.new
      ProcessGroup.new(PID, posix:)

      assert_empty posix.killed
    end

    def test_ends_nothing_when_no_process_is_left_in_the_group_or_one_isnt_its_to_end
      [Errno::ESRCH, Errno::EPERM].each do |error|
        posix = MemoryPosix.new({ PID => PID }, killing: error)

        assert_nil ProcessGroup.new(PID, posix:).kill, error.name
        assert_equal [PID], posix.killed
      end
    end
  end
end
