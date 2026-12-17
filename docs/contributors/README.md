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

`mise trust` lets mise read `mise.toml`, which pins the tools. `mise x --` installs the Ruby that `mise.toml` pins, and runs `tasks/setup.rb` on it. The script asks nothing, needs no sudo, and is safe to run again, which takes a few seconds when nothing has changed. On macOS and Linux, `bin/setup` is a shell script that runs those two commands, and prints where to get mise when mise is missing:

```console
$ bin/setup
```

- **Tools.** The script installs the tools `mise.toml` pins: Ruby, Node, `usage`, Python with `uv` and the REUSE tool, and Alibi. Tools listed only in your mise configuration stay uninstalled. To install fewer, set `MISE_ENABLE_TOOLS` to a comma-separated list of tools, such as `ruby,node`.
- **Gems and packages.** The script runs `tasks/release_gems.rb`, which downloads the gems that rubygems.org doesn't have, such as ferro-kdl, from their GitHub releases into `vendor/cache`, and checks each against its SHA-256 in `Gemfile.lock`. It downloads the file for your platform only, the one Bundler installs. It then runs `bundle install --no-cache`, which installs them from there, then `bundle exec rake fixtures`, which runs `npm ci` for each built-in plugin and each of its test fixtures, so that the tests find the packages they lock.
- **Where the gems go.** Bundler puts the gems in `~/.cache/crosslint/bundle`, outside the repository, because RuboCop and `reuse lint` read gems in any folder inside it. To use another folder, set `BUNDLE_PATH` before you run the script. `bundle exec` reads `BUNDLE_PATH` from the environment too, so set it again for every `bundle exec`:

  ```console
  $ export BUNDLE_PATH="$HOME/.cache/crosslint/bundle"
  ```

- **Worktrees.** Run `bin/setup` in the clone itself, never in a Git worktree: the pre-commit hook below is shared by every worktree of a clone. In a worktree, run `mise install`, `mise exec -- ruby tasks/release_gems.rb`, and `bundle install --no-cache` instead.
- **The pre-commit hook.** The script writes a `pre-commit` hook into the clone's hooks folder. Before each commit, the hook runs `bin/pre-commit`, which runs `rake check` on the working tree. `git commit --no-verify` skips the hook. The script installs no hook, and says why, when `CI` is set, when `core.hooksPath` is set (Git then reads hooks from that folder, so make a `pre-commit` hook there that runs `bin/pre-commit`), when a `pre-commit` hook that the script didn't write is already there (the script leaves it as it is), or when the folder isn't a Git clone.

## The gate before a push

Run `rake check` before every push:

```console
$ mise exec -- bundle exec rake check
```

`bundle exec rake` and `bundle exec rake gate` run the same task. It runs every check that CI's Linux job runs, in three lanes at the same time, so that the gate takes as long as its slowest lane:

1. The short checks, one after another, cheapest first:
   1. `usage lint` of `crosslint.usage.kdl`, and a check that `docs/reference/cli.md` is what `usage` generates from it.
   2. Every Ruby example in the documentation, with the results it shows.
   3. CrossLint's check of this repository (`.config/crosslint/config.kdl`), which finds a file under `lib/` with no signature under `sig/` and a relative Markdown link that points nowhere.
   4. Alibi, which fails on each banned pattern that has no alibi.
   5. RuboCop, and `tsc` in strict mode over the JavaScript of each built-in plugin.
   6. `rbs validate` of `sig/`, and a check that every public part of CrossLint has a doc comment there.
   7. RubyCritic, `reuse lint`, and Steep.
   8. Each built-in plugin's tests on the oldest Node that its `package.json` supports.
2. The tests, with a coverage of 100% for each file.
3. The same tests under RBS's runtime type checker, which write their coverage report to `coverage/rbs`.

A test run (`test`, `test:rbs`, and `test:oldest_node`) fails on any Ruby warning about a file of the project, in `lib/`, `exe/`, `tasks/`, `test/`, or `plugins/`, and prints each warning with its file and line at the end; warnings about gems and Ruby's own files don't fail it.

Each check runs as a `rake` of its own and runs to its end, whichever check fails. `rake check` prints each check's output whole, in the order above, once that check and the ones before it have ended, then names the checks that failed. Each check runs in a process tree of its own, as a plugin's helper does: a process group on macOS and Linux, and a job object on Windows. Ctrl-C ends every check that is running at once, with every process in its tree, and when a check exits, `rake check` ends whatever it left running in the tree. A process that leaves the tree, such as one that calls `setsid` on macOS or Linux, keeps running; [the plugins page](design/plugins.md#known-limits) lists the limits.

`bundle exec rake -T` lists each check as a separate task, so that you can run one while you work, such as `rake rubocop` or `rake test`:

```console
$ mise exec -- bundle exec rake -T
$ mise exec -- bundle exec rake test
```

The tests that behave differently on Windows, or that read the path separator, run on Windows and on the other systems in CI, as [CONTRIBUTING.md](../../CONTRIBUTING.md#committing-to-the-trunk) says.

## Continuous integration

GitHub runs three workflows for a push to `trunk`, and `ci.yml` also runs for a tag.

- [`fast.yml`](../../.github/workflows/fast.yml) runs for each push to `trunk` and each pull request. On Linux, it sets the clone up with `tasks/setup.rb` and runs `rake check`, so that each commit gets a verdict.
- [`ci.yml`](../../.github/workflows/ci.yml) runs on pushes to `trunk` in batches, for every pull request, and for each pushed `v0.*.*` tag. It runs `rake check` on Linux, and the tests on macOS and Windows. For a tag, it also builds the app with Fledge for each platform, smoke-tests each archive, and calls the release workflow of `setdef/Cutter`, which publishes the release. On `trunk`, that last job only reports in the run's summary the version that the commit would release as.
- [`build-cop.yml`](../../.github/workflows/build-cop.yml) watches both workflows on `trunk`. When a run is red, it runs the failed jobs again. When they fail again, it finds the commit that broke `trunk`, bisecting the batch when the run tested several commits, and reverts that commit.

The comment at the top of each workflow file describes it in full.

## Questions and corrections

Ask in the [CrossLint category](https://forum.setdef.com/c/crosslint), or say there that this page is wrong.
