# frozen_string_literal: true

module CrossLint
  module Core
    module StartedHelpers
      def self.around(helpers, root, plugins)
        running = helpers.start(root, plugins)
        begin
          yield running
        rescue SignalException
          # Before stop, which waits for each helper to exit.
          running.kill
          raise
        ensure
          running.stop
        end
      end
    end
  end
end
