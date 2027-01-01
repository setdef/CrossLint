# frozen_string_literal: true

require "test_helper"

module CrossLint
  # The markdown-links plugin's reader of one Markdown file, on the forms
  # that GitHub renders and the forms that only look like them.
  class MarkdownLinksDocumentTest < Minitest::Test
    Plugin = Data.define(:folder)

    namespace = Module.new
    LoadedPlugins::CrossLintRuby.new.load(Plugin.new(File.join(TestHelper::ROOT, "plugins/markdown-links")), "rules/links_resolve.rb", 1, namespace)
    Document = namespace::LinksResolve::Document

    def test_reads_each_form_of_inline_link_with_its_line
      text = "[a](<a b.md> \"A title\")\r\n[b](b_(bb).md  'Single title')\r\n[c](c.md (Paren title) )\r\n[d](d.md )\r\n" \
        "[![e](e.svg)](e/) [f](<>) [g]()\r\n[h](h\\_1\\).md)\r\n"

      assert_equal [["a b.md", 1], ["b_(bb).md", 2], ["c.md", 3], ["d.md", 4], ["e.svg", 5], ["e/", 5], ["h_1).md", 6]], links(text)
    end

    def test_counts_the_lines_of_a_link_whose_text_spans_them
      assert_equal [["a.md", 1], ["b.md", 3]], links("[one\ntwo](a.md)\n[three](b.md)\n")
    end

    def test_reads_each_form_of_reference_definition_with_its_line
      assert_equal [["r.md", 1], ["s t.md", 2], ["u.md", 3]], links("[r]:r.md\n  [s]:  <s t.md>\n[u]:\nu.md\nsee [v]: v.md\n")
    end

    def test_reads_href_and_src_in_html_with_either_quote_and_space_around_the_equals_sign
      assert_equal [["one.md", 2], ["two.png", 3]], links("x\n<a href = \"one.md\">a</a>\n<img src='two.png' alt=\"\">\n")
    end

    def test_reads_no_link_in_front_matter_that_ends_at_a_line_of_its_own
      assert_equal [["b.md", 6]], links("\uFEFF---\r\ntitle: ---\r\n---x\r\n[a](a.md)\r\n---\r\n[b](b.md)\r\n")
      assert_equal [["b.md", 4]], links("---\n[a](a.md)\n...\n[b](b.md)\n")
      assert_equal [["a.md", 3]], links("x\n---\n[a](a.md)\n---\n")
    end

    def test_reads_no_link_in_a_comment_a_code_span_or_across_either
      assert_equal [], links("<!-- [a](a.md)\n--> `[b](b.md)` `` ` [c](c.md) `` [d]`x`(d.md)")
    end

    def test_reads_no_link_in_a_fenced_block_until_a_fence_as_long_closes_it
      text = "   ```ruby\n[a](a.md)\n```\n````\n```\n[b](b.md)\n````\n~~~~\n```\n~~~~~ \n[c](c.md)\n~~~\n[d](d.md)\n"

      assert_equal [["c.md", 11]], links(text)
      assert_equal [], links("[a]:\n```\n```\n")
    end

    def test_opens_no_fence_in_the_middle_of_a_line_or_with_one_mark
      assert_equal [["a.md", 4]], links("a ~~~\n`x` y\n~z\n[a](a.md)\n")
    end

    def test_anchors_each_atx_heading_without_its_closing_marks
      text = "# One\n   ###### Two words  ##\n#  Spaced\n#\tTabbed\t#\t\n  ## Dup\n## Dup\n####### Seven\n#None\n"

      assert_equal %w[one two-words spaced tabbed dup dup-1], anchors(text)
    end

    def test_anchors_a_setext_heading_by_its_text_without_the_space_around_it
      assert_equal %w[title sub-title compare-a---b--c], anchors("  Title  \n===\nSub title\n   ---  \nCompare a - b | c\n---\n")
    end

    def test_takes_no_underline_under_anything_but_a_paragraphs_line
      text = "===\nPara\n\n---\n   \n---\n- a\n---\n  * b\n---\n+ c\n---\n12) d\n---\n1. e\n---\n> f\n---\n| g |\n---\n# H\n---\n"

      assert_equal ["h"], anchors(text)
      assert_equal [], anchors("===\nPara\n")
      assert_equal [], anchors("Word\n---x\nOther\nx ===\n```\ncode\n```\n---\n")
    end

    def test_anchors_a_heading_by_the_text_it_renders
      text = "# ![a](a.png) ![b](b.png) [c](c.md) [d][ref] <span>e</span> `f` **g** __h__ snake_case x_*y*\n"

      assert_equal ["--c-d-e-f-g-h-snake_case-x_y"], anchors(text)
    end

    def test_anchors_each_id_and_name_in_html_outside_code
      text = "<a id = \"one\"></a> <a name='two'></a>\n`<a id=\"span\">` `` ` <a id=\"double\"> `` <!-- <a id=\"comment\"> -->\n<a id=\"a\\_b\\_c\">\n"

      assert_equal %w[one two a_b_c], anchors(text)
    end

    private def links(text) = Document.new(text).links

    private def anchors(text) = Document.new(text).anchors
  end
end
