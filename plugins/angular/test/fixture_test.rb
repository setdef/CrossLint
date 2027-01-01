# frozen_string_literal: true

require "test_helper"
require "open3"

module CrossLint
  # The Angular plugin on its fixture, an Angular-shaped project with a
  # component, stub, and interface for each form of input and output, a
  # file of each role, and a debt file moved unchanged from ng-nudge. Its
  # helper runs on Node with the plugin's own ts-morph. What it
  # keeps from ng-nudge, with a test for each ng-nudge defect that reading
  # TypeScript could copy and doesn't.
  class AngularFixtureTest < Minitest::Test
    FIXTURE = File.join(__dir__, "fixture")

    # The inputs and outputs the plugin finds in each component whose stub
    # and interface have none of them.
    MISSING = {
      # A decorated input with no initializer, a setter, model(),
      # outputFromObservable(), and aliases (lib/artifact/api.js:52-88).
      "card" => %w[input:caption input:noInit input:open input:size input:tip output:changes output:openChange],
      # Each form Angular's compiler resolves to its API, by the name the
      # API is imported under.
      "forms" => [
        *%w[renamedInput renamedModel renamedDecorated namespacedInput namespacedRequired namespacedModel namespacedDecorated].map { "input:#{it}" },
        *%w[parenthesized asserted quoted-name fromConst fromTemplateConst fromTemplate].map { "input:#{it}" },
        *%w[renamedModelChange renamedOutput namespacedModelChange namespacedOutput].map { "output:#{it}" },
  ],
      # Its own, and those of each base Angular's compiler reads: a class
      # of the project's through a mixin, whose plain property keeps its
      # base's input, and a directive from a declaration file. made's base,
      # a class a function makes, has none it reads.
      "derived" => %w[input:own input:label input:packagedAlias input:legacyAlias input:value output:picked output:valueChange],
    }.freeze

    # ng-nudge reports, on the same project, each line here marked "both".
    # Each other line is one ng-nudge's defects hide, and ng-nudge reports
    # three that aren't here: card's interface missing title, which it
    # inherits (lib/artifact/interface-api.js:28-31), and api's spec and
    # menu's stub, which tsconfig.json leaves out
    # (lib/artifact/artifact-file.js:16-18).
    REPORTED = [
      # Both, as one widget (lib/console-output.js:15-24).
      "src/app/b/widget/widget.component.ts: no spec file at src/app/b/widget/widget.component.spec.ts (angular/spec-exists)",
      # Stylesheets relative to the working directory, and the rule's
      # declared severity (lib/artifact/component.artifact.js:71-77).
      "src/app/badge/badge.component.ts: scss file exists at src/app/badge/badge.component.scss (angular/prefer-css-over-scss)",
      # An exception that stops every check (lib/artifact/interface-api.js:20-25).
      "src/app/bare/bare.component.ts: interface file at src/app/bare/bare.component.i.d.ts has no interface, where it should have one " \
        "(angular/interface-matches-component)",
      *MISSING.flat_map do |component, members|
        members.flat_map do |member|
          kind, name = member.split(":")
          [
            "src/app/#{component}/#{component}.component.ts: interface missing #{kind}: #{name} (angular/interface-matches-component)",
            "src/app/#{component}/#{component}.component.ts: stub missing #{kind}: #{name} (angular/stub-matches-component)",
  ]
        end
      end,
      # Both.
      "src/app/directives/highlight.directive.ts: no spec file at src/app/directives/highlight.directive.spec.ts (angular/spec-exists)",
      "src/app/interceptors/log.interceptor.ts: no spec file at src/app/interceptors/log.interceptor.spec.ts (angular/spec-exists)",
      # An exception that stops every check.
      "src/app/pair/pair.component.ts: interface file at src/app/pair/pair.component.i.d.ts has 2 interfaces, where it should have one " \
        "(angular/interface-matches-component)",
      # Both.
      "src/app/panel/panel.component.ts: no stub file at src/app/panel/panel.component.stub.ts (angular/stub-exists)",
      # A silent pass (lib/artifact/api.js:37-38).
      "src/app/profile/profile.component.ts: stub file at src/app/profile/profile.component.stub.ts has no @Component class " \
        "(angular/stub-matches-component)",
      # expects, which turned ng-nudge's checks of the role off (lib/artifact/artifact.js:80-82).
      "src/app/stores/cart.store.ts: no spec file at src/app/stores/cart.store.spec.ts (angular/spec-exists)",
      # Both.
      "src/app/tab/tab.component.ts: no interface file at src/app/tab/tab.component.i.d.ts (angular/interface-exists)",
    ].sort.freeze

    @checking = Mutex.new

    # The fixture's check, run once for the tests that read its result, which
    # is a value no test changes.
    def self.checked(app)
      @checking.synchronize { @checked ||= on_a_copy { |root| app.check(root) } }
    end

    # Runs the block on a copy of the fixture, in a repository of its own. A
    # test checks a copy because Poka-Yoke Mutation runs it with a defect in
    # the code, which can make a check write the debt file.
    def self.on_a_copy
      Dir.mktmpdir("crosslint") do |root|
        FileUtils.cp_r(File.join(FIXTURE, "."), root)
        Open3.capture3("git", "init", "-q", chdir: root)
        yield root
      end
    end

    def test_reports_what_ng_nudge_reports_and_what_its_defects_hid
      packages_installed
      result = self.class.checked(app)

      assert_equal REPORTED, result.violations.map { |violation| "#{violation.artifact}: #{violation.message} (#{violation.plugin}/#{violation.policy})" }
      assert_equal [:warning], result.violations.select { |violation| violation.policy == "prefer-css-over-scss" }.map(&:severity)
      # The detail of a missing member, which tells a debt entry which one it excuses.
      members = MISSING.values.flatten.map { |member| member.tr(":", " ") }
      assert_equal (members * 2).sort, result.violations.select { |violation| violation.message.match?(/ missing (in|out)put: /) }.map(&:detail).sort
      assert_equal [
        "checked 15 component, 1 directive, 1 pipe, 2 service, 1 guard, 1 resolver, 1 interceptor, and 1 store artifacts: " \
          "71 errors, 1 warning, 3 accepted as debt",
        true,
        [],
  ], [result.summary.line, result.failed, result.faults]
    end

    # ng-nudge's debt file names an artifact by its base path, relative to
    # srcDir and without its role, and its rule alone, so its entry for
    # foo's spec excuses the component and the service both, as ng-nudge's
    # does (lib/debt.js:30-35).
    def test_excuses_what_a_debt_file_moved_from_ng_nudge_excuses
      packages_installed
      result = self.class.checked(app)

      assert_empty result.violations.map(&:artifact).grep(%r{/(foo|pipes)/})
      assert_equal ["3 accepted as debt"], result.summary.steps
      assert_equal [
        ".config/crosslint/debt.tsv:2: the entry for angular/spec-exists on app/foo/foo matches the violations of 2 artifacts, " \
          "src/app/foo/foo.component.ts as component and src/app/foo/foo.service.ts as service; crosslint debt update writes one entry for each",
        ".config/crosslint/debt.tsv:3: the entry for angular/spec-exists on app/pipes/currency has no detail, so it matches every violation of " \
          "angular/spec-exists on it; crosslint debt update writes one entry for each, with its detail",
  ],
        result.notices.map { |notice| "#{notice.place}: #{notice.message}" }
    end

    # A project without the helper's command gets exit status 2, naming the
    # plugin and the command.
    def test_stops_with_2_naming_the_plugin_and_node_when_node_isnt_on_the_path
      packages_installed
      without_node = app(helpers: Adapters::ProcessHelpers.new(env: { "PATH" => "" }))
      err = StringIO.new
      status = self.class.on_a_copy do |root|
        CLI.new(["check", "-C", root], out: StringIO.new, err:, env: {}, app: without_node).run
      end

      assert_equal 2, status
      assert_match %(plugin angular needs node on the PATH for its helper "angular", and there is none), err.string
    end

    # The plugin reads TypeScript with its own ts-morph, so a project needs
    # its tsconfig and no typescript package of its own; a tsconfig the
    # helper can't read stops the plugin with what the helper said.
    def test_stops_the_plugin_at_a_project_without_its_tsconfig_or_with_one_the_helper_cant_read
      root = Dir.mktmpdir("crosslint")
      write(root, ".config/crosslint/config.kdl", %(plugin "angular"\n))
      write(root, "src/a/a.component.ts", "")
      write(root, "src/a/a.component.spec.ts", "")
      write(root, "src/a/a.component.stub.ts", "")
      write(root, "src/a/a.component.i.d.ts", "")
      Open3.capture3("git", "init", "-q", chdir: root)
      missing = app.check(root).faults.map(&:message)
      write(root, "tsconfig.json", "{}\n")
      found = app.check(root).faults.map(&:message)
      write(root, "tsconfig.json", "[]\n")
      unreadable = app.check(root).faults.map(&:message)

      assert_equal [[%(failed in helper "angular": reads TypeScript with tsconfig.json, the tsconfig setting's file, which doesn't exist)]],
        [missing.uniq]
      assert_empty found
      assert_equal [%(failed in helper "angular": The root value of a 'tsconfig.json' file must be an object.)], unreadable.uniq
    ensure
      FileUtils.rm_rf(root)
    end

    private def app(**) = App.new(crosslint_ruby: LoadedPlugins::CrossLintRuby.new, **)

    # Installing the plugin's own packages is a setup step, npm ci in
    # plugins/angular, which no test runs.
    private def packages_installed
      modules = File.join(__dir__, "..", "node_modules", "ts-morph")
      flunk "plugins/angular/node_modules/ts-morph doesn't exist; run npm ci in plugins/angular" unless File.directory?(modules)
    end
  end
end
