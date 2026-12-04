# frozen_string_literal: true

module CrossLint
  class CLI
    class InitCommand
      NEXT_STEPS = "moved from ng-nudge; next, replace ng-nudge's dev dependency and each npx ng-nudge in your scripts and CI with crosslint check, " \
        "and run crosslint debt update once"

      def initialize(line, app, console)
        @line = line
        @app = app
        @console = console
      end

      def call
        flags = @line.flags
        start = @line.start
        force = flags.key?("force")
        dry_run = flags.key?("dry-run")
        silent = flags.key?("silent")
        return move_from_ng_nudge(start, force:, dry_run:, silent:) if flags.key?("from-ng-nudge")

        result = @app.init(start, force:, dry_run:)
        result.lines.each { |text| @console.say(text) } unless silent
        0
      end

      # Lists every change before it makes the first, so the person can
      # stop it before anything changes.
      private def move_from_ng_nudge(start, force:, dry_run:, silent:)
        console = @console
        tense = dry_run ? "would" : "will"
        planned = lambda do |changes, notes|
          unless silent
            changes.each { |change| console.say("#{tense} #{change}") }
            notes.each { |note| console.say(note) }
          end
        end
        @app.move_from_ng_nudge(start, force:, dry_run:, planned:)
        console.say(NEXT_STEPS) unless dry_run || silent
        0
      end
    end
  end
end
