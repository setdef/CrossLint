# frozen_string_literal: true

# Every line and branch of lib/ and of each built-in plugin's Ruby must run
# in the tests. The runs of the whole suite (rake test, rake test:rbs, and
# rake test:quarantined, which runs rake test) load this file before any
# test, so that SimpleCov sees lib/ load. A run of some of the tests, such
# as rake test:oldest_node or one test file, loads no coverage, since it
# can't reach every line.
require "minitest"
require "simplecov"

SimpleCov.start do
  root File.expand_path("..", __dir__)
  enable_coverage :branch
  track_files "{lib,plugins}/**/*.rb"
  # A plugin's tests are counted no more than test/ is.
  add_filter %r{\A/(test|tasks|vendor)/}
  add_filter %r{\A/plugins/[^/]+/test/}
  # Nothing of lib/ is left out on any system, the bindings to one
  # system's calls included: SharedLibrary and Posix take the library they
  # call as a value, so each system's tests run their every line, against
  # a library that system has or one kept in memory (CONTRIBUTING.md,
  # "Quality gates").
  # One process runs every test, so there is nothing to merge. SimpleCov
  # would merge in the result of any run in the same folder within the
  # last ten minutes, such as one of a few tests, or of other code, and
  # that run's branches, at lines that have since moved, would count as
  # branches no test reached.
  use_merging false
  # rake check runs rake test and rake test:rbs at the same time, and
  # gives test:rbs a folder of its own for the report.
  coverage_dir ENV.fetch("CROSSLINT_COVERAGE_DIR", "coverage")
  minimum_coverage line: 100, branch: 100
end
# Minitest 6 loads no plugin it isn't asked to, SimpleCov's included,
# so this does what that plugin would: it checks the coverage once the
# tests have run, and not when Ruby exits, which can come first.
SimpleCov.external_at_exit = true
Minitest.after_run { SimpleCov.at_exit_behavior }
