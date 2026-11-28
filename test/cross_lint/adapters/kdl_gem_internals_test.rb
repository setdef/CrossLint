# frozen_string_literal: true

require "test_helper"

# KDLDocument::Parser overrides a private method of the kdl gem, because
# the gem gives no public way to learn the line of a name or a string.
# These tests fail when a kdl release changes what that override reads.
class KDLGemInternalsTest < Minitest::Test
  Parser = CrossLint::Adapters::KDLDocument::Parser

  CHECK = "Check what changed in the kdl gem's KDL::ParserCommon#next_token and KDL::Tokenizer::Token, and whether the gem now " \
    "gives the line of a node and a string publicly; then update CrossLint::Adapters::KDLDocument::Parser and the exact kdl " \
    "version in cross_lint.gemspec together"

  SAMPLES = { IDENT: "name", STRING: %("string"), RAWSTRING: %(#"raw"#) }.freeze

  def test_the_gemspec_pins_the_kdl_version_the_parser_was_checked_against
    requirement = Gem::Specification.load(File.expand_path("../../../cross_lint.gemspec", __dir__)).dependencies.find { |each| each.name == "kdl" }.requirement

    assert_equal "= #{Gem.loaded_specs.fetch('kdl').version}", requirement.to_s, "cross_lint.gemspec must pin kdl to one exact version. #{CHECK}"
  end

  def test_the_gems_parser_has_the_private_next_token_that_takes_no_arguments
    assert_includes ::KDL::Parser.private_instance_methods, :next_token, "KDL::Parser has no private next_token. #{CHECK}"
    assert_equal 0, ::KDL::Parser.instance_method(:next_token).arity, "KDL::Parser#next_token takes arguments. #{CHECK}"
  end

  def test_the_parser_overrides_that_method_privately
    assert_includes Parser.private_instance_methods(false), :next_token
  end

  def test_the_gems_tokenizer_gives_a_type_and_a_token_with_a_value_a_line_and_a_column_for_each_kind_of_word
    assert_equal Parser::WORDS.sort, SAMPLES.keys.sort, "Parser::WORDS and this test's samples differ"
    SAMPLES.each do |type, source|
      token = tokens(source).fetch(type) { flunk "KDL::Tokenizer gave no #{type} token for #{source}. #{CHECK}" }

      assert_equal [source.delete('#"'), 1, 1], [token.value, token.line, token.column], "KDL::Tokenizer's #{type} token changed. #{CHECK}"
    end
  end

  private

  def tokens(source)
    tokenizer = ::KDL::Tokenizer.new(source)
    found = {}
    loop do
      type, token = tokenizer.next_token
      break if type == false || type.nil?

      found[type] = token
    end
    found
  end
end
