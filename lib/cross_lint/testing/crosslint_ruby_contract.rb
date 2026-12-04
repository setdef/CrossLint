# frozen_string_literal: true

module CrossLint
  module Testing
    module CrossLintRubyContract
      def test_puts_a_files_constants_in_the_namespace_it_is_given
        namespace = Module.new
        crosslint_ruby_port({ "tests/rules/a.rb" => "class NamesClass < CrossLint::Rule\nend\n" }).load(ruby_plugin("tests"), "rules/a.rb", manifest_place("tests", 3), namespace)

        assert_operator namespace.const_get(:NamesClass, false), :<, CrossLint::Rule
        refute Object.const_defined?(:NamesClass, false)
      end

      def test_keeps_two_plugins_classes_of_one_name_apart
        files = { "one/a.rb" => "class Same < CrossLint::Rule\n  def name = 1\nend\n", "two/a.rb" => "class Same < CrossLint::Rule\n  def name = 2\nend\n" }
        port = crosslint_ruby_port(files)
        found = %w[one two].map do |plugin|
          namespace = Module.new
          port.load(ruby_plugin(plugin), "a.rb", manifest_place(plugin, 3), namespace)
          namespace.const_get(:Same, false).new.name
        end

        assert_equal [1, 2], found
      end

      def test_stops_at_a_file_the_plugins_folder_lacks
        mistake = assert_raises(Core::Mistake) { crosslint_ruby_port({}).load(ruby_plugin("tests"), "rules/missing.rb", manifest_place("tests", 7), Module.new) }

        assert_equal ["tests/plugin.kdl:7", %(no file "rules/missing.rb" in the plugin's folder)], [mistake.location, mistake.message]
      end

      def test_raises_what_the_file_raises
        port = crosslint_ruby_port({ "tests/a.rb" => "raise ArgumentError, \"boom\"\n" })
        error = assert_raises(ArgumentError) { port.load(ruby_plugin("tests"), "a.rb", manifest_place("tests", 3), Module.new) }

        assert_equal "boom", error.message
      end

      private def manifest_place(name, line) = Core::Place.new(file: "#{name}/plugin.kdl", line:)

      private def ruby_plugin(name)
        manifest = Core::Manifest.new(file: "#{name}/plugin.kdl", artifacts: [], policies: [], rules: [], helpers: [])
        listing = Core::ListedPlugin.new(name: "./#{name}", ref: nil, settings: [], place: Core::Place.new(file: ".config/crosslint/config.kdl", line: 1))
        Core::Plugin.new(name:, folder: File.join(plugin_base, name), listing:, manifest:)
      end
    end
  end
end
