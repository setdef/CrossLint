# frozen_string_literal: true

module CrossLint
  class CLI
    class UpdateCommand
      def initialize(line, app, console)
        @line = line
        @app = app
        @console = console
      end

      # --silent leaves out each plugin's line, but not the line before each
      # request, which tells the person that CrossLint is reaching the network.
      def call
        flags = @line.flags
        result = @app.update(@line.start, dry_run: flags.key?("dry-run"), latest: flags.key?("latest"))
        result.lines.each { |text| @console.say(text) } unless flags.key?("silent")
        0
      end
    end
  end
end
