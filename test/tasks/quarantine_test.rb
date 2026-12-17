# frozen_string_literal: true

require "test_helper"
require_relative "../../tasks/quarantine"

# tasks/quarantine.rb: the flaky tests test/quarantine.yml lists, which
# every run of the tests leaves out but rake test:quarantined's.
class QuarantineTest < Minitest::Test
  include TestHelper

  # Stands in for a class of tests, with the names Minitest would run.
  class Suite
    def self.runnable_methods = %w[test_flaky test_steady]
  end

  # Another class with a test of the same name.
  class OtherSuite
    def self.runnable_methods = %w[test_flaky]
  end

  ENTRY = { "issue" => "https://github.com/setdef/CrossLint/issues/1", "reason" => "Timed out once on Windows." }.freeze

  def test_leaves_out_only_the_listed_test_of_its_class
    quarantine = Quarantine.new("QuarantineTest::Suite#test_flaky" => ENTRY)
    suite = Class.new(Suite) { define_singleton_method(:name) { "QuarantineTest::Suite" } }
    other = Class.new(OtherSuite) { define_singleton_method(:name) { "QuarantineTest::OtherSuite" } }
    [suite, other].each { |klass| klass.singleton_class.prepend(quarantine.leaving_out) }

    assert_equal %w[test_steady], suite.runnable_methods
    assert_equal %w[test_flaky], other.runnable_methods
  end

  def test_a_list_with_no_entry_is_empty
    Dir.mktmpdir("quarantine") do |folder|
      list = write(folder, "quarantine.yml", "# No test is quarantined.\n")

      assert_predicate Quarantine.load(list), :empty?
      refute_predicate Quarantine.new("QuarantineTest::Suite#test_flaky" => ENTRY), :empty?
    end
  end

  def test_each_quarantined_test_exists_with_its_issue_and_reason
    problems = Quarantine.load.entries.flat_map do |test, entry|
      klass, method = test.split("#", 2)
      found = Object.const_defined?(klass) && Object.const_get(klass).public_method_defined?(method)
      [
        ("test/quarantine.yml lists #{test}, which no test is" unless found),
        ("#{test} in test/quarantine.yml needs the issue that tracks it" unless %r{\Ahttps://github\.com/setdef/CrossLint/issues/\d+\z}.match?(entry["issue"].to_s)),
        ("#{test} in test/quarantine.yml needs its reason" if entry["reason"].to_s.strip.empty?),
      ].compact
    end

    assert_empty problems
  end
end
