# frozen_string_literal: true

require "test_helper"
require_relative "../../tasks/helper_environment"

# tasks/helper_environment.rb on listings in the form `env` writes them.
class HelperEnvironmentTest < Minitest::Test
  def test_finds_no_problem_when_the_two_differ_only_in_what_sh_and_msys2_set
    started = "PATH=/bin\nPWD=/a\nSHLVL=1\n_=/bin/env\n!C:=C:\\a\n"
    helper = "PATH=/bin\r\nPWD=/b\r\nOLDPWD=/a\r\nSHLVL=2\r\n"

    assert_empty HelperEnvironment.problems(started:, helper:)
  end

  def test_gives_a_line_for_each_variable_that_is_changed_missing_or_added
    problems = HelperEnvironment.problems(started: "A=1\nB=2\nC=x=y\n", helper: "A=3\nC=x=y\nD=4\n")

    assert_equal [
      'A: started with "1", the helper got "3"',
      'B: started with "2", the helper got nil',
      'D: started with nil, the helper got "4"',
    ], problems
  end

  def test_finds_a_problem_in_each_listing_that_env_did_not_write
    assert_equal ["sh listed no environment with env", "the helper listed no environment with env"], HelperEnvironment.problems(started: "", helper: "")
    assert_equal ["sh listed no environment with env"], HelperEnvironment.problems(started: "", helper: "A=1\n")
    assert_equal ["the helper listed no environment with env"], HelperEnvironment.problems(started: "A=1\n", helper: "")
  end
end
