# frozen_string_literal: true

require "digest"
require "open3"
require "rbconfig"
require "tmpdir"

# Installs each package for this computer, those that Fledge wrote and the
# wheel for PyPI, with the tool a person installs it with, and fails where
# what it installs differs from the built app (rake build:check:packages). The
# tools install from files and offline, since no check may depend on a
# registry, and the wheel takes the app from a file:// URL.
class InstalledPackages
  class Failure < StandardError; end

  WINDOWS = RbConfig::CONFIG.fetch("host_os").match?(/mswin|mingw/)

  # How a tool installs: +files+ are patterns of the packages it takes, one
  # file each; +env+ gives, for the folder it installs into, what to set
  # for the tool and for the command; +steps+ gives the tool's commands for
  # that folder and those files; and +command+ and +app+ are patterns of
  # the command and of the app's folder in that folder.
  Tool = Data.define(:name, :files, :env, :steps, :command, :app)

  PYPI = File.expand_path("../pypi", __dir__)
  CROSSLINT_IN_ENV = WINDOWS ? "env/Scripts/crosslint.exe" : "env/bin/crosslint"

  TOOLS = [
    Tool.new(
      name: "gem", files: ["crosslint-*-*.gem"], env: -> (folder) { { "GEM_HOME" => folder, "GEM_PATH" => folder } },
      steps: -> (_, files) { [[RbConfig.ruby, "-S", "gem", "install", "--local", "--no-document", *files]] },
      command: WINDOWS ? "bin/crosslint.bat" : "bin/crosslint", app: "gems/crosslint-*/libexec"
    ),
    Tool.new(
      name: "npm", files: ["crosslint-[a-z]*.tgz", "crosslint-[0-9]*.tgz"], env: -> (_) { {} },
      steps: -> (folder, files) { [["npm", "install", "--global", "--offline", "--no-audit", "--no-fund", "--prefix", folder, *files]] },
      command: WINDOWS ? "crosslint.cmd" : "bin/crosslint", app: "{,lib/}node_modules/crosslint-*/app"
    ),
    # The wheel's dependencies come from uv's cache, where rake test:pypi and
    # the build of the wheel put what pypi/uv.lock locks. The last step is the
    # first run, which brings the app.
    Tool.new(
      name: "uv", files: ["crosslint-*.whl"],
      env: lambda do |folder|
        cache = File.join(folder, "cache")
        # The first two move CrossLint's cache folder, and uv's with it.
        { "XDG_CACHE_HOME" => cache, "LOCALAPPDATA" => cache, "UV_CACHE_DIR" => IO.popen(%w[uv cache dir], &:read).chomp, "UV_PROJECT_ENVIRONMENT" => File.join(folder, "env") }
      end,
      steps: lambda do |folder, files|
        [
          ["uv", "sync", "--project", PYPI, "--locked", "--offline", "--no-dev"],
          ["uv", "pip", "install", "--offline", "--no-deps", "--python", File.join(folder, "env"), *files],
          [File.join(folder, CROSSLINT_IN_ENV), "--version"],
        ]
      end,
      command: CROSSLINT_IN_ENV, app: "cache/crosslint/{,cache/}apps/*/CrossLint-*"
    ),
  ].freeze

  def initialize(packages:, program:, tools: TOOLS, run: Open3.method(:capture2e))
    @packages = File.expand_path(packages)
    @program = File.expand_path(program)
    @tools = tools
    @run = run
  end

  # Gives the block, for each tool, its name, the command it installed, and
  # what to set for that command, once the command has answered each of
  # +lines+ in +project+ as the app's program does.
  def check(project, lines)
    @tools.each do |tool|
      Dir.mktmpdir("crosslint-#{tool.name}") do |folder|
        command, env = install(tool, folder)
        lines.each { |words| compare(tool, command, env, words, project) }
        yield tool.name, command, env if block_given?
      end
    end
  end

  private def install(tool, folder)
    env = tool.env.call(folder)
    files = tool.files.map { |pattern| only(@packages, pattern) }
    tool.steps.call(folder, files).each do |step|
      output, status = @run.call(env, *step)
      raise Failure, "#{step.join(' ')} exited with #{status.exitstatus}:\n#{output}" unless status.success?
    end
    compare_files(tool, only(folder, tool.app))
    [only(folder, tool.command), env]
  end

  # A tool may put a file under another name, as npm does a .gitignore, so
  # this looks for what each file of the app holds and not for its path.
  private def compare_files(tool, folder)
    lacking = contents(File.dirname(@program)).except(*contents(folder).keys).values
    raise Failure, "what #{tool.name} installs lacks files of the app: #{lacking.sort.join(', ')}" unless lacking.empty?
  end

  private def contents(folder)
    files = Dir.glob("**/*", File::FNM_DOTMATCH, base: folder).reject { |path| File.symlink?(File.join(folder, path)) || File.directory?(File.join(folder, path)) }
    files.to_h { |path| [Digest::SHA256.file(File.join(folder, path)).hexdigest, path] }
  end

  private def compare(tool, command, env, words, project)
    expected, actual = [[@program, {}], [command, env]].map { |each, set| answer(set, each, words, project) }
    return if actual == expected

    raise Failure, "crosslint #{words.join(' ')}, installed with #{tool.name}, exited with #{actual.first}, and the app with #{expected.first}. " \
      "The first printed:\n#{actual.last}\nand the app:\n#{expected.last}"
  end

  private def answer(env, command, words, project)
    output, status = @run.call(env, command, *words, chdir: project)
    [status.exitstatus, output]
  end

  private def only(folder, pattern)
    found = Dir.glob(pattern, base: folder)
    raise Failure, "expected one #{pattern} in #{folder}, and found: #{found.join(', ')}" unless found.one?

    File.join(folder, found.first)
  end
end
