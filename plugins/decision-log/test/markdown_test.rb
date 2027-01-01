# frozen_string_literal: true

require "test_helper"

module CrossLint
  # The decision-log plugin's Markdown reader, which its rules share, on
  # the forms that GitHub renders and the forms that only look like them.
  class DecisionLogMarkdownTest < Minitest::Test
    def test_hides_front_matter_up_to_its_closing_line
      assert_equal "...\n..........\n....\n...\ntext", shown("\uFEFF---\r\ntitle: ---\r\n---x\r\n---\r\ntext\r\n")
      assert_equal "...\n....\n...\ntext", shown("---\na: 1\n...\ntext\n")
    end

    def test_takes_a_rule_after_the_first_line_as_text
      assert_equal "a\n---\nb\n---", shown("a\n---\nb\n---\n")
    end

    def test_hides_a_comment_and_a_code_span
      assert_equal "x ......\n..... y", shown("x <!-- a\nb --> y")
      assert_equal "a ... c ..............", shown("a `b` c `` ` [x](y) ``")
    end

    def test_empties_the_lines_of_a_fenced_block_until_a_fence_as_long_closes_it
      assert_equal "\n\n\ny", shown("   ```ruby\nx\n```\ny")
      assert_equal "\n\n\n\nafter", shown("````\n```\nstill\n````\nafter")
      assert_equal "\n\n\nafter", shown("~~~~\n```\n~~~~~ \nafter")
      assert_equal "\n", shown("~~~\nx\n")
    end

    def test_opens_no_fence_in_the_middle_of_a_line_or_with_one_mark
      assert_equal "a ~~~\n... y\n~z\nw", shown("a ~~~\n`x` y\n~z\nw")
    end

    def test_hides_each_character_escaped_with_a_backslash_from_the_syntax
      assert_equal "¤a¤ ¤ b", shown("\\[a\\] \\\\ b")
    end

    def test_reads_each_form_of_inline_link_with_its_line
      text = "[a](<a b.md> \"A title\")\r\n[b](b_(bb).md  'Single title')\r\n[c](c.md (Paren title) )\r\n[d](d.md )\r\n" \
        "[![e](e.svg)](e/) [f](<>) [g]()\r\n[h](h\\_1\\).md)\r\n"

      assert_equal [["a b.md", 1], ["b_(bb).md", 2], ["c.md", 3], ["d.md", 4], ["e.svg", 5], ["e/", 5], ["h_1).md", 6]], DecisionLogMarkdown.links(text)
    end

    def test_counts_the_lines_of_a_link_whose_text_spans_them
      assert_equal [["a.md", 1], ["b.md", 3]], DecisionLogMarkdown.links("[one\ntwo](a.md)\n[three](b.md)\n")
    end

    def test_reads_each_form_of_reference_definition_with_its_line
      text = "[r]:r.md\n  [s]:  <s t.md>\n[u]:\nu.md\nsee [v]: v.md\n"

      assert_equal [["r.md", 1], ["s t.md", 2], ["u.md", 3]], DecisionLogMarkdown.links(text)
    end

    def test_reads_href_and_src_in_html_with_either_quote_and_space_around_the_equals_sign
      text = "x\n<a href = \"one.md\">a</a>\n<img src='two.png' alt=\"\">\n"

      assert_equal [["one.md", 2], ["two.png", 3]], DecisionLogMarkdown.links(text)
    end

    private def shown(text) = DecisionLogMarkdown.prose(text).tr("\u{F00FF}", ".").tr("\u{F0021}-\u{F007E}", "¤")
  end
end
