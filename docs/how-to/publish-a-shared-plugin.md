# Publish a shared plugin

In this guide, you move a project's local plugin to a Git repository apart from the project, where other projects can list it as a shared plugin, release versions of it with tags, and move a project to each new version with `crosslint update`. A shared plugin is a folder with a `plugin.kdl` in a Git repository, which a project lists by the repository's URL, a ref, and, for a plugin in one of the repository's folders, `path=`. [The configuration reference](../reference/configuration.md#plugin) gives every rule for listing one.

The plugin is the `modules` plugin from [Write and test a plugin for a project](write-and-test-a-plugin.md), with its helper on Node, its fixture project, and its test. You need a Git repository for it on a host that every project's computers and CI can reach over `https`, such as GitHub. The examples use `https://github.com/OWNER/crosslint-plugins`; put your repository's URL in its place. In the examples, `$` is the shell's prompt, followed by the command to type; the lines after it are what the command prints.

## Choose what the plugin's helpers run on

A project that lists the plugin needs whatever its helpers run on. The `modules` helper runs on Node, which a JavaScript project has, so `modules` is for JavaScript projects. A plugin meant for projects of every language has its helpers on CrossLint's Ruby, as the plugins in CrossLint's repository have, since every project has that Ruby. [Helpers](../reference/plugin.md#helpers), in the plugin reference, says what each runtime can use.

CrossLint installs nothing for a plugin, so a helper can use its runtime's standard library, the files in the plugin's folder, and, for a helper on a program such as `node`, the packages the project has installed.

## Lay out the repository

Copy the plugin's folder, `.config/crosslint/modules` in the project, to a folder named `modules` at the root of the plugin's repository:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ find modules -type f | sort
modules/plugin.kdl
modules/rules/imports.mjs
modules/test/fixture/.config/crosslint/config.kdl
modules/test/fixture/src/complete.d.ts
modules/test/fixture/src/complete.js
modules/test/fixture/src/misimported.d.ts
modules/test/fixture/src/misimported.js
modules/test/fixture/src/undeclared.js
modules/test/fixture/src/untested.d.ts
modules/test/fixture/src/untested.js
modules/test/fixture/test/complete.test.js
modules/test/fixture/test/misimported.test.js
modules/test/fixture/test/undeclared.test.js
modules/test/plugin.test.js
```
<!-- SPDX-SnippetEnd -->

A plugin listed with `path=` is named after its folder's last part, so this one is still `modules`. The project's violations, its debt entries, and any `policy` line in its configuration hold the plugin's name, as in `modules/has-declaration`, so with the name unchanged they keep matching. A plugin whose `plugin.kdl` is at the repository's root is listed with no `path=` and named after the repository, which suits a repository of one plugin.

The fixture's configuration lists the plugin as `plugin "../.."`, which is still the plugin's folder, so the plugin's test runs as it did in the project. It needs `crosslint` in this repository too: [add it](add-to-a-project.md) as in any project, and run the test from a script in `package.json`, or [install it for yourself](install.md):

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ node --test modules/test/plugin.test.js
✔ reports each case of the fixture, and nothing for the complete module (185.686488ms)
✔ the helper answers a request with one line (22.726245ms)
ℹ tests 2
ℹ suites 0
ℹ pass 2
ℹ fail 0
ℹ cancelled 0
ℹ skipped 0
ℹ todo 0
ℹ duration_ms 240.328001
```
<!-- SPDX-SnippetEnd -->

Add a `README.md` to the folder that says what the plugin checks, the line that lists it, what a project needs to run it, such as Node, and its settings, if it has any. The READMEs of the plugins in CrossLint's repository, such as [markdown-links](../../plugins/markdown-links/README.md), have that form.

## Release a version

A project lists a shared plugin at a ref: a tag, or a full commit SHA, and never a branch, so a plugin's version changes only when the project's configuration does. Release a version with a tag of the form `vX.Y.Z` or `X.Y.Z`, which `crosslint update` moves projects between:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```sh
git add modules
git commit -m "Add the modules plugin"
git push origin main
git tag -a v1.0.0 -m v1.0.0
git push origin v1.0.0
```
<!-- SPDX-SnippetEnd -->

A tag is the repository's, so in a repository of several plugins, each tag releases all of them at once.

> [!WARNING]
> **Never move a tag after you push it.** CrossLint keeps the copy it fetched for each URL and ref, and fetches it again only when that copy is gone ([the cache folder](../reference/deployment.md#the-cache-folder)), so a project that fetched the tag before keeps the old code, and one that fetches it later gets the new code, under the same version. Release a change as a new version.

## List it in a project

In the project, list the plugin by the repository's URL, the tag, and the folder, in place of its local folder, and delete the local folder:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```kdl
// .config/crosslint/config.kdl
plugin "debt"
plugin "https://github.com/OWNER/crosslint-plugins" ref="v1.0.0" path="modules"
```
<!-- SPDX-SnippetEnd -->

The first check fetches that commit of the repository into CrossLint's cache folder, and says so on standard error before it does. This project accepted its three violations as debt with `crosslint debt update` while the plugin was local, and the debt file's entries still match:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ crosslint check
crosslint: fetching https://github.com/OWNER/crosslint-plugins at v1.0.0
crosslint: checked 3 module artifacts: 3 accepted as debt
```
<!-- SPDX-SnippetEnd -->

Later checks use the copy in the cache, with no request. A plugin in a private repository needs Git's credentials on every computer that checks the project, from a Git credential helper; CrossLint refuses a URL that holds them.

## Release a fix

Fix the plugin, run its test, commit, and tag the fix as the next patch version:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```sh
git tag -a v1.0.1 -m v1.0.1
git push origin v1.0.1
```
<!-- SPDX-SnippetEnd -->

In each project that lists the plugin, `crosslint update --dry-run` says what `crosslint update` would change, and `crosslint update` moves the plugin to the newest tag compatible with its ref, by the rule [the command reference](../reference/cli.md#crosslint-update) gives: from `v1.0.0`, any `v1` tag.

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ crosslint update
crosslint: listing the tags of https://github.com/OWNER/crosslint-plugins
crosslint: fetching https://github.com/OWNER/crosslint-plugins at v1.0.1
crosslint: https://github.com/OWNER/crosslint-plugins (modules): moved from v1.0.0 to v1.0.1
$ cat .config/crosslint/config.kdl
plugin "debt"
plugin "https://github.com/OWNER/crosslint-plugins" ref="v1.0.1" path="modules"
```
<!-- SPDX-SnippetEnd -->

`crosslint update` changes only the `ref` in the configuration. Commit the configuration, and every computer that checks the project uses the fix.

## Release a breaking change

A change that can fail a project's check where the version before passed it is a breaking change, and goes in a new major version. Renaming a policy is one: the project's debt entries and `policy` lines hold its name. Here `tests-its-module` becomes `test-imports-module`, released as `v2.0.0`. `crosslint update` doesn't move a project across it, and says it's there:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ crosslint update
crosslint: listing the tags of https://github.com/OWNER/crosslint-plugins
crosslint: https://github.com/OWNER/crosslint-plugins (modules): is at its newest compatible tag, v1.0.1; newer incompatible versions: v2.0.0; crosslint update --latest moves to v2.0.0, or, when v2.0.0 needs a newer CrossLint, to the newest tag below it that this CrossLint reads
```
<!-- SPDX-SnippetEnd -->

`crosslint update --latest` moves the project to `v2.0.0`, and the check fails until the project's maintainer deals with the change. Here the debt entry for the old policy is paid off, and the violation it accepted is new under the new policy's name:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ crosslint update --latest
crosslint: listing the tags of https://github.com/OWNER/crosslint-plugins
crosslint: fetching https://github.com/OWNER/crosslint-plugins at v2.0.0
crosslint: https://github.com/OWNER/crosslint-plugins (modules): moved from v1.0.1 to v2.0.0
$ crosslint check
src/format.js: test/format.test.js doesn't import src/format.js (modules/test-imports-module)
src/format.js: the debt entry at .config/crosslint/debt.tsv:4 is paid off, since no violation matches it; crosslint debt update removes it (modules/tests-its-module)
crosslint: checked 3 module artifacts: 1 error, 1 entry paid off, 2 accepted as debt
```
<!-- SPDX-SnippetEnd -->

Write in the tag's message, or in the plugin's changelog, what changed and what a project does about it, here: run `crosslint debt update`, which adds an entry for the new policy and removes the old one, and write the old entry's comment on the new one.

## Release a version that needs a newer CrossLint

When a version of the plugin uses something only a newer CrossLint has, start its `plugin.kdl` with that CrossLint's version as the plugin's [minimum version](../reference/plugin.md#crosslint), such as `crosslint min="1.2"`. On an older CrossLint, `crosslint update` skips that tag, and moves the project to the newest tag it can read, so a project keeps getting your fixes until it [upgrades CrossLint](add-to-a-project.md#upgrade-crosslint).

## What CrossLint doesn't do

CrossLint has no registry of plugins and no command that publishes one: a shared plugin is a Git repository with tags, on any host that serves Git over `https`. CrossLint doesn't sandbox a plugin either, so a helper runs with the rights of whoever checks the project, and, as [the configuration reference](../reference/configuration.md#plugin) warns, a project should list a plugin only at a ref whose code its maintainers have read.
