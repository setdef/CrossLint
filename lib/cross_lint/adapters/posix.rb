# frozen_string_literal: true

require "open3"

module CrossLint
  module Adapters
    # Only macOS and Linux have process groups: on Windows, Ruby raises
    # ArgumentError for `pgroup:` and NotImplementedError for getpgid, so
    # the coverage of Windows leaves this file out (test/test_helper.rb),
    # and holds nothing else to it.
    class Posix
      def popen3(command, root, environment)
        env = environment #: untyped
        Open3.popen3(env, *command, chdir: root, pgroup: true)
      end

      def group_of(pid) = Process.getpgid(pid)

      def kill_group(pid) = Process.kill("KILL", -pid)
    end
  end
end
