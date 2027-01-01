# frozen_string_literal: true

require "json"
require "minitest/test_task"
require "tmpdir"

# CrossLint's tests, and each built-in plugin's in its own folder, so a
# plugin can move to a repository of its own with its tests.
TESTS = ["test/**/*_test.rb", "plugins/*/test/**/*_test.rb"].freeze

# What every run of the tests loads before any other file: the catch for
# Ruby's warnings about the project's files, which fails the run
# (test/ruby_warnings.rb).
WARNINGS = 'require "catch_ruby_warnings"'

# What every run of the whole suite loads before its tests: the coverage
# test/measure_coverage.rb measures, which must be 100%.
COVERAGE = 'require "measure_coverage"'

# The tests, with the catch for warnings and the coverage.
Minitest::TestTask.create(:test) do |task|
  task.test_globs = TESTS
  task.test_prelude = [WARNINGS, COVERAGE].join("; ")
  task.warning = true
end

# The tests of each built-in plugin whose package.json names the Node it
# runs on in engines.node, on the oldest Node release line that names (">=22"
# is line 22). mise installs that Node beside the one mise.toml pins, for this
# command alone. These tests cover part of lib/, so this task measures no
# coverage, which the runs of the whole suite do.
desc "Run the tests of each built-in plugin on the oldest Node it supports"
task "test:oldest_node" do
  Dir.glob("plugins/*/package.json").each do |manifest|
    oldest = JSON.parse(File.read(manifest)).dig("engines", "node")&.[](/\d+/) or next
    tests = Dir.glob("#{File.dirname(manifest)}/test/**/*_test.rb")
    sh "mise", "x", "node@#{oldest}", "--", "bundle", "exec", "ruby", "-w", "-Ilib", "-Itest", "-I.",
      "-r", "catch_ruby_warnings", "-e", "ARGV.each { |file| require file }", *tests
  end
end

# Every test, the flaky ones test/quarantine.yml lists included, which
# every other run of the tests leaves out, so that a fix shows. It isn't
# part of rake check. With nothing in quarantine, it runs no test.
desc "Run every test, the quarantined ones in test/quarantine.yml too"
task "test:quarantined" do
  require_relative "tasks/quarantine"
  next puts "rake test:quarantined: no test is quarantined (test/quarantine.yml)" if Quarantine.load.empty?

  ENV["CROSSLINT_QUARANTINED"] = "run"
  Rake::Task[:test].execute
end

# The tests of the launcher that PyPI gets (pypi/), which must run its every
# line and branch. uv installs what pypi/uv.lock locks into pypi/.venv first.
desc "Run the tests of the package for PyPI, which must cover all of it"
task "test:pypi" do
  python = ["uv", "run", "--locked", "coverage"]
  sh(*python, "run", "-m", "unittest", "discover", "tests", chdir: "pypi")
  sh(*python, "report", chdir: "pypi")
end

# The packages each built-in plugin needs when it runs, which its
# package-lock.json locks, installed with npm ci and no dev dependencies.
# The app carries them: Fledge copies the plugin's node_modules with the
# rest of the project, and leaves out only a folder a CACHEDIR.TAG marks.
# The build (rake build) runs this task before it builds; setup runs it
# with the fixtures. A plugin installed from the same lockfile is left as
# it is.
desc "Install the packages each built-in plugin runs with, with npm ci"
task :packages do
  Dir.glob("plugins/*/package-lock.json").each do |lock|
    install_packages(lock, "--omit=dev")
  end
end

# The packages a built-in plugin's test fixture locks in its
# package-lock.json, installed with npm ci, after each plugin's own.
# Setup does this, once, after installing the tools: no test task depends
# on it, and a test whose fixture has no packages fails saying to run it.
# A fixture installed from the same lockfile is left as it is.
# CACHEDIR.TAG marks a fixture's node_modules as a folder a tool makes,
# which the Fledge build leaves out of the app.
desc "Install the packages each built-in plugin and its test fixtures lock, with npm ci"
task fixtures: :packages do
  Dir.glob("plugins/*/test/**/package-lock.json").reject { |lock| lock.include?("/node_modules/") }.each do |lock|
    install_packages(lock, tag: true)
  end
end

# Installs the packages LOCK locks into the node_modules beside it, with
# npm ci and OPTIONS, unless that lockfile installed them already; with
# TAG, marks the folder as one the app leaves out.
def install_packages(lock, *options, tag: false)
  modules = File.join(File.dirname(lock), "node_modules")
  installed = File.join(modules, ".crosslint-package-lock.json")
  return if File.file?(installed) && File.binread(installed) == File.binread(lock)

  sh "npm", "ci", "--no-audit", "--no-fund", *options, chdir: File.dirname(lock)
  File.binwrite(File.join(modules, "CACHEDIR.TAG"), "Signature: 8a477f597d28d172789f06886806bc55\n# rake fixtures makes this folder again with npm ci.\n") if tag
  File.binwrite(installed, File.binread(lock))
