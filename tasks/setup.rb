# frozen_string_literal: true

# Sets up a clone of CrossLint for work, on macOS, Linux, and Windows, on a
# machine that has mise (https://mise.jdx.dev): installs the tools mise.toml
# pins, the gems (those only a GitHub release holds through
# tasks/release_gems.rb), the packages the tests lock (rake fixtures), and a
# pre-commit hook that runs bin/pre-commit, the quality gates (bundle exec
# rake check:pre_commit). It asks nothing, needs no sudo, and takes a few seconds to run
# again when nothing has changed.
#
#   mise trust -q mise.toml
#   mise x -- ruby tasks/setup.rb
#
# bin/setup is those two lines in a shell, for a habit's sake. The script
# installs only the tools mise.toml pins, never the ones in a contributor's
# mise configuration. MISE_ENABLE_TOOLS, mise's setting for the tools it
# uses (names with commas between them, such as ruby,node), narrows that to
# the ones named, as a CI job that needs fewer sets it.
#
# BUNDLE_PATH, if set, is where Bundler puts the gems (the default is the
# one bin/bundle-path gives). The hook goes in the clone's hooks folder,
# which every worktree of the clone shares, and `git commit --no-verify`
# skips it. A pre-commit hook that this script didn't write stays as it is,
# and with core.hooksPath set, or CI, as on a CI runner, no hook is
# installed.

require "fileutils"
require "open3"

