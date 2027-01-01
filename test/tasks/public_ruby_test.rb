# frozen_string_literal: true

require "test_helper"
require_relative "../../tasks/public_ruby"

class PublicRubyTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir("crosslint")
    write(@root, "sig/cross_lint.rbs", "module CrossLint\nend\n")
    write(@root, "sig/cross_lint/rule.rbs", "module CrossLint\n  class Rule\n    LIMIT: Integer\n\n    class Piece\n      def read: () -> String\n    end\n  end\nend\n")
    write(@root, "sig/_internal/cross_lint/core.rbs", "module CrossLint\n  module Core\n  end\nend\n")
  end

  def teardown
    FileUtils.rm_rf(@root)
  end

  def test_gives_each_class_module_and_constant_the_public_signatures_declare
    assert_equal %w[CrossLint CrossLint::Rule CrossLint::Rule::LIMIT CrossLint::Rule::Piece], PublicRuby.names(@root)
  end

  def test_finds_no_problem_in_a_site_with_a_page_for_each_public_class_and_module
    assert_empty problems("trunk/CrossLint.html", "trunk/CrossLint/Rule.html", "trunk/CrossLint/Rule/Piece.html", "trunk/docs/README_md.html", "v0.1/CrossLint.html")
  end

  def test_reports_a_page_for_a_private_class_and_a_public_class_with_no_page
    assert_equal [
      "CrossLint::Core has a page in v0.1, and no signature outside sig/_internal/ declares it",
      "CrossLint::Rule::Piece has no page in trunk, and a signature outside sig/_internal/ declares it",
    ], problems("trunk/CrossLint.html", "trunk/CrossLint/Rule.html", "v0.1/CrossLint/Core.html", "v0.1/CrossLint/Rule/Piece.html")
  end

  private def problems(*pages)
    pages.each { |page| write(@root, "site/#{page}", "") }
    PublicRuby.site_problems(@root, File.join(@root, "site"))
  end
end