end

# The type check of each built-in plugin's JavaScript: tsc, with the
# plugin's jsconfig.json, over the plugin's own files. tsc and the types
# it needs (typescript and @types/node, dev dependencies) install with npm
# ci from the plugin's lockfile into a temporary folder, so the plugin's
# node_modules keeps the packages the app carries and nothing more.
# tsc finds the plugin's packages beside its files, and the dev
# dependencies' types through --typeRoots.
desc "Check the JavaScript of each built-in plugin in strict mode, with tsc"
task typecheck: :packages do
  Dir.glob("plugins/*/jsconfig.json").each do |config|
    plugin = File.dirname(File.expand_path(config))
    Dir.mktmpdir do |tools|
      FileUtils.cp(%w[package.json package-lock.json].map { |name| File.join(plugin, name) }, tools)
      sh "npm", "ci", "--no-audit", "--no-fund", chdir: tools
      sh "node", File.join("node_modules", "typescript", "bin", "tsc"), "-p", File.join(plugin, "jsconfig.json"), "--noEmit",
        "--typeRoots", File.join(tools, "node_modules", "@types"), chdir: tools
    end
  end
end

# The same tests under RBS's runtime type checker, which raises at every
# call into CrossLint whose arguments, block, or result differ from
# sig/.
Minitest::TestTask.create("test:rbs") do |task|
  task.test_globs = TESTS
  task.warning = true
  task.test_prelude = [
    WARNINGS,
    'ENV["RBS_TEST_TARGET"] = "CrossLint::*"',
    # RBS aliases each hooked test_* method to more test_* names, so Minitest would run every contract test three times.
    'ENV["RBS_TEST_SKIP"] = "::CrossLint::Testing::*"',
    'ENV["RBS_TEST_OPT"] = "-r digest -r ferro-kdl -r fileutils -r json -r minitest -r open3 -r pathname -r securerandom -r strscan -I sig"',
    'ENV["RBS_TEST_RAISE"] = "true"',
    'ENV["RBS_TEST_LOGLEVEL"] = "error"',
    'require "rbs/test/setup"',
    COVERAGE,
  ].join("; ")
end

namespace :rbs do
  desc "Validate the signatures in sig/, and those outside sig/_internal/ alone"
  task :validate do
    sh "rbs", "-r", "digest", "-r", "ferro-kdl", "-r", "fileutils", "-r", "json", "-r", "minitest", "-r", "open3", "-r", "pathname", "-r", "securerandom", "-r", "strscan", "-I", "sig", "validate"
    sh "rbs", "-I", "sig/cross_lint.rbs", "-I", "sig/cross_lint", "validate"
  end

  desc "Check that every part of CrossLint but the private methods has a comment in sig/"
  task :comments do
    ruby "tasks/signature_comments.rb"
  end
end

desc "Run every Ruby example in the documentation, and check the results it shows"
task :doctest do
  ruby "-Ilib", "tasks/doctest.rb"
end

desc "Check the style of every Ruby file with RuboCop (.rubocop.yml)"
task :rubocop do
  sh "rubocop"
end

# RubyCritic exits the process when the score is below .rubycritic.yml's
# minimum_score, so a shell runs it and Rake reports the failure.
desc "Check the score of exe/, lib/, and sig/ with RubyCritic (.rubycritic.yml)"
task :rubycritic do
  sh "rubycritic"
end

# Steep exits with 0 when it logs an error inside its own checking and
# reports no type error, so tasks/steep_check.rb fails on that log line.
desc "Check lib/ against sig/ with Steep (Steepfile), and fail when Steep logs an error"
task :steep do
  ruby "tasks/steep_check.rb", "steep", "check"
end

namespace :usage do
  desc "Lint crosslint.usage.kdl"
  task :lint do
    sh "usage", "lint", "crosslint.usage.kdl"
  end

  desc "Check that docs/reference/cli.md is what usage generates from crosslint.usage.kdl"
  task :reference do
    generated = IO.popen(%w[usage generate markdown --file crosslint.usage.kdl --out-file -], &:read)
    abort "rake usage:reference: usage generate markdown failed" unless $?.success?
    next if generated == File.read("docs/reference/cli.md")

    abort <<~MESSAGE
      rake usage:reference: docs/reference/cli.md isn't what crosslint.usage.kdl generates. Regenerate it with:
        usage generate markdown --file crosslint.usage.kdl --out-file docs/reference/cli.md
    MESSAGE
  end
