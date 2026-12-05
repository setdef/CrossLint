# frozen_string_literal: true

require "test_helper"
require "rbconfig"
require "ruby_warnings"

# test/ruby_warnings.rb, which fails a run of the tests on a Ruby warning
# about a file of the project. The catch is first tried on its own, with
# messages, and then installed in a Ruby of its own, since only a process
# that ends can show that it fails.
class RubyWarningsTest < Minitest::Test
  def setup
    @root = Dir.mktmpdir("crosslint-warnings")
    @gems = Dir.mktmpdir("crosslint-warnings-gems")
    @catch = RubyWarnings.new(root: @root, start: @gems)
  end

  def teardown
    FileUtils.rm_rf([@root, @gems])
  end

  def test_keeps_a_warning_about_a_file_in_each_folder_of_the_project
    messages = RubyWarnings::FOLDERS.map { |folder| "#{@root}/#{folder}/a.rb:3: warning: unused variable - x\n" }

    messages.each { |message| @catch.record(message) }

    assert_equal messages.map(&:chomp), @catch.caught
  end

  def test_leaves_out_a_warning_about_a_gem_or_about_rubys_own_file
    @catch.record("#{@gems}/gems/rainbow-3.1.1/lib/rainbow.rb:3: warning: method redefined; discarding old color\n")
    @catch.record("#{RbConfig::CONFIG.fetch('rubylibdir')}/set.rb:3: warning: assigned but unused variable - x\n")

    assert_empty @catch.caught
  end

  def test_leaves_out_a_folder_that_only_starts_with_the_name_of_a_folder_of_the_project
    @catch.record("#{@root}/library/a.rb:3: warning: unused variable - x\n")
    @catch.record("#{@root}/vendor/bundle/gems/a.rb:3: warning: unused variable - x\n")

    assert_empty @catch.caught
  end

  def test_leaves_out_a_warning_that_names_no_file
    @catch.record("warning: Ruby's own message\n")
    @catch.record("a message that is no warning\n")

    assert_empty @catch.caught
  end

  def test_reads_a_relative_path_from_the_folder_the_process_started_in
    inside = RubyWarnings.new(root: @root, start: @root)
    inside.record("lib/a.rb:3: warning: unused variable - x\n")
    outside = RubyWarnings.new(root: @root, start: @gems)
    outside.record("lib/a.rb:3: warning: unused variable - x\n")

    assert_equal ["lib/a.rb:3: warning: unused variable - x"], inside.caught
    assert_empty outside.caught
  end

  def test_finishing_prints_every_warning_with_its_file_and_line_and_fails
    @catch.record("#{@root}/lib/a.rb:3: warning: unused variable - x\n")
    @catch.record("#{@root}/test/b.rb:9: warning: method redefined; discarding old y\n")
    out = StringIO.new

    assert_raises(SystemExit) { @catch.finish(out:) }

    assert_equal "Ruby warned 2 times about the project's files (lib, exe, tasks, test, plugins). Fix the cause of each:\n  " \
      "#{@root}/lib/a.rb:3: warning: unused variable - x\n  #{@root}/test/b.rb:9: warning: method redefined; discarding old y\n", out.string
  end

  def test_finishing_with_no_warning_prints_nothing_and_does_not_fail
    out = StringIO.new

    @catch.finish(out:)

    assert_empty out.string
  end

  def test_a_run_fails_on_a_warning_ruby_gives_about_a_file_of_the_project
    write(@root, "lib/redefines.rb", "def twice = 1\ndef twice = 2\n")

    output, status = run_ruby("load File.join(ARGV.first, 'lib/redefines.rb')")

    refute_predicate status, :success?
    assert_includes output, "#{@root}/lib/redefines.rb:2: warning: method redefined; discarding old twice"
    assert_includes output, "Ruby warned 1 time about the project's files"
  end

  def test_a_run_catches_a_warning_ruby_gives_while_a_file_of_the_project_loads
    write(@root, "lib/redefines.rb", "def twice = 1\ndef twice = 2\n")

    output, status = run_ruby("$LOAD_PATH.unshift(File.join(ARGV.first, 'lib')); require 'redefines'")

    refute_predicate status, :success?
    assert_includes output, "/lib/redefines.rb:2: warning: method redefined"
    assert_includes output, "Ruby warned 1 time about the project's files"
  end

  def test_a_run_passes_when_the_only_warning_is_about_a_gem
    write(@gems, "gems/noisy/lib/noisy.rb", "def twice = 1\ndef twice = 2\n")

    output, status = run_ruby("load File.join(ARGV.last, 'gems/noisy/lib/noisy.rb')")

    assert_predicate status, :success?, output
    assert_includes output, "#{@gems}/gems/noisy/lib/noisy.rb:2: warning: method redefined"
    refute_includes output, "Ruby warned"
  end

  private def run_ruby(code)
    catching = File.join(TestHelper::ROOT, "test", "ruby_warnings.rb")
    script = "require #{catching.inspect}; RubyWarnings.install(root: ARGV.first); #{code}"
    output, status = Open3.capture2e(RbConfig.ruby, "-w", "-e", script, @root, @gems)
    [output, status]
  end
end
