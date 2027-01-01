# frozen_string_literal: true

require_relative "../../mistake"
require_relative "../mistakes"
require_relative "../track_debt"
require_relative "carried"
require_relative "comparison"
require_relative "files"
require_relative "rc"
require_relative "survey"

module CrossLint
  module Core
    module NgNudge
      class MoveResult < Data.define(:changes, :notes, :dry_run); end

      class Move
        EMPTY = "{}"

        def initialize(configuration:, ng_nudge:, debt_files:, javascript:, project_files:, debug: nil)
          @debug = debug
          @configuration = configuration
          @ng_nudge = ng_nudge
          @debt_files = debt_files
          @javascript = javascript
          @project_files = project_files
        end

        def call(root, force: false, dry_run: false, planned: nil)
          survey, converted = check(root, force)
          configuration = converted.configuration
          files = survey.writes(@configuration.file, configuration.plugins.map(&:name))
          carried = Carried.new(configuration:).lines
          said(converted, files, carried, dry_run)
          changes = [*survey.assumed, *files, *converted.changes, *carried, *survey.left]
          notes = Comparison.new(javascript: @javascript, project_files: @project_files).notes(root, converted)
          planned&.call(changes, notes)
          make(root, configuration, survey.moves) unless dry_run
          MoveResult.new(changes:, notes:, dry_run:)
        end

        private def check(root, force)
          mistakes = Mistakes::List.new
          replaced = @configuration.exist?(root)
          mistakes.attempt { refuse_existing(@configuration.file, "the configuration") } if replaced && !force
          text = @ng_nudge.settings(root)
          found = mistakes.attempt { Rc.new(text || EMPTY).call }
          paths = @ng_nudge.extensions(root)
          mistakes.concat(code_files(paths))
          debt = mistakes.attempt { @debt_files.read(root, DEBT_FILE) }
          moves = @debt_files.exist?(root, DEBT_FILE)
          replaces = moves && @debt_files.exist?(root, TrackDebt::FILE)
          mistakes.attempt { refuse_existing(TrackDebt::FILE, "the debt file") } if replaces && !force
          matching = found&.matching
          mistakes.attempt { matching.agree(debt) { |source, comments| @javascript.matches(source, comments) } } if matching
          survey = Survey.new(text:, paths:, replaced:, debt:, moves:, replaces:)
          @debug&.write("read") { survey.read(@configuration.file) }
          mistakes.raise_any

          converted = found #: Rc::Result
          [survey, converted]
        end

        private def make(root, configuration, moves)
          return @configuration.write(root, configuration) unless moves

          # Moving the debt file is one step, and the last, so that the project is moved once it
          # has moved, and until then a failure or a signal, whenever it comes, puts the configuration back.
          restore = @configuration.restore_point(root)
          begin
            @configuration.write(root, configuration)
            @debt_files.move(root, DEBT_FILE, TrackDebt::FILE)
          rescue StandardError, SignalException
            restore.call if @debt_files.exist?(root, DEBT_FILE)
            raise
          end
        end

        private def said(converted, files, carried, dry_run)
          tense = dry_run ? "would" : "will"
          @debug&.write("setting") do
            [*converted.changes.map { |change| "from #{SETTINGS_FILE}: #{change}" }, *carried.map { |line| "into #{@configuration.file}: #{line}" }].join("\n")
          end
          @debug&.write("write") { files.map { |line| "#{tense} #{line}" }.join("\n") }
        end

        private def refuse_existing(file, what)
          raise Mistake.new("already exists, and crosslint init --from-ng-nudge changes nothing in #{what}; crosslint init --from-ng-nudge --force replaces it", place: Place.new(file:))
        end

        private def code_files(paths)
          paths.reject { |each| each.include?("/rules/") }.map do |path|
            Mistake.new("is a file ng-nudge loads to change what it checks, which CrossLint can't run; declare the same check in a local plugin " \
              "(docs/reference/plugin.md), then move the file out of .config/ng-nudge", place: Place.new(file: path))
          end
        end
      end
    end
  end
end
