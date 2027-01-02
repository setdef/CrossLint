# Contributor documentation

These pages are for the people and agents who change CrossLint. They say how to set up a clone, which checks a change passes before a push, and which checks CI runs after it. Every other page in `docs/` is for CrossLint's users.

- [Working rules](../../CONTRIBUTING.md): the rules for every change, such as how a change lands on the trunk, how a commit message is written, and which gates a change passes. Read it before your first commit.
- [Design](design/README.md): how each part of CrossLint works and why it is shaped that way, for the people who change that part.
- [Decision log](decisions/README.md): the few decisions that CrossLint's structure rests on, one record each.
- [Glossary](../glossary.md): the words that CrossLint's code and prose use for its concepts.

## Setting up

Install [mise](https://mise.jdx.dev/installing-mise.html), which installs the tools CrossLint is built with. In the clone, run the setup step, the same way on macOS, Linux, and Windows:

```console
$ mise trust -q mise.toml
$ mise x -- ruby tasks/setup.rb
```

`mise trust` lets mise read `mise.toml`, which pins the tools. `mise x --` installs the tools you lack of those that `mise.toml` and your mise configuration list, and runs `tasks/setup.rb` on the Ruby that `mise.toml` pins. The script asks nothing, needs no sudo, and is safe to run again, which takes a few seconds when nothing has changed. On macOS and Linux, you can run `bin/setup` instead. It installs only that Ruby before it starts the script, so the tools in your mise configuration stay uninstalled, and it prints where to get mise when mise is missing:

```console
$ bin/setup
```

When mise can't download that Ruby, as on a poor network, both ways stop with mise's error. Run the command again.

- **Tools.** The script installs the tools `mise.toml` pins: Ruby, Node, `usage`, Python with `uv` and the REUSE tool, Alibi, and the command line of Cutter. On Linux, it also compiles libffi, the C library that the `fiddle` gem needs, from the source that `mise.toml` pins. The script itself installs no tool that only your mise configuration lists. To install fewer, set `MISE_ENABLE_TOOLS` to a comma-separated list of tools, such as `ruby,node`, or `ruby,node,http:libffi` on Linux.
- **Gems and packages.** The script runs `bundle install`, which installs the gems that `Gemfile.lock` locks, then `bundle exec rake fixtures`, which runs `npm ci` for each built-in plugin and each of its test fixtures, so that the tests find the packages they lock.
- **Where the gems go.** Bundler puts the gems in `~/.cache/crosslint/bundle`, outside the repository, because RuboCop and `reuse lint` read gems in any folder inside it. To use another folder, set `BUNDLE_PATH` before you run the script. `bundle exec` reads `BUNDLE_PATH` from the environment too, so set it again for every `bundle exec`:

  ```console
  $ export BUNDLE_PATH="$HOME/.cache/crosslint/bundle"
  ```

- **Worktrees.** Run `bin/setup` in the clone itself, never in a Git worktree: the pre-commit hook below is shared by every worktree of a clone. In a worktree, run `mise install`, `mise exec -- bundle install`, and `mise exec -- bundle exec rake fixtures` instead.
- **The pre-commit hook.** The script writes a `pre-commit` hook into the clone's hooks folder. Before each commit, the hook runs `bin/pre-commit`, which runs every check of [`rake check`](#the-gate-before-a-push) but the build of the documentation site, on the working tree. `git commit --no-verify` skips the hook. The script installs no hook, and says why, when `CI` is set, when `core.hooksPath` is set (Git then reads hooks from that folder, so make a `pre-commit` hook there that runs `bin/pre-commit`), when a `pre-commit` hook that the script didn't write is already there (the script leaves it as it is), or when the folder isn't a Git clone.

## Line endings

`.gitattributes` says `* text=auto`, so Git checks each text file out with the line ending of the system: LF on macOS and Linux, CRLF on Windows. RuboCop's `Layout/EndOfLine` expects the same (its `native` style), and `rake rubocop` reports every Ruby file in a clone with the other ending, as "Carriage return character detected" on macOS and Linux and "Carriage return character missing" on Windows.

Git's defaults give the right endings: a clone on macOS or Linux with no `core.autocrlf` or `core.eol` setting, and a clone with Git for Windows' default of `core.autocrlf=true`. These give the wrong ones:

- On Windows, `core.autocrlf=input`, or `core.eol=lf` with `core.autocrlf` not `true`.
- On macOS and Linux, `core.autocrlf=true`, or `core.eol=crlf` with `core.autocrlf` not `input`.
- A clone checked out while `.gitattributes` said `eol=lf`, until its files are checked out again.
- A copy of a commit's files made without a checkout, such as the output of `git archive`. It holds the commit's bytes, which end in LF, so it fails on Windows. Check the commit out in a clone instead.

To set up a clone, give `git clone` the setting for your system, so that the settings in your Git configuration files can't change the result. On Windows:

```console
$ git clone -c core.autocrlf=true https://github.com/setdef/CrossLint.git
```

On macOS and Linux:

```console
$ git clone -c core.autocrlf=input https://github.com/setdef/CrossLint.git
```

`git clone -c` writes the setting into the clone's `.git/config`, which every worktree of the clone shares, and applies it to the first checkout. Put `-c` after `clone`: `git -c ... clone` applies the setting to the clone command only.

To see which settings a clone uses, run this. Each line shows the file that holds the setting, and the last line for a name wins:

```console
$ git config --show-origin --get-regexp "core\.(autocrlf|eol)"
```

To fix a clone whose files have the wrong ending, set `core.autocrlf` in the clone as above (`true` on Windows, `input` on macOS and Linux), and check every file out again:

```console
$ git config core.autocrlf true
$ git rm --cached -r -q .
$ git reset --hard -q
```

Use `input` in place of `true` on macOS and Linux. `git reset --hard` discards the uncommitted changes to tracked files, so commit them first. It alone leaves a file that Git sees as unchanged as it is, which is why `git rm --cached` comes first. Untracked files stay as they are. A worktree has files of its own and shares the clone's settings, so run the last two commands in each worktree whose files have the wrong ending.

Then `rake rubocop` passes:

```console
$ mise exec -- bundle exec rake rubocop
```

## The gate before a push

Run `rake check` before every push:

```console
$ mise exec -- bundle exec rake check
```

`bundle exec rake` and `bundle exec rake gate` run the same task. It runs every check that CI's Linux job runs, in three lanes at the same time, so that the gate takes as long as its slowest lane:

1. The short checks, one after another, cheapest first:
   1. `usage lint` of `crosslint.usage.kdl`, and a check that `docs/reference/cli.md` is what `usage` generates from it.
   2. [`cutter lint`](https://github.com/setdef/Cutter/blob/v3.2.1/docs/reference/cli.md#cutter-lint), which checks what Cutter reads to make [a release](#releases): its settings, the changelog, the version files, and how the workflows call it.
   3. Every Ruby example in the documentation, with the results it shows.
   4. CrossLint's check of this repository (`.config/crosslint/config.kdl`), which finds a file under `lib/` with no signature under `sig/` or `sig/_internal/` and a relative Markdown link that points nowhere.
   5. Alibi, which fails on each banned pattern that has no alibi.
   6. RuboCop, and `tsc` in strict mode over the JavaScript of each built-in plugin.
   7. `rbs validate` of `sig/`, and of [the public signatures](design/public-ruby.md) alone, and a check that every class and every method but the private ones has a doc comment in `sig/`.
   8. RubyCritic, `reuse lint`, and Steep.
   9. Each built-in plugin's tests on the oldest Node that its `package.json` supports.
   10. The tests of [the package for PyPI](design/pypi.md), with a coverage of 100%.
   11. A build of [the documentation site](#the-documentation-site), which the check throws away, so that a broken link or image, or a page for a private class, fails before the push.
2. The tests, with a coverage of 100% for each file.
3. The same tests under RBS's runtime type checker, which write their coverage report to `coverage/rbs`.

A test run (`test`, `test:rbs`, and `test:oldest_node`) fails on any Ruby warning about a file of the project, in `lib/`, `exe/`, `tasks/`, `test/`, or `plugins/`, and prints each warning with its file and line at the end; warnings about gems and Ruby's own files don't fail it.

The build of the site is `rake site`. RDoculous builds the commit that `HEAD` points to and each release tag, so commit your change before you check it. The pre-commit hook leaves this build out, since it runs before its commit exists: it runs `rake check:pre_commit`, the other checks in the same lanes.

Each check runs as a `rake` of its own and runs to its end, whichever check fails. `rake check` prints each check's output whole, in the order above, once that check and the ones before it have ended, then names the checks that failed. Each check runs in a process tree of its own, as a plugin's helper does: a process group on macOS and Linux, and a job object on Windows. Ctrl-C ends every check that is running at once, with every process in its tree, and when a check exits, `rake check` ends whatever it left running in the tree. A process that leaves the tree, such as one that calls `setsid` on macOS or Linux, keeps running; [the plugins page](design/plugins.md#known-limits) lists the limits.

`bundle exec rake -T` lists each check as a separate task, so that you can run one while you work, such as `rake rubocop` or `rake test`:

```console
$ mise exec -- bundle exec rake -T
$ mise exec -- bundle exec rake test
```

The tests that behave differently on Windows, or that read the path separator, run on Windows and on the other systems in CI, as [CONTRIBUTING.md](../../CONTRIBUTING.md#committing-to-the-trunk) says.

## Verifying the tests with Poka-Yoke Mutation

`pym`, the command of [Poka-Yoke Mutation](https://github.com/setdef/PokaYokeMutation), puts one known defect at a time into Ruby files, runs the tests that run the changed code, and lists each defect that none of them rejected. Its scope is the Ruby files of `lib/`, which include `lib/cross_lint/testing/`, the contract tests that every adapter of a port passes, and the Ruby files of the plugins in `plugins/`. `rake check` doesn't run it, and neither does a push: [the Mutation workflow](#continuous-integration) runs it on a schedule. `.config/pym/config.kdl` has its options.

`pym` isn't in the `Gemfile`. Install it from RubyGems.org into the Ruby that runs the tests, and again after the version in this command changes. [`mutation.yml`](../../.github/workflows/mutation.yml) installs the same version, so change both together:

```console
$ mise exec -- gem install pym -v 0.4.1 --no-document
```

`pym` has no build for Intel Macs, or for Linux without glibc. Once it's installed, verify the files you changed, with `-s`. Run `pym` by name, not through `bundle exec`, and set `BUNDLE_PATH` as for the other commands, since `pym` sets up the bundle from it. `pym` runs the tests on the `ruby` it finds on `PATH`, where `mise exec` puts the Ruby that `mise.toml` pins:

```console
$ mise exec -- pym verify -s lib/cross_lint/core/version_tag.rb
```

`pym` writes its log to the terminal and to `reports/mutation/mutation.html`, which Git ignores, and doesn't edit the files it verifies. The log lists each miss, a defect that no test rejected, with its file and line, and the tests that ran that code. Strengthen one of those tests, write the missing test, or delete the code that nothing needs. [How to choose a countermeasure for a miss](https://github.com/setdef/PokaYokeMutation/blob/v0.4.1/docs/how-to/answer-a-miss.md) shows each.

Without `-s`, `pym` makes red rabbits from every file in scope: more than ten thousand, which each run through the tests that run their code. Give `-s` the files you changed.

`pym` pulls the andon cord, and exits with status 1, when the miss rate is over `andon` in `.config/pym/config.kdl`. That is the miss rate of a full verification on Linux, so the rate of a few files can be over it. `pym` counts only the code that runs on the system it runs on: `lib/cross_lint/adapters/job_object.rb`, which runs only on Windows, has no controls on Linux. Lower `andon` when a verification of the whole scope on Linux ends with a lower miss rate, and never raise it.

`pym` empties `Minitest::Runnable.runnables` as it loads the tests, so that its process doesn't run them again when it exits. Under `pym`, a test that reads that list sees an empty list, and fails in the green rabbit test, where `pym` runs the tests on your unchanged code. Find test classes with `ObjectSpace.each_object(Class)` instead.

`test/test_helper.rb` fails a test that makes no assertion. `pym` empties the body of a test method in `lib/cross_lint/testing/`, and Minitest would pass the emptied test; this check fails it, so `pym` rejects that defect. A test that checks only that code raises nothing needs an assertion, such as `assert_silent`.

## Continuous integration

GitHub runs three workflows for a push to `trunk`, `fast.yml`, `ci.yml`, and `docs.yml`, and a fourth, `build-cop.yml`, when a run of `fast.yml` or `ci.yml` ends. A fifth, `mutation.yml`, runs on a schedule.

- [`fast.yml`](../../.github/workflows/fast.yml) runs for each push to `trunk` or a release branch, and for each pull request. On Linux, it sets the clone up with `tasks/setup.rb` and runs `rake check`, so that each commit gets a verdict. Its checkout, like `ci.yml`'s for `rake check`, has the whole history, since the build of the site reads every release tag.
- [`ci.yml`](../../.github/workflows/ci.yml) runs on pushes to `trunk` in batches, for every pull request, and for the tag `v1.0.0`. It runs `rake check` on Linux, and the tests on macOS and Windows. It also builds the app with Fledge for each platform, and smoke-tests each archive, the Linux one on [the oldest glibc CrossLint supports](#moving-fledge). It writes the wheels for PyPI from the archives that passed. Its jobs that call `setdef/Cutter` [release](#releases) what the run tested, and [publish its packages](#the-package-registries).
- [`build-cop.yml`](../../.github/workflows/build-cop.yml) calls the build cop of `setdef/Cutter`, which watches `fast.yml` and `ci.yml` on `trunk`. When a run is red, the build cop runs the failed jobs again. When they fail again, it takes back Cutter's commit for the release, if the run made one, finds the commit that broke `trunk`, bisecting the batch when the run tested several commits, and reverts that commit.
- [`docs.yml`](../../.github/workflows/docs.yml) builds [the documentation site](#the-documentation-site) and publishes it to GitHub Pages. It runs for each push to `trunk`. `ci.yml`'s last job starts it after a release, and after a push by the build cop. You can also start it by hand. The build cop doesn't watch it, since publishing the site can fail for a reason that no commit caused.
- [`mutation.yml`](../../.github/workflows/mutation.yml) runs every night, and when started by hand, on Linux. It sets the clone up as `fast.yml` does, installs `pym` into the Ruby that runs the tests, and runs a full verification, which fails the job when `pym` pulls the andon cord or can't finish. It keeps the verification log as the artifact `error-proofing-verification-log`. The build cop doesn't watch it, so a red run reverts no commit.

The comment at the top of each workflow file describes it in full.

## Releases

A push to `trunk` releases CrossLint when `CHANGELOG.md` lists something under `## [Unreleased]`. Nobody picks the version, pushes a tag, or dates the changelog: [Cutter](https://github.com/setdef/Cutter/blob/v3.2.1/docs/README.md) does, in the run of `ci.yml` that the push starts.

1. Before the tests, Cutter pushes a commit to `trunk`, such as `chore: release v0.6.0`, with the next version in `crosslint.usage.kdl`, `Gemfile.lock`, and `docs/reference/cli.md`, and with a dated heading in the changelog over the entries.
2. The run's other jobs test that commit and build its archives.
3. Once every job has passed, Cutter tags the commit, and publishes the GitHub release with the archives, the gems, `SHA256SUMS`, and the changelog's entries.
4. Cutter publishes the release's packages to [RubyGems.org, npm, and PyPI](#the-package-registries).

When a job before the release fails twice, the build cop takes Cutter's commit back, and the entries are under `## [Unreleased]` again.

- **Start an entry with `**Breaking:**` when the change breaks something people rely on.** Cutter chooses the version from the entries: a breaking one, or any under `### Removed`, raises the middle number before 1.0.0, and the others raise the last. Without the marker, people's tools install the change as if it were safe: [How Cutter picks a version](https://github.com/setdef/Cutter/blob/v3.2.1/docs/explanation/versions.md).
- **Land a change without its entry to keep it out of a release's notes until it's ready,** and add the entry when it is. The code goes out with the next release either way, so it has to be fit to ship.
- **After a rebase, look where your entry went.** When Cutter has dated the section meanwhile, Git can put the entry under the released version's heading without a conflict. Move it back to `## [Unreleased]`.
- **Leave the version in the files alone.** Cutter never lowers a number, and releases nothing while a file states a higher one than the next release's. [`.config/cutter.yml`](../../.config/cutter.yml) lists the places that state it.
- **1.0.0 is the maintainer's.** Cutter releases it only when its commit and the tag `v1.0.0` are pushed together: [How to release 1.0.0](https://github.com/setdef/Cutter/blob/v3.2.1/docs/how-to/release-1.0.md).
- **Move every pin of Cutter together:** each workflow that calls it, `mise.toml`, and the release in the first line of `.config/cutter.yml`. Then see each line where the new release will write the next version number:

  ```console
  $ mise exec -- cutter lint --places
  ```

To stop a release that is under way, follow [How to stop a release](https://github.com/setdef/Cutter/blob/v3.2.1/docs/how-to/stop-a-release.md). When Cutter needs a person, it files an issue in this repository, labeled `cutter`, that says what to do.

## The package registries

Every release goes to RubyGems.org, npm, and PyPI as the package `crosslint`, from the jobs of [`ci.yml`](../../.github/workflows/ci.yml) that start after it. The package on PyPI [downloads the app](design/pypi.md), and the others contain it. A registry takes nothing from a job until a person connects the two.

### Connecting a registry

The repository doesn't store a token for any registry. Each registry trusts a workflow of this repository instead, when it runs in the GitHub environment named for the registry's job, which only `trunk`, release branches, and version tags may use. An admin of the repository who owns an account on the registry, with two-factor authentication, makes that connection once. Run each command as `mise exec -- cutter …`, which is the `cutter` that `mise.toml` pins, with `--dry-run` first to read what it would do:

- **RubyGems.org:** `cutter connect rubygems` pushes the gems of the newest release, if RubyGems.org lacks them, and has it trust Cutter's `rubygems.yml`. That release has to have gems.
- **npm:** `cutter connect npm` publishes the packages in the artifact `npm-packages` of the newest release's run, and has npm trust `ci.yml` for each. That artifact lacks [a platform that npm lacks](#a-platform-that-npm-lacks). Release again within 2 days, or npm forgets the connection.
- **PyPI:** `cutter connect pypi crosslint` shows the page on PyPI where you enter the values. The next release creates the project, and until then anyone can take the name.

Run the command for a registry again after you rename `ci.yml`. [Publish a gem](https://github.com/setdef/Cutter/blob/v3.2.1/docs/how-to/push-gems.md), [Publish packages to npm](https://github.com/setdef/Cutter/blob/v3.2.1/docs/how-to/publish-to-npm.md), and [Publish wheels to PyPI](https://github.com/setdef/Cutter/blob/v3.2.1/docs/how-to/publish-to-pypi.md) have the details.

### A platform that npm lacks

npm lets a workflow publish only a package that it has, so a person publishes the first version of each platform's package, and npm can refuse it. Cutter holds back every npm package of a release when one can't go out. So the job "Choose the npm packages" asks npm, after each release, which of the packages it has. It leaves the others out of the artifact that Cutter publishes, and out of what the package `crosslint` installs (`tasks/npm_packages.rb`). Where npm lacks the package for a person's system, `npm install crosslint` succeeds, and the command stops and says which package isn't installed.

To add a platform to npm, here Windows, publish its package from the newest release's run, whose ID is `RUN_ID`, and then connect it at once. A release that finds the package on npm before npm trusts `ci.yml` for it publishes nothing to npm:

```console
$ gh run download RUN_ID --repo setdef/CrossLint --name packages-windows-x86_64 --dir npm-first
$ npm publish ./npm-first/crosslint-win32-x64-*.tgz --access public
$ mise exec -- cutter connect npm crosslint-win32-x64
```

The next release has the platform, and has to come within 2 days, or npm forgets the connection. Then take out what these say of npm and Windows: the [README](../../README.md), the [package reference](../reference/packages.md#npm-on-windows), and the pages that link there, which are [Add CrossLint to a project](../how-to/add-to-a-project.md#add-the-package), [Install CrossLint for yourself](../how-to/install.md), [Fix an installation](../how-to/fix-an-installation.md), [Move an Angular project from ng-nudge](../how-to/move-from-ng-nudge.md), [Getting started](../getting-started.md), [Run CrossLint in CI](../how-to/run-in-ci.md#run-the-crosslint-that-the-project-pins), and [About CrossLint's packages](../explanation/packages.md#choosing-a-source). Take out "on macOS or Linux" from the message in `pypi/crosslint/__init__.py` too, and add a changelog entry.

### When a publication fails

The GitHub release and the other registries go on, and the run stays green. Cutter files an issue in this repository, such as "Cutter can't publish `v1.2.3` to npm", that says why.

1. Find the reason in Cutter's table for [RubyGems.org](https://github.com/setdef/Cutter/blob/v3.2.1/docs/reference/rubygems.md#what-a-run-says), [npm](https://github.com/setdef/Cutter/blob/v3.2.1/docs/reference/npm.md#what-a-run-says), or [PyPI](https://github.com/setdef/Cutter/blob/v3.2.1/docs/reference/pypi.md#what-a-run-says), and do what it says.
2. Run that registry's job of the release's run again, from the run's page. It publishes only what is missing. For PyPI, do so within 14 days of the release, after which PyPI takes no more files for the version. When Cutter says that the artifact `npm-packages` has no `.tgz` file, npm didn't say which packages it has: run "Choose the npm packages" again instead, and GitHub runs the npm job after it.

When the packages themselves are wrong, put the cause right on `trunk` and release again. No registry takes a second file for a version it has. Keep every archive of a GitHub release whose version is on PyPI, since the package downloads it.

## Moving Fledge

On each platform that it releases an archive for, CrossLint supports the system versions that the Fledge it is built with supports, so moving Fledge can move them. Read [Fledge's platforms page](https://github.com/setdef/Fledge/blob/v0.37.7/docs/reference/platforms.md) at the tag of the release you move to, change the tag in that link, and make each of these agree with the page:

- **The versions users read:** the [README's Compatibility section](../../README.md#compatibility), [Systems](../reference/packages.md#systems) in the package reference, the reason [Run CrossLint in CI](../how-to/run-in-ci.md) gives for its runner, and the systems in `long-description` in `fledge.kdl`, which the gem's page shows. Add a changelog entry that says which versions changed.
- **The Linux smoke test's image,** in [`ci.yml`](../../.github/workflows/ci.yml): a system with the oldest glibc the page gives for `x86_64-linux`, with Git, pinned by digest. [`smoke-archive.sh`](../../.github/scripts/smoke-archive.sh) fails there when one of the archive's compiled files needs a newer glibc or libstdc++ than the system has.
- **The tags of the wheels for PyPI,** in `PLATFORMS` in `tasks/pypi_wheels.rb`, which have pip and uv refuse older systems: the oldest macOS and glibc the page gives.
- **The macOS runner** of `ci.yml`'s build and smoke test jobs: the oldest macOS the page gives.
- **Ruby.** Pin the Ruby of that release's runtimes in `mise.toml`, and for Windows, change the download's URL and SHA-256 there.

## The documentation site

[The site](https://setdef.github.io/CrossLint/) holds the Markdown pages of the repository and the doc comments of [the Ruby that a plugin's author can use](design/public-ruby.md), for trunk and for each minor version of each release, in the highest release of that minor version. [RDoculous](https://github.com/setdef/RDoculous) builds it, with the settings in [`.config/rdoculous/config.kdl`](../../.config/rdoculous/config.kdl). [RDoculous's calling workflow](https://github.com/setdef/RDoculous/blob/v1.0.0/.github/workflows/github-pages.yml) installs the app of the release that `docs.yml` pins, builds trunk from its tip and every release from its tag, and deploys the result.

- **The site is published after each push to `trunk` and each release.** GitHub starts `docs.yml` for your push, beside `ci.yml`, so the site has the push's docs while its tests still run. GitHub starts nothing for a push or a tag that a workflow run makes with its token, so `ci.yml`'s last job starts `docs.yml` once Cutter has published a release, and at the end of a run that tests a push by the build cop, such as a revert, if every job of that run passes.
- **The newest docs are published last.** `docs.yml` builds and publishes in one run at a time, and a newer run replaces one that waits, which GitHub then shows as canceled. Each run builds `trunk`'s tip and every release tag as they are when its turn comes, so the last run has the newest docs, whether a push or a release started it.
- **To publish the site again,** start `docs.yml` on `trunk` from the Actions tab. Don't rerun the failed publish job of an old run: it publishes the site that the old run built, over a newer one.
- **The repository's settings.** Pages publishes from GitHub Actions, and the `github-pages` environment allows deployments from `trunk`, where `docs.yml` runs. Without that rule, GitHub refuses the deployment and the job fails.
- **Move both pins to move RDoculous.** `docs.yml` and the `Gemfile` have the same release. In `docs.yml`, change the commit and the version in the comment of the job's `uses:` together, to a commit that a release tag of RDoculous points at. In the `Gemfile`, change the version, then run `bundle install`. Read the release's changelog for settings that `config.kdl` can use.
- **The site holds no code.** RDoculous gives every Ruby and text file a page, so `config.kdl` excludes the code, the signatures in `sig/_internal/`, and the tool settings. When you add such a file in a place that no `exclude` covers, add it there. A file that a page links to stays on the site, so `hide` it from the sidebar instead: excluding it breaks the link.
- **The only classes on the site are the public ones.** `rake site` fails when a class page of any version isn't one of a class that `sig/` declares outside `sig/_internal/`, or when such a class has no page on trunk. [Public Ruby](design/public-ruby.md#making-a-class-public) says how to make a class public. A release from before `sig/_internal/` has no class pages.
- **A broken link or image fails the build,** and `rake check` before that. RDoculous checks the links and images of every version it builds, and a build with a broken one publishes nothing. A link to a folder, such as `plugins/`, leads to the folder's index, which RDoculous writes only for a folder that a `section` of `config.kdl` lists. After a failure, put the cause right on `trunk`: your push starts `docs.yml` again. A link in an older release that fails can't be changed, so leave its file out with `exclude`, or set `oldest-version` above that release.

## Questions and corrections

Ask in the [CrossLint category](https://forum.setdef.com/c/crosslint), or say there that this page is wrong.
