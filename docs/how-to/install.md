# Install CrossLint for yourself

In this guide, you install the command `crosslint` on your computer, for any project you work on, and later upgrade it or remove it. To give everyone on a project the same version, [add CrossLint to the project](add-to-a-project.md) instead. CrossLint runs on [these systems](../reference/packages.md#systems), and needs [Git](https://git-scm.com/downloads) to check a project.

## With a package manager

Take the row for a tool you have. Each installs the same CrossLint:

| You have | Install | Upgrade | Remove |
| --- | --- | --- | --- |
| uv | `uv tool install crosslint` | `uv tool upgrade crosslint` | `uv tool uninstall crosslint` |
| Ruby | `gem install crosslint` | `gem update crosslint` | `gem uninstall crosslint` |
| Node, on macOS or Linux | `npm install --global crosslint` | `npm install --global crosslint@latest` | `npm uninstall --global crosslint` |
| mise | `mise use --global 'github:setdef/CrossLint[bin_path=.,strip_components=1]'` | `mise upgrade github:setdef/CrossLint` | `mise unuse --global github:setdef/CrossLint` |

- **npm's package doesn't run on Windows,** since npm [lacks a part of it](../reference/packages.md#npm-on-windows).
- **uv's downloads CrossLint from GitHub,** 50 to 70 MB, the first time you run `crosslint`, and says so.
- **With mise, keep the brackets.** Without them, mise on macOS and Linux puts a folder on the `PATH` that has CrossLint's Ruby and not `crosslint`. mise also passes over a release that is less than a day old, so it may install an older one. For a version you choose, write it after the brackets, such as `@0.10.1`.

Check that the shell finds it:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```console
$ crosslint --version
crosslint VERSION+COMMIT
built for linux-x86_64
ruby 4.1.0 (2026-12-25 revision 149c31e378) +PRISM [x86_64-linux]
```
<!-- SPDX-SnippetEnd -->

If it doesn't, the message is in [Fix an installation](fix-an-installation.md).

## From an archive

The archive needs none of these tools. On macOS or Linux, set `version` to one from [the releases page](https://github.com/setdef/CrossLint/releases), without its `v`. Set `platform` to `linux-x86_64` or `macos-aarch64`. Then download the archive, check it against the release's SHA-256, and unpack it:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```sh
version=VERSION
platform=linux-x86_64
release="https://github.com/setdef/CrossLint/releases/download/v$version"
curl --fail --location --remote-name "$release/crosslint-$version-$platform.tar.gz"
curl --fail --location --remote-name "$release/SHA256SUMS"
shasum --algorithm 256 --check --ignore-missing SHA256SUMS &&
  tar -xzf "crosslint-$version-$platform.tar.gz"
```
<!-- SPDX-SnippetEnd -->

On Windows, download the `.zip` from the releases page, compare what `Get-FileHash` prints for it in PowerShell with its line in `SHA256SUMS`, and unpack it.

Move the unpacked folder, whose name starts with `CrossLint-`, to where you keep programs, and add it to your `PATH`. Keep the folder whole, because `crosslint` runs on the files beside it, and keep it out of any project, because CrossLint would check its files as the project's.

On macOS, download with `curl`, as here. macOS may refuse to open a program that a browser downloaded, since Apple hasn't notarized CrossLint.

To upgrade, put the newer release's folder in place of the old one. To remove CrossLint, delete the folder, and take it off the `PATH`.

## Delete what CrossLint leaves

Removing the command leaves the [cache folder](../reference/deployment.md#the-cache-folder), which has the shared plugins that CrossLint fetched and each version that the package from PyPI downloaded. Delete it to free the space: `~/.cache/crosslint` on macOS and Linux, and `%LOCALAPPDATA%\crosslint` on Windows. CrossLint keeps nothing else outside your projects.
