# Fix an installation

This guide is for when `crosslint` doesn't install, doesn't start, or isn't the version you expect. Find the message you got among the headings. For a message about a configuration or a plugin, CrossLint has started: read the file and the node that the message gives.

## `crosslint: command not found`

On Windows, the message is `'crosslint' is not recognized as an internal or external command`, or PowerShell's longer one.

- **The project has CrossLint in its lockfile:** package managers don't put a project's commands on the `PATH`. Run it as `bundle exec crosslint`, `npx crosslint`, or `uv run crosslint` ([Add CrossLint to a project](add-to-a-project.md#add-the-package)).
- **You installed it for yourself:** the folder that the command went to isn't on the `PATH`. For uv, run `uv tool update-shell`. For npm on macOS and Linux, add the `bin` folder in the folder that `npm prefix --global` prints, and on Windows, that folder itself. For RubyGems, add the folder that `gem environment` lists as the executable directory. Then open another terminal.
- **You installed it with mise, on macOS or Linux:** its settings need `bin_path` and `strip_components`, [as in this command](install.md#with-a-package-manager) or [in `mise.toml`](add-to-a-project.md#use-mise).

## Another version answers

`crosslint --version` prints a version that isn't the one in the project's lockfile, because plain `crosslint` is one that you installed for yourself. Run the project's with its package manager, such as `npx crosslint --version`.

`npx crosslint` also prints another version in a project whose packages aren't installed: npx then fetches the newest CrossLint from npm. Run `npm ci` first.

## `the package crosslint-win32-x64 isn't installed`

The whole message is `crosslint: the package crosslint-win32-x64 isn't installed. Install again, with optional dependencies.` Installing again doesn't help, since npm lacks that package. On Windows, install CrossLint [from RubyGems.org, from PyPI, or from the archive](install.md).

For a team whose `package.json` has CrossLint, and where some work on Windows, [move the project to another source](add-to-a-project.md#add-the-package).

## `the package crosslint-linux-x64 isn't installed`

The same goes for `crosslint-darwin-arm64`. npm skipped an optional dependency, and that is the package that contains CrossLint.

1. Run `npm config get omit`. If it prints `optional`, take that setting out of your `.npmrc` or the project's. Take `--omit=optional` out of the command or the script that installs the packages too.
2. Run `npm install` again.

If `node_modules` came from a computer with another system, as when a container shares the project's folder, delete it and run `npm ci` where you run CrossLint.

## `crosslint wasn't installed. This gem is for computers that crosslint has no build for`

The message has the version after `crosslint`, among the lines of a failed native extension. RubyGems.org has a gem for each system CrossLint supports, and one more, for every other computer, which only prints this. The message gives your computer's platform.

- **The platform is `arm64-darwin`, `x86_64-linux-gnu`, or `x64-mingw-ucrt`:** CrossLint supports it, and the project's `Gemfile.lock` lacks it. Run `bundle lock --add-platform` with the platform, run `bundle install`, and commit `Gemfile.lock`. [Lock every system your team uses](add-to-a-project.md#lock-every-system-your-team-uses) adds all three at once.
- **The platform is another one:** [CrossLint doesn't support the system](#crosslint-has-no-build-for-the-system).

## `that version can no longer be found in that source`

Bundler says this of `crosslint (0.10.1-x86_64-linux)`, or another version, on Linux with a RubyGems older than 3.3.21, and nobody removed the gem. Such a RubyGems can't read `x86_64-linux-gnu` in a `Gemfile.lock`. Run `gem update --system`, or use a newer Ruby.

## CrossLint has no build for the system

Each source says so in its way:

| From | The message |
| --- | --- |
| RubyGems.org | `crosslint wasn't installed`, with a platform such as `x86_64-linux-musl` or `x86_64-darwin` |
| npm | The package installs, and the command says `crosslint: there is no build for linux-x64-musl.` |
| PyPI, with uv | `has no wheels with a matching platform tag` |
| PyPI, with pip | `No matching distribution found for crosslint`, which pip also prints on a Python older than 3.10 |

On a supported kind of system that is too old, the gem and npm's package install, and CrossLint stops as it starts, on Linux with a message such as ``version `GLIBC_2.28' not found``.

[The package reference](../reference/packages.md#systems) lists the systems that CrossLint runs on, and no source has it for any other. In a container, take an image that isn't Alpine, such as the `slim` variant of the official images of Ruby, Node, and Python, in place of the `alpine` one.

## `crosslint: can't download https://github.com/setdef/CrossLint/releases/`

The package from PyPI couldn't get CrossLint from GitHub, and the end of the line says why. The next run tries again.

- **Your network needs a proxy:** set `HTTPS_PROXY` to its address. The package doesn't read the proxy in pip's or uv's settings. If another variable whose name ends in `_proxy` is set, the package doesn't read the system's settings either.
- **Your network doesn't let you reach GitHub:** install CrossLint from RubyGems.org or npm, whose packages contain it, or have somebody [carry the cache folder over](../reference/deployment.md#common-deployments).

If the message is `crosslint: refused what` followed by the address, something on the way answered in GitHub's place, such as a proxy with its sign-in page. The package deleted what it got, and never ran it. Sign in to the network, or take CrossLint from another source.

## `the app isn't there`, or `can't start the app`

The gem or the npm package is on the computer, and CrossLint's program in it is missing or damaged, as after an interrupted installation or a cleanup by another program. Install it again:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```sh
# The one that fits where you have CrossLint from:
bundle pristine crosslint
gem pristine crosslint
npm ci
```
<!-- SPDX-SnippetEnd -->

## `found no git command on the PATH`

CrossLint has started, and [needs Git](../reference/deployment.md#git) to list the project's files. Install Git, which slim container images often lack.

## None of these

[Post on the forum](https://forum.setdef.com/c/crosslint) with the command you ran, everything it printed, your system, and where you have CrossLint from.
