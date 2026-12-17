# frozen_string_literal: true

require "test_helper"
require "kdl_schema"

# The readings of KDL Schema that test/kdl_schema.rb takes where the
# specification leaves one open, which the schemas' headers state, and its
# refusal of what it doesn't read.
class KdlSchemaTest < Minitest::Test
  def schema(text) = KdlSchema::Schema.new(KdlSchema::Reader.new.definitions(KdlSchema.parse(text)))

  def test_reads_a_missing_value_property_or_children_node_as_none
    found = schema(%(document {\n  node a\n  node b { value { min 1; max 1; }; }\n}\n))

    assert_equal ["a: takes no values", "a: no property y=", "a: takes no children", "b: 2 values, not 1 to 1"],
      found.faults(%(a "x" y=1 {\n  c\n}\nb #true #false\n))
  end

  def test_reads_a_node_with_no_name_as_every_node_of_its_level_and_a_prop_with_no_key_as_every_property
    found = schema(%(document {\n  node a {\n    children { node { max 2; value; prop { type string; }; }; }\n  }\n}\n))

    assert_empty found.faults(%(a {\n  b 1 x="y"\n  c\n}\n))
    assert_equal ["a > b: x= is not a string", "a > any node: 3 of it, not 0 to 2"], found.faults(%(a {\n  b x=1\n  c\n  d\n}\n))
  end

  def test_checks_a_property_by_its_own_prop_and_by_the_prop_with_no_key
    found = schema(%(document {\n  node a {\n    prop b { enum x; }\n    prop { type string; }\n  }\n}\n))

    assert_equal ["a: b= is not one of [\"x\"]", "a: c= is not a string"], found.faults(%(a b="y" c=1\n))
  end

  def test_gives_a_children_node_with_ref_the_nodes_of_the_one_whose_id_it_names
    found = schema(%(document {\n  node a {\n    children id=inner { node b { children ref=#"[id="inner"]"#; }; }\n  }\n}\n))

    assert_empty found.faults(%(a {\n  b {\n    b {\n      b\n    }\n  }\n}\n))
    assert_equal ["a > b > b > c: no such node"], found.faults(%(a {\n  b {\n    b {\n      c\n    }\n  }\n}\n))
  end

  def test_reads_patterns_as_ruby_and_ecmascript_read_them_alike
    assert_equal(/\Ax[.$^]\z/, KdlSchema::Pattern.compile("^x[.$^]$"))
    assert_match(/\. differs between Ruby and ECMAScript/, assert_raises(KdlSchema::Unread) { KdlSchema::Pattern.compile("a.b") }.message)
    assert_raises(KdlSchema::Unread) { KdlSchema::Pattern.compile("\\sx") }
    assert_raises(KdlSchema::Unread) { KdlSchema::Pattern.compile("(?i)x") }
  end

  def test_refuses_what_it_does_not_read
    {
      %(document {\n  node a { format date; }\n}\n) => /does not read format/,
      %(document {\n  node a { value; value; }\n}\n) => /reads one value node, not 2/,
      %(document {\n  node a\n  node a\n}\n) => /defined twice/,
      %(document {\n  node a { children { node; node b; }; }\n}\n) => /no name stands beside named ones/,
      %(document {\n  node a { children ref=#"[id="x"]"#; }\n}\n) => /reads only \[id="NAME"\]/,
      %(document {\n  node a { children ref="a > b"; }\n}\n) => /reads only \[id="NAME"\]/,
      %(document {\n  node a { prop b; prop b; }\n}\n) => /prop b: defined twice/,
      %(document\ndocument\n) => /the schema's one node is document/,
    }.each do |text, refusal|
      assert_match refusal, assert_raises(KdlSchema::Unread) { schema(text) }.message, text
    end
  end
end
