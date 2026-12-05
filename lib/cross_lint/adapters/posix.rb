# frozen_string_literal: true

require "open3"

module CrossLint
  module Adapters
    class Posix
      def initialize(process: Process, starter: Open3)
        @process = process
        @starter = starter
      end

      def popen3(command, root, environment) = @starter.popen3(environment, *command, chdir: root, pgroup: true)

      def spawn(command, environment, log) = @process.spawn(environment, *command, pgroup: true, in: File::NULL, out: [log, "w"], err: %i[child out])

      def group_of(pid) = @process.getpgid(pid)

      def kill_group(pid) = @process.kill("KILL", -pid)
    end
  end
end
