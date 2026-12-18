# frozen_string_literal: true

module CrossLint
  module Core
    class DebtEntry < Data.define(:rule, :artifact, :comment, :detail, :line, :source)
      def self.fresh(rule:, artifact:, comment: "", detail: nil) = new(rule:, artifact:, comment:, detail:, line: nil, source: nil)

      def description = "#{rule} on #{artifact}#{" (#{detail})" unless detail.to_s.empty?}"

      def slashed
        # Keys use / on every system, so an entry written on Windows with \
        # matches elsewhere, and is written back with /.
        artifact.include?("\\") ? with(artifact: artifact.tr("\\", "/"), source: nil) : self
      end
    end

    class DebtFile < Data.define(:file, :entries, :header); end
  end
end
