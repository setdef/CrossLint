# frozen_string_literal: true

module CrossLint
  module Core
    class PaidOffEntry < Data.define(:plugin, :policy, :artifact, :file, :line, :message); end

    class StepInput < Data.define(:project, :plugin, :violations, :faulted, :command, :flags); end

    class StepResult < Data.define(:excused, :violations, :paid_off, :notices, :wrote, :excused_as); end
  end
end
