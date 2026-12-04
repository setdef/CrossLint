# frozen_string_literal: true

require "fileutils"
require_relative "replace_file"
require_relative "tsv_debt_files/records"
require_relative "../core"

module CrossLint
  module Adapters
    class TSVDebtFiles
      COLUMNS = %w[Rule Artifact Comment].freeze

      DETAIL = "Detail"

      # Each of these makes d3-dsv quote a field when it writes one.
      QUOTED = /["\t\n\r]/

      def read(root, path)
        full = File.join(root, path)
        return empty(path) unless File.file?(full)

        data = File.binread(full)
        raise Core::Mistake.new("isn't valid UTF-8", place: Core::Place.new(file: path)) unless data.dup.force_encoding(Encoding::UTF_8).valid_encoding?

        records = Records.of(data, path)
        header = records.fetch(0)
        rows = records.drop(1)
        # An empty file, and the single newline ng-nudge writes for one,
        # read as one empty field.
        return empty(path) if rows.empty? && header.fields == [""]

        columns = header_columns(header, path)
        Core::DebtFile.new(file: path, entries: rows.map { |row| entry(row, columns, path) }, header: header.source)
      end

      def write(root, path, debt)
        full = File.join(root, path)
        FileUtils.mkdir_p(File.dirname(full))
        replace(full, path, contents(debt))
      end

      def exist?(root, path) = File.file?(File.join(root, path))

      def move(root, from, to)
        source = File.join(root, from)
        raise Core::Mistake.new("doesn't exist", place: Core::Place.new(file: from)) unless File.file?(source)

        target = File.join(root, to)
        FileUtils.mkdir_p(File.dirname(target))
        File.rename(source, target)
      rescue Errno::EACCES
        raise Core::Mistake.new("couldn't be moved to #{to}, since permission was denied; close any program that has either file open, and run again",
          place: Core::Place.new(file: from))
      end

      private def empty(path) = Core::DebtFile.new(file: path, entries: [], header: nil)

      # Every header read has the columns COLUMNS has, with Detail after
      # them or not.
      private def contents(debt)
        header = debt.header
        detail = debt.entries.any?(&:detail) || header.to_s.include?(DETAIL)
        ending = (header && ending(header)) || "\n"
        header = (detail ? COLUMNS + [DETAIL] : COLUMNS).join("\t") if header.nil? || (detail && !header.include?(DETAIL))
        rows = debt.entries.map do |entry|
          source = entry.source
          next ended(source, ending) if source

          fields = [entry.rule, entry.artifact, entry.comment] #: Array[String]
          fields << entry.detail.to_s if detail
          fields.map { |field| field.match?(QUOTED) ? %("#{field.gsub('"', '""')}") : field }.join("\t") + ending
        end
        ended(header, ending) + rows.join
      end

      private def ending(line) = ["\r\n", "\n", "\r"].find { |each| line.end_with?(each) }

      private def ended(line, ending) = ending(line) ? line : line + ending

      # Windows refuses to rename over a file another program has open, and
      # the file is left as it was.
      private def replace(full, path, contents)
        ReplaceFile.call(full, contents)
      rescue Errno::EACCES
        raise Core::Mistake.new("couldn't be replaced, since permission was denied; close any program that has it open, and run again",
          place: Core::Place.new(file: path))
      end

      private def header_columns(header, path)
        columns = header.fields
        return columns if [COLUMNS, [*COLUMNS, DETAIL]].include?(columns)

        raise Core::Mistake.new("has the columns #{columns.map(&:dump).join(', ')} in its header, " \
          "where CrossLint reads \"Rule\", \"Artifact\", \"Comment\", and an optional \"Detail\"", place: Core::Place.new(file: path, line: 1))
      end

      private def entry(row, columns, path)
        fields = row.fields
        line = row.line
        if fields.size > columns.size
          raise Core::Mistake.new("has #{fields.size} fields, where the header has #{columns.size} columns", place: Core::Place.new(file: path, line:))
        end

        rule = fields.fetch(0)
        artifact = fields.fetch(1, "")
        detail = fields.fetch(3, "")
        { "rule" => rule, "artifact" => artifact }.each do |column, value|
          raise Core::Mistake.new("has an entry with no #{column}", place: Core::Place.new(file: path, line:)) if value.empty?
        end

        Core::DebtEntry.new(rule:, artifact:, comment: fields.fetch(2, ""), detail: (detail unless detail.empty?), line:, source: row.source)
      end
    end
  end
end
