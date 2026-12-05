# frozen_string_literal: true

require "open3"

require_relative "../core"
require_relative "shared_library"
require_relative "process_tree"

module CrossLint
  module Adapters
    class JobObject
      extend ProcessTree

      # JOBOBJECT_EXTENDED_LIMIT_INFORMATION's size on x64, and where its
      # LimitFlags are.
      LIMITS_SIZE = 144
      LIMIT_FLAGS = 16

      # Ends the job's processes when its last handle closes, as when
      # CrossLint itself ends.
      KILL_ON_JOB_CLOSE = 0x2000

      EXTENDED_LIMIT_INFORMATION = 9

      # PROCESS_SET_QUOTA and PROCESS_TERMINATE, which
      # AssignProcessToJobObject needs of the process's handle, and
      # SYNCHRONIZE, which WaitForSingleObject needs to tell whether the
      # process has exited, and PROCESS_QUERY_LIMITED_INFORMATION, which
      # GetProcessTimes needs.
      ASSIGN = 0x0101 | 0x00100000 | 0x1000

      # How many milliseconds a process that Windows refuses to put in a
      # job has to signal that it has exited. A process on its way out is
      # refused before it signals, and signals within moments.
      EXIT_WAIT = 1000

      # Seconds from 1601, which a FILETIME counts from, to 1970.
      EPOCH = 11_644_473_600

      # FILETIME counts 100-nanosecond ticks.
      TICKS = 10_000_000

      # When popen3 or spawn started each child that no job holds yet, by pid. A
      # pid is free once its process has exited and been reaped, and
      # another process can take it before the job holds it.
      SPAWNED = {}

      # What OpenProcess answers for a pid no process has, as a process that
      # has exited and been reaped.
      INVALID_PARAMETER = 87

      def initialize(pid, spawned: SPAWNED.delete(pid), kernel32: SharedLibrary.new("kernel32", :win32_last_error))
        @kernel32 = kernel32
        @job = checked("CreateJobObjectW", %i[pointer pointer], :pointer, nil, nil)
        begin
          limits = "\0" * LIMITS_SIZE
          limits[LIMIT_FLAGS, 4] = [KILL_ON_JOB_CLOSE].pack("L")
          checked("SetInformationJobObject", %i[pointer int pointer int], :int, @job, EXTENDED_LIMIT_INFORMATION, limits, LIMITS_SIZE)
          hold(pid, spawned)
        rescue Core::PluginError
          kill
          raise
        end
      end

      def self.popen3(command, root, environment)
        env = environment #: untyped
        Open3.popen3(env, *command, chdir: root).tap do |input, _, _, wait|
          # Binary, or Windows' Ruby turns each "\n" written to the helper
          # into "\r\n".
          input.binmode
          # After the spawn, not before: Windows rounds a creation time
          # down to its clock's tick, so a time before the spawn could
          # fall after the child's.
          SPAWNED[wait.pid] = Time.now
        end
      end

      def self.spawn(command, environment, log)
        # RBS's signature for spawn has no [:child, :out].
        redirects = { in: File::NULL, out: [log, "w"], err: %i[child out] } #: untyped
        # After the spawn, as for popen3.
        Kernel.spawn(environment, *command, **redirects).tap { |pid| SPAWNED[pid] = Time.now }
      end

      def self.close_input(input)
        input.close
      rescue Errno::EPIPE, Errno::EINVAL
        # Closing a pipe flushes it, and a helper that has exited makes the
        # flush raise EPIPE, which ends nothing.
      end

      def kill
        job = @job
        return unless job

        @job = nil
        call("TerminateJobObject", %i[pointer int], :int, job, 1)
        call("CloseHandle", %i[pointer], :int, job)
      end

      private def hold(pid, spawned)
        process = call("OpenProcess", %i[int int int], :pointer, ASSIGN, 0, pid)
        if process.to_i.zero?
          # A process that has exited has nothing to hold, and its output
          # and status are read as for any process that has finished.
          return if pid.positive? && @kernel32.last_error == INVALID_PARAMETER

          raise failed("OpenProcess")
        end
        begin
          # A process created after `spawned` took the pid of a child that
          # has exited and been reaped: it is no child's, and the child has
          # nothing to hold.
          return if spawned && created(process) > spawned

          checked("AssignProcessToJobObject", %i[pointer pointer], :int, @job, process)
        rescue Core::PluginError
          # Windows refuses to put a process that has exited, but has not
          # been reaped, in a job, with error 5, access denied.
          raise unless exited?(process)
        ensure
          call("CloseHandle", %i[pointer], :int, process)
        end
      end

      private def created(process)
        # Windows writes the process's creation, exit, kernel, and user
        # times, in that order.
        creation = filetime
        checked("GetProcessTimes", %i[pointer] * 5, :int, process, creation, filetime, filetime, filetime)
        Time.at(Rational(creation.unpack1("Q"), TICKS) - EPOCH)
      end

      private def filetime = "\0" * 8

      private def checked(name, arguments, result, *values)
        value = call(name, arguments, result, *values)
        raise failed(name) if value.to_i.zero?

        value
      end

      private def exited?(process)
        # WaitForSingleObject answers WAIT_OBJECT_0, which is 0, once the process has exited.
        call("WaitForSingleObject", %i[pointer int], :int, process, EXIT_WAIT).to_i.zero?
      end

      private def failed(name) = Core::PluginError.new("couldn't be put in a job object: #{name} failed with Windows error #{@kernel32.last_error}")

      private def call(...) = @kernel32.call(...)
    end
  end
end
