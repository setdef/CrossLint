# frozen_string_literal: true

require "minitest/autorun"
require "fileutils"
require "open3"
require "securerandom"
require "stringio"
require "tmpdir"

# CrossLint keeps what it fetches in the user's cache, and Git reads the
# user's home folder. A test gives its own folder to every port it makes,
# and these point the ones it doesn't, and every program a test starts,
# at folders that go with the run, so that a mistake in CrossLint reads and
# writes nowhere in the user's home. Git's
# settings for the tests are in one file, which is all of Git's
# configuration: no system file, and no file in the home folder.
SANDBOX = Dir.mktmpdir("crosslint-sandbox")
SANDBOX_HOME = File.join(SANDBOX, "home")
CACHE = File.join(SANDBOX, "cache")
FileUtils.mkdir_p([SANDBOX_HOME, CACHE])
File.binwrite(File.join(SANDBOX, "gitconfig"), "[user]\n\tname = Test\n\temail = test@example.com\n[commit]\n\tgpgsign = false\n[tag]\n\tgpgsign = false\n" \
  "[core]\n\tautocrlf = false\n[init]\n\tdefaultBranch = main\n")
ENV["HOME"] = ENV["USERPROFILE"] = SANDBOX_HOME
ENV["XDG_CACHE_HOME"] = ENV["LOCALAPPDATA"] = CACHE
ENV["GIT_CONFIG_GLOBAL"] = File.join(SANDBOX, "gitconfig")
ENV["GIT_CONFIG_NOSYSTEM"] = "1"
Minitest.after_run { FileUtils.rm_rf(SANDBOX) }

require "cross_lint"
require "cross_lint/testing"
require_relative "crosslint_ruby"

module TestHelper
  ROOT = File.expand_path("..", __dir__)

  def write(base, path, text)
    full = File.join(base, path)
    FileUtils.mkdir_p(File.dirname(full))
    File.binwrite(full, text)
    full
  end

  # The file URL of the folder `path`.
  def file_url(path) = "file://#{'/' unless path.start_with?('/')}#{path}"

  # A Git repository in `folder` that has `files`, a hash of paths and
  # text, in one commit on the branch main, with `tags` on that commit.
  # Its file URL.
  def repository_at(folder, files, tags: [])
    files.each { |path, text| write(folder, path, text) }
    [%w[init -q -b main], %w[add -A], %w[commit -q -m one], *tags.map { |tag| ["tag", tag] }].each do |arguments|
      _, error, status = Open3.capture3("git", *arguments, chdir: folder)
      raise error unless status.success?
    end
    file_url(folder)
  end

  # Runs the block with a Git setting, in a home folder that goes with
  # the block, that sends the https URL `url` to `origin`, a file URL, so
  # that what asks for `url` reaches no network.
  def rewriting(url, origin)
    Dir.mktmpdir("crosslint-home") do |home|
      File.binwrite(File.join(home, ".gitconfig"), %([url "#{origin}"]\n\tinsteadOf = #{url}\n))
      names = %w[HOME USERPROFILE]
      saved = ENV.values_at(*names)
      names.each { |name| ENV[name] = home }
      begin
        yield
      ensure
        names.zip(saved) { |name, value| ENV[name] = value }
      end
    end
  end

  # The code blocks of `language` in a documentation page, so a test
  # fails when the page and CrossLint disagree.
  def doc_blocks(page, language)
    File.read(File.join(ROOT, page)).scan(/^```#{language}\n(.*?)^```$/m).flatten
  end

  # The one code block of `language` in a documentation page that
  # `containing` matches, found by what it holds and not by where it
  # sits, so that adding or moving an example breaks no test. Fails
  # when the page has none, or more than one, to say which.
  def doc_block(page, language, containing)
    found = doc_blocks(page, language).grep(containing)

    assert_equal 1, found.size, "#{page} should have one #{language} block matching #{containing.inspect}, and has #{found.size}"
    found.first
  end
end

module CrossLint
  # What the tests share that is made of CrossLint's classes.
  module TestObjects
    def fixture_spec = UsageSpec.load(File.join(__dir__, "fixtures", "tool.usage.kdl"))

    # The shipped spec, read once, as CrossLint reads it: reading it takes
    # longer than most tests, and tests ask for it hundreds of times. A spec
    # is built whole and only appended to while it is built, so sharing it
    # is safe.
    def shipped_spec = UsageSpec.shipped

    # What crosslint --version prints when run from this clone, which no
    # build stamped.
    def unstamped_version = "crosslint #{shipped_spec.version}\nno build stamped this copy with a commit or a platform\n#{RUBY_DESCRIPTION}\n"

    # A process tree of this system's kind that holds only the process it is
    # given, so that every process that one starts has left it, as a
    # process that leaves its group does on macOS and Linux. A job object
    # on Windows lets no process leave.
    def shallow_tree
      Class.new(Adapters::ProcessHelpers::TREE) do
        define_method(:initialize) { |pid| @pid = pid }
        define_method(:kill) do
          Process.kill("KILL", @pid)
        rescue SystemCallError
          nil
        end
      end
    end
  end
end

# Fails a test that made no assertion: it passes whatever the code does,
# as a test does whose body a defect of Poka-Yoke Mutation emptied.
module AssertionRequired
  def after_teardown
    super
    flunk "#{name} made no assertion" if passed? && assertions.zero?
  end
end

Minitest::Test.include(TestHelper)
module CrossLint
  Minitest::Test.include(TestObjects)
end
Minitest::Test.prepend(AssertionRequired)

# Leaves out the flaky tests test/quarantine.yml lists, except in rake
# test:quarantined, which runs every test.
require_relative "../tasks/quarantine"
Minitest::Test.singleton_class.prepend(Quarantine.load.leaving_out) unless ENV["CROSSLINT_QUARANTINED"] == "run"
