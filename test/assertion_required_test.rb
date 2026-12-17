# frozen_string_literal: true

require "test_helper"

# What test/test_helper.rb does with a test that makes no assertion.
class AssertionRequiredTest < Minitest::Test
  def test_fails_a_test_that_makes_no_assertion
    result = run_test { nil }

    assert_equal ["test_something made no assertion"], result.failures.map(&:message)
  end

  def test_passes_a_test_that_makes_an_assertion
    result = run_test { assert true }

    assert_empty result.failures
  end

  def test_leaves_a_skipped_test_skipped
    result = run_test { skip "for a reason" }

    assert_predicate result, :skipped?
  end

  def test_adds_no_failure_to_a_test_that_already_failed
    result = run_test { raise "broken" }

    assert_equal 1, result.failures.size
  end

  private def run_test(&body)
    test = Minitest::Test.new("test_something")
    test.define_singleton_method(:test_something, &body)
    test.run
  end
end
