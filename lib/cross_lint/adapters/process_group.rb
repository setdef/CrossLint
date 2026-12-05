# frozen_string_literal: true

require_relative "../core"
require_relative "posix"
require_relative "process_tree"

module CrossLint
  module Adapters
    class ProcessGroup
      extend ProcessTree

      def self.popen3(command, root, environment, posix: Posix.new) = posix.popen3(command, root, environment)

      def self.spawn(command, environment, log, posix: Posix.new) = posix.spawn(command, environment, log)

      def self.close_input(input) = input.close

      def initialize(pid, posix: Posix.new)
        @pid = pid
        @posix = posix
        # Ruby starts the process in its group before popen3 returns.
        raise Core::PluginError, "wasn't put in a process group of its own" unless posix.group_of(pid) == pid
      rescue Errno::ESRCH
        # The process has exited, and left nothing to end.
      end

      def kill
        @posix.kill_group(@pid)
      rescue Errno::ESRCH, Errno::EPERM
        # The group outlives its first process while any process in it is
        # running, and is gone, so Ruby raises ESRCH, once none is.
        nil
      end
    end
  end
end
