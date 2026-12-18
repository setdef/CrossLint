# frozen_string_literal: true

module CrossLint
  module Core
    class PaidOffEntry < Data.define(:plugin, :policy, :artifact, :file, :line, :message)
      def sort_key = [artifact, 0, artifact, plugin, policy, message]
    end

    class StepInput < Data.define(:project, :plugin, :violations, :faulted, :command, :flags)
      def checked?(plugin, policy)
        project.plugins.any? { |listed| listed.name == plugin } && !faulted.include?(plugin) && !project.configuration.off?(plugin, policy)
      end
    end

    class StepResult < Data.define(:excused, :violations, :paid_off, :notices, :wrote, :excused_as)
      def summary(checked)
        count = checked.count { |violation| excused.include?(violation) }
        "#{count} #{excused_as}" unless count.zero?
      end
    end

    class StepResults < Data.define(:results)
      def excused = results.flat_map(&:excused)

      def added(configuration) = results.flat_map(&:violations).reject { |violation| configuration.off?(violation.plugin, violation.policy) }

      def paid_off = results.flat_map(&:paid_off)

      def notices = results.flat_map(&:notices)

      def wrote = results.flat_map(&:wrote)

      def summary(checked) = results.filter_map { |result| result.summary(checked) }
    end
  end
end