end

namespace :cutter do
  desc "Check Cutter's settings, the changelog, the version files, and the workflows' calls of Cutter, with cutter lint"
  task :lint do
    sh "cutter", "lint"
  end
end

desc "Check every file's copyright and license (REUSE.toml)"
task :reuse do
  sh "reuse", "lint"
end

desc "Fail on each banned pattern that has no alibi, with Alibi (.config/alibi/)"
task :alibi do
  sh "alibi"
end

desc "Build the documentation site with RDoculous from HEAD and each release tag, and throw it away, failing on a broken link or image, or on a class page that isn't of a public class (.config/rdoculous/config.kdl)"
task :site do
  require_relative "tasks/public_ruby"
  Dir.mktmpdir("crosslint-site") do |folder|
    site = File.join(folder, "site")
    sh "rdoculous", "build", "--output", site
    problems = PublicRuby.site_problems(__dir__, site)
    abort "rake site: #{problems.join("\nrake site: ")}" unless problems.empty?
  end
end

desc "Check CrossLint with CrossLint itself (.config/crosslint/config.kdl): each file under lib/ has its signature under sig/, and each relative Markdown link resolves"
task :crosslint do
  ruby "exe/crosslint", "check"
end

# Every check CI's Linux job runs, which is also what to run before a
# push, in three lanes at the same time (tasks/gate.rb): the short checks,
# cheapest first; the tests; and the tests again under RBS's runtime type
# checker (test:rbs), since a call that breaks sig/ is otherwise found only
# after the push. Each check is a rake of its own, so no two share an
# environment, and no two at once write the same file: test:rbs writes
# its coverage report to coverage/rbs, typecheck's Node keeps its compile
# cache in a folder of its own and not in the temporary folder, as the
# tests' Node does, and the plugins' packages are installed first, since
# typecheck would install them while the tests read them.
CHECK_LANES = [
  ["usage:lint", "usage:reference", "cutter:lint", "doctest", "crosslint", "alibi", "rubocop", "typecheck", "rbs:comments", "rbs:validate", "rubycritic", "reuse", "steep", "test:oldest_node", "test:pypi", "site"],
  ["test"],
  ["test:rbs"],
].freeze

# Runs the checks of CHECK_LANES, but those `except` names.
def run_checks(except: [])
  require_relative "tasks/gate"
  rake = [RbConfig.ruby, Gem.bin_path("rake", "rake")]
  Dir.mktmpdir("crosslint-check") do |folder|
    env = {
      "test:rbs" => { "CROSSLINT_COVERAGE_DIR" => "coverage/rbs" },
      "typecheck" => { "NODE_COMPILE_CACHE" => File.join(folder, "node-compile-cache") },
    }
    failed = Gate.new(CHECK_LANES, command: -> (step) { [*rake, step] }, env:, except:).call
    abort "rake check: #{failed.join(', ')} failed" unless failed.empty?
  end
end

desc "Run every check CI's Linux job runs"
task check: :packages do
  run_checks
end

# The site's build reads the commit HEAD points to, which in a pre-commit
# hook is the one before the commit being made.
desc "Run every check of rake check but the site's build, as the pre-commit hook does (bin/pre-commit)"
task "check:pre_commit" => :packages do
  run_checks(except: ["site"])
end

desc "Run every check, before a push"
task gate: :check

task default: :check

# The module or class `name` of CrossLint's, which is private to the code
# inside the CrossLint module; const_get ignores that.
def private_ruby(name) = CrossLint.const_get(name)

# The commit HEAD is at, as Git abbreviates it, in at least 7 digits.
def head_commit
  commit = IO.popen(%w[git rev-parse --short=7 --verify HEAD], &:read).chomp
  abort "rake: git rev-parse found no commit at HEAD" unless $?.success?

  commit
end

# The app carries the packages rake packages installs, so the build needs
# them, and writes their notices and SBOM into the project, which Fledge
# copies into the app (tasks/npm_notices.rb).
#
# Those two files and the stamp, the commit and the platform that
# crosslint --version prints, are in the project's folder only while Fledge
# builds, so that a run from the clone never prints the commit of a build.
# Git ignores them, and fledge.kdl has Fledge ship them.
desc "Build the app for this computer with Fledge, into build/dist, stamped with HEAD's commit and PLATFORM, " \
  "such as linux-x86_64, as in rake 'build[linux-x86_64]'"
