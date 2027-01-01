# frozen_string_literal: true

require "test_helper"

module CrossLint
  # CrossLint::Artifacts, which the Ruby of a helper that declares
  # artifacts inherits from.
  class ArtifactsTest < Minitest::Test
    include Core

    def setup
      @declarer = Artifacts.new
      @declarer.instance_variable_set(:@crosslint_place, Place.new(file: "plugin.kdl", nodes: ["artifacts"]))
    end

    def test_declares_an_artifact_inside_the_node_that_names_its_file
      declared = @declarer.artifact("component", primary: "src/{path}.component.ts", pieces: { "spec" => "src/{path}.component.spec.ts" },
        key: "{path}", optional: true, dotfiles: false)

      assert_equal ArtifactDeclaration.new(name: "component", primary: PathPattern.new(source: "src/{path}.component.ts"), place: Place.new(file: "plugin.kdl", nodes: ["artifacts", %(artifact "component")]),
        pieces: [PieceDeclaration.new(name: "spec", pattern: PathPattern.new(source: "src/{path}.component.spec.ts"), place: Place.new(file: "plugin.kdl", nodes: ["artifacts", %(artifact "component"), %(piece "spec")]))],
        key: PathPattern.new(source: "{path}"), optional: true, dotfiles: false), declared
    end

    def test_declares_an_artifact_with_no_pieces_no_key_not_optional_and_dot_named_files_unless_given
      assert_equal ArtifactDeclaration.new(name: "doc", primary: PathPattern.new(source: "{path}.md"), pieces: [], place: Place.new(file: "plugin.kdl", nodes: ["artifacts", %(artifact "doc")])),
        @declarer.artifact("doc", primary: "{path}.md")
    end

    # The KDL reader gives a setting's strings as a kind of String.
    def test_declares_an_artifact_from_strings_of_a_kind_of_string
      kind = Class.new(String)
      declared = @declarer.artifact(kind.new("doc"), primary: kind.new("{path}.md"), pieces: Class.new(Hash)[kind.new("note") => kind.new("{path}.txt")],
        key: kind.new("{path}"))

      assert_equal [["doc", "{path}.md", "note", "{path}.txt", "{path}"]],
        [[declared.name, declared.primary.source, declared.pieces.first.name, declared.pieces.first.pattern.source, declared.key.source]]
    end

    def test_refuses_an_artifact_it_cant_declare
      {
        -> { @declarer.artifact(:doc, primary: "{path}.md") } => "declared an artifact named :doc, which is no string",
        -> { @declarer.artifact("doc", primary: 3) } => %(declared artifact "doc" with the pattern 3, which is no string),
        -> { @declarer.artifact("doc", primary: "{pth}.md") } =>
          %(declared artifact "doc" with a path pattern "{pth}.md" has unknown placeholder "{pth}", did you mean "{path}"?),
        -> { @declarer.artifact("doc", primary: "{path}.md", key: "") } => %(declared artifact "doc" with a path pattern "" is empty),
        -> { @declarer.artifact("doc", primary: "{path}.md", pieces: "a") } => %(declared artifact "doc" with pieces "a", which is no hash),
        -> { @declarer.artifact("doc", primary: "{path}.md", pieces: { a: "b" }) } =>
          %(declared artifact "doc" with a piece named :a, which is no string),
        -> { @declarer.artifact("doc", primary: "{path}.md", pieces: { "a" => nil }) } => %(declared artifact "doc" with the pattern nil, which is no string),
        -> { @declarer.artifact("doc", primary: "{path}.md", optional: "yes") } => %(declared artifact "doc" with optional: "yes", which is neither true nor false),
        -> { @declarer.artifact("doc", primary: "{path}.md", dotfiles: nil) } => %(declared artifact "doc" with dotfiles: nil, which is neither true nor false),
        -> { @declarer.declare([]) } => "has no declare method",
      }.each do |call, message|
        assert_equal message, assert_raises(PluginError, &call).message
      end
    end

    # A helper has the plugin reference's word for a StandardError with a message,
    # and a bare rescue catches nothing else.
    def test_refuses_an_artifact_with_an_error_a_helper_can_rescue_that_says_what_was_wrong
      message = begin
        @declarer.artifact("doc", primary: "{pth}.md")
      rescue => error
        error.message
      end

      assert_equal %(declared artifact "doc" with a path pattern "{pth}.md" has unknown placeholder "{pth}", did you mean "{path}"?), message
    end

    def test_makes_a_mistake_naming_the_configurations_node_for_the_plugin
      mistake = @declarer.mistake("src-dir takes a folder", Setting.new(name: "src-dir", arguments: [], properties: {}, children: [], place: Place.new(file: ".config/crosslint/config.kdl", nodes: [%(plugin "x"), "src-dir"])))

      assert_equal %(.config/crosslint/config.kdl: plugin "x": src-dir takes a folder), mistake.text
    end

    # A plugin's author can't know which private names the base class uses.
    def test_declares_artifacts_when_the_subclass_defines_a_private_method_of_any_name_the_base_class_might_use
      names = %i[pattern problem declared source new match key files pieces]
      subclass = Class.new(Artifacts) do
        private

        names.each { |name| define_method(name) { |*| raise "the subclass's #{name} was called" } }
      end
      declarer = subclass.allocate
      declarer.instance_variable_set(:@crosslint_place, Place.new(file: "plugin.kdl", nodes: ["artifacts"]))

      declared = declarer.artifact("doc", primary: "{path}.md", pieces: { "note" => "{path}.txt" }, key: "{path}")

      assert_equal [PathPattern.new(source: "{path}.md"), PathPattern.new(source: "{path}.txt"), PathPattern.new(source: "{path}")],
        [declared.primary, declared.pieces.first.pattern, declared.key]
      assert_equal "declared artifact \"doc\" with the pattern 3, which is no string",
        assert_raises(PluginError) { declarer.artifact("doc", primary: 3) }.message
    end
  end
end
