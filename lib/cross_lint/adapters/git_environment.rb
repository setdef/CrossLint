# frozen_string_literal: true

require_relative "process_helpers"

module CrossLint
  module Adapters
    module GitEnvironment
      def self.cleared(env = ENV, windows: ProcessHelpers::WINDOWS)
        env.keys.filter_map { |name| [name, nil] if (windows ? name.upcase : name).start_with?("GIT_") }.to_h
      end
    end
  end
end