task :build, [:platform] => :packages do |_, arguments|
  require_relative "lib/cross_lint/stamp"
  require_relative "tasks/npm_notices"
  platform = arguments[:platform] || abort("rake build: name the platform the app is for, as in rake 'build[linux-x86_64]'")
  FileUtils.mkdir_p(File.dirname(private_ruby(:Stamp)::PATH))
  private_ruby(:Stamp).new(commit: head_commit, platform:).write
  begin
    NpmNotices.write(__dir__)
  rescue NpmNotices::Failure => failure
    abort "rake build: #{failure.message}"
  end
  sh "fledge", "build", "--out", "build/dist"
ensure
  FileUtils.rm_f([private_ruby(:Stamp)::PATH, *NpmNotices.files(__dir__)]) if defined?(NpmNotices)
end

# --version names HEAD's commit, so the app was built from this checkout;
# the smoke test of each archive checks its platform, which this task
# isn't told.
desc "Run the built app with nothing on PATH, and check its --version and --help, its notices and SBOM, its rules in Ruby and helpers, " \
  "the environment of a helper, its built-in plugins and their commands, a shared plugin, Ctrl-C and SIGTERM, and the packages that install it"
task "build:check" do
  require_relative "lib/cross_lint"
  app = Dir["build/dist/*/crosslint{,.exe}"].first || abort("rake build:check: no app in build/dist; run rake build")
  spec = private_ruby(:UsageSpec).load
  expected = {
    "--version" => /\A#{Regexp.escape("#{spec.bin} #{spec.version}+#{head_commit}")}\nbuilt for [a-z0-9_-]+\nruby \S[^\n]*\n\z/,
    "--help" => /\A#{Regexp.escape(Ferro::UsageLib::Docs::Cli.render_help(spec, spec.cmd, true))}\z/,
  }
  Dir.mktmpdir do |empty|
    Bundler.with_unbundled_env do
      expected.each do |flag, output|
        actual = IO.popen({ "PATH" => empty }, [File.expand_path(app), flag], err: %i[child out], &:read)
        abort "rake build:check: #{app} #{flag} exited with #{$?.exitstatus}:\n#{actual}" unless $?.success?
        abort "rake build:check: #{app} #{flag} printed:\n#{actual}" unless output.match?(actual)

        puts "#{app} #{flag}: matches the spec"
      end
    end
  end
  Rake::Task["build:check:notices"].invoke(app)
  Rake::Task["build:check:plugins"].invoke(app)
  Rake::Task["build:check:environment"].invoke(app)
  Rake::Task["build:check:debt"].invoke(app)
  Rake::Task["build:check:angular"].invoke(app)
  Rake::Task["build:check:shared"].invoke(app)
  Rake::Task["build:check:signals"].invoke(app)
  Rake::Task["build:check:packages"].invoke(app)
end

# The packages that Fledge wrote beside the app, and the wheel for PyPI, which
# this task writes beside them from the archive of the app, to download that
# archive from this computer. The command lines end with each of CrossLint's
# exit statuses, since a package starts the app through a script of its own,
# which could change one.
task "build:check:packages", [:app] do |_, arguments|
  require_relative "tasks/installed_packages"
  app = File.expand_path(arguments.fetch(:app))
  packages = File.expand_path("..", File.dirname(app))
  write_checked_wheel(app, packages)
  Dir.mktmpdir do |project|
    {
      ".config/crosslint/config.kdl" => %(plugin "debt"\nplugin ".config/crosslint/docs"\n),
      ".config/crosslint/docs/plugin.kdl" => %(artifact "doc" {\n  primary "{path}.md"\n  piece "note" "{path}.txt"\n}\n) +
        %(policy "has-note" {\n  applies-to "doc"\n  rule "piece-exists" piece="note"\n}\n),
      "a.md" => "",
    }.each do |file, text|
      FileUtils.mkdir_p(File.dirname(File.join(project, file)))
      File.binwrite(File.join(project, file), text)
    end
    Bundler.with_unbundled_env do
      system("git", "init", "-q", chdir: project) || abort("rake build:check: git init failed")
      InstalledPackages.new(packages:, program: app).check(project, [%w[--version], %w[--help], %w[check], %w[check --no-such-flag]]) do |tool, command, env|
        puts "crosslint, installed with #{tool}: holds the app's files and answers as the app does"
        check_signals(command, env) if tool == "uv"
      end
    end
  rescue InstalledPackages::Failure => failure
    abort "rake build:check: #{failure.message}"
  end
end

