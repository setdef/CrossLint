# frozen_string_literal: true

require "test_helper"
require "open3"
require "rbconfig"
require_relative "../../tasks/steep_check"

class SteepCheckTaskTest < Minitest::Test
  LOGGED = "2026-12-04 20:36:18.864: ERROR: [Steep 2.1.0] [typecheck:typecheck@1] `T <: instance` doesn't hold generally"

  def test_passes_when_steep_logs_no_error_and_exits_with_0
    assert_equal ["...\n\nNo type error detected.\n", 0], steep(%(puts "...", "", "No type error detected."), 0)
  end

  def test_fails_when_steep_logs_an_error_in_the_middle_of_its_progress_dots_and_exits_with_0
    output, status = steep(%(print "..#{LOGGED}\\n...\\n\\nNo type error detected.\\n"), 0)

    assert_equal 1, status
    assert_includes output, LOGGED
    assert_includes output, "rake steep: Steep logged 1 error, shown above\n"
  end

  def test_counts_each_error_steep_logs
    output, status = steep(%(2.times { warn "#{LOGGED}" }), 0)

    assert_equal 1, status
    assert_includes output, "rake steep: Steep logged 2 errors, shown above\n"
  end

  # Which lines count is asked in this process; the tests above run the
  # task, and show that a line that counts fails it.
  def test_fails_when_steep_logs_a_fatal_error
    fatal = LOGGED.sub("ERROR", "FATAL")

    assert_equal [fatal], SteepCheck.logged("..#{fatal}\n")
  end

  def test_passes_a_lower_level_of_the_log
    assert_empty SteepCheck.logged("#{LOGGED.sub('ERROR', 'WARN')}\n")
  end

  def test_fails_when_steep_exits_with_a_status_that_is_not_0
    assert_equal 1, steep(%(puts "Detected 1 problem"), 1).last
  end

  private def steep(script, status)
    output, result = Open3.capture2e(RbConfig.ruby, File.join(ROOT, "tasks/steep_check.rb"), RbConfig.ruby, "-e", "#{script}; exit #{status}")
    [output, result.exitstatus]
  end
end
