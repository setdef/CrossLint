# frozen_string_literal: true

require "strscan"
require_relative "../../core"

module CrossLint
  module Adapters
    class TSVDebtFiles
      class Record < Data.define(:fields, :line, :source)
        # Each of these makes d3-dsv quote a field when it writes one.
        NEEDS_QUOTES = /["\t\n\r]/

        def self.written(fields) = fields.map { |field| field.match?(NEEDS_QUOTES) ? %("#{field.gsub('"', '""')}") : field }.join("\t")
      end

      class Records
        SEPARATOR = /\t/

        LINE_ENDING = /\r\n|[\n\r]/

        TEXT = /[^\t\n\r]/

        UNQUOTED = /[^\t\n\r]*/

        # The possessive repeat keeps a doubled quote from being read as a
        # closing quote and a quote after it, which d3-dsv never does.
        QUOTED = /"((?:[^"]|"")*+)"/

        def self.of(data, path) = new(data, path).read

        def initialize(data, path)
          @data = data
          @path = path
          # One line ending at the end of the data ends its last record, and
          # starts none.
          @scanner = StringScanner.new(data.chomp)
          @line = 1
          @ended = false
        end

        def read
          records = [] #: Array[Record]
          records << record until @ended
          records
        end

        private def record
          start = @scanner.pos
          line = @line
          values = fields
          # A record ends at a line ending, which the next record follows,
          # even when nothing is after it but the line ending removed from
          # the end of the data; or at the end of the data, which the last
          # record's source runs to.
          @ended = !@scanner.skip(LINE_ENDING)
          source = slice(start, @ended ? @data.bytesize : @scanner.pos)
          @line += breaks(source)
          Record.new(fields: values, line:, source:)
        end

        private def fields
          fields = [field]
          fields << field while @scanner.skip(SEPARATOR)
          fields
        end

        private def field
          return quoted if @scanner.peek(1) == '"'

          utf8(@scanner.scan(UNQUOTED).to_s)
        end

        private def quoted
          raise mistake("has a quote that doesn't end") unless @scanner.scan(QUOTED)

          inside = utf8(@scanner[1].to_s).gsub('""', '"')
          raise mistake("has text after a closing quote") if @scanner.match?(TEXT)

          inside
        end

        private def breaks(bytes) = bytes.count("\n") + bytes.count("\r") - bytes.scan("\r\n").size

        private def slice(from, to) = utf8(@data.byteslice(from, to - from).to_s)

        private def utf8(bytes) = String.new(bytes, encoding: Encoding::UTF_8)

        private def mistake(message) = Core::Mistake.new(message, place: Core::Place.new(file: @path, line: @line))
      end
    end
  end
end
