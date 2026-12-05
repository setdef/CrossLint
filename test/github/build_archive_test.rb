# frozen_string_literal: true

require "test_helper"

# .github/scripts/build-archive.sh's check of the checkout, run from a copy
# of the script in a Git repository of these tests' own, with a bundle of
# the tests' own on the PATH that leaves one archive in build/dist when
# asked to build it for the script's platform.
class BuildArchiveTest < Minitest::Test
  SCRIPTS = File.expand_path("../../.github/scripts", __dir__)

  def setup
    @root = Dir.mktmpdir("build-archive")
    @bin = Dir.mktmpdir("build-archive-bin")
    FileUtils.mkdir_p(File.join(@root, ".github/scripts"))
    FileUtils.cp(%w[build-archive.sh spec-version.sh].map { |name| File.join(SCRIPTS, name) }, File.join(@root, ".github/scripts"))
    FileUtils.mkdir_p(File.join(@root, "tasks"))
    FileUtils.cp(File.expand_path("../../tasks/release_gems.rb", __dir__), File.join(@root, "tasks"))
    File.binwrite(File.join(@root, "Gemfile.lock"), "CHECKSUMS\n  rake (13.4.2)\n")
    File.binwrite(File.join(@root, "crosslint.usage.kdl"), %(name "CrossLint"\nversion "0.4.0"\n))
    File.binwrite(File.join(@root, ".gitignore"), "/build/\n/archives/\n/coverage/\n")
    File.binwrite(File.join(@bin, "bundle"),
      %(#!/usr/bin/env bash\necho "$*" >> "#{File.join(@bin, 'bundle.log')}"\n[ "$*" = "exec rake build[linux-x86_64]" ] || exit 0\nmkdir -p build/dist\necho app > build/dist/CrossLint.tar.gz\n))
    File.chmod(0o755, File.join(@bin, "bundle"))
    git("init", "--quiet")
    git("add", ".")
    git("commit", "--quiet", "-m", "start")
  end

  def teardown
    FileUtils.remove_entry(@root)
    FileUtils.remove_entry(@bin)
  end

  def test_builds_from_a_checkout_whose_tracked_files_are_changed
    File.binwrite(File.join(@root, "crosslint.usage.kdl"), %(name "CrossLint"\nversion "0.5.0"\n))

    status, out, err = run_script

    assert_equal [0, "build-archive.sh: wrote archives/crosslint-0.5.0-linux-x86_64.tar.gz\n", ""], [status.exitstatus, out, err]
  end

  # With vendor/cache there, a plain bundle install copies every gem into it.
  def test_installs_the_gems_without_copying_them_into_vendor_cache
    run_script

    assert_equal ["install --no-cache", "exec rake build[linux-x86_64]"], File.read(File.join(@bin, "bundle.log")).lines(chomp: true)
  end

  def test_refuses_a_checkout_that_holds_a_file_git_ignores_and_lists_it
    FileUtils.mkdir_p(File.join(@root, "coverage"))
    File.binwrite(File.join(@root, "coverage/index.html"), "")

    status, out, err = run_script

    # The message names the folder as the script's shell writes it, which
    # on Windows isn't Ruby's spelling.
    assert_equal [1, "", "is not a fresh checkout; it holds files Git doesn't track:\ncoverage/\n"],
      [status.exitstatus, out, err[/is not a fresh checkout.*/m]]
    assert_match(/\Abuild-archive.sh: \S/, err)
  end

  def test_stops_before_it_builds_when_a_gem_from_a_github_release_cant_be_put_in_vendor_cache
    # The script fetches the file for the platform it runs on.
    File.binwrite(File.join(@root, "Gemfile.lock"), "CHECKSUMS\n  ferro-kdl (0.2.0-#{Gem::Platform.local})\n")

    status, out, err = run_script

    assert_equal [1, ""], [status.exitstatus, out]
    assert_includes err, "tasks/release_gems.rb: Gemfile.lock has no SHA-256 for ferro-kdl-0.2.0-#{Gem::Platform.local}.gem"
    refute_path_exists File.join(@root, "build/dist")
  end

  def test_refuses_a_checkout_that_holds_an_untracked_file
    File.binwrite(File.join(@root, "notes.txt"), "")

    status, _, err = run_script

    assert_equal [1, "notes.txt\n"], [status.exitstatus, err.lines.last]
  end

  private def git(*) = system("git", *, chdir: @root, exception: true)

  private def run_script
    # The script's ruby runs tasks/release_gems.rb, which needs no bundle,
    # so it gets none of the bundle these tests run in.
    env = { "PATH" => [@bin, ENV.fetch("PATH")].join(File::PATH_SEPARATOR), "BUNDLE_PATH" => File.join(@bin, "bundle-path"), "RUBYOPT" => nil, "BUNDLE_GEMFILE" => nil }
    out, err, status = Open3.capture3(env, "bash", ".github/scripts/build-archive.sh", "linux-x86_64", "archives", chdir: @root)
    [status, out, err]
  end
end
