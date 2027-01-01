# frozen_string_literal: true

require "test_helper"

module CrossLint
  class CommandLineProbeTest < Minitest::Test
    Found = CommandLine::Probe::Found

    def test_finds_the_project_and_the_words_wherever_they_are_and_whatever_flags_it_doesnt_know
      assert_equal Found.new(project: "d", words: %w[debt update], helping: false), probe("debt", "update", "--dry-run", "-C", "d")
      assert_equal Found.new(project: "d", words: %w[debt update], helping: false), probe("-qCd", "debt", "update")
      assert_equal Found.new(project: "d", words: %w[check], helping: false), probe("--project=d", "check", "--json=1")
    end

    def test_says_whether_help_is_asked_and_reads_no_further
      assert_equal Found.new(project: nil, words: %w[debt], helping: true), probe("debt", "-h", "-C", "d")
    end

    def test_takes_every_word_after_two_dashes_as_a_word
      assert_equal Found.new(project: nil, words: %w[-C d], helping: false), probe("--", "-C", "d")
    end

    def test_finds_nothing_on_a_line_it_cant_read
      assert_equal Found::NONE, probe("-C")
    end

    private def probe(*argv) = CommandLine::Probe.new(shipped_spec).read(argv)
  end
end