class Setup
  # Why the script stopped, and the exit status it stops with.
  class Stopped < StandardError
    attr_reader :status, :report

    # `report` is what to complain of, when the program that failed hasn't.
    def initialize(status, report = nil)
      super("the script stopped with status #{status}")
      @status = status
      @report = report
    end
  end

  # Starts the programs the script needs, in a folder, with an environment.
  class Shell
    # Runs the command with its output going where this process's goes, and
    # gives its exit status, or nil when no such program exists.
    def run(env, *command, chdir:)
      ran = system(env, *command, chdir:)
      return if ran.nil?

      ran ? 0 : Process.last_status.exitstatus || 1
    end

    # Runs the command and gives what it printed and whether it succeeded;
    # a program that doesn't exist didn't succeed.
    def capture(env, *command, chdir:)
      out, _, status = Open3.capture3(env, *command, chdir:)
      [out, status.success?]
    rescue Errno::ENOENT
      ["", false]
    end
  end

  # The pre-commit hook that runs the quality gates, in the clone's hooks
  # folder.
  class Hook
    # The hook's text. A hook that has a line starting this way is the
    # script's to rewrite; the older one, from bin/setup before
    # tasks/setup.rb, started a different way.
    TEXT = <<~HOOK
      #!/bin/sh
      # Installed by CrossLint's tasks/setup.rb: runs the quality gates before each
      # commit. `git commit --no-verify` skips them.
      script="$(git rev-parse --show-toplevel)/bin/pre-commit"
      [ -f "$script" ] || exit 0
      exec bash "$script"
    HOOK
    OURS = %r{^# Installed by CrossLint's (?:tasks/setup\.rb|bin/setup)}

    def initialize(root:, env:, shell:)
      @root = root
      @env = env
      @shell = shell
    end

    # Installs the hook, and says what happened. It installs nothing when CI
    # or core.hooksPath is set, when a hook that someone else wrote is
    # there, or when the folder isn't a clone.
    def install
      return "CI is set, so no pre-commit hook" unless @env.fetch("CI", "").empty?

      common, cloned = @shell.capture(@env, "git", "rev-parse", "--git-common-dir", chdir: @root)
      return "this isn't a Git clone, so no pre-commit hook" unless cloned

      configured, set = @shell.capture(@env, "git", "config", "--get", "core.hooksPath", chdir: @root)
      return elsewhere(configured.chomp) if set

      write(File.join(common.chomp, "hooks", "pre-commit"))
    end

    private def elsewhere(folder)
      "core.hooksPath is #{folder}, so Git reads hooks from there and not from this clone, and no pre-commit hook is installed. " \
        "To run the quality gates before each commit, make a pre-commit hook in that folder run bin/pre-commit."
    end

    # `shown` is the hook's path as Git gave it, which is relative to the
    # clone for the clone's hooks folder.
    private def write(shown)
      file = File.expand_path(shown, @root)
      found = File.binread(file) if File.file?(file)
      if found && !found.match?(OURS)
        "left #{shown} as it is, since tasks/setup.rb didn't write it. To run the quality gates before each commit, make it run bin/pre-commit."
      elsif found == TEXT
        "the pre-commit hook is installed: git commit runs the quality gates, and --no-verify skips them"
      else
        FileUtils.mkdir_p(File.dirname(file))
        File.binwrite(file, TEXT)
        File.chmod(0o755, file)
        "installed the pre-commit hook: git commit runs the quality gates, and --no-verify skips them"
      end
    end
  end

  # Bundler's gems go outside the repository (CONTRIBUTING.md): RuboCop and
  # `reuse lint` read gems in any folder inside it. This is bin/bundle-path's
  # default, which the shell scripts source.
  BUNDLE_FOLDER = ".cache/crosslint/bundle"

  def initialize(root:, env:, shell: Shell.new, out: $stdout, err: $stderr)
    @root = root
    @env = env.merge("BUNDLE_PATH" => bundle_path(env))
    @shell = shell
    @out = out
    @err = err
  end

  # Sets the clone up, and gives the exit status for the script.
  def call
    install_tools
    say "installing the gems into #{@env.fetch('BUNDLE_PATH')}"
    mise "exec", "--", "ruby", "tasks/release_gems.rb"
    # vendor/cache holds the gems from GitHub releases, and with it there,
    # Bundler would copy every other gem into it as well.
    mise "exec", "--", "bundle", "install", "--no-cache"
    say "installing the packages the tests lock"
    mise "exec", "--", "bundle", "exec", "rake", "fixtures"
    say Hook.new(root: @root, env: @env, shell: @shell).install
    say "done"
    0
  rescue Stopped => stopped
    @err.puts "tasks/setup.rb: #{stopped.report}" if stopped.report
    stopped.status
  end

  private def bundle_path(env)
    return env.fetch("BUNDLE_PATH") unless env.fetch("BUNDLE_PATH", "").empty?

    File.join(env["HOME"] || Dir.home, BUNDLE_FOLDER)
  end

  private def install_tools
    say "installing the tools mise.toml pins"
    mise "trust", "-q", "mise.toml"
    @env = @env.merge("MISE_ENABLE_TOOLS" => project_tools) unless @env.key?("MISE_ENABLE_TOOLS")
    mise "install"
  end

  # The names of the tools mise.toml pins, with commas between them. The
  # first command is for mise 2026.10.22 and later; older ones have only
  # --local to leave out the global configuration.
  private def project_tools
    listing, listed = capture_listing("--no-global")
    listing, listed = capture_listing("--local") unless listed
    raise Stopped, 1 unless listed

    listing.lines.filter_map { |line| line.split.first }.uniq.join(",")
  end

  private def capture_listing(flag) = @shell.capture(@env, "mise", "ls", flag, "--no-header", chdir: @root)

  private def mise(*)
    status = @shell.run(@env, "mise", *, chdir: @root)
    raise Stopped.new(1, "mise isn't installed. Install it from https://mise.jdx.dev/installing-mise.html, and run mise x -- ruby tasks/setup.rb again.") if status.nil?
    raise Stopped, status unless status.zero?
  end

  private def say(message)
    @out.puts "tasks/setup.rb: #{message}"
  end
end

if $PROGRAM_NAME == __FILE__
  $stdout.sync = true
  exit Setup.new(root: File.expand_path("..", __dir__), env: ENV.to_h).call
end
