# frozen_string_literal: true

require_relative "../core"

module CrossLint
  module Adapters
    module ProcessTree
      def hold(wait)
        new(wait.pid)
      rescue Core::PluginError
        begin
          Process.kill("KILL", wait.pid)
        rescue Errno::ESRCH
          # It has exited already.
        end
        wait.join
        raise
      end
    end
  end
end
