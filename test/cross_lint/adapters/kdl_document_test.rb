# frozen_string_literal: true

require "test_helper"

module CrossLint
  class KDLDocumentTest < Minitest::Test
    Document = Adapters::KDLDocument

    def test_names_each_node_by_its_name_and_first_argument_as_written_after_the_nodes_it_is_inside
      document = Document.new(<<~KDL, "a.kdl")
        // a comment
        top "x" "y" {
          when piece-exists "z" {
            "quoted name" a=1 #"raw"# 2
          }
          /- skipped "y"
          inner b="c"
          number 5
        }
        last
      KDL
      first, last = document.nodes
      within = first.children

      assert_equal ['a.kdl: top "x"', "a.kdl: last"], [first, last].map { |node| node.place.to_s }
      assert_equal ['a.kdl: top "x": when piece-exists', 'a.kdl: top "x": inner', 'a.kdl: top "x": number 5'], within.map { |node| node.place.to_s }
      assert_equal 'a.kdl: top "x": when piece-exists: "quoted name" #"raw"#', within.first.children.first.place.to_s
    end

    def test_names_a_node_on_one_line_when_its_first_argument_is_on_several
      node = Document.new(%(n """\n  a\n  b\n  """\n), "a.kdl").nodes.first

      assert_equal 'a.kdl: n "a\\nb"', node.place.to_s
    end

    def test_names_a_plugin_by_its_path_too_as_the_file_has_it
      source = <<~KDL
        plugin "https://h/o" ref="v1" path="plugins/links" {
          src-dir "a"
        }
        plugin "https://h/o" path=#"plugins/x"# ref="v1"
        plugin "https://h/o" ref="v1"
        plugin path="a"
        other "x" path="y"
      KDL
      nodes = Document.new(source, "a.kdl").nodes

      assert_equal [
        %(a.kdl: plugin "https://h/o" path="plugins/links"),
        %(a.kdl: plugin "https://h/o" path=#"plugins/x"#),
        %(a.kdl: plugin "https://h/o"),
        %(a.kdl: plugin path="a"),
        %(a.kdl: other "x"),
], nodes.map { |node| node.place.to_s }
      assert_equal %(a.kdl: plugin "https://h/o" path="plugins/links": src-dir "a"), nodes.first.children.first.place.to_s
    end

    def test_names_a_plugin_whose_path_is_on_several_lines_on_one_line
      node = Document.new(%(plugin "https://h/o" path="""\n  a/b\n  """\n), "a.kdl").nodes.first

      assert_equal 'a.kdl: plugin "https://h/o" path="a/b"', node.place.to_s
    end

    def test_finds_the_bytes_of_a_property_string_written_as_plain_text_between_quotes
      source = %(plugin "é" ref="v1"\n  other ref=#"v2"# "a"\nthird "ref" = ##"v3"## ref="v4"\n)
      document = Document.new(source, "a.kdl")

      assert_equal %w[v1 v2 v4], document.nodes.map { |node| source.byteslice(document.plain_string(node, "ref")) }
    end

    def test_refuses_a_property_string_with_text_other_than_its_value
      [
        [%(n x="a\\"b"), %(x="a\\"b")],
        [%(n x="v\\u{31}"), %(x="v1")],
        [%(n x=v1), %(x="v1")],
        [%(n \\\n  x="""\n  a\n  """\n), %(x="a")],
      ].each do |source, shown|
        document = Document.new(source, "a.kdl")
        mistake = assert_raises(Mistake, source) { document.plain_string(document.nodes.first, "x") }

        assert_equal ["can't rewrite #{shown}, which isn't written as plain text between quotes on one line; write it as #{shown}", "a.kdl: n"],
          [mistake.message, mistake.location]
      end
    end

    def test_reads_values_as_plain_ruby_values
      node = Document.new(%(n "s" 1 2.5 #true #false #null raw=#"r"# bare=word), "a.kdl").nodes.first

      assert_equal [["s", 1, 2.5, true, false, nil], { "raw" => "r", "bare" => "word" }], [node.arguments, node.properties]
      assert_equal [String, String], [node.arguments.first.class, node.name.class]
    end

    def test_reads_the_last_of_a_property_written_twice
      assert_equal({ "x" => 2 }, Document.new(%(n x=1 x=2), "a.kdl").nodes.first.properties)
    end

    def test_names_the_file_alone_for_a_syntax_error_with_the_parsers_first_diagnostic
      assert_mistake "isn't valid KDL: No closing '}' for child block", nil, %(a 1\nb {\n)
      assert_mistake "isn't valid KDL: Expected identifier string", nil, %(a 1\nb true\n)
      assert_mistake "isn't valid KDL: Expected end of document", nil, %(n {\n} "late"\n)
      assert_mistake "isn't valid KDL: Unexpected newline in single-line quoted string", nil, %(n "a\n)
    end

    # ferro-kdl's KdlError can hold no diagnostic, where the crate's parser
    # gives none; this parse raises one for a source that says so.
    module ErrorWithNoDiagnostic
      def parse(text)
        raise Ferro::Kdl::KdlError.new(input: text, diagnostics: []) if text == "no diagnostic"

        super
      end
    end
    Ferro::Kdl::KdlDocument.singleton_class.prepend(ErrorWithNoDiagnostic)

    def test_names_the_file_alone_for_a_parse_error_with_no_diagnostic
      assert_mistake "isn't valid KDL: Failed to parse KDL document", nil, "no diagnostic"
    end

    def test_refuses_a_comment_that_is_never_closed_and_does_not_hang
      assert_mistake "isn't valid KDL: Expected closing of multi-line comment", nil, %(plugin "debt"\n/* never closed\n\n)
    end

    def test_refuses_a_string_that_a_backslash_ends
      message = "isn't valid KDL: Expected quoted string"

      assert_mistake message, nil, %(plugin "debt"\nnode "abc\\)
      mistake = assert_raises(Mistake) { Document.new(%(crosslint min="1.2"\nnode "abc\\), "a.kdl") }

      assert_equal "a.kdl: #{message}", mistake.text
    end

    def test_reads_a_space_or_a_comment_after_a_closing_brace
      [%(plugin "a" {\n  x 1\n} // note\nnext\n), %(plugin "a" {\n}  \nnext\n), %(plugin "a" {\n} /* note */\nnext\n)].each do |source|
        assert_equal %w[plugin next], Document.new(source, "a.kdl").nodes.map(&:name), source
      end
    end

    def test_refuses_a_type_annotation
      assert_mistake "has the type annotation (t), which CrossLint doesn't read", "n", %((t)n)
      assert_mistake "has the type annotation (t), which CrossLint doesn't read", "n", %(m\nn x=(t)1)
      assert_mistake "has the type annotation (date), which CrossLint doesn't read", %(n (date)"nope"), %(n (date)"nope")
    end

    def test_reads_a_type_annotation_it_is_told_a_property_at_the_top_may_have
      typed = { "helper" => { "command" => ["crosslint"] } }
      helper = Document.new(%(helper command=(crosslint)"ruby" file="a.rb"), "a.kdl", typed:).nodes.first

      assert_equal [Document::Typed.new(type: "crosslint", value: "ruby"), "a.rb"], helper.properties.values_at("command", "file")
      [
        %(helper command=(other)"ruby"),
        %(helper file=(crosslint)"a.rb"),
        %(other command=(crosslint)"ruby"),
        %(helper (crosslint)"x"),
        %(a {\n  helper command=(crosslint)"ruby"\n}\n),
  ].each do |source|
        assert_raises(Mistake, source) { Document.new(source, "a.kdl", typed:).nodes }
      end
    end

    def test_refuses_what_is_not_utf_8
      assert_mistake "isn't valid UTF-8", nil, %(n "\xFF")
    end

    def test_loads_a_file_as_utf_8
      Dir.mktmpdir("crosslint") do |folder|
        path = write(folder, "a.kdl", %(\xEF\xBB\xBFn "é"\n).b)
        document = Document.load(path, "a.kdl")

        assert_equal [["n", ["é"]], "a.kdl"], [document.nodes.map { |node| [node.name, node.arguments] }.first, document.file]
        assert_equal Encoding::UTF_8, document.nodes.first.arguments.first.encoding
      end
    end

    def test_takes_the_arguments_a_node_has
      document = Document.new(%(one "a"\ntwo "a" 2\nnone), "a.kdl")
      one, two, none = document.nodes

      assert_equal ["a"], one.strings("one NAME", 1)
      assert_equal "a", one.string("one NAME")
      assert_equal ["a", 2], two.counted_arguments("two NAME N", 2)
      assert_equal [], none.counted_arguments("none", 0)
      assert_refuses "has 2 arguments; write it as two NAME", document, two, -> { two.string("two NAME") }
      assert_refuses "has 1 argument; write it as one A B", document, one, -> { one.counted_arguments("one A B", 2) }
      assert_refuses "has 2 where a string goes; write it as two A B", document, two, -> { two.strings("two A B", 2) }
      null = Document.new(%(n #null), "a.kdl").nodes.first

      assert_refuses "has nil where a string goes; write it as n NAME", document, null, -> { null.string("n NAME") }
    end

    def test_takes_the_properties_and_children_it_allows
      document = Document.new(%(n a=1 { c; d; }), "a.kdl")
      node = document.nodes.first

      assert_equal({ "a" => 1 }, node.allowed_properties(["a"]))
      node.allowed_children(%w[c d e])
      assert_refuses %(unknown property "a"; n takes none), document, node, -> { node.allowed_properties([]) }
      assert_refuses %(unknown node "d"; expected "c"), document, node, -> { node.allowed_children(["c"]) }
      assert_refuses %(unknown node "c"; n takes no children), document, node, -> { node.allowed_children([]) }
    end

    def test_reads_a_string_or_boolean_property
      document = Document.new(%(n s="x" b=#false t=#true i=1 z=#null), "a.kdl")
      node = document.nodes.first

      assert_equal ["x", nil, false, true, nil], [
        node.string_property("s"),
        node.string_property("none"),
        node.boolean_property("b"),
        node.boolean_property("t"),
        node.boolean_property("none"),
  ]
      assert_refuses "i= takes a string, not 1", document, node, -> { node.string_property("i") }
      assert_refuses "z= takes a string, not nil", document, node, -> { node.string_property("z") }
      assert_refuses %(s= takes #true or #false, not "x"), document, node, -> { node.boolean_property("s") }
      assert_refuses "z= takes #true or #false, not nil", document, node, -> { node.boolean_property("z") }
    end

    def test_takes_one_of_the_choices
      document = Document.new(%(n), "a.kdl")
      node = document.nodes.first

      assert_equal :none, node.choice("mode", "none", %w[all none])
      assert_refuses %(unknown mode "nnoe", did you mean "none"?), document, node, -> { node.choice("mode", "nnoe", %w[all none]) }
    end

    def test_finds_a_child_that_is_there_once
      document = Document.new(%(p "x" {\n  a 1\n  b 2\n  b 3\n}\n), "a.kdl")
      node = document.nodes.first

      assert_equal [[1], nil], [node.optional_child("a").arguments, node.optional_child("c")]
      assert_equal [1], node.required_child("a").arguments
      assert_refuses "has no c", document, node, -> { node.required_child("c") }
      assert_refuses "has b twice; keep one", document, node, -> { node.optional_child("b") }
    end

    def test_finds_the_nodes_at_the_top_called_a_name_in_the_order_they_are_written
      document = Document.new(%(a 1\nb {\n  a 2\n}\na 3\n), "a.kdl")

      assert_equal [[1], [3]], document.nodes_called("a").map(&:arguments)
      assert_equal [], document.nodes_called("c")
    end

    def test_reads_the_minimum_version_in_the_first_node
      found = Document.new(%(// for CrossLint 1.2\ncrosslint min="1.2"\nplugin "a"\n), "a.kdl").minimum

      assert_equal ["1.2", [1, 2, 0], "a.kdl: crosslint"], [found.text, found.version.numbers, found.place.to_s]
      assert_nil Document.new(%(plugin "a"\n), "a.kdl").minimum
      assert_nil Document.new("", "a.kdl").minimum
    end

    def test_reads_only_the_minimum_so_a_newer_crosslint_can_add_to_it
      found = Document.new(%(crosslint "x" min="2" soft=#true {\n  more\n}\nunknown-node\n(later)other a=(later)1\ncrosslint\n), "a.kdl").minimum

      assert_equal "2", found.text
    end

    def test_reads_the_minimum_past_a_type_annotation_a_newer_crosslint_can_add_to_its_line
      lines = [%((later)crosslint min="2"), %(crosslint (later)"x" min="2"), %(crosslint min="2" soft=(later)#true), %(crosslint min="2" {\n  (later)more\n})]

      assert_equal(["2"] * lines.size, lines.map { |line| Document.new("#{line}\n", "a.kdl").minimum.text })
    end

    def test_refuses_a_crosslint_line_that_is_not_first_or_is_there_twice
      assert_minimum_mistake "comes after plugin; write it before every other node, so that a CrossLint too old for the file " \
        "says so before it reads any other", "crosslint", %(plugin "a"\ncrosslint min="1.2"\n)
      assert_minimum_mistake "has crosslint twice; keep one", nil, %(crosslint min="1.2"\nplugin "a"\ncrosslint min="1.3"\n), whole: true
    end

    def test_refuses_a_crosslint_line_with_no_bare_version
      assert_minimum_mistake %(has no min=; write it as crosslint min="1.2"), %(crosslint "1.2"), %(crosslint "1.2"\n)
      [%(">=1.2"), %("1.2.0-rc.1"), %("v1.2"), %("1.2.3.4"), "1.2", "#null"].each do |value|
        shown = Document.new("n x=#{value}", "a.kdl").nodes.first.properties.fetch("x").inspect
        assert_minimum_mistake "min= takes a version of one to three numbers in a string, with no operator or pre-release part, " \
          "such as min=\"1.2\", not #{shown}", "crosslint", %(crosslint min=#{value}\n)
      end
    end

    def test_refuses_anything_but_min_on_the_crosslint_line_once_the_minimum_is_read
      assert_minimum_mistake %(has 1 argument; write it as crosslint min="1.2"), %(crosslint "x"), %(crosslint "x" min="1.2"\n), whole: true
      assert_minimum_mistake %(unknown property "soft"; expected "min"), "crosslint", %(crosslint min="1.2" soft=#true\n), whole: true
      assert_minimum_mistake %(unknown node "more"; crosslint takes no children), "crosslint", %(crosslint min="1.2" {\n  more\n}\n), whole: true
      assert_equal "1.2", Document.new(%(crosslint min="1.2"\n), "a.kdl").whole_minimum.text
      assert_nil Document.new(%(plugin "a"\n), "a.kdl").whole_minimum
    end

    # `node` is the node the mistake is at, or nil for the whole file.
    private def assert_minimum_mistake(message, node, source, whole: false)
      document = Document.new(source, "a.kdl")
      mistake = assert_raises(Mistake) { whole ? document.whole_minimum : document.minimum }

      assert_equal ["a.kdl", node, message].compact.join(": "), mistake.text
    end

    private def assert_mistake(message, node, source)
      mistake = assert_raises(Mistake) { Document.new(source, "a.kdl").nodes }

      assert_equal ["a.kdl", node, message].compact.join(": "), mistake.text
    end

    private def assert_refuses(message, document, node, call)
      mistake = assert_raises(Mistake, &call)

      assert_equal [message, document.file, node.place], [mistake.message, mistake.file, mistake.place]
    end
  end
end
