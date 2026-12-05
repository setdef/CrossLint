# frozen_string_literal: true

require_relative "../track_debt"
require_relative "files"

module CrossLint
  module Core
    module NgNudge
      class Survey < Data.define(:text, :paths, :replaced, :debt, :moves, :replaces)
        def read(configuration_file) = [*settings_read, *debt_read, existence(configuration_file, replaced)].join("\n")

        def assumed
          return [] if text

          ["treat #{SETTINGS_FILE}, which isn't there, as #{Move::EMPTY}, since ng-nudge then runs on its defaults"]
        end

        # The debt file is read whenever it moves, or the move stops before
        # it says what it writes.
        def writes(configuration_file, plugins)
          lines = ["#{replaced ? 'replace' : 'write'} #{configuration_file}, with the plugins #{plugins.join(' and ')}"]
          return lines unless moves

          read = debt #: DebtFile
          lines << "move #{DEBT_FILE} to #{TrackDebt::FILE}, byte for byte, with #{entries(read)}#{', and replace the debt file that is there' if replaces}"
        end

        def left = paths.map { |path| "leave #{path}, which ng-nudge never ran" }

        private def settings_read
          rc = text ? existence(SETTINGS_FILE, true) : "#{SETTINGS_FILE}: isn't there, so it is read as #{Move::EMPTY}"
          [rc, *paths.map { |path| "#{path}: is a file ng-nudge loads" }]
        end

        private def debt_read
          read = debt
          lines = [moves ? "#{existence(DEBT_FILE, true)}#{", with #{entries(read)}" if read}" : existence(DEBT_FILE, false)]
          lines << existence(TrackDebt::FILE, true) if replaces
          lines
        end

        private def existence(file, there) = "#{file}: #{there ? 'is there' : "isn't there"}"

        private def entries(file)
          count = file.entries.size
          "#{count} #{(count == 1) ? 'entry' : 'entries'}"
        end
      end
    end
  end
end
