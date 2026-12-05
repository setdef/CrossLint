# frozen_string_literal: true

module CrossLint
  class CLI
    class Console
      attr_reader :out

      attr_reader :err

      def initialize(out:, err:, env:, debug:)
        @out = out
        @err = err
        @env = env
        @debug = debug
      end

      def write(text) = @out.write(text)

      def say(message) = @err.puts(PREFIX + message)

      def debug? = @debug

      def color?
        env = @env
        return false if !env.fetch("NO_COLOR", "").empty? || env.fetch("TERM", "").casecmp?("dumb")

        !env.fetch("FORCE_COLOR", "").empty? || @out.tty?
      end
    end
  end
end
