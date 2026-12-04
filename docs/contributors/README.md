# Contributor documentation

You have cloned CrossLint and want to change it. This page sets up the clone, then lists the pages for the people who change CrossLint. [CONTRIBUTING.md](../../CONTRIBUTING.md) has the rules for every change. Every other page in `docs/` is for CrossLint's users.

## Setting up a clone

Install [mise](https://mise.jdx.dev/installing-mise.html), which installs the tools CrossLint is built with. In the clone, run:

```console
$ mise trust -q mise.toml
$ mise x -- ruby tasks/setup.rb
```

This works on macOS, Linux, and Windows. `mise trust` lets mise read `mise.toml`, which pins the tools. `mise x --` installs the Ruby that `mise.toml` pins, and runs `tasks/setup.rb` on it. The script asks nothing, needs no sudo, and is safe to run again, which takes a few seconds when nothing has changed.

On macOS and Linux, `bin/setup` is a shell script that runs those two commands. It prints where to get mise when mise is missing.

```console
$ bin/setup
```

### What the script installs

- The tools `mise.toml` pins: Ruby, Node, `usage`, Python with `uv` and the REUSE tool, and Alibi. Tools listed only in your mise configuration stay uninstalled. To install fewer, set `MISE_ENABLE_TOOLS` to a comma-separated list of tools, such as `ruby,node`.
- The gems, with `bundle install`.
- The packages that the tests lock, with `bundle exec rake fixtures`, which runs `npm ci` for each built-in plugin and each of its test fixtures.
- A pre-commit hook, below.

### Where the gems go

Bundler puts the gems in `~/.cache/crosslint/bundle`, outside the repository, because RuboCop and `reuse lint` read gems in any folder inside it. To use another folder, set `BUNDLE_PATH` before you run the script. `bundle exec` reads `BUNDLE_PATH` from the environment too, so set it again for every `bundle exec`:

```console
$ export BUNDLE_PATH="$HOME/.cache/crosslint/bundle"
```

### The pre-commit hook

The script writes a `pre-commit` hook into the clone's hooks folder. Before each commit, the hook runs `bin/pre-commit`, which runs the quality gates on the working tree. `git commit --no-verify` skips the hook. Git shares one hooks folder among every worktree of a clone, so the hook runs in each of them.

The script installs no hook, and says why, when:

- `CI` is set.
- `core.hooksPath` is set, since Git then reads hooks from that folder. Make a `pre-commit` hook there that runs `bin/pre-commit`.
- A `pre-commit` hook that the script didn't write is already there. The script leaves it as it is.
- The folder isn't a Git clone.

### Running the gates by hand

`bundle exec rake` runs every quality gate, the ones CI's Linux job runs, and is the same as `bundle exec rake check`. `bundle exec rake -T` lists each gate as a separate task, such as `rake rubocop` or `rake test`.

```console
$ mise exec -- bundle exec rake
$ mise exec -- bundle exec rake -T
$ mise exec -- bundle exec rake test
```

## The pages for contributors

- [CONTRIBUTING.md](../../CONTRIBUTING.md): the rules for every change, such as how a change lands on the trunk, how a commit message is written, and which gates a change passes.
- [Design](design/README.md): how each part of CrossLint works and why it is shaped that way, for the people who change that part.
- [Decision log](decisions/README.md): the few decisions that CrossLint's structure rests on, one record each.
- [Glossary](../glossary.md): the words that CrossLint's code and prose use for its concepts.

## Questions and corrections

Ask in the [CrossLint category](https://forum.setdef.com/c/crosslint), or say there that this page is wrong.
