# frozen_string_literal: true

require_relative "ruby_warnings"

# Every test task loads this file first, so that Ruby's warnings about the
# project's files are caught from the first file that loads, and fail the
# run (test/ruby_warnings.rb).
RubyWarnings.install(root: File.expand_path("..", __dir__))
