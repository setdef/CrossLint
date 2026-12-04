# frozen_string_literal: true

require_relative "check_result"
require_relative "check/run"

module CrossLint
  module Core
    class Check
      class Output < Data.define(:warnings, :verbosity, :all)
        def warnings_shown? = warnings != :none

        def warnings_fail? = warnings == :error

        def normal? = verbosity == :normal

        def silent? = verbosity == :silent

        def shows?(violation) = warnings_shown? || violation.severity == :error

        def fails?(violation) = violation.severity == :error || warnings_fail?

        def findings(shown) = (verbosity == :quiet) ? shown.select { |violation| fails?(violation) } : shown

        def lists_passed? = all && normal?

        # Every notice is a warning, so --quiet reports one only when it
        # fails the check.
        def shows_notices? = warnings_shown? && (normal? || (verbosity == :quiet && warnings_fail?))

        # A step's warnings never fail the check.
        def shows_step_notices? = warnings_shown? && normal?
      end

      def initialize(project_files:, crosslint_ruby:, helpers:, steps:, debug: nil)
        @project_files = project_files
        @crosslint_ruby = crosslint_ruby
        @helpers = helpers
        @steps = steps
        @debug = debug
      end

      def call(project, warnings: nil, verbosity: nil, all: false, command: nil, flags: {}, started: nil)
        configuration = project.configuration
        output = Output.new(warnings: warnings || configuration.warnings, verbosity: verbosity || configuration.verbosity || :normal, all:)
        Run.new(project:, output:, project_files: @project_files, crosslint_ruby: @crosslint_ruby, helpers: @helpers, steps: @steps, debug: @debug)
          .call(command:, flags:, started:)
      end
    end
  end
end
