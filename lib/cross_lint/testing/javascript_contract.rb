# frozen_string_literal: true

module CrossLint
  module Testing
    module JavaScriptContract
      def test_says_which_texts_a_regular_expression_matches_anywhere_in
        assert_equal [true, false, true, false], javascript_port.matches("b", ["abc", "xyz", "b", ""])
      end

      def test_matches_the_start_of_the_whole_text_only_with_a_caret
        assert_equal [true, false, false], javascript_port.matches("^a", ["a", "ba", "b\na"])
      end

      def test_reads_texts_with_new_lines_and_characters_beyond_ascii
        assert_equal [true, false, true], javascript_port.matches("é", ["café", "cafe", "é\n"])
      end

      def test_answers_for_no_texts_with_no_matches
        assert_empty javascript_port.matches("b", [])
      end

      def test_finds_the_files_of_each_pattern_with_the_glob_the_project_has_in_the_folder_it_is_told_to_look_in
        found = glob_port(true).glob(glob_root, "src", ["**/*.a.ts", "echo", "none"], ["missing", ""])

        none = [] #: Array[String]

        assert_equal({ "**/*.a.ts" => ["app/x.a.ts"], "echo" => ["src", "true"], "none" => none }, found)
      end

      def test_gives_no_files_when_no_folder_it_is_told_to_ask_has_a_glob
        assert_nil glob_port(false).glob(glob_root, "src", ["**/*.a.ts"], ["", "other"])
      end

      def test_raises_the_reason_for_an_expression_javascript_does_not_accept
        error = assert_raises(Core::InvalidExpression) { javascript_port.matches("(", ["a"]) }

        assert_includes error.message, "("
      end

      def test_raises_the_reason_for_an_expression_javascript_does_not_accept_with_no_texts
        error = assert_raises(Core::InvalidExpression) { javascript_port.matches("(", []) }

        assert_includes error.message, "("
      end
    end
  end
end
