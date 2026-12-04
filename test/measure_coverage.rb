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
  # A helper's process tree is a job object on Windows and a process
  # group elsewhere, and each system leaves out the one file that binds an
  # API only the other has.
  windows = RbConfig::CONFIG.fetch("host_os").match?(/mswin|mingw/)
  # kernel32.rb binds Windows' kernel32.dll, which only Windows has.
  add_filter "lib/cross_lint/adapters/kernel32.rb" unless windows
  # posix.rb binds the process-group calls of POSIX, which only macOS and
  # Linux have.
  add_filter "lib/cross_lint/adapters/posix.rb" if windows
  # One process runs every test, so there is nothing to merge. SimpleCov
  # would merge in the result of any run in the same folder within the
  # last ten minutes, such as one of a few tests, or of other code, and
  # that run's branches, at lines that have since moved, would count as
  # branches no test reached.
  use_merging false
  minimum_coverage line: 100, branch: 100
end
# Minitest 6 loads no plugin it isn't asked to, SimpleCov's included,
# so this does what that plugin would: it checks the coverage once the
# tests have run, and not when Ruby exits, which can come first.
SimpleCov.external_at_exit = true
Minitest.after_run { SimpleCov.at_exit_behavior }
