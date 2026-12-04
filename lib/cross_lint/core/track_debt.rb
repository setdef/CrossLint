# frozen_string_literal: true

require_relative "artifact"
require_relative "debt_file"
require_relative "mistake"
require_relative "spelling"
require_relative "step"
require_relative "track_debt/settings"
require_relative "track_debt/matching"

module CrossLint
  module Core
    class TrackDebt
      # What an update does with one entry: keeps it, removes it, or
      # rewrites it as the entries it writes in its place.
      class Change < Data.define(:entry, :written, :kind)
        # The entry as it was read, or, when it wasn't read as it is
        # written, rewritten as it now is.
        def self.keep(entry) = new(entry:, written: [entry], kind: entry.source ? :kept : :rewritten)

        def self.replace(entry, written) = new(entry:, written:, kind: :rewritten)

        def self.remove(entry) = new(entry:, written: [], kind: :removed)

        def removed? = kind == :removed

        def rewritten? = kind == :rewritten

        # The lines that say what the update does, in a dry run.
        def lines
          case kind
          when :kept then []
          when :removed then ["remove #{entry.description}, line #{entry.line}"]
          else ["replace #{entry.description}, line #{entry.line}"] + written.map { |each| "add #{each.description}" }
          end
        end
      end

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

      private

      # Keys use / on every system, so an entry written on Windows with \
      # matches elsewhere, and is written back with /.
      def slashed(entry) = entry.artifact.include?("\\") ? entry.with(artifact: entry.artifact.tr("\\", "/"), source: nil) : entry

      def state(input, settings, matching, wrote)
        debt = matching.debt
        matching.pairs.each { |entry, match| said(debt, entry, match) }
        checked = matching.checked
        StepResult.new(excused: matching.excused, violations: report_entries(input, settings, debt, checked),
          paid_off: checked.select(&:paid_off?).map { |match| paid_off(debt, match) }, notices: notices(debt, checked), wrote:,
          excused_as: EXCUSED_AS)
      end

      def said(debt, entry, match)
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

      def paid_off(debt, match)
        line = match.entry.line #: Integer
        PaidOffEntry.new(plugin: match.plugin, policy: match.policy, artifact: match.entry.artifact, file: debt.file, line:,
          message: "the debt entry at #{debt.file}:#{line} is paid off, since no violation matches it; crosslint debt update removes it")
      end

      def notices(debt, checked)
        checked.filter_map do |match|
          warning = match.coarse
          line = match.entry.line #: Integer
          Notice.new(place: Place.new(file: debt.file, line:), message: warning) if warning
        end
      end

      # Writes the debt file, or with dry_run only lists what it would
      # change, in the order it writes it; and returns the lines that say so,
      # the last of them the counts.
      def update(input, settings, matching, dry_run:)
        debt = matching.debt
        identities = matching.identities
        covered = [] #: Array[Identity]
        changes = matching.pairs.map do |entry, match|
          next Change.keep(entry) unless match

          left = match.identities - covered
          covered.concat(left)
          if match.coarse
            Change.replace(entry, left.sort_by(&:deconstruct).map { |identity| fresh(identity, identities, entry.comment) })
          elsif left.empty?
            Change.remove(entry)
          else
            Change.keep(entry)
          end
        end
        added = (identities - covered).sort_by(&:deconstruct).map { |identity| fresh(identity, identities, "") }
        @debt_files.write(input.project.root, settings.file, debt.with(entries: changes.flat_map(&:written) + added)) unless dry_run
        rewritten = changes.count(&:rewritten?)
        counts = ["#{added.size} #{(added.size == 1) ? 'entry' : 'entries'} added", "#{changes.count(&:removed?)} removed"]
        counts << "#{rewritten} rewritten" unless rewritten.zero?
        return ["wrote #{debt.file}: #{counts.join(', ')}"] unless dry_run

        (changes.flat_map(&:lines) + added.map { |entry| "add #{entry.description}" }).map { |line| "would #{line}" } +
          ["would write #{debt.file}: #{counts.join(', ')}"]
      end

      # An entry for one identity, keyed by its artifact, or by its
      # artifact and role when another artifact of the policy has that key.
      def fresh(identity, identities, comment)
        roles = identities.select { |other| [other.plugin, other.policy, other.artifact] == [identity.plugin, identity.policy, identity.artifact] }
          .map(&:role).uniq
        DebtEntry.fresh(rule: identity.rule, artifact: (roles.size > 1) ? "#{identity.artifact}.#{identity.role}" : identity.artifact, comment:,
          detail: (identity.detail unless identity.detail.empty?))
      end

      def report_entries(input, settings, debt, checked)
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
