# Deployment reference

This page lists what `crosslint` reads, writes, reaches over the network, and runs, so that you can deploy it in CI, in a container, or behind a firewall without surprises, and where its [licenses and notices](#licenses-notices-and-bills-of-materials) are. Each item links to the page that explains it.

If you install CrossLint from PyPI, `crosslint` downloads CrossLint the first time it runs, whatever the command. [The download from PyPI's package](#the-download-from-pypis-package) says what it does then. After that, CrossLint does what the rest of this page says, as it does when you install it [in any other way](../../README.md#installation).

A plugin's helper is code that runs with your rights, and it can do anything you can ([the warning in the README](../../README.md#where-plugins-come-from)). This page covers CrossLint, the plugins that ship inside it, and the shared plugins in CrossLint's repository. A plugin you wrote, or one from another repository, can have a helper that reads, writes, or reaches whatever the helper's code does.

## What each command does

| Command | Reads | Writes | Network | Runs |
| --- | --- | --- | --- | --- |
| [`crosslint check`](cli.md#crosslint-check) | The [configuration](#files-crosslint-reads), the plugins' manifests, the project's files, and the debt file when the debt plugin is listed | Nothing in the project. The [cache](#the-cache-folder), when a listed shared plugin isn't in it | Only to fetch a shared plugin that isn't in the cache | [Git](#git), each [helper that runs a program](#helpers), and Node when the Angular plugin is listed |
| A plugin's command, such as `crosslint debt update` | As `check` | As `check`, and the debt file, unless `--dry-run` | As `check` | As `check` |
| [`crosslint init`](cli.md#crosslint-init) | Whether the configuration exists | The configuration, unless `--dry-run` | None | Nothing |
| `crosslint init --from-ng-nudge` | Whether the configuration exists, ng-nudge's files, the `glob` package in `node_modules`, and the project's files | The configuration, and the move of the debt file, unless `--dry-run` | None | [Node](#node-for-the-move-from-ng-nudge), and Git when the project has the `glob` package |
| [`crosslint update`](cli.md#crosslint-update) | The configuration, and the manifest of each tag it tries | The cache. Each moved `ref=` in the configuration, unless `--dry-run` | To list the tags of each shared plugin, and to fetch each tag it tries | Git |
| [`crosslint --help`](cli.md#crosslint), `crosslint help`, and `crosslint PLUGIN`, with or without `--help` | The usage spec in CrossLint's folder, and the configuration and manifests already on disk | Nothing | None. Help never fetches | Nothing |
| `crosslint` with no arguments, `crosslint COMMAND --help`, and `crosslint help COMMAND` | The usage spec | Nothing | None | Nothing |
| `crosslint --version` | The build stamp in CrossLint's folder | Nothing | None | Nothing |

Every command writes to standard output and standard error, and none reads standard input.

## The download from PyPI's package

The package on PyPI has a program in Python in place of CrossLint. At each run, the program looks in the [cache folder](#the-cache-folder) for the CrossLint of its version, and starts it. When it isn't there, as at the first run after you install or upgrade the package, the program downloads it first. For `--version`, `--help`, and `init` too, it writes this line to standard error, with `--quiet` and `--silent` as well, and then makes the request:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```text
crosslint: downloading CrossLint VERSION (SIZE MB) from https://github.com/setdef/CrossLint/releases/download/vVERSION/crosslint-VERSION-PLATFORM.tar.gz to FOLDER
```
<!-- SPDX-SnippetEnd -->

On Windows, the file is a `.zip`.

- **Two hosts:** `github.com`, which redirects the request to `release-assets.githubusercontent.com`, both over `https` on port 443.
- **One file:** the archive whose SHA-256 is in the package. The program deletes any other, and never starts it.
- **One download for each version.** A second `crosslint` that starts meanwhile writes `crosslint: waiting for another crosslint to download the app`, and waits for the first. After a download that was interrupted, the next run starts over.
- **A time limit:** the download stops when GitHub sends nothing for 30 seconds, or after 10 minutes.
- **Your proxy:** the one in `HTTPS_PROXY`, unless `NO_PROXY` lists the host. When no such variable is set, it is the one in the system's settings on macOS and Windows. The program doesn't read pip's or uv's proxy settings.
- **Your certificates:** those that the system trusts.
- **When it fails,** the program says why, gives commands that install the same version from RubyGems.org and npm, and exits with status 2.

In the C locale, Python sets `LC_CTYPE` to a UTF-8 locale, and CrossLint and its helpers get that variable.

## Files CrossLint reads

| What | When it is read |
| --- | --- |
| `.config/crosslint/config.kdl` | Found in the current folder or the first folder above it that has one, or from the folder you give `-C`. [The configuration reference](configuration.md) says what it holds. `init` asks only whether it exists |
| Each plugin's `plugin.kdl` | A local plugin's is in the project, a shared plugin's in [the cache](#the-cache-folder), and a built-in plugin's in `plugins/` in CrossLint's folder. [The plugin reference](plugin.md) says what it holds |
| A helper's file | CrossLint loads and runs the file of a helper on `command=(crosslint)"ruby"`. The program of any other helper reads the helper's file itself ([Helpers](plugin.md#helpers)) |
| The project's files | Git lists them, and CrossLint matches each role's patterns against that list. It checks that a piece exists by looking for its exact name in the folder's listing, and reads a file's text only for a piece or an artifact with `regex=` and for a rule that reads it ([`artifact`](plugin.md#artifact)). A file Git ignores never matches a pattern, but a rule in CrossLint's Ruby can read one by its exact name, and no rule can read a path or a link that leaves the project |
| The debt file | `.config/crosslint/debt.tsv`, or the path in the `file` setting, when the debt plugin is listed ([`debt`](configuration.md#debt)) |
| TypeScript | The Angular plugin's helper reads the project's `tsconfig.json` and the TypeScript it describes ([`angular`](configuration.md#angular)) |
| ng-nudge's files | `crosslint init --from-ng-nudge` reads `.config/ng-nudge/rc.json` and `.config/ng-nudge/debt.tsv`, lists the files in `.config/ng-nudge/artifacts`, `policies`, and `rules`, and has Node find the `glob` package in `node_modules` ([Moving from ng-nudge](../../README.md#moving-from-ng-nudge)) |
| CrossLint's folder | The usage spec `crosslint.usage.kdl`, the built-in plugins `angular` and `debt`, and `build/stamp.json`, which `--version` prints. CrossLint never writes in this folder |

Where CrossLint's folder is depends on how you installed it:

| From | CrossLint's folder |
| --- | --- |
| An archive | The folder that the archive unpacks to |
| RubyGems.org | `libexec` in the gem's folder, which `bundle info crosslint --path` prints in a project that pins CrossLint |
| npm | `app` in the folder of the package for your system in `node_modules`, such as `crosslint-linux-x64` |
| PyPI | The folder whose name starts with `CrossLint-`, in `apps/VERSION-DIGITS` in the [cache folder](#the-cache-folder) |

## Files CrossLint writes

CrossLint writes the files in this table, and the temporary files it makes to write them. It never changes a source file, `.gitignore`, ng-nudge's `rc.json`, or the repository's Git files.

| File | Written by |
| --- | --- |
| `.config/crosslint/config.kdl` | `crosslint init` and `crosslint init --from-ng-nudge` write it, with the folders above it. `crosslint update` rewrites the text of each `ref=` it moves, and nothing else in the file |
| The debt file | `crosslint debt update` rewrites it, with the folders above it. `crosslint init --from-ng-nudge` renames `.config/ng-nudge/debt.tsv` to `.config/crosslint/debt.tsv`, so ng-nudge's copy is gone |
| The [cache folder](#the-cache-folder) | `crosslint check`, a plugin's command, and `crosslint update`, to fetch a shared plugin. Any command of the package from PyPI, to [download CrossLint](#the-download-from-pypis-package) |

`--dry-run` writes nothing in the project. `crosslint update --dry-run` still fetches into the cache, since it reads the manifests of the tags it would move to.

CrossLint replaces a file whole. It writes the contents to a file named `.crosslint-`, 32 hexadecimal digits, and `.tmp` in the file's folder, gives it the old file's permissions, and renames it over the file. A write that stops partway, or a signal, leaves either the old file or the replacement, whole, and CrossLint deletes the temporary file. On Windows, a program that has the file open makes the rename fail, and CrossLint stops with exit status 2 and says to close the program. `crosslint init --from-ng-nudge` puts the configuration back as it was if the move of the debt file fails.

## The cache folder

CrossLint keeps each shared plugin it fetches in a folder of the user's, outside the project, and uses that copy from then on ([`plugin`](configuration.md#plugin)). The folder depends on the system:

| System | Cache folder |
| --- | --- |
| Linux and macOS | `$XDG_CACHE_HOME/crosslint` when `XDG_CACHE_HOME` is an absolute path, and `~/.cache/crosslint` when it is unset, empty, or relative |
| Windows | `%LOCALAPPDATA%\crosslint\cache`, or `AppData\Local\crosslint\cache` in the user's home folder when `LOCALAPPDATA` is unset or empty |

The home folder is the one Ruby's `Dir.home` finds, which on macOS and Linux is `HOME` when it is set, and the system's record of the user otherwise. When Ruby finds none, CrossLint stops with exit status 2, and its message says to set `XDG_CACHE_HOME`, or `LOCALAPPDATA` on Windows.

Each copy is in `plugins/KEY/NAME` below the cache folder, where `KEY` comes from the URL and the ref alone and `NAME` is the repository's name, so a folder that CI restores between runs gives each check its copies with no request. The package from PyPI keeps CrossLint itself in `apps/VERSION-DIGITS`, where `DIGITS` are the first 12 of its archive's SHA-256, with a lock file beside it. Each version takes 150 to 200 MB. The layout may change in a minor or patch release ([Versions](../../README.md#versions)), so leave the folder to CrossLint.

CrossLint fetches into `plugins/.fetching-` and 32 hexadecimal digits, and renames the folder into place when the fetch ends, so a fetch that fails or is interrupted leaves no copy. A later fetch deletes a `.fetching-` folder that is more than an hour old. CrossLint never deletes a fetched copy, and the package from PyPI never deletes the CrossLint of an older version. To free the space, or to fetch again, delete the folder; the next run that needs a copy fetches it.

## Environment variables

| Variable | What CrossLint does with it |
| --- | --- |
| `DEBUG` | Any value that isn't empty has the effect of `--debug` ([`--debug`](cli.md#global-flags)) |
| `NO_COLOR`, `FORCE_COLOR`, `TERM` | Decide whether findings have color ([`--no-color`](cli.md#global-flags)) |
| `XDG_CACHE_HOME`, `LOCALAPPDATA` | Choose the [cache folder](#the-cache-folder) |
| `PATH`, and `PATHEXT` on Windows | Find a helper's program ([Programs CrossLint runs](#programs-crosslint-runs)). CrossLint skips an empty entry of `PATH` |
| `GIT_*` | Unset for every Git that CrossLint starts, as Git sets them in a hook. For the Git that fetches, `GIT_TERMINAL_PROMPT` is then set to `0`. Give such a Git a setting in a Git configuration file instead |

CrossLint reads no other variable, and the home folder only when the cache folder falls back to it. Every program it starts inherits the rest of its environment, secrets in it included:

- **A helper, and the Git that fetches,** get the environment CrossLint was started with, without what the archive's launcher sets for the Ruby inside it, such as `RUBYOPT`, `BUNDLE_*`, and its folders in `PATH` ([Plugins](../contributors/design/plugins.md#helpers-a-program-runs)).
- **The Git that lists the project's files, and Node,** get the environment CrossLint runs in, which has those variables.

Git reads the proxy variables it documents, such as `HTTPS_PROXY`, and CrossLint reads none of them. The package from PyPI reads `HTTPS_PROXY` and `NO_PROXY` [for its download](#the-download-from-pypis-package).

## The network

CrossLint's only network requests are Git's, to fetch shared plugins over `https`. Before CrossLint starts, the package from PyPI may also [download it](#the-download-from-pypis-package), from other hosts and with other limits than this section gives. A configuration whose shared plugin has a URL that doesn't start with `https://` is a mistake, with exit status 2.

| When | What Git asks the repository | The line CrossLint writes to standard error first |
| --- | --- | --- |
| `crosslint check` or a plugin's command needs a shared plugin that isn't in the cache | Which commit the tag points to (not for a full commit SHA), then that commit alone, with no history and no tags | `crosslint: fetching URL at REF` |
| `crosslint update` for each repository that has a plugin whose ref is a plain version tag | Every tag | `crosslint: listing the tags of URL` |
| `crosslint update` for each tag it tries to move a plugin to, the highest first | As for `check` | `crosslint: fetching URL at TAG` |

- **No request goes out silently.** The line comes before the request, and `--quiet` and `--silent` leave it in.
- **One host and port:** the host in the plugin's URL, on port 443 unless the URL gives another. A Git setting such as `url.*.insteadOf` can send the request elsewhere, to another `https` address or to a folder on the computer ([Known limits](../contributors/design/plugins.md#known-limits)).
- **A time limit:** CrossLint ends Git, and everything Git started, when listing the tags of a repository or fetching a commit takes more than 60 seconds, and stops with exit status 2.
- **No credentials in a URL:** a plugin's name that can hold them in a URL [is refused](configuration.md#plugin) before any request. Git gets credentials from its credential helpers, and never asks a person at a terminal.
- **No other request.** A check whose shared plugins are in the cache makes none, and neither do `init`, help, and `--version`. CrossLint checks for no newer version of itself and sends no usage data ([Installation](../../README.md#installation)). No plugin that ships inside CrossLint or lives in its repository makes a request.

## Programs CrossLint runs

CrossLint starts a program with an array of arguments, never through a shell.

### Git

`crosslint check` needs Git on the `PATH` to list the project's files, and stops with exit status 2 without it ([Compatibility](../../README.md#compatibility)).

| Purpose | Arguments after `git` |
| --- | --- |
| List the project's files | `-C ROOT ls-files -z --cached --others --exclude-standard` |
| Say why Git refused the project, when it did | `-C ROOT rev-parse --is-inside-work-tree` |
| List a repository's tags | `ls-remote --tags --refs URL` |
| Find the tag for a ref | `ls-remote URL refs/tags/REF refs/heads/REF` |
| Fetch a commit | `init -q`, then `fetch -q --depth 1 --no-tags URL REF`, then `checkout -q --detach FETCH_HEAD` |

The first two run in the project, and never change its repository. The others run in a work folder in the cache, which holds the repository that the fetch makes. Each of them has `-c protocol.allow=never -c protocol.https.allow=always -c protocol.file.allow=always` before its other arguments, and `init`, `fetch`, and `checkout` also have `-c core.autocrlf=false -c core.longpaths=true -c advice.detachedHead=false`. Git's standard input is closed. Git reads the user's Git configuration. The Git that fetches may start other programs, such as a credential helper, and CrossLint ends them with Git.

### Helpers

A helper whose command is a program runs as `PROGRAM WORD... FILE`, with the program found on the `PATH`, the words from the manifest, and the file in the plugin's folder ([Helpers](plugin.md#helpers)). CrossLint starts it in the project's root at its first request, once for each helper, in a process group, or a job object on Windows. Each answer has 60 seconds. When the check ends, CrossLint closes the helper's input, gives it 2 seconds to exit, and ends it and everything it started. Without the program on the `PATH`, CrossLint stops with exit status 2, naming the plugin and the command.

A helper on `command=(crosslint)"ruby"` starts no program: it runs inside CrossLint ([Rules in CrossLint's Ruby](plugin.md#rules-in-crosslints-ruby)).

The Angular plugin has one helper, `node` with the file `lib/helper.js` in CrossLint's folder, so a check of a project that lists `angular` starts Node ([`angular`](configuration.md#angular)). The plugins in CrossLint's repository run on CrossLint's Ruby and start no program.

### Node for the move from ng-nudge

`crosslint init --from-ng-nudge` starts `node -e` with a short script, and gives it its input on standard input. It does so once to find the files that ng-nudge's patterns find, with the `glob` package ng-nudge uses, and once more when `rc.json` has a `withComment.matching`, to test that JavaScript expression on each comment of the debt file. `--dry-run` does both too. A project with no `glob` package, or with no Node, gets a note on standard error in place of the first, and the move goes on. Without Node, a `withComment.matching` in `rc.json` stops the move with exit status 2. CrossLint ends Node after 10 seconds.

## Licenses, notices, and bills of materials

CrossLint comes with other people's software, and with its licenses and notices. SPDX 2.3 bills of materials list all of it but CrossLint's gems. The paths start at [CrossLint's folder](#files-crosslint-reads):

| What comes with CrossLint | Notices | Bill of materials |
| --- | --- | --- |
| Ruby, its libraries, and the gems that come with it | `notices/outfit/NOTICES.txt` | `notices/outfit/sbom.spdx.json` |
| The launcher, and what else [Fledge](https://github.com/setdef/Fledge), which builds the archives, adds to Ruby | `notices/NOTICES.txt` | `notices/sbom.spdx.json` |
| The npm packages that the Angular plugin runs with, and the works bundled in them, such as TypeScript | `app/THIRD-PARTY-NOTICES.txt` | `app/THIRD-PARTY-SBOM.spdx.json` |
| CrossLint's gems, which read KDL and the command line, and the Rust crates compiled into them | `LICENSE-DEPENDENCIES.md` and `LICENSES/` in each `ferro-` folder of `lib/ruby/gems/4.1.0/gems/`, or of `ruby\lib\ruby\gems\4.1.0\gems\` on Windows | None |

## What CrossLint never does

- **It writes nothing in the project during `check`.** The one write is the cache, outside the project, for a shared plugin it hasn't fetched, or for the CrossLint that the package from PyPI hasn't downloaded, so a check runs in a checkout it can't write to.
- **It makes no request that it hasn't announced on standard error first.** Neither does the package from PyPI.
- **It installs nothing.** CrossLint runs no `npm`, `gem`, or `pip`, and refuses a gem it wasn't built with. The package from PyPI downloads CrossLint alone.
- **It never changes the project's Git repository or Git configuration.**
- **It never prompts.** It reads nothing from standard input.
- **It never sandboxes a plugin.** A helper runs with your rights, and a shared plugin's code is fetched at a ref you chose, so list one only at a ref whose code you have read ([the README's warning](../../README.md#where-plugins-come-from)).

## Common deployments

- **A read-only checkout in CI.** Run `crosslint check`. Set `XDG_CACHE_HOME`, or `LOCALAPPDATA` on Windows, to a folder the job can write to, and restore that folder between runs to skip the fetches, and the download of the package from PyPI.
- **A machine with no network.** List no shared plugin, and install CrossLint from anywhere but PyPI. Otherwise, run `crosslint check` once on a computer of the same system where the network is open, and carry the cache folder over.
- **A firewall.** Allow `https` from the machine to the host of each shared plugin's URL, and set Git's proxy in its configuration or in the proxy variables Git reads. For the package from PyPI, also allow `github.com` and `release-assets.githubusercontent.com`.
- **A container.** Put Git in the image, and Node too when the project lists the Angular plugin or a helper that runs `node`. With the package from PyPI, run `crosslint --version` while you build the image, as the user who will run CrossLint, so that the image contains CrossLint.
