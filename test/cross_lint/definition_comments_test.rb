# frozen_string_literal: true

require "test_helper"

module CrossLint
  # The check of this repository's own configuration that no comment sits
  # directly above a definition in lib/, run once on a project of its own that
  # has the check's plugin and a file under lib/ for each case.
  class DefinitionCommentsTest < Minitest::Test
    PLUGIN = ".config/crosslint/definition-comments"

    FLAGGED = {
      "def" => "# Doc.\ndef x = 1\n",
      "def_after_blank_line" => "# Doc.\n\n  def x = 1\n",
      "private_def" => "class A\n  # Doc.\n  private def x = 1\nend\n",
      "macro_def" => "class A\n  # Doc.\n  private_class_method def self.x = 1\nend\n",
      "module_function_def" => "module A\n  # Doc.\n  module_function def x = 1\nend\n",
      "class" => "# Doc.\nclass A; end\n",
      "module" => "# Doc.\nmodule A; end\n",
      "attribute_macro" => "class A\n  # Doc.\n  attr_reader :x\nend\n",
      "data_class" => "# Doc.\nA = Data.define(:x)\n",
      "struct_class" => "# Doc.\nA = Struct.new(:x)\n",
    }.freeze

    UNFLAGGED = {
      "magic_comment" => "# frozen_string_literal: true\nclass A; end\n",
      "comment_in_body" => "def x\n  # Why.\n  y\nend\n",
      "comment_above_statement" => "# Why.\nputs 1\n",
      "trailing_comment" => "y = 1 # Why.\ndef x = 1\n",
    }.freeze

    def setup
      @base = Dir.mktmpdir("crosslint")
      write(@base, ".config/crosslint/config.kdl", %(plugin "#{PLUGIN}"\n))
      write(@base, "#{PLUGIN}/plugin.kdl", File.read(File.join(ROOT, PLUGIN, "plugin.kdl")))
      FLAGGED.merge(UNFLAGGED).each { |name, source| write(@base, "lib/#{name}.rb", source) }
      Open3.capture3("git", "init", "-q", chdir: @base)
    end

    def teardown
      FileUtils.rm_rf(@base)
    end

    def test_flags_a_comment_directly_above_each_kind_of_definition_and_nothing_else
      flagged = App.new.check(@base).violations.map(&:artifact)

      assert_equal FLAGGED.keys.map { |name| "lib/#{name}.rb" }.sort, flagged.sort
    end
  end
end