# Writes the wheel of the built +app+ into the folder +packages+, where the
# archive that Fledge wrote is, with the URL of a copy there that has the name
# a release gives it.
def write_checked_wheel(app, packages)
  require_relative "tasks/pypi_wheels"
  lines = IO.popen([app, "--version"], &:readlines)
  version = lines.fetch(0)[/ (.+)\+/, 1]
  archives = File.join(packages, "pypi")
  FileUtils.rm_rf([archives, *Dir[File.join(packages, "crosslint-*.whl")]])
  FileUtils.mkdir(archives)
  built = Dir[File.join(packages, "*.{tar.gz,zip}")].first || abort("rake build:check: no archive in #{packages}; run rake build")
  FileUtils.cp(built, File.join(archives, "crosslint-#{version}-#{lines.fetch(1)[/built for (\S+)/, 1]}#{built[/\.(tar\.gz|zip)\z/]}"))
  PypiWheels.new(version:, url: "file:///#{archives.delete_prefix('/')}").write(archives, packages)
rescue PypiWheels::Failure => failure
  abort "rake build:check: #{failure.message}"
end

# Each signal this system can send, sent to the built app while a
# plugin's helper and a process it started wait, as ExeTest sends it to
# exe/crosslint: the app says it is stopping, ends both, and ends as
# CrossLint ends on this system, which the app's launcher would hide if it
# caught the signal or changed the status. PATH holds only the folders of
# Git and sh.
task "build:check:signals", [:app] do |_, arguments|
  check_signals(File.expand_path(arguments.fetch(:app)))
end

def check_signals(program, env = {})
  require_relative "tasks/interruption"
  finder = private_ruby(:Adapters)::ProcessHelpers.new
  path = %w[git sh].map { |command| File.dirname(finder.find(command) || abort("rake build:check: no #{command} on the PATH")) }.uniq
  interruption = Interruption.new([program], env: env.merge("PATH" => path.join(File::PATH_SEPARATOR)))
  Bundler.with_unbundled_env do
    Interruption.signals.each do |name|
      result = interruption.call(name)
      expected = Interruption::Result.new(said: "crosslint: stopping on SIG#{name}\n", ended_on: Signal.list.fetch(name), left: [])
      abort "rake build:check: #{program} check on SIG#{name}: expected #{expected.inspect}, got #{result.inspect}" unless result == expected

      puts "#{program} check: says it is stopping on SIG#{name}, ends its helpers, and ends as CrossLint ends on this system"
    end
  end
end

# The notices and the SBOM that rake build put in the app list each npm
# package the app carries, with its version and license, and each work
# those packages bundle.
task "build:check:notices", [:app] do |_, arguments|
  require_relative "tasks/npm_notices"
  folder = File.join(File.dirname(File.expand_path(arguments.fetch(:app))), "app")
  carried = NpmNotices.installed(folder)
  abort "rake build:check: #{folder} carries no npm package, and the Angular plugin needs ts-morph" if carried.empty?

  problems = NpmNotices.problems(folder)
  abort "rake build:check: #{folder}:\n#{problems.join("\n")}" unless problems.empty?

  works = BundledWorks.find(folder, carried)
  abort "rake build:check: #{folder} carries no work that npm packages bundle, and @ts-morph/common bundles TypeScript" unless works.any? { |work| work.work.name == "TypeScript" }

  puts "#{folder}: lists the #{carried.size} npm packages it carries, and the #{works.size} works they bundle, in its notices and SBOM"
end

