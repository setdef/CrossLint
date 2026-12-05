# frozen_string_literal: true

require_relative "artifact"
require_relative "debt_file"
require_relative "mistake"
require_relative "spelling"
require_relative "step"
require_relative "track_debt/settings"
require_relative "track_debt/matching"
require_relative "track_debt/update"

module CrossLint
  module Core
    class TrackDebt
      FILE = ".config/crosslint/debt.tsv"

      POLICY = "has-debt"

      COMMAND = "update"

      DRY_RUN = "dry-run"

      EXCUSED_AS = "accepted as debt"

      def initialize(debt_files:, debug: nil)
        @debt_files = debt_files
        @debug = debug
      end

      def policies = [POLICY]

      def check_settings(settings)
        Settings.read(settings)
      end

      def call(input)
        project = input.project
        settings = Settings.read(input.plugin.listing.settings)
        debt = @debt_files.read(project.root, settings.file)
        debt = debt.with(entries: debt.entries.map { |entry| slashed(entry) })
        wrote = [] #: Array[String]
        if input.command == COMMAND
          dry_run = input.flags.key?(DRY_RUN)
          wrote.concat(update(input, settings, Matching.new(input, debt), dry_run:))
          debt = @debt_files.read(project.root, settings.file) unless dry_run
        end
        state(input, settings, Matching.new(input, debt), wrote)
      end

      private def slashed(entry)
        # Keys use / on every system, so an entry written on Windows with \
        # matches elsewhere, and is written back with /.
        entry.artifact.include?("\\") ? entry.with(artifact: entry.artifact.tr("\\", "/"), source: nil) : entry
      end

      private def state(input, settings, matching, wrote)
        debt = matching.debt
        matching.pairs.each { |entry, match| said(debt, entry, match) }
        checked = matching.checked
        StepResult.new(excused: matching.excused, violations: report_entries(input, settings, debt, checked),
          paid_off: checked.select(&:paid_off?).map { |match| paid_off(debt, match) }, notices: notices(debt, checked), wrote:,
          excused_as: EXCUSED_AS)
      end

      private def said(debt, entry, match)
        @debug&.write("debt") do
          found = if match.nil?
            "left alone, since CrossLint doesn't check that policy: its plugin isn't listed or stopped at a fault, or it is off"
          elsif match.paid_off?
            "matches no violation, so it is paid off"
          else
            "matches #{Spelling.count(match.identities.size, 'violation')}, accepted as debt"
          end
          "#{debt.file}:#{entry.line}, #{entry.description}: #{found}"
        end
      end

      private def paid_off(debt, match)
        line = match.entry.line #: Integer
        PaidOffEntry.new(plugin: match.plugin, policy: match.policy, artifact: match.entry.artifact, file: debt.file, line:,
          message: "the debt entry at #{debt.file}:#{line} is paid off, since no violation matches it; crosslint debt update removes it")
      end

      private def notices(debt, checked)
        checked.filter_map do |match|
          warning = match.coarse
          line = match.entry.line #: Integer
          Notice.new(place: Place.new(file: debt.file, line:), message: warning) if warning
        end
      end

      private def update(input, settings, matching, dry_run:)
        update = Update.new(matching)
        file = matching.debt.file
        return update.lines.map { |line| "would #{line}" } + ["would write #{file}: #{update.counts}"] if dry_run

        @debt_files.write(input.project.root, settings.file, update.written)
        ["wrote #{file}: #{update.counts}"]
      end

      private def report_entries(input, settings, debt, checked)
        report = settings.report
        policy = input.project.configuration.policy_setting(input.plugin.name, POLICY)
        return [] if report.nil? || policy&.off?

        severity = policy&.severity || :error
        checked.filter_map do |match|
          entry = match.entry
          comment = entry.comment
          level = report.severity(comment, severity)
          next if level == :none

          said = comment.empty? ? ", with no comment" : ": #{comment}"
          Violation.new(plugin: input.plugin.name, policy: POLICY, artifact: debt.file, role: "debt-file", severity: level,
            message: "line #{entry.line} lists #{entry.rule} on #{entry.artifact} as debt#{said}", detail: entry.line.to_s)
        end
      end
    end
  end
end
