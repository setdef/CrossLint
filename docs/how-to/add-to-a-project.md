# Add CrossLint to a project

In this guide, you add CrossLint to a project's development dependencies, so that everyone who works on the project, and its CI, runs the version in the project's lockfile. [Upgrading it](#upgrade-crosslint) and [taking it out](#take-crosslint-out) come later. CrossLint runs on [these systems](../reference/packages.md#systems). To install it for yourself alone, or from an archive, read [Install CrossLint for yourself](install.md) instead.

## Add the package

CrossLint is the package `crosslint` on RubyGems.org, npm, and PyPI. Whichever you take, you get the same CrossLint, and it checks a project in any language. So take the one for the package manager that everyone on the project runs already. In the project's root, run its command:

| The project has | Add CrossLint | Run CrossLint |
| --- | --- | --- |
| A `Gemfile` | `bundle add crosslint --group development` | `bundle exec crosslint` |
| A `package.json` | `npm install --save-dev crosslint` | `npx crosslint` |
| A `pyproject.toml`, and uses uv | `uv add --dev crosslint` | `uv run crosslint` |
| None of these | [With mise](#use-mise) | `mise exec -- crosslint` |

- **When anyone works on the project on Windows, don't take it from npm,** which lacks [the package for Windows](../reference/packages.md#npm-on-windows).
- **When GitHub is out of reach, don't take it from PyPI.** That package [downloads CrossLint from GitHub](../reference/deployment.md#the-download-from-pypis-package), 50 to 70 MB, the first time each person runs it.
- **With pnpm or Yarn,** add `crosslint` as you add any development dependency, and run it as `pnpm exec crosslint` or `yarn run crosslint`.

[About CrossLint's packages](../explanation/packages.md) weighs the sources against each other.

Check that it runs, here in a project with a `package.json`. The first line has the version in the lockfile:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```console
$ npx crosslint --version
crosslint VERSION+COMMIT
built for linux-x86_64
ruby 4.1.0 (2026-12-25 revision 149c31e378) +PRISM [x86_64-linux]
```
<!-- SPDX-SnippetEnd -->

This documentation writes the command as `crosslint`. In the project, type what the table's last column has in its place, such as `bundle exec crosslint check` for `crosslint check`. Plain `crosslint` is either not found, or a CrossLint that you installed for yourself, at another version.

If the command stops instead, its message is in [Fix an installation](fix-an-installation.md).

### Use mise

For a project that uses none of the three, [mise](https://mise.jdx.dev) installs CrossLint's archive. Add these lines to `mise.toml`, with the version you choose from [the releases page](https://github.com/setdef/CrossLint/releases), and run `mise install`:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```toml
# mise.toml
[tools."github:setdef/CrossLint"]
version = "0.10.1"
bin_path = "."
strip_components = 1
```
<!-- SPDX-SnippetEnd -->

Keep the last two lines. Without them, as after `mise use github:setdef/CrossLint`, mise on macOS and Linux puts the archive's `bin` folder on the `PATH`, which has CrossLint's Ruby and not `crosslint`.

## Have Git ignore the installed packages

CrossLint checks every file Git lists in the project, untracked files included, and its package has nearly 5,000 files. Where packages go in the project's folder, list their folder in `.gitignore`, or CrossLint checks them as the project's:

| From | The folder | The line in `.gitignore` |
| --- | --- | --- |
| npm | `node_modules` | `node_modules/` |
| Bundler, when `BUNDLE_PATH` or `bundle config path` puts the gems in the project, as CI often does | Usually `vendor/bundle` | `/vendor/bundle/` |
| uv | `.venv` | None, since uv writes a `.gitignore` in the folder |

## Lock every system your team uses

npm and uv write each system's package into the lockfile, whichever system you run them on. Bundler may write only yours. On another system, `bundle install` then adds that system to `Gemfile.lock`, and a frozen install, as in CI, stops. List every system at once:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```sh
bundle lock --add-platform arm64-darwin x86_64-linux-gnu x64-mingw-ucrt
```
<!-- SPDX-SnippetEnd -->

These are macOS, Linux, and Windows. Leave out the ones that nobody uses. On Linux, a computer that reads `x86_64-linux-gnu` from the lockfile needs RubyGems 3.3.21 or later, which `gem --version` prints.

An older `Gemfile.lock` may have no `CHECKSUMS` section. It then pins CrossLint's version and not the gem's bytes, and Bundler doesn't add the section when it installs or updates a gem. Add it with `bundle lock --add-checksums`.

## Write the configuration, and commit

If the project has no `.config/crosslint/config.kdl`, run `crosslint init` with the prefix from the table, such as `npx crosslint init`. Then commit that file, `.gitignore`, and the two files where the package manager wrote CrossLint, such as `package.json` and `package-lock.json`.

The configuration lists the debt plugin alone, so there is nothing to check yet. Add a check from [the cookbook](../cookbook/README.md), and [run CrossLint in CI](run-in-ci.md#run-the-crosslint-that-the-project-pins), in the job that installs the project's packages.

## Upgrade CrossLint

Read [the changelog](../../CHANGELOG.md) from your version to the newest. An entry that starts with **Breaking:** may need a change in the project, and [any release before 1.0.0 may have one](../reference/versions.md). Then move the project:

| The project has | Upgrade with |
| --- | --- |
| `Gemfile.lock` | `bundle update crosslint` |
| `package-lock.json` | `npm install --save-dev crosslint@latest` |
| `uv.lock` | `uv lock --upgrade-package crosslint` |
| `mise.toml` | Change `version`, then `mise install` |

`npm update crosslint` stays within the range in `package.json`, so from `^0.10.1` it never reaches 0.11.

Run the check, and commit the lockfile with whatever the upgrade changed. Everyone else gets the version when they next install the project's packages.

[Install CrossLint for yourself](install.md#with-a-package-manager) has the commands that upgrade one that isn't the project's. CrossLint doesn't look for a newer version of itself. When the configuration uses something that an older CrossLint can't read, [its first line can say so](../reference/configuration.md#crosslint), which tells anyone with an older one to upgrade.

## Take CrossLint out

Run the command for the lockfile, which changes the file beside it too:

| The project has | Remove with |
| --- | --- |
| `Gemfile.lock` | `bundle remove crosslint` |
| `package-lock.json` | `npm uninstall crosslint` |
| `uv.lock` | `uv remove --dev crosslint` |
| `mise.toml` | Delete CrossLint's lines |

Then delete `.config/crosslint`, which has the configuration, the local plugins, and the debt file with its comments, and take `crosslint check` out of CI. Each person's [cache folder](../reference/deployment.md#the-cache-folder) stays until they delete it.
