# frozen_string_literal: true

require "test_helper"

class MemoryConfigurationTest < Minitest::Test
  include CrossLint::Testing::ConfigurationContract

  FILE = ".config/crosslint/config.kdl"

  def configuration_port(projects, broken: nil, minimum: {})
    held = projects.to_h do |project, plugins|
      listed = plugins.map { |name| CrossLint::Core::ListedPlugin.new(name:, ref: nil, settings: [], place: CrossLint::Core::Place.new(file: FILE, nodes: [%(plugin "#{name}")])) }
      [folder(project), CrossLint::Core::Configuration.new(file: FILE, plugins: listed, policies: [], warnings: nil, verbosity: nil)]
    end
    held[folder(broken)] = CrossLint::Core::Mistake.new("unknown node", place: CrossLint::Core::Place.new(file: FILE)) if broken
    minimums = minimum.to_h { |project, text| [folder(project), CrossLint::Core::MinimumVersion.parse(text, place: CrossLint::Core::Place.new(file: FILE, nodes: ["crosslint"]))] }
    CrossLint::Adapters::MemoryConfiguration.new(held, minimums:)
  end

  def example_configuration_port
    core = CrossLint::Core
    plugins = [
      core::ListedPlugin.new(name: "https://github.com/OWNER/REPO", ref: "v1.2.0", settings: [], place: core::Place.new(file: FILE, nodes: [%(plugin "https://github.com/OWNER/REPO")])),
      core::ListedPlugin.new(name: "angular", ref: nil, place: core::Place.new(file: FILE, nodes: [%(plugin "angular")]), settings: [
        core::Setting.new(name: "src-dir", arguments: ["src"], properties: {}, children: [], place: core::Place.new(file: FILE, nodes: [%(plugin "angular"), %(src-dir "src")])),
        core::Setting.new(name: "role", arguments: ["store"], properties: { "files" => "{path}.store.ts" }, place: core::Place.new(file: FILE, nodes: [%(plugin "angular"), %(role "store")]),
          children: [core::Setting.new(name: "expects", arguments: ["spec"], properties: {}, children: [], place: core::Place.new(file: FILE, nodes: [%(plugin "angular"), %(role "store"), %(expects "spec")]))]),
      ]),
      core::ListedPlugin.new(name: ".config/crosslint/signatures", ref: nil, settings: [], place: core::Place.new(file: FILE, nodes: [%(plugin ".config/crosslint/signatures")])),
    ]
    policies = [
      core::PolicySetting.new(name: "angular/prefer-css-over-scss", enabled: nil, severity: :error, place: core::Place.new(file: FILE, nodes: [%(policy "angular/prefer-css-over-scss")])),
      core::PolicySetting.new(name: "angular/spec-exists", enabled: nil, severity: :warning, place: core::Place.new(file: FILE, nodes: [%(policy "angular/spec-exists")])),
      core::PolicySetting.new(name: "signatures/has-test", enabled: false, severity: nil, place: core::Place.new(file: FILE, nodes: [%(policy "signatures/has-test")])),
    ]
    configuration = core::Configuration.new(file: FILE, plugins:, policies:, warnings: :error, verbosity: :silent)
    CrossLint::Adapters::MemoryConfiguration.new({ folder("example") => configuration })
  end

  def folder(path) = File.join("/memory", path)

  def root_outside = nil

  def test_holds_no_project_unless_it_is_given_some
    port = CrossLint::Adapters::MemoryConfiguration.new
    mistake = assert_raises(CrossLint::Core::Mistake) { port.read("/memory/app") }

    assert_nil port.find_root("/memory/app")
    assert_equal [FILE, "doesn't exist"], [mistake.file, mistake.message]
  end

  def test_raises_a_mistake_of_any_kind_it_holds
    kind = Class.new(CrossLint::Core::Mistake)
    port = CrossLint::Adapters::MemoryConfiguration.new({ "/memory/app" => kind.new("broken") })

    assert_raises(kind) { port.read("/memory/app") }
  end

  def test_sets_the_ref_of_the_listing_with_the_path_it_is_given_and_keeps_every_path
    url = "https://github.com/OWNER/REPO"
    listed = %w[plugins/a plugins/b].map.with_index(1) { |path, line| CrossLint::Core::ListedPlugin.new(name: url, ref: "v1.0.0", path:, settings: [], place: CrossLint::Core::Place.new(file: FILE, nodes: ["plugin #{url.dump}"])) }
    port = CrossLint::Adapters::MemoryConfiguration.new({
"/memory/app" => CrossLint::Core::Configuration.new(file: FILE, plugins: listed, policies: [],
  warnings: nil, verbosity: nil),
})
    port.set_refs("/memory/app", { [url, "plugins/b"] => "v1.1.0" })

    assert_equal [["v1.0.0", "plugins/a"], ["v1.1.0", "plugins/b"]], port.read("/memory/app").plugins.map { |plugin| [plugin.ref, plugin.path] }
  end

  def test_names_the_file_it_is_given
    assert_equal "crosslint.json", CrossLint::Adapters::MemoryConfiguration.new(file: "crosslint.json").file
    assert_equal FILE, CrossLint::Adapters::MemoryConfiguration.new.file
  end
end
