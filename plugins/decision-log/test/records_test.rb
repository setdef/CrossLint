# frozen_string_literal: true

require "test_helper"

module CrossLint
  # Which files the decision-log plugin takes as records, and where a link
  # of one of its files leads.
  class DecisionLogRecordsTest < Minitest::Test
    def test_takes_a_markdown_file_whose_name_starts_with_a_number_as_a_record
      assert DecisionLogRecords.record?("docs/0001-use-ruby.md")

      ["docs/adr-0001.md", "docs/0001-use-ruby.mdx", "docs/0001-use-ruby.md.bak", "docs/template.md"].each do |path|
        refute DecisionLogRecords.record?(path), path
      end
    end

    def test_numbers_each_record_directly_in_the_folder
      files = %w[d/0010-a.md d/2-b.md d/12_3-c.md d/old/3-d.md d/index.md]

      assert_equal({ "d/0010-a.md" => 10, "d/2-b.md" => 2, "d/12_3-c.md" => 12 }, DecisionLogRecords.in(files, "d"))
    end

    def test_leads_a_relative_link_from_the_files_folder_and_a_rooted_one_from_the_root
      { "d.md" => "a/b/d.md", "./d%20e%20f.md#x" => "a/b/d e f.md", "../d.md?plain=1" => "a/d.md", "/d.md" => "d.md", "x/y:z.md" => "a/b/x/y:z.md" }.each do |written, path|
        assert_equal path, DecisionLogRecords.resolve("a/b/c.md", written), written
      end
    end

    def test_leads_nowhere_for_a_link_that_leaves_the_repository_or_the_project
      ["https://example.com/0001-a.md", "a:0001-a.md", "//example.com/0001-a.md", "../../../0001-a.md"].each do |written|
        assert_nil DecisionLogRecords.resolve("a/b/c.md", written), written
      end
    end
  end
end
