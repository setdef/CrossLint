# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.10.1] - 2027-01-02

### Added

- CrossLint is the package `crosslint` on RubyGems.org, npm, and PyPI, so a project can pin it in its `Gemfile`, its `package.json`, or its Python development dependencies, and `gem install crosslint`, `npm install --global crosslint`, or `uv tool install crosslint` installs the command. The packages are for the systems that CrossLint has an archive for, except that npm lacks the one for Windows, and compile nothing. [Installation](README.md#installation) says how to have a `Gemfile.lock` work on each system that a team uses.
- The package from PyPI downloads CrossLint from its GitHub release the first time it runs, and says so on standard error before it does. It refuses any file but the one it was made for, and keeps CrossLint in the cache folder. [The deployment reference](docs/reference/deployment.md#the-download-from-pypis-package) lists the hosts it reaches, and says how it uses a proxy. The gem and the npm packages contain CrossLint, for a network that can't reach GitHub.

## [0.10.0] - 2027-01-01

### Changed

- **Breaking:** CrossLint takes the encoding of arguments and paths from the locale, as other Ruby programs do, and a helper on CrossLint's Ruby reads a file in that encoding unless it gives another. In 0.9.0, both were UTF-8 in any locale. In a locale that isn't UTF-8, such as `LC_ALL=C`, CrossLint can now stop with `stopped on a bug in CrossLint` and an encoding error, at an argument that isn't ASCII or in a project with such characters in its folder and file names. Run it in a UTF-8 locale.

### Fixed

- The `decision-log` shared plugin takes a record's number from the digits its name starts with, so `12_3-use-ruby.md` is record 12. In 0.9.0 it was record 123, so a citation of record 12 matched nothing.
- A message about a `plugin` line with a `path` gives the `path` too, as `plugin "https://github.com/OWNER/REPO" path="plugins/links": needs ref=, a tag or a full commit SHA`. Before, two plugins listed from one repository read alike.
- `crosslint update` names the CrossLint that runs it only for a tag that needs a newer CrossLint. A tag with a broken `plugin.kdl` is listed with its mistake alone, as `skipped v1.1.0, which has a mistake: plugin.kdl: isn't valid KDL: No closing '}' for child block`. Before, the line said that this CrossLint couldn't read the file, and gave its version as the reason.

## [0.9.0] - 2027-01-01

### Fixed

- **Breaking:** CrossLint refuses a plugin's name with an `@`, a `?`, or a `#` that isn't the path of a local plugin's folder, and doesn't print it. Before, `crosslint check` and `crosslint update` could print a password or token in such a name, as in `https://u:pa/SECRET@example.com/o/r`, in a mistyped URL such as `https:/u:SECRET@example.com/o/r`, and in a URL with a no-break space before it. A shared plugin whose URL has an `@` after the host, such as in a folder's name, ran before and is refused now.
- In a locale that isn't UTF-8, such as the C locale of many containers, CrossLint reads arguments, paths, and what helpers write as UTF-8. Before, it stopped with `stopped on a bug in CrossLint` and an encoding error at an argument that isn't ASCII, or in a project where a folder on its path and a file in it both have such characters in their names. A helper on CrossLint's Ruby reads a file as UTF-8 there too, unless it gives another encoding.

## [0.8.0] - 2027-01-01

### Changed

- A message about a mistake in `.config/crosslint/config.kdl` or a `plugin.kdl`, or a warning about one, names the node, with the nodes it is inside, in place of a line: `plugin.kdl: policy "has-test": rule "piece-exists": unknown piece "tset", did you mean "test"?`, where it was `plugin.kdl:9: unknown piece "tset", did you mean "test"?`. A node that is there twice is named, without the line of the first. Under `--debug`, the lines that say where a plugin is listed or a policy is off give the configuration's path and no line.
- **Breaking:** A helper that declares artifacts gets no line with a setting. In a program's request, a setting has no `"line"`, and in CrossLint's Ruby, a setting has no `line` method. The helper answers a mistake in a setting as `{"mistake": {"message": TEXT}}`, and the message CrossLint prints names the configuration's `plugin` node, so write in `TEXT`, and in the message you give `mistake` in CrossLint's Ruby, which setting it is about. An answer that still has a `"line"` works, and CrossLint doesn't print the line.
- **Breaking:** A helper on CrossLint's Ruby can name only the classes that [the plugin reference](docs/reference/plugin.md#rules-in-crosslints-ruby) gives it, such as `CrossLint::Rule`. Every other class of CrossLint's is private, and naming one is a fault in the plugin, as `raised NameError: private constant CrossLint::Core referenced`. The `page-features` shared plugin from an earlier release names one when the project sets `page` or `feature`, so a project that lists it has to move its `ref` to this release's tag or a later one. What the plugin reference gives a helper works as before.
- When a project gives the `page-features` shared plugin a `page` or `feature` that isn't a path pattern, the message says so in other words, and still names the configuration's `plugin` node: `page takes a path pattern, and CrossLint refused this one: declared artifact "page" with a path pattern "src/{nam}.tsx" has unknown placeholder "{nam}", did you mean "{name}"?`.
- A configuration or a `plugin.kdl` that isn't valid KDL stops CrossLint with the message that it isn't, even when its first line has a minimum version newer than this CrossLint. Before, CrossLint read the lines before the fault for the minimum version.

### Fixed

- A configuration or a `plugin.kdl` whose minimum version is newer than this CrossLint says to upgrade, even when its `crosslint` line has a type annotation, as `crosslint min="9" soft=(later)#true`. Before, CrossLint stopped at the type annotation.

## [0.7.4] - 2027-01-01

### Fixed

- `crosslint --help` and the help of a plugin's commands say that CrossLint refuses a shared plugin's URL with a user name, a password, a query, or a fragment, and don't print the URL. Before, they printed it in the message about another mistake, such as the same URL listed twice, so a password in it could end up in a log. `crosslint check` and `crosslint update` refuse such a URL with white space before it too, where they printed it as an unknown built-in plugin.

## [0.7.3] - 2027-01-01

### Changed

- CrossLint supports Linux on x86-64 with glibc 2.28 or later, as on Debian 10, Ubuntu 20.04, and AlmaLinux 8, where it supported 2.39 or later. On Windows, it supports Windows 11 or later, and not Windows 10.

### Fixed

- A mistake in a shared plugin's `plugin.kdl` says which plugin it is about, with that plugin's URL and `ref`, then the file's path in the plugin's repository, as `https://github.com/OWNER/REPO at v1.2.0: plugin.kdl: isn't valid KDL: No closing '}' for child block`. Warnings about such a file start the same way. Before, they gave the file's path alone, which didn't say which plugin, and read like a file of the project.
- `crosslint update` says that a tag it skips has a `plugin.kdl` it can't read, and why. Before, it said that the tag had a `crosslint` line it couldn't read, even when the file had none.

## [0.7.2] - 2027-01-01

### Changed

- A configuration or a `plugin.kdl` that isn't valid KDL stops CrossLint with a message that gives the file and what the KDL reader found wrong, with no line, as `.config/crosslint/config.kdl: isn't valid KDL: Unexpected newline in single-line quoted string`. Before, the message also gave a line, the one where the KDL reader placed the fault, which for a `/*` comment that is never closed was line 1.

## [0.7.1] - 2027-01-01

### Fixed

- `--help` and the command reference say that `--silent` also prints the line before each network request, that `--quiet` leaves out only parts of a check's output, so a command still prints what it wrote, and that color covers a violation's whole message, red for an error and yellow for a warning.

## [0.7.0] - 2027-01-01

### Changed

- Every archive carries Ruby 4.1.0, which a `(crosslint)"ruby"` helper runs on and the third line of `crosslint --version` names. Before, it carried Ruby 4.1.0-preview2. Ruby's `String#crypt` changed with it: on Windows it raises `NotImplementedError`, and on Linux it raises `Errno::EINVAL` for a salt of a method it doesn't compute, such as yescrypt's `$y$`.
- **Breaking:** In each archive, the notices of the npm packages that the Angular plugin runs with, and of the works bundled in them, are in `app/THIRD-PARTY-NOTICES.txt`, and their SPDX bill of materials is `app/THIRD-PARTY-SBOM.spdx.json`. Before, they were in `notices/NOTICES.txt` and `notices/sbom.spdx.json`, which list only what comes with the Ruby. A tool that reads a CrossLint archive's bill of materials has to read both files. [The deployment reference](docs/reference/deployment.md#licenses-notices-and-bills-of-materials) says where the notices of everything in an archive are.

### Fixed

- The macOS and Linux archives carry the copyright notices of the Rust crates compiled into CrossLint's gems, in each gem's `LICENSE-DEPENDENCIES.md`, as the Windows archive did.

## [0.6.0] - 2027-01-01

### Changed

- **Breaking:** usage-lib reads the command line and writes the help, so CrossLint takes what usage-lib takes and says what it says. `--help` prints usage-lib's long page and `-h` its short one, and `crosslint` alone prints the short page. `crosslint --help` lists a plugin's name among CrossLint's commands, as "The commands of the debt plugin", in place of a "Plugin commands" section, and a shared plugin not fetched yet is listed with a line saying `crosslint check` fetches it. A mistake in the command line stops CrossLint with usage-lib's message, such as ``crosslint: Invalid flag `--quite`: no such flag`` and `crosslint: unexpected word: extra`, in place of one that named the nearest spelling. A flag that doesn't take a value accepts `=` and any value after it, as `--json=1`, which CrossLint refused. CrossLint refuses `-Cdir`, `-C=dir`, `-qC dir`, a word after `--`, and a flag it doesn't know before `--help`, all of which it took. `--help` after `--` prints help.
- `crosslint help` is usage-lib's own command, so the command reference doesn't list it, and `crosslint help debt update` explains a plugin's command. `crosslint help` followed by a word that is neither a command nor a plugin prints the program's help, unless the configuration can't be read and the word is near a command of CrossLint's. A plugin can't have commands and the name `help`.

## [0.5.0] - 2026-12-18

### Added

- The documentation is published at <https://setdef.github.io/CrossLint/> after each release: the README, the guides and references in `docs/`, the plugins' READMEs, and the reference of CrossLint's Ruby classes. Each minor version has its pages, from its highest release, beside trunk's, and a switcher on every page changes the version.
- [`docs/reference/config-kdl.schema.kdl`](docs/reference/config-kdl.schema.kdl) and [`docs/reference/plugin-kdl.schema.kdl`](docs/reference/plugin-kdl.schema.kdl) describe `.config/crosslint/config.kdl` and `plugin.kdl` in KDL Schema 1.0.0, so that a tool that reads KDL Schema can check either file before `crosslint check` runs. The configuration reference and the plugin reference link them, and list the rules that CrossLint checks and the schemas leave out.

### Changed

- Every archive carries Ruby 4.1.0-preview2, which a `(crosslint)"ruby"` helper runs on and the third line of `crosslint --version` names. Before, the macOS and Linux archives carried Ruby 4.1.0-preview1, and the Windows archive a build of Ruby's development branch.
- **Breaking:** The macOS archive runs on macOS 26 or later. Before, it ran on macOS 14 or later.
- A `piece-absent` rule on a piece found by a regex lists the line of every match in its message, in order, as `todo at src/cart/total.js:2, 10, 16`, and `--json`'s "message" says the same. It is still one violation for each artifact, so a debt entry written for it still matches. Before, the message gave only the line of the first match, so the other matches showed only as each was fixed.

### Fixed

- A `primary` whose `regex=` uses a placeholder of its path pattern, as in `primary "src/{path}.js" regex=#"^// {path}: (?<function>\w+)"#`, reads as the plugin reference says: the placeholder stands for what it matched in the path. Before, CrossLint stopped on such a manifest with exit status 2, saying it had stopped on a bug in CrossLint.

## [0.4.5] - 2026-12-05

### Changed

- A configuration or a `plugin.kdl` that isn't valid KDL stops CrossLint with a message in new words, the first fault that the KDL reader finds, at the line where that reader places it, as `isn't valid KDL: Unexpected newline in single-line quoted string`. A block left open, as in `plugin "angular" {` with no `}`, is reported at the line of its `{`. Before, the message had the words of the kdl gem, and named the line where the file ended.

### Fixed

- A configuration or a `plugin.kdl` with a `/*` comment that is never closed stops CrossLint with exit status 2 and says the file isn't valid KDL, in `--help` and in every command. Before, CrossLint never finished, and Ctrl-C was the only way to stop it. The message names line 1, wherever the comment starts.
- A configuration or a `plugin.kdl` that ends inside a string, right after a backslash, is reported at the line of the string. Before, the message named the file and no line.
- A space or a comment after a closing `}`, as in `} // note`, which KDL 2 allows, reads as KDL 2 says. Before, CrossLint said the file isn't valid KDL, at the line of the brace.

## [0.4.4] - 2026-12-04

### Fixed

- The Angular plugin finds a component's inputs and outputs in these forms as Angular's compiler does: `@Input()`, `@Output()`, `input()`, `model()`, and `output()` imported under another name or through a namespace, as `ng.input()`; a signal input in parentheses or with `as`; a property with a quoted name, by that name; an alias that `@Input()` or `@Output()` takes from a constant; and the inputs and outputs of a base class from a package, from its `.d.ts` file. It doesn't count a property with a computed name, or one that calls a function or decorator of the project named `input` or `Input`. Before, it went by the names in the source text alone, so it missed the first forms, reported the alias from a constant by the property's name, and counted the last two.

## [0.4.3] - 2026-12-04

### Changed

- The Angular plugin supports each Node.js release line that [Node.js maintains](https://nodejs.org/en/about/previous-releases), the oldest of them Node 22, and its package declares `node >=22`. Before, the documentation said only that the plugin needs Node on the `PATH`.

### Fixed

- On Windows, when CrossLint finds no home folder to keep its cache in, the message tells you to set `LOCALAPPDATA`, the variable CrossLint reads there. Before, it told you to set `XDG_CACHE_HOME`, which CrossLint doesn't read on Windows.
- Ctrl-C or SIGTERM during `crosslint init --from-ng-nudge`, or a debt file that can't be moved, such as one another program has open on Windows, leaves the project as it was, or moved whole when the debt file had already moved. Before, CrossLint could stop with its configuration written and ng-nudge's debt file where it was, or, on Windows, with the debt file in both places.

## [0.4.2] - 2026-12-04

### Added

- On Ctrl-C or SIGTERM, CrossLint says at once on standard error that it is stopping, as `crosslint: stopping on SIGINT` or `crosslint: stopping on SIGTERM`, with `--quiet` and `--silent` too, before it ends its helpers.

### Changed

- On macOS and Linux, Ctrl-C ends CrossLint by SIGINT once it has ended its helpers, so a shell script that runs it stops too. Before, CrossLint exited with status 130, which a shell shows the same, but which told the script that CrossLint had handled the interrupt itself, so the script went on to its next command. On Windows, CrossLint exits with 130 on Ctrl-C, as before.
- `crosslint --version` prints three lines, for a bug report: the version, with the commit the archive was built from as Semantic Versioning build metadata, as in `crosslint 0.5.0+e83c516`; the platform the archive was built for, as in `built for linux-x86_64`; and the Ruby the archive carries, as `ruby --version` prints it. A script that reads the version reads the first line. Before, it printed only `crosslint` and the version. Run from a clone of the repository, the first line has no commit, and the second says that no build stamped the copy.

### Fixed

- On SIGTERM, CrossLint ends every helper and everything it started at once, as it does on Ctrl-C. Before, it gave each helper up to 2 seconds to exit. Ctrl-C or SIGTERM while a plugin's helper declares the plugin's artifacts ends that helper at once too; before, CrossLint gave it up to 2 seconds to exit.

## [0.4.1] - 2026-12-04

### Fixed

- A configuration or a `plugin.kdl` that ends inside a string, right after a backslash, stops CrossLint with exit status 2 and a message that names the file and says it isn't valid KDL, in `--help` and in every command. Before, CrossLint stopped on "a bug in CrossLint: TypeError". Any other error that the kdl gem raises while it reads a file is reported the same way.
- A policy in `plugin.kdl` with two `rule` lines of the same rule and the same arguments, such as `rule "piece-exists" piece="test"` twice, stops CrossLint with exit status 2 and says on which line the first is. Before, `crosslint check` reported each violation of the rule twice, and one debt entry accepted both.
- `crosslint check --json` gives the same `debt` in its `summary` as the number in the summary line's "accepted as debt", also when a rule reports one violation twice. Before, `debt` counted the repeated violation once and the summary line counted it twice.
- When a helper exits without answering, the message gives the status the helper exited with, as in `called helper NAME, which exited with status 3 before it answered`. When the helper's output closed before the helper had exited, the message could give the status that CrossLint's ending of the helper gives, `status 1` on Windows or `signal 9` on macOS and Linux, where the helper had exited with 3. CrossLint waits up to 2 seconds for such a helper to exit before it ends it.

## [0.4.0] - 2026-11-28

### Added

- `crosslint check --json` adds `debt` to its `summary`: the number of violations the check accepted as debt, which the summary line calls "accepted as debt". A script can tell a project with no violations from one whose every violation is debt. `--quiet` and `--warnings=none` don't change it, and it is 0 when the project lists no debt plugin.
- `--debug`, or `DEBUG` set to a value that isn't empty, makes `crosslint update` and `crosslint init` print what they do at each step, on standard error, in the form `crosslint check` uses, and they print with `--quiet` and `--silent` too. `crosslint update` says, under `plugin`, each shared plugin it considers, with its ref; under `tag`, each tag the plugin's repository lists, with whether update may move to it, and each tag it skips, with why, or takes; and under `write`, which ref it sets in the configuration, or would with `--dry-run`. `crosslint init` says, under `read`, which of its files are there; under `setting`, each setting `--from-ng-nudge` carries and the key of `rc.json` it comes from; and under `write`, what it writes or moves, or would. Standard output is the same with and without them.

## [0.3.0] - 2026-11-28

### Added

- `crosslint update --latest` moves each shared plugin to the highest version tag of its repository, even when that version isn't compatible with the plugin's ref.
- A `primary` line in `plugin.kdl` takes `regex=REGEX`: each match in a file the pattern finds is an artifact, on the line where the match starts. The regex's named captures are placeholders for the artifact's name, its pieces' paths, and its pieces' regexes.
- A `piece` line takes `regex=REGEX`: the piece is a part of its file, such as a `<style>` block, and exists when the regex has a match there. CrossLint refuses a regex that Ruby reads differently from PCRE or JavaScript, and says what to write instead.
- An `artifact` block takes `name PATTERN`, which gives each artifact of the role a name, such as `GET /cart`, in place of its primary piece's path. A violation and a debt entry use the name. Two artifacts of one role with one name are a fault.
- `rule NAME helper=HELPER` and `artifacts helper=HELPER` let a helper in any language run a rule and declare a plugin's artifacts.
- A helper's block takes `command "PROGRAM" "WORD" ...` for a program that needs words before its file, such as `bundle exec ruby`.
- `crosslint check` prints the line of an artifact found inside a file, and the artifact's name when it isn't its primary piece's path, before the message. `--json` adds a `line` key to each finding, which is a number or `null`.
- The artifact a Ruby rule gets has `primary`, its primary piece, a piece like the others, with `name`, `path`, `exist?`, and `read`, and `artifact.piece("primary")` gives the same piece. `artifact.path` and `artifact.read` stay.
- A configuration or a plugin's `plugin.kdl` can start with a minimum version, the oldest CrossLint that reads it, written `crosslint min="1.2"`. An older CrossLint stops at that line with exit status 2, before it reads any other, names both versions, and the plugin for a `plugin.kdl`, and says to upgrade.
- `crosslint update` skips a tag whose `plugin.kdl` has a minimum version newer than this CrossLint, and moves to the newest tag below it that this CrossLint reads. To learn which, it fetches each tag it would move to, the highest first, saying so on standard error, and stops at the first one it reads, with `--dry-run` too. The line it writes for the plugin lists each tag it skipped, with that tag's minimum version.
- `crosslint check --json` prints the version of the CrossLint that wrote the object as its first key, `crosslint_version`, such as `"crosslint_version": "1.0.0"`.
- The artifact a Ruby rule gets has `name`, `line`, and `key`, as a program helper's request does: the name CrossLint calls the artifact by, the line its primary piece's regex matched at (`nil` for a whole file), and its key (`nil` when its declaration gives none).
- A program helper's request has `name` and `line` in its `artifact` object: the name CrossLint calls the artifact by, and the line its primary piece's regex matched at (`null` for a whole file).
- `--debug`, or `DEBUG` set to a value that isn't empty, makes `crosslint check` and a plugin's command print what the check does at each step, on standard error, each line beginning with `crosslint: debug:` and a word for what it is about: `project` for the project's root, `plugin` for where each plugin is from, `file` for each file Git lists, in order, `role` for how many artifacts a role's primary pattern found and each file it left out, `artifact` for each artifact with each of its pieces and whether it exists, `policy` for what each policy applies to and whether it runs on each artifact, with what its `when` found, `rule` for what each rule found there, `helper` for what each helper gets and answers, as JSON, and `debt` for what each debt entry matched. Search the lines for a path to see why a check found, or didn't find, what you expected. The lines print with `--quiet` and `--silent` too.
- Each release file has a build provenance attestation, so `gh attestation verify` can check an archive or `SHA256SUMS` against this repository.

### Changed

- Under `--debug`, a line a helper writes to standard error prints as `crosslint: debug: helper PLUGIN/HELPER wrote to standard error: LINE`, where it printed as `crosslint: helper HELPER: LINE`, so every debug line begins with `crosslint: debug:`.
- A violation of the built-in rules `piece-exists` and `piece-absent` has the name of the piece it checks as its detail, such as `test`, so `crosslint check --json` prints it as `"detail"`, and `crosslint debt update` writes one debt entry for each failing piece, where it wrote one entry for all of an artifact's. A debt entry written before has no detail, and still matches every such violation of its policy on its artifact, with a warning, until `crosslint debt update` rewrites it.
- **Breaking:** `crosslint check --json` prints `paid_off` in place of `stale`, both as the top-level key and inside `summary`. A script that reads either key has to read `paid_off`.
- The debt plugin calls an entry that no violation matches a paid-off entry, not a stale one. The text summary says "1 entry paid off", and the entry's message is "the debt entry at FILE:LINE is paid off, since no violation matches it; crosslint debt update removes it". The check still fails on such an entry, with exit status 1, until `crosslint debt update` removes it.
- **Breaking:** `crosslint update` moves a shared plugin only to the highest tag that is compatible with its ref, by the rule Cargo and npm use for Semantic Versioning: from X.Y.Z on, the same X; from 0.Y.Z on, the same 0.Y; and at 0.0.Z, no move. To move across an incompatible version, pass `--latest`. The line `crosslint update` writes for a plugin lists the tag of each newer incompatible version, lowest first, and the highest tag, which `--latest` moves to, or, when that tag's minimum version is newer than this CrossLint, to the newest tag below it that this CrossLint reads.
- **Breaking:** `plugin.kdl` uses the glossary's words for the parts of an artifact. Rename `files` to `primary` and `companion` to `piece`, the rules `companion-exists` and `companion-absent` to `piece-exists` and `piece-absent` with `piece=NAME`, and the condition `companion-exists` to `piece-exists`. A Ruby rule calls `artifact.piece(NAME)`, `CrossLint::Artifacts#artifact` takes `primary:` and `pieces:`, and a helper sends and receives `primary` and `pieces`.
- **Breaking:** CrossLint stops with exit status 2 at a piece named `primary`, in a manifest or in the artifacts a helper declares, because `primary` is the name of an artifact's primary piece. A plugin author who named a piece `primary` has to rename it.
- **Breaking:** `rule NAME ruby=FILE` and `artifacts ruby=FILE` are gone, and CrossLint stops with exit status 2 at either. Declare the file as `helper NAME command=(crosslint)"ruby" file=FILE`, and write `rule NAME helper=NAME` or `artifacts helper=NAME`. A helper on `(crosslint)"ruby"` runs on the Ruby CrossLint carries, and `command="ruby"` without the annotation is the project's Ruby.
- The warning that no file matches a role's `primary` pattern says `the primary pattern of role "doc"`, where it said `the files of artifact "doc"`. The warning that no file matches the pattern of any of a plugin's roles says `the primary pattern of any role of plugin NAME`, where it said `the files of any artifact of plugin NAME`.
- The Angular plugin reads TypeScript 6.0 with the ts-morph the plugin carries, so a project needs no `typescript` package. The plugin still needs [Node](https://nodejs.org/) on the `PATH`.

### Fixed

- `crosslint version`, and any other word that isn't one of CrossLint's commands, stops with exit status 2 in a folder with no `.config/crosslint/config.kdl`, where it printed the program's help and exited with 0. The word `version` gets `did you mean --version?`, as does any word that is the name of a flag. A word that may be a plugin's name, which CrossLint can't know without the configuration, stops with the message that says the configuration is missing. `--help`, `-h`, and `help` still print help.
- `notices/NOTICES.txt` and `notices/sbom.spdx.json` in each release archive list the npm packages the archive carries for the Angular plugin (ts-morph, `@ts-morph/common`, and their dependencies), each with its version and license.
- The same two files list the works that those npm packages carry inside their files, each as a separate entry with its version and license: Microsoft's TypeScript 6.0.2 (Apache-2.0), which `@ts-morph/common` bundles, tslib's helpers (0BSD) in `ts-morph` and `@ts-morph/common`, and Node.js's `path` module (MIT) in `path-browserify`. `NOTICES.txt` has the full text of the Apache License 2.0 and TypeScript's third-party notices, and the SBOM has each work as a package that the npm package carrying it contains.
- `crosslint update` treats a shared plugin's `path=` that leads out of the plugin's repository, such as one with `..` or an absolute path, as a mistake: it stops with exit status 2 at that line of the configuration, with the message `crosslint check` gives for it. In 0.2.0, `update` took such a path and read a `plugin.kdl` outside the plugin it fetched.

### Security

- CrossLint stops with exit status 2, before any request, at a shared plugin's URL that has a query or a fragment, such as `https://example.com/OWNER/REPO?token=SECRET`, as it does at one with a user name or password, in `crosslint check`, in `crosslint update`, and in a plugin's command. The message names the line of the configuration, says to use a Git credential helper, and prints no part of the URL. CrossLint prints a shared plugin's URL on standard error before each request and in a failed fetch's message, so a token in it would reach the output of CI.

## [0.2.0] - 2026-11-26

### Added

- Four shared plugins in this repository's `plugins/` folder, each listed by the repository's URL, a tag, and its `path=`:
  - `markdown-links` checks that every relative link in a Markdown file resolves, anchors included.
  - `decision-log` checks that a decision log's index links to exactly the records in its folder, that no two records have one number, and that no Markdown file cites a record number that no record has.
  - `agents-md` checks that every `AGENTS.md` has a `CLAUDE.md` beside it whose first line is `@AGENTS.md`.
  - `page-features` checks that every page component of an app has a Gherkin feature file.
- A rule written in Ruby can call `project_files`, which lists every file Git lists for the project, tracked or not, except those Git ignores, and `read(PATH)`, which returns a file's text. `read` raises `Errno::ENOENT` for an absolute path, a path that leaves the project, and a file that links to somewhere outside the project.

## [0.1.0] - 2026-11-26

### Added

- `crosslint check` runs the plugins a project lists, prints each violation on a line of standard output, and exits with 0 when every check passes, 1 when a check fails, and 2 when CrossLint can't run. It takes `--warnings=all|none|error`, `--all`, and `--json`. `--quiet`, `--silent`, `--no-color`, `--debug`, and `-C DIR` work with every command.
- `crosslint init` writes `.config/crosslint/config.kdl` with the recommended plugins, and takes `--force` and `--dry-run`.
- `crosslint init --from-ng-nudge` moves a project from ng-nudge 0.3.0: it writes the configuration from `.config/ng-nudge/rc.json`, moves the debt file to `.config/crosslint/debt.tsv`, and lists every change before it makes any.
- `crosslint update` moves each shared plugin to the highest version tag of its repository, and takes `--dry-run`.
- `crosslint help` explains one command or lists every command.
- Plugins declared in `plugin.kdl` as data: artifacts with `files` and `companion` lines, policies with `applies-to`, `when`, and `rule` lines, and the built-in rules `companion-exists` and `companion-absent`. A plugin can also carry rules written in Ruby, and helpers that run in another language.
- A project lists plugins in its configuration: local plugins by folder, shared plugins by a Git URL and a tag or commit, and the built-in `angular` and `debt` plugins.
- The Angular plugin carries ng-nudge's checks: a spec for each component, directive, pipe, service, guard, resolver, and interceptor, a stub and an interface that match their component's inputs and outputs, and a warning for a `.scss` stylesheet with no `.css`.
- The debt plugin excuses the violations that a project's debt file lists, and fails the check on an entry that no violation matches. `crosslint debt update` rewrites the debt file to match the current violations.
- Release archives of CrossLint for macOS on Apple silicon, Linux on x86-64, and Windows on x86-64, each with everything it needs, and a `SHA256SUMS` file.

[Unreleased]: https://github.com/setdef/CrossLint/compare/v0.10.1...HEAD
[0.10.1]: https://github.com/setdef/CrossLint/releases/tag/v0.10.1
[0.10.0]: https://github.com/setdef/CrossLint/releases/tag/v0.10.0
[0.9.0]: https://github.com/setdef/CrossLint/releases/tag/v0.9.0
[0.8.0]: https://github.com/setdef/CrossLint/releases/tag/v0.8.0
[0.7.4]: https://github.com/setdef/CrossLint/releases/tag/v0.7.4
[0.7.3]: https://github.com/setdef/CrossLint/releases/tag/v0.7.3
[0.7.2]: https://github.com/setdef/CrossLint/releases/tag/v0.7.2
[0.7.1]: https://github.com/setdef/CrossLint/releases/tag/v0.7.1
[0.7.0]: https://github.com/setdef/CrossLint/releases/tag/v0.7.0
[0.6.0]: https://github.com/setdef/CrossLint/releases/tag/v0.6.0
[0.5.0]: https://github.com/setdef/CrossLint/releases/tag/v0.5.0
[0.4.5]: https://github.com/setdef/CrossLint/releases/tag/v0.4.5
[0.4.4]: https://github.com/setdef/CrossLint/releases/tag/v0.4.4
[0.4.3]: https://github.com/setdef/CrossLint/releases/tag/v0.4.3
[0.4.2]: https://github.com/setdef/CrossLint/releases/tag/v0.4.2
[0.4.1]: https://github.com/setdef/CrossLint/releases/tag/v0.4.1
[0.4.0]: https://github.com/setdef/CrossLint/releases/tag/v0.4.0
[0.3.0]: https://github.com/setdef/CrossLint/releases/tag/v0.3.0
[0.2.0]: https://github.com/setdef/CrossLint/releases/tag/v0.2.0
[0.1.0]: https://github.com/setdef/CrossLint/releases/tag/v0.1.0
