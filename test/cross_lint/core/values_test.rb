# frozen_string_literal: true

require "test_helper"

module CrossLint
  # The value objects of the core that have behavior beyond their fields.
  class CoreValuesTest < Minitest::Test
    include Core

    def test_a_violation_and_a_rule_line_explain_themselves_with_their_detail_and_arguments_only_when_they_have_some
      violation = Violation.new(plugin: "tests", policy: "p", artifact: "a.md", role: "doc", message: "no title", severity: :error, detail: nil)
      rules = [PolicyRule.new(name: "titled", arguments: {}, severity: nil, place: Place.new(file: "plugin.kdl", nodes: [%(rule "titled")])), PolicyRule.new(name: "piece-exists", arguments: { "piece" => "note" }, severity: nil, place: Place.new(file: "plugin.kdl", nodes: [%(rule "piece-exists")]))]

      assert_equal ["error: no title", %(warning: no title, with detail "title")], [violation, violation.with(severity: :warning, detail: "title")].map(&:explanation)
      assert_equal ["titled", %(piece-exists piece="note")], rules.map(&:explanation)
    end

    def test_a_command_flag_is_written_as_the_usage_spec_writes_one_with_each_name_it_takes_and_no_more_than_its_help
      flag = CommandFlag.new(short: "s", long: "since", value: "rev", help: "H", place: Place.new(file: "plugin.kdl", nodes: ["flag"]))
      bare = CommandFlag.new(short: nil, long: "dry-run", value: nil, help: "H", place: Place.new(file: "plugin.kdl", nodes: ["flag"]))

      assert_equal [["--since <rev>", ["--since", "-s"]], ["--dry-run", ["--dry-run"]]], [flag, bare].map { |each| [each.usage, each.names] }
      assert_equal [[nil, nil, nil]] * 2, [flag, bare].map { |each| [each.long_help, each.choices, each.default] }
      given = CommandFlag.new(short: nil, long: "mode", value: "m", help: "H", place: Place.new(file: "plugin.kdl", nodes: ["flag"]), long_help: "Long", choices: %w[a b], default: "a")

      assert_equal ["Long", %w[a b], "a"], [given.long_help, given.choices, given.default]
    end

    def test_a_command_declares_no_flag_unless_given
      assert_equal [], CommandDeclaration.new(name: "update", help: "H", place: Place.new(file: "plugin.kdl", nodes: [%(command "update")])).flags
    end

    def test_an_artifact_declaration_has_no_key_isnt_optional_and_may_match_dot_named_files_unless_given
      declaration = ArtifactDeclaration.new(name: "doc", primary: PathPattern.new(source: "{path}.md"), pieces: [], place: Place.new(file: "plugin.kdl", nodes: [%(artifact "doc")]))

      assert_equal [nil, false, true], [declaration.key, declaration.optional, declaration.dotfiles]
    end

    def test_a_policy_names_each_piece_its_condition_and_rules_name_once
      exists = -> (name) { Condition::PieceExists.new(piece: name, place: Place.new(file: "plugin.kdl", nodes: ["when piece-exists"])) }
      rule = -> (arguments) { PolicyRule.new(name: "r", arguments:, severity: nil, place: Place.new(file: "plugin.kdl", nodes: [%(rule "r")])) }
      policy = Policy.new(name: "p", applies_to: nil, condition: Condition::All.new(conditions: [exists.call("stub"), exists.call("css")], place: Place.new(file: "plugin.kdl", nodes: ["all"])),
        rules: [rule.call({ "piece" => "stub" }), rule.call({}), rule.call({ "piece" => "spec" })], place: Place.new(file: "plugin.kdl", nodes: [%(policy "p")]))

      assert_equal %w[stub css spec], policy.pieces
      assert_equal ["spec"], policy.with(condition: nil, rules: [rule.call({ "piece" => "spec" })]).pieces
    end

    def test_a_plugin_applies_a_policy_to_what_its_applies_to_names_or_else_to_each_artifact_with_its_pieces
      declaration = -> (name, *pieces) do
        ArtifactDeclaration.new(name:, primary: PathPattern.new(source: "{path}.#{name}"), place: Place.new(file: "plugin.kdl", nodes: ["artifact #{name.dump}"]),
          pieces: pieces.map { |piece| PieceDeclaration.new(name: piece, pattern: PathPattern.new(source: "{path}.#{piece}"), place: Place.new(file: "plugin.kdl", nodes: ["piece #{piece.dump}"])) })
      end
      manifest = Manifest.new(file: "plugin.kdl", artifacts: [declaration.call("a", "spec"), declaration.call("b"), declaration.call("c", "spec", "stub")],
        policies: [], rules: [], helpers: [])
      plugin = Plugin.new(name: "tests", folder: "/tests", listing: ListedPlugin.new(name: "./tests", ref: nil, settings: [], place: Place.new(file: ".config/crosslint/config.kdl", nodes: [%(plugin "./tests")])), manifest:)
      rule = PolicyRule.new(name: "piece-exists", arguments: { "piece" => "spec" }, severity: nil, place: Place.new(file: "plugin.kdl", nodes: [%(rule "piece-exists")]))
      policy = Policy.new(name: "p", applies_to: nil, condition: nil, rules: [rule], place: Place.new(file: "plugin.kdl", nodes: [%(policy "p")]))

      assert_equal [%w[tests a], %w[tests c]], plugin.targets(policy)
      assert_equal [%w[tests c]], plugin.targets(policy.with(condition: Condition::PieceExists.new(piece: "stub", place: Place.new(file: "plugin.kdl", nodes: ["when piece-exists"]))))
      assert_equal [%w[tests b]], plugin.targets(policy.with(applies_to: AppliesTo.new(artifact: "b", place: Place.new(file: "plugin.kdl", nodes: [%(applies-to "b")]))))
      assert_equal [%w[other b]], plugin.targets(policy.with(applies_to: AppliesTo.new(artifact: "other/b", place: Place.new(file: "plugin.kdl", nodes: [%(applies-to "other/b")]))))
    end

    def test_a_place_says_its_file_and_its_line_where_it_has_one
      assert_equal ["plugin.kdl:2", "plugin.kdl"], [Place.new(file: "plugin.kdl", line: 2).to_s, Place.new(file: "plugin.kdl").to_s]
    end

    def test_a_mistake_says_its_place
      mistake = Mistake.new("unknown", place: Place.new(file: "plugin.kdl", line: 2))

      assert_equal ["plugin.kdl:2", "plugin.kdl", 2], [mistake.location, mistake.file, mistake.line]
    end

    def test_a_mistake_names_where_it_is
      assert_equal ["plugin.kdl:2", "unknown"], [Mistake.new("unknown", place: Place.new(file: "plugin.kdl", line: 2)).location, Mistake.new("unknown").message]
      assert_equal "plugin.kdl", Mistake.new("x", place: Place.new(file: "plugin.kdl")).location
      assert_equal "", Mistake.new("x").location
    end

    def test_a_mistake_stands_for_itself_alone
      mistake = Mistake.new("is wrong")

      assert_equal [mistake], mistake.all
    end

    def test_one_mistake_stands_alone_and_several_are_listed_together
      first = Mistake.new("is wrong", place: Place.new(file: "a.json"))
      second = Mistake.new("is wrong too", place: Place.new(file: "b.json", line: 3))

      assert_same first, Mistakes.of([first])
      many = Mistakes.of([first, second])

      assert_kind_of Mistake, many
      assert_equal [[first, second], "2 mistakes: a.json: is wrong; b.json:3: is wrong too", nil, nil], [many.all, many.message, many.file, many.line]
    end

    def test_a_list_of_mistakes_gives_what_an_attempt_gives_and_keeps_each_mistake_one_raised_in_order
      first = Mistake.new("is wrong")
      nested = [Mistake.new("is wrong too"), Mistake.new("and this")]
      last = Mistake.new("and that")
      list = Mistakes::List.new
      given = [list.attempt { 1 }, list.attempt { raise first }, list.attempt { raise Mistakes.new(nested) }]
      list << last
      list.concat([first])
      raised = assert_raises(Mistakes) { list.raise_any }

      assert_equal [1, nil, nil], given
      assert_equal [first, *nested, last, first], raised.all
    end

    def test_a_list_of_mistakes_raises_nothing_when_it_has_none_and_the_mistake_alone_when_it_has_one
      list = Mistakes::List.new

      assert_nil list.raise_any
      only = Mistake.new("is wrong")
      list << only

      assert_same only, assert_raises(Mistake) { list.raise_any }
    end

    def test_spelling_names_the_nearest_known_word
      assert_equal "files", Spelling.nearest("file", ["files", "piece"])
      assert_nil Spelling.nearest("zzz", ["files"])
      assert_equal %(unknown node "file", did you mean "files"?), Spelling.unknown("node", "file", ["files"])
      assert_equal %(unknown node "zzz"; there are none), Spelling.unknown("node", "zzz", [])
      assert_equal %(unknown node "zzz"; it takes none), Spelling.unknown("node", "zzz", [], none: "it takes none")
      assert_equal %(unknown node "\\u00E9"; expected "a"), Spelling.unknown("node", "é", ["a"])
    end

    def test_spelling_lists_words_as_in_a_sentence
      assert_equal ["a", "a or b", "a, b, or c", "a, b, c, or d"], [["a"], %w[a b], %w[a b c], %w[a b c d]].map { |words| Spelling.list(words) }
    end

    def test_a_condition_holds_its_piece_conditions
      a = Condition::PieceExists.new(piece: "a", place: Place.new(file: "plugin.kdl", nodes: ["when piece-exists"]))
      b = Condition::PieceExists.new(piece: "b", place: Place.new(file: "plugin.kdl", nodes: ["when piece-exists"]))
      c = Condition::PieceExists.new(piece: "c", place: Place.new(file: "plugin.kdl", nodes: ["when piece-exists"]))
      condition = Condition::All.new(conditions: [a, Condition::Not.new(condition: Condition::Any.new(conditions: [b, c], place: Place.new(file: "plugin.kdl", nodes: ["any"])), place: Place.new(file: "plugin.kdl", nodes: ["not"]))], place: Place.new(file: "plugin.kdl", nodes: ["all"]))

      assert_equal [a, b, c], condition.piece_conditions
      assert_equal [b, c], Condition::Any.new(conditions: [Condition::All.new(conditions: [b, c], place: Place.new(file: "plugin.kdl", nodes: ["all"]))], place: Place.new(file: "plugin.kdl", nodes: ["any"])).piece_conditions
      assert_equal [a], a.piece_conditions
    end

    def test_the_line_of_a_piece_with_several_matches_is_that_of_its_first
      assert_equal 3, Piece.new(name: "test", path: "a_test.rb", exists: true, lines: [3, 7]).line
    end

    def test_an_artifact_finds_its_piece_by_name
      test = PieceDeclaration.new(name: "test", pattern: PathPattern.new(source: "test/{path}_test.rb"), place: Place.new(file: "plugin.kdl", nodes: [%(piece "test")]))
      sig = PieceDeclaration.new(name: "sig", pattern: PathPattern.new(source: "sig/{path}.rbs"), place: Place.new(file: "plugin.kdl", nodes: [%(piece "sig")]))
      artifact = ArtifactDeclaration.new(name: "ruby-file", primary: PathPattern.new(source: "lib/{path}.rb"), pieces: [test, sig], place: Place.new(file: "plugin.kdl", nodes: [%(artifact "ruby-file")]))

      assert_equal [test, sig, nil], %w[test sig stub].map { |name| artifact.piece(name) }
    end

    def test_a_listed_plugin_is_local_shared_or_built_in_by_its_name
      kinds = [".config/x", "./x", "/x", "https://github.com/o/r", "debt", "http://example.com/x", "x/.y"].map do |name|
        ListedPlugin.new(name:, ref: nil, settings: [], place: Place.new(file: ".config/crosslint/config.kdl", nodes: ["plugin #{name.dump}"])).kind
      end

      assert_equal %i[local local local shared built_in built_in built_in], kinds
    end

    def test_a_listed_plugin_is_shared_by_its_kind_or_when_the_port_accepts_its_name
      https = Adapters::MemorySharedPlugins.new(err: StringIO.new)
      files = Adapters::MemorySharedPlugins.new(err: StringIO.new, schemes: ["file://"])
      shared = [".config/x", "file:///x", "https://example.com/o/r", "debt"].map do |name|
        listing = ListedPlugin.new(name:, ref: nil, settings: [], place: Place.new(file: ".config/crosslint/config.kdl", nodes: ["plugin #{name.dump}"]))
        [listing.shared?(https), listing.shared?(files)]
      end

      assert_equal [[false, false], [false, true], [true, true], [false, false]], shared
    end

    def test_a_local_plugin_is_never_shared_whatever_the_port_accepts
      everything = Adapters::MemorySharedPlugins.new(err: StringIO.new, schemes: [""])

      assert_equal [false, true], ["./x", "x"].map { |name| ListedPlugin.new(name:, ref: nil, settings: [], place: Place.new(file: ".config/crosslint/config.kdl", nodes: ["plugin #{name.dump}"])).shared?(everything) }
    end

    def test_the_built_in_rules
      assert_equal [["piece-exists", ["piece"], :error], ["piece-absent", ["piece"], :error]],
        BuiltInRule::ALL.map { |rule| [rule.name, rule.arguments, rule.severity] }
      assert_equal BuiltInRule::ALL.last, BuiltInRule.named("piece-absent")
      assert_nil BuiltInRule.named("piece")
    end

    def test_a_project_lists_the_ruby_rules_no_policy_of_their_plugin_runs
      used = RuleDeclaration.new(name: "used", ruby: "a.rb", place: Place.new(file: "plugin.kdl", nodes: [%(rule "used")]))
      unused = RuleDeclaration.new(name: "unused", ruby: "b.rb", place: Place.new(file: "plugin.kdl", nodes: [%(rule "unused")]))
      policy = Policy.new(name: "p", applies_to: AppliesTo.new(artifact: "a", place: Place.new(file: "plugin.kdl", nodes: [%(applies-to "a")])), condition: nil,
        rules: [PolicyRule.new(name: "used", arguments: {}, severity: nil, place: Place.new(file: "plugin.kdl", nodes: [%(rule "used")]))], place: Place.new(file: "plugin.kdl", nodes: [%(policy "p")]))
      one = plugin("one", Manifest.new(file: "one/plugin.kdl", artifacts: [], policies: [policy], rules: [used, unused], helpers: []))
      two = plugin("two", Manifest.new(file: "two/plugin.kdl", artifacts: [], policies: [], rules: [used], helpers: []))
      configuration = Configuration.new(file: ".config/crosslint/config.kdl", plugins: [one.listing, two.listing], policies: [],
        warnings: nil, verbosity: nil)
      project = Project.new(root: "/app", configuration:, plugins: [one, two])

      assert_equal [[one, unused], [two, used]], project.unused_rules
    end

    private def plugin(name, manifest)
      Plugin.new(name:, folder: "/app/#{name}", listing: ListedPlugin.new(name: "./#{name}", ref: nil, settings: [], place: Place.new(file: ".config/crosslint/config.kdl", nodes: [%(plugin "./#      ")])), manifest:)
    end
  end
end
