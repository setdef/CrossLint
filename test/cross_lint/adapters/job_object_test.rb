# frozen_string_literal: true

require "test_helper"

module CrossLint
  # A helper's process tree on Windows, run on every system against Windows
  # as it is kept in memory. ProcessTreeTest runs it against Windows itself,
  # on Windows.
  class JobObjectTest < Minitest::Test
    JobObject = Adapters::JobObject

    # The functions of kernel32.dll that a job object calls, as Microsoft
    # declares them, held in memory: the processes it has, by pid, each with
    # when it was created and whether it has exited, and the calls it
    # refuses, with error 5, access denied.
    class MemoryKernel32
      # Each function's arguments and result, as pointers and ints.
      SIGNATURES = {
        "CreateJobObjectW" => [%i[pointer pointer], :pointer],
        "SetInformationJobObject" => [%i[pointer int pointer int], :int],
        "OpenProcess" => [%i[int int int], :pointer],
        "GetProcessTimes" => [%i[pointer pointer pointer pointer pointer], :int],
        "AssignProcessToJobObject" => [%i[pointer pointer], :int],
        "WaitForSingleObject" => [%i[pointer int], :int],
        "TerminateJobObject" => [%i[pointer int], :int],
        "CloseHandle" => [%i[pointer], :int],
      }.freeze

      FUNCTIONS = {
        "CreateJobObjectW" => :create_job,
        "SetInformationJobObject" => :set_information,
        "OpenProcess" => :open_process,
        "GetProcessTimes" => :process_times,
        "AssignProcessToJobObject" => :assign,
        "WaitForSingleObject" => :wait,
        "TerminateJobObject" => :terminate,
        "CloseHandle" => :close,
      }.freeze

      # What a FILETIME counts from.
      FILETIME_START = Time.utc(1601)

      WAIT_TIMEOUT = 0x102

      ACCESS_DENIED = 5

      INVALID_PARAMETER = 87

      # Each call's name, the information each job was given, the pids each
      # job holds, the jobs ended, the handles closed, and the milliseconds
      # each wait waited.
      attr_reader :calls, :information, :held, :ended, :closed, :waits, :last_error

      # `processes` has, by pid, when each was created and whether it has
      # exited.
      def initialize(processes = {}, refusing: [])
        @processes = processes
        @refusing = refusing
        @handles = {}
        @calls = []
        @information = []
        @held = []
        @ended = []
        @closed = []
        @waits = []
        @last_error = 0
      end

      def call(name, arguments, result, *values)
        raise ArgumentError, "#{name} takes #{SIGNATURES.fetch(name)}" unless [arguments, result] == SIGNATURES.fetch(name)

        @calls << name
        @refusing.include?(name) ? fail_with(ACCESS_DENIED) : __send__(FUNCTIONS.fetch(name), *values)
      end

      private def handle(what) = (@handles.size + 100).tap { |handle| @handles[handle] = what }

      private def fail_with(error)
        @last_error = error
        0
      end

      private def create_job(_attributes, _name) = handle(:job)

      private def set_information(_job, kind, information, size)
        @information << [kind, information.dup, size]
        1
      end

      private def open_process(_access, _inherit, pid) = @processes.key?(pid) ? handle(pid) : fail_with(INVALID_PARAMETER)

      private def process_times(process, creation, *)
        created, = @processes.fetch(@handles.fetch(process))
        creation.replace([((created.to_r - FILETIME_START.to_r) * 10_000_000).floor].pack("Q"))
        1
      end

      private def assign(_job, process)
        pid = @handles.fetch(process)
        return fail_with(ACCESS_DENIED) if exited?(pid)

        @held << pid
        1
      end

      private def wait(process, milliseconds)
        @waits << milliseconds
        exited?(@handles.fetch(process)) ? 0 : WAIT_TIMEOUT
      end

      private def terminate(job, _code)
        @ended << job
        1
      end

      private def close(handle)
        @closed << @handles.fetch(handle)
        1
      end

      private def exited?(pid) = @processes.fetch(pid).last
    end

    PID = 4242

    STARTED = Time.at(1_800_000_000)

    def test_holds_the_process_in_a_job_that_ends_it_when_the_job_closes
      kernel32 = running
      JobObject.new(PID, kernel32:)
      kernel32.information => [[kind, information, size]]

      assert_equal [9, 144, 144, 0x2000], [kind, size, information.bytesize, information.unpack1("L", offset: 16)]
      assert_equal [[PID], [PID]], [kernel32.held, kernel32.closed]
    end

    def test_ends_its_processes_once
      kernel32 = running
      job = JobObject.new(PID, kernel32:)
      job.kill
      job.kill

      assert_equal [1, [PID, :job]], [kernel32.ended.size, kernel32.closed]
    end

    def test_stops_at_a_process_it_cant_hold
      error = assert_raises(Core::PluginError) { JobObject.new(0, kernel32: running) }

      assert_equal "couldn't be put in a job object: OpenProcess failed with Windows error 87", error.message
    end

    # Windows answers error 87, invalid parameter, to the pid of a process
    # that has exited and been reaped.
    def test_has_nothing_to_hold_of_a_process_that_has_exited_and_been_reaped
      kernel32 = MemoryKernel32.new
      JobObject.new(PID, kernel32:).kill

      assert_equal [[], 1], [kernel32.held, kernel32.ended.size]
    end

    # Windows opens a process that has exited and not been reaped, and
    # refuses to put it in a job with error 5.
    def test_has_nothing_to_hold_of_a_process_that_has_exited_and_has_not_been_reaped
      kernel32 = MemoryKernel32.new({ PID => [STARTED, true] })
      JobObject.new(PID, kernel32:)

      assert_equal [[], [PID]], [kernel32.held, kernel32.closed]
    end

    # A reaped child's pid is free, and another process can take it. The job
    # then has to leave that process alone: it was created after the child
    # was started.
    def test_leaves_a_process_alone_that_was_created_after_the_child_was_started
      kernel32 = running
      JobObject.new(PID, spawned: STARTED - 60, kernel32:)

      assert_equal [[], [PID]], [kernel32.held, kernel32.closed]
    end

    # What popen3 records is the time of the spawn, which the child was
    # created at or before.
    def test_holds_a_process_that_was_created_by_the_time_of_the_spawn
      kernel32 = running
      JobObject.new(PID, spawned: STARTED, kernel32:)

      assert_equal [PID], kernel32.held
    end

    # Windows refuses a process that is exiting, with error 5, a moment
    # before it signals that it has exited, so one wait of no time at all
    # takes it for a running process.
    def test_waits_for_a_process_windows_refuses_to_signal_that_it_has_exited
      kernel32 = running(refusing: ["AssignProcessToJobObject"])
      error = assert_raises(Core::PluginError) { JobObject.new(PID, kernel32:) }

      assert_equal "couldn't be put in a job object: AssignProcessToJobObject failed with Windows error 5", error.message
      assert_equal [JobObject::EXIT_WAIT], kernel32.waits
      assert_operator JobObject::EXIT_WAIT, :>, 0
    end

    def test_stops_at_each_call_windows_refuses_and_closes_what_it_made
      made = {
        "CreateJobObjectW" => [],
        "SetInformationJobObject" => [:job],
        "OpenProcess" => [:job],
        "GetProcessTimes" => [PID, :job],
        "AssignProcessToJobObject" => [PID, :job],
      }
      made.each do |refused, closed|
        kernel32 = running(refusing: [refused])
        error = assert_raises(Core::PluginError, refused) { JobObject.new(PID, spawned: STARTED, kernel32:) }

        assert_equal "couldn't be put in a job object: #{refused} failed with Windows error 5", error.message
        assert_equal [closed, closed.include?(:job) ? 1 : 0], [kernel32.closed, kernel32.ended.size], refused
      end
    end

    # Binary, so that a "\n" reaches the child as it was written on Windows
    # too.
    def test_starts_a_child_with_binary_input_and_holds_it_as_one_started_then
      started = Time.now
      input, output, error, wait = JobObject.popen3([RbConfig.ruby, "--disable=rubyopt", "-e", "$stdout.binmode.write($stdin.binmode.read)"], Dir.pwd, {})
      spawned = JobObject::SPAWNED.fetch(wait.pid)
      kernel32 = MemoryKernel32.new({ wait.pid => [spawned, false] })
      JobObject.new(wait.pid, kernel32:)
      input.write("a\nb")
      JobObject.close_input(input)

      assert_equal ["a\nb", [wait.pid], false], [output.read, kernel32.held, JobObject::SPAWNED.key?(wait.pid)]
      assert_operator spawned, :>=, started
    ensure
      [input, output, error].each { |pipe| pipe&.close }
      wait&.join
    end

    def test_spawns_a_child_that_writes_its_output_and_errors_in_order_to_a_file_and_holds_it_as_one_started_then
      started = Time.now
      log = File.join(Dir.mktmpdir("crosslint"), "log")
      script = "$stdout.binmode; $stderr.binmode; print ENV.fetch('KEPT'), $stdin.read.size; $stdout.flush; warn ' err'"
      pid = JobObject.spawn([RbConfig.ruby, "--disable=rubyopt", "-e", script], { "KEPT" => "yes" }, log)
      spawned = JobObject::SPAWNED.fetch(pid)
      kernel32 = MemoryKernel32.new({ pid => [spawned, false] })
      JobObject.new(pid, kernel32:)
      Process.wait(pid)

      assert_equal ["yes0 err\n", [pid], false], [File.binread(log), kernel32.held, JobObject::SPAWNED.key?(pid)]
      assert_operator spawned, :>=, started
    ensure
      FileUtils.rm_rf(File.dirname(log)) if log
    end

    # Closing a pipe writes what it holds, and a child that has exited makes
    # that write fail.
    def test_closes_the_input_of_a_child_that_has_exited
      reader, writer = IO.pipe
      writer.sync = false
      writer.write("unread")
      reader.close
      JobObject.close_input(writer)

      assert_predicate writer, :closed?
    end

    # A kernel32 that has the one process PID, running since STARTED.
    private def running(refusing: []) = MemoryKernel32.new({ PID => [STARTED, false] }, refusing:)
  end
end
