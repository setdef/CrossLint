# frozen_string_literal: true

# First, so that its hook sees every constant defined after it.
require_relative "cross_lint/namespace"

require_relative "cross_lint/usage_spec"
require_relative "cross_lint/stamp"
require_relative "cross_lint/command_line"
require_relative "cross_lint/plugin_commands"
require_relative "cross_lint/app"
require_relative "cross_lint/cli"
