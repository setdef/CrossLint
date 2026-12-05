# frozen_string_literal: true

require_relative "../path_pattern"

module CrossLint
  module Core
    module NgNudge
      class Differences
        def self.found(files, src_dir, pattern)
          prefix = src_dir.empty? ? "" : "#{src_dir}/"
          path_pattern = PathPattern.new(source: pattern)
          files.filter_map do |file|
            next unless file.start_with?(prefix)

            relative = file.delete_prefix(prefix)
            captured = path_pattern.match(relative)
            next unless captured
            next if captured.values.any? { |value| value.split("/").any? { |segment| segment.start_with?(".") } }

            relative
          end
        end

        def initialize(role:, src_dir:)
          @role = role
          @src_dir = src_dir
        end

        def lines(glob_found, crosslint_found)
          (glob_found - crosslint_found).sort.map { |path| "node-glob finds #{named(path)} as a #{@role}, and CrossLint doesn't" } +
            (crosslint_found - glob_found).sort.map { |path| "CrossLint finds #{named(path)} as a #{@role}, and node-glob doesn't" }
        end

        private def named(path) = [@src_dir, path].reject(&:empty?).join("/")
      end
    end
  end
end
