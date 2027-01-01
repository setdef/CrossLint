# frozen_string_literal: true

require "test_helper"

module CrossLint
  class MemoryPluginManifestsTest < Minitest::Test
    include Testing::PluginManifestsContract
    include Core

    def base = "/memory"

    def manifests_port(example: [], broken: [], minimum: {})
      held = example.to_h { |folder| [File.expand_path(folder, base), example_manifest(folder)] }
      broken.each { |folder| held[File.expand_path(folder, base)] = Mistake.new("unknown node", place: Place.new(file: "#{folder}/plugin.kdl")) }
      minimums = minimum.to_h do |folder, text|
        [File.expand_path(folder, base), Core::MinimumVersion.parse(text, place: Core::Place.new(file: "#{folder}/plugin.kdl", nodes: ["crosslint"]))]
      end
      Adapters::MemoryPluginManifests.new(held, minimums:)
    end

    def test_holds_no_manifest_unless_it_is_given_some
      assert_nil Adapters::MemoryPluginManifests.new.read("/memory", "plugins/x")
    end

    def test_raises_a_mistake_of_any_kind_it_holds
      kind = Class.new(Mistake)
      port = Adapters::MemoryPluginManifests.new({ File.expand_path("/memory/x") => kind.new("broken") })

      assert_raises(kind) { port.read("/memory", "x") }
    end

    def test_names_the_file_it_is_given
      assert_equal "plugin.json", Adapters::MemoryPluginManifests.new(file: "plugin.json").file
      assert_equal "plugin.kdl", Adapters::MemoryPluginManifests.new.file
    end

    private def example_manifest(folder)
      pieces = [
        PieceDeclaration.new(name: "signature", pattern: PathPattern.new(source: "sig/{path}.rbs"), place: Place.new(file: "plugin.kdl", nodes: [%(artifact "ruby-file"), %(piece "signature")])),
        PieceDeclaration.new(name: "test", pattern: PathPattern.new(source: "test/{path}_test.rb"), place: Place.new(file: "plugin.kdl", nodes: [%(artifact "ruby-file"), %(piece "test")])),
  ]
      artifact = ArtifactDeclaration.new(name: "ruby-file", primary: PathPattern.new(source: "lib/{path}.rb"), pieces:, place: Place.new(file: "plugin.kdl", nodes: [%(artifact "ruby-file")]))
      Manifest.new(file: folder.empty? ? "plugin.kdl" : "#{folder}/plugin.kdl", artifacts: [artifact], policies: example_policies,
        rules: [RuleDeclaration.new(name: "names-class", ruby: "rules/names_class.rb", place: Place.new(file: "plugin.kdl", nodes: [%(rule "names-class")]))],
        helpers: [HelperDeclaration.new(name: "members", command: "node", file: "helpers/members.mjs", place: Place.new(file: "plugin.kdl", nodes: [%(helper "members")]))],
        step_policies: [StepPolicy.new(name: "has-debt", place: Place.new(file: "plugin.kdl", nodes: [%(policy "has-debt")]))],
        settings: [SettingDeclaration.new(name: "file", place: Place.new(file: "plugin.kdl", nodes: [%(setting "file")])), SettingDeclaration.new(name: "report-entries", place: Place.new(file: "plugin.kdl", nodes: [%(setting "report-entries")]))],
        commands: [CommandDeclaration.new(name: "update", help: "Rewrite the debt file to list the current violations", place: Place.new(file: "plugin.kdl", nodes: [%(command "update")]))], steps: [StepDeclaration.new(name: "track-debt", place: Place.new(file: "plugin.kdl", nodes: [%(step "track-debt")]))])
    end

    private def example_policies
      applies = AppliesTo.new(artifact: "ruby-file", place: Place.new(file: "plugin.kdl", nodes: [%(applies-to "ruby-file")]))
      signature = Condition::PieceExists.new(piece: "signature", place: Place.new(file: "plugin.kdl", nodes: ["when piece-exists"]))
      test = Condition::PieceExists.new(piece: "test", place: Place.new(file: "plugin.kdl", nodes: ["when piece-exists"]))
      inner = test.with(place: Place.new(file: "plugin.kdl", nodes: [%(policy "names-match"), "when not", %(piece-exists "test")]))
      [
        Policy.new(name: "has-signature", applies_to: applies, condition: nil, place: Place.new(file: "plugin.kdl", nodes: [%(policy "has-signature")]),
          rules: [PolicyRule.new(name: "piece-exists", arguments: { "piece" => "signature" }, severity: :warning, place: Place.new(file: "plugin.kdl", nodes: [%(policy "has-signature"), %(rule "piece-exists")]))]),
        Policy.new(name: "names-match", applies_to: applies, place: Place.new(file: "plugin.kdl", nodes: [%(policy "names-match")]),
          condition: Condition::Not.new(condition: inner, place: Place.new(file: "plugin.kdl", nodes: [%(policy "names-match"), "when not"])),
          rules: [PolicyRule.new(name: "names-class", arguments: {}, severity: nil, place: Place.new(file: "plugin.kdl", nodes: [%(policy "names-match"), %(rule "names-class")]))]),
        Policy.new(name: "covered", applies_to: applies, place: Place.new(file: "plugin.kdl", nodes: [%(policy "covered")]),
          condition: Condition::All.new(conditions: [signature, test], place: Place.new(file: "plugin.kdl", nodes: ["all"])),
          rules: [PolicyRule.new(name: "piece-exists", arguments: { "piece" => "test" }, severity: :error, place: Place.new(file: "plugin.kdl", nodes: [%(policy "covered"), %(rule "piece-exists")]))]),
        Policy.new(name: "either", applies_to: applies, place: Place.new(file: "plugin.kdl", nodes: [%(policy "either")]),
          condition: Condition::Any.new(conditions: [signature, Condition::Not.new(condition: test, place: Place.new(file: "plugin.kdl", nodes: ["not"]))], place: Place.new(file: "plugin.kdl", nodes: ["any"])),
          rules: [PolicyRule.new(name: "piece-absent", arguments: { "piece" => "signature" }, severity: nil, place: Place.new(file: "plugin.kdl", nodes: [%(policy "either"), %(rule "piece-absent")]))]),
      ]
    end
  end
end