# A project that lists a shared plugin at an https URL, which a Git
# setting in a home folder of the task's own sends to a repository in a
# temporary folder, so that no request leaves the computer. The app
# fetches it into a cache folder of the task's own, uses it, and then,
# with the repository gone, uses the copy without a fetch. PATH holds only
# Git's folder.
task "build:check:shared", [:app] do |_, arguments|
  app = File.expand_path(arguments.fetch(:app))
  url = "https://example.test/OWNER/signatures"
  plugin = %(artifact "doc" {\n  primary "{path}.md"\n  piece "note" "{path}.txt"\n}\n) +
    %(policy "has-note" {\n  applies-to "doc"\n  rule "piece-exists" piece="note"\n}\n)
  finder = private_ruby(:Adapters)::ProcessHelpers.new
  git = File.dirname(finder.find("git") || abort("rake build:check: no git on the PATH"))
  fetching = "crosslint: fetching #{url} at v1.0.0"
  violation = "a.md: no note file at a.txt (signatures/has-note)"
  Dir.mktmpdir do |base|
    origin = File.join(base, "origin", "signatures")
    files = {
File.join(origin, "plugin.kdl") => plugin,
File.join(base, "home", ".gitconfig") => %([url "file:///#{origin.delete_prefix('/')}"]\n\tinsteadOf = #{url}\n),
File.join(base, "project", ".config/crosslint/config.kdl") => %(plugin "#{url}" ref="v1.0.0"\n),
File.join(base, "project", "a.md") => "",
}
    files.each do |file, text|
      FileUtils.mkdir_p(File.dirname(file))
      File.binwrite(file, text)
    end
    Bundler.with_unbundled_env do
      settings = %w[-c user.name=CrossLint -c user.email=crosslint@example.test -c commit.gpgsign=false -c tag.gpgsign=false]
      [%w[init -q -b main], %w[add -A], %w[commit -q -m one], %w[tag v1.0.0]].each do |command|
        system("git", *settings, *command, chdir: origin) || abort("rake build:check: git #{command.first} failed")
      end
      system("git", "init", "-q", chdir: File.join(base, "project")) || abort("rake build:check: git init failed")
      home = File.join(base, "home")
      cache = File.join(base, "cache")
      env = { "PATH" => git, "HOME" => home, "USERPROFILE" => home, "XDG_CACHE_HOME" => cache, "LOCALAPPDATA" => cache }
      [[true, "fetches a shared plugin"], [false, "uses the copy of a shared plugin, with no fetch"]].each do |fetches, what|
        FileUtils.rm_rf(File.join(base, "origin")) unless fetches
        actual = IO.popen(env, [app, "check", "-C", File.join(base, "project")], err: %i[child out], &:read)
        lines = actual.lines(chomp: true)
        abort "rake build:check: #{app} check exited with #{$?.exitstatus}, not 1:\n#{actual}" unless $?.exitstatus == 1
        abort "rake build:check: #{app} check printed:\n#{actual}" unless lines.include?(violation) && lines.include?(fetching) == fetches

        puts "#{app} check: #{what}"
      end
    end
  end
end

# A project that lists the built-in Angular plugin, which the app
# carries, with a component that has SCSS and no spec, and a stub that
# lacks its input, which the plugin's helper reads on Node with the
# ts-morph the app carries in the plugin's node_modules, so the project
# installs no package. PATH holds only the folders of Git and Node.
task "build:check:angular", [:app] do |_, arguments|
  app = File.expand_path(arguments.fetch(:app))
  component = %(import { Component, input } from '@angular/core';\n\n@Component({ selector: 'app-card', template: '' })\n)
  files = {
    ".config/crosslint/config.kdl" => %(plugin "angular"\n),
    ".gitignore" => "node_modules/\n",
    "tsconfig.json" => %({"include": ["src/**/*.ts"]}\n),
    "src/app/card/card.component.ts" => %(#{component}export class CardComponent {\n  title = input('');\n}\n),
    "src/app/card/card.component.stub.ts" => %(#{component}export class CardComponentStub {}\n),
    "src/app/card/card.component.i.d.ts" => %(export interface CardApi {\n  title: unknown;\n}\n),
    "src/app/card/card.component.scss" => "",
  }
  finder = private_ruby(:Adapters)::ProcessHelpers.new
  path = %w[git node].map { |command| File.dirname(finder.find(command) || abort("rake build:check: no #{command} on the PATH")) }.uniq
  Dir.mktmpdir do |project|
    files.each do |file, text|
      FileUtils.mkdir_p(File.dirname(File.join(project, file)))
      File.binwrite(File.join(project, file), text)
    end
    Bundler.with_unbundled_env do
      system("git", "init", "-q", chdir: project) || abort("rake build:check: git init failed")
      actual = IO.popen({ "PATH" => path.join(File::PATH_SEPARATOR) }, [app, "check", "-C", project], err: %i[child out], &:read)
      expected = "src/app/card/card.component.ts: warning: scss file exists at src/app/card/card.component.scss (angular/prefer-css-over-scss)\n" \
        "src/app/card/card.component.ts: no spec file at src/app/card/card.component.spec.ts (angular/spec-exists)\n" \
        "src/app/card/card.component.ts: stub missing input: title (angular/stub-matches-component)\n" \
        "crosslint: checked 1 component artifact: 2 errors, 1 warning\n"
      abort "rake build:check: #{app} check exited with #{$?.exitstatus}, not 1:\n#{actual}" unless $?.exitstatus == 1
      abort "rake build:check: #{app} check printed:\n#{actual}" unless actual == expected

      puts "#{app} check: runs the built-in Angular plugin and its helper"
    end
  end
end

# A project that lists the built-in debt plugin, which the app carries,
# and whose debt file, in the form crosslint debt update writes, with
# the piece's name as the detail, accepts its one violation; then a
# second violation, which the plugin's command, crosslint debt update,
# writes to the debt file. PATH holds only Git's folder.
task "build:check:debt", [:app] do |_, arguments|
  app = File.expand_path(arguments.fetch(:app))
  files = {
    ".config/crosslint/config.kdl" => %(plugin "debt"\nplugin ".config/crosslint/docs"\n),
    ".config/crosslint/docs/plugin.kdl" => %(artifact "doc" {\n  primary "{path}.md"\n  piece "note" "{path}.txt"\n}\n) +
      %(policy "has-note" {\n  applies-to "doc"\n  rule "piece-exists" piece="note"\n}\n),
    ".config/crosslint/debt.tsv" => "Rule\tArtifact\tComment\tDetail\r\ndocs/has-note\ta.md\tlater\tnote\r\n",
    "a.md" => "",
  }
  finder = private_ruby(:Adapters)::ProcessHelpers.new
  git = File.dirname(finder.find("git") || abort("rake build:check: no git on the PATH"))
  Dir.mktmpdir do |project|
    files.each do |file, text|
      FileUtils.mkdir_p(File.dirname(File.join(project, file)))
      File.binwrite(File.join(project, file), text)
    end
    Bundler.with_unbundled_env do
      system("git", "init", "-q", chdir: project) || abort("rake build:check: git init failed")
      actual = IO.popen({ "PATH" => git }, [app, "check", "-C", project], err: %i[child out], &:read)
      expected = "crosslint: checked 1 doc artifact: 1 accepted as debt\n"
      abort "rake build:check: #{app} check exited with #{$?.exitstatus}, not 0:\n#{actual}" unless $?.success?
      abort "rake build:check: #{app} check printed:\n#{actual}" unless actual == expected

      puts "#{app} check: runs the built-in debt plugin"
      File.binwrite(File.join(project, "b.md"), "")
      [
        [["check"], 1, "b.md: no note file at b.txt (docs/has-note)\ncrosslint: checked 2 doc artifacts: 1 error, 1 accepted as debt\n", "fails for a violation the debt file lacks"],
        [["debt", "update"], 0, "crosslint: wrote .config/crosslint/debt.tsv: 1 entry added, 0 removed\ncrosslint: checked 2 doc artifacts: 2 accepted as debt\n", "writes the debt file"],
        [["check"], 0, "crosslint: checked 2 doc artifacts: 2 accepted as debt\n", "passes with the debt file it wrote"],
      ].each do |words, status, output, what|
        actual = IO.popen({ "PATH" => git }, [app, *words, "-C", project], err: %i[child out], &:read)
        abort "rake build:check: #{app} #{words.join(' ')} exited with #{$?.exitstatus}, not #{status}:\n#{actual}" unless $?.exitstatus == status
        abort "rake build:check: #{app} #{words.join(' ')} printed:\n#{actual}" unless actual == output

        puts "#{app} #{words.join(' ')}: #{what}"
      end
    end
  end
end

# A project whose rules in Ruby run on the app's Ruby, the way an app
# loads gems: one plugin's rule asks a helper that runs on sh, one's
# requires a gem the app wasn't built with, and one's requires
# bundler/inline. PATH holds only the folders of Git and sh.
task "build:check:plugins", [:app] do |_, arguments|
  app = File.expand_path(arguments.fetch(:app))
  rule = -> (name, body) { %(class #{name} < CrossLint::Rule\n  def check(artifact)\n    #{body}\n  end\nend\n) }
  plugin = -> (rule_name, extra = "") { %(artifact "doc" {\n  primary "{path}.md"\n}\nhelper "rule" command=(crosslint)"ruby" file="rule.rb"\nrule "#{rule_name}" helper="rule"\n#{extra}policy "p" {\n  applies-to "doc"\n  rule "#{rule_name}"\n}\n) }
  files = {
    ".config/crosslint/config.kdl" => %w[asks gems inline].map { |name| %(plugin ".config/crosslint/#{name}"\n) }.join,
    ".config/crosslint/asks/plugin.kdl" => plugin.call("asks", %(helper "answers" command="sh" file="answers.sh"\n)),
    ".config/crosslint/asks/rule.rb" => rule.call("Asks", %([violation(artifact, "answered \#{helper("answers").call("hi")}")])),
    ".config/crosslint/asks/answers.sh" => %(while read -r line; do echo "$line"; done\n),
    ".config/crosslint/gems/plugin.kdl" => plugin.call("uses-gem"),
    ".config/crosslint/gems/rule.rb" => %(require "rainbow"\n#{rule.call('UsesGem', '[]')}),
    ".config/crosslint/inline/plugin.kdl" => plugin.call("uses-inline"),
    ".config/crosslint/inline/rule.rb" => %(require "bundler/inline"\n#{rule.call('UsesInline', '[]')}),
    "a.md" => "",
  }
  finder = private_ruby(:Adapters)::ProcessHelpers.new
  path = %w[git sh].map { |command| File.dirname(finder.find(command) || abort("rake build:check: no #{command} on the PATH")) }.uniq
  expected = [
    "a.md: answered hi (asks/p)",
    "crosslint: fault in plugin gems: rule uses-gem requires rainbow, which is neither in Ruby's standard library nor in the plugin's folder, " \
      "and CrossLint can load no gem it wasn't built with",
    "crosslint: fault in plugin inline: rule uses-inline requires bundler/inline, which CrossLint doesn't offer, since it would install gems into CrossLint's folder",
  ]
  Dir.mktmpdir do |project|
    files.each do |file, text|
      FileUtils.mkdir_p(File.dirname(File.join(project, file)))
      File.binwrite(File.join(project, file), text)
    end
    Bundler.with_unbundled_env do
      system("git", "init", "-q", chdir: project) || abort("rake build:check: git init failed")
      actual = IO.popen({ "PATH" => path.join(File::PATH_SEPARATOR) }, [app, "check", "-C", project], err: %i[child out], &:read)
      lines = actual.lines(chomp: true)
      abort "rake build:check: #{app} check exited with #{$?.exitstatus}, not 2:\n#{actual}" unless $?.exitstatus == 2
      abort "rake build:check: #{app} check printed:\n#{actual}" unless (expected - lines).empty?

      puts "#{app} check: runs a rule in Ruby that asks a helper, and refuses a gem and bundler/inline"
    end
  end
end

# The environment a helper of the built app gets is the one the app was
# started with: what the helper's `env` lists is what `env` lists when sh
# starts with that environment, which has RUBYOPT, GEM_HOME and
# BUNDLE_GEMFILE set, and a PATH of the folders of Git, sh, and env alone. The
# launcher's own settings for the Ruby it carries, saved and put back,
# must not show.
task "build:check:environment", [:app] do |_, arguments|
  require_relative "tasks/helper_environment"
  app = File.expand_path(arguments.fetch(:app))
  files = {
    ".config/crosslint/config.kdl" => %(plugin ".config/crosslint/dumps"\n),
    ".config/crosslint/dumps/plugin.kdl" => %(artifact "doc" {\n  primary "{path}.md"\n}\nhelper "dumps" command=(crosslint)"ruby" file="rule.rb"\nrule "dumps" helper="dumps"\n) +
      %(helper "dumper" command="sh" file="dumper.sh"\npolicy "p" {\n  applies-to "doc"\n  rule "dumps"\n}\n),
    ".config/crosslint/dumps/rule.rb" => %(class Dumps < CrossLint::Rule\n  def check(artifact)\n    helper("dumper").call("hi")\n    []\n  end\nend\n),
    ".config/crosslint/dumps/dumper.sh" => %(env > helper-env.txt\nread -r line\necho '{}'\n),
    "a.md" => "",
  }
  finder = private_ruby(:Adapters)::ProcessHelpers.new
  sh = finder.find("sh") || abort("rake build:check: no sh on the PATH")
  env = finder.find("env") || abort("rake build:check: no env on the PATH")
  # sh's folder comes first, so that the app finds the sh that `expected`
  # is measured with. Git for Windows' bin folder holds an sh.exe that
  # starts a login shell, which sets TEMP, TMP, PATH, EXEPATH, and
  # PLINK_PROTOCOL itself, and a helper that the app starts as `sh` gets
  # that one when its folder comes first.
  # env's folder comes last: on macOS it is neither sh's nor always Git's,
  # and holds a git of its own.
  folders = [sh, finder.find("git") || abort("rake build:check: no git on the PATH"), env].map { |program| File.dirname(program) }.uniq
  # None of these values is a path, which MSYS2 would convert.
  started = {
"PATH" => folders.join(File::PATH_SEPARATOR),
"RUBYOPT" => "-W0",
"GEM_HOME" => "crosslint-check-gem-home",
"BUNDLE_GEMFILE" => "crosslint-check-gemfile",
"CROSSLINT_CHECK" => "kept",
}
  Dir.mktmpdir do |project|
    files.each do |file, text|
      FileUtils.mkdir_p(File.dirname(File.join(project, file)))
      File.binwrite(File.join(project, file), text)
    end
    Bundler.with_unbundled_env do
      system("git", "init", "-q", chdir: project) || abort("rake build:check: git init failed")
      expected = IO.popen(started, [sh, "-c", "env"], &:read)
      actual = IO.popen(started, [app, "check", "-C", project], err: %i[child out], &:read)
      abort "rake build:check: #{app} check exited with #{$?.exitstatus}, not 0:\n#{actual}" unless $?.success?

      problems = HelperEnvironment.problems(started: expected, helper: File.read(File.join(project, "helper-env.txt")))
      unless problems.empty?
        abort "rake build:check: can't say that a helper of #{app} got the environment it was started with:\n" +
          problems.map { |problem| "  #{problem}" }.join("\n")
      end

      puts "#{app} check: starts a helper with the environment it was started with"
    end
  end
end
