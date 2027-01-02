# Move an Angular project from ng-nudge

In this guide, you replace [ng-nudge](https://github.com/OverTheTopMarketing/ng-nudge) 0.3.0 with CrossLint in an Angular project, and keep its settings, its debt entries, and the comments on them. CrossLint's [Angular plugin](../reference/configuration.md#angular) has ng-nudge's checks, under the same names.

Start from a project that passes `npx ng-nudge`, with its work committed, so that Git shows what the move changes. The plugin runs on Node 22 or later.

## Add CrossLint

Follow [Add CrossLint to a project](add-to-a-project.md) up to its configuration, which the next step writes. This guide writes the command as `npx crosslint`, as in a project that has CrossLint in its `package.json`. If anyone on the project uses Windows, take CrossLint from another source, and run it as that guide shows, since npm lacks the package for Windows.

Keep ng-nudge installed for now. CrossLint uses a package that comes with it, to find out whether its file patterns still find the same files.

## See what the move changes

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```console
$ npx crosslint init --from-ng-nudge --dry-run
crosslint: would write .config/crosslint/config.kdl, with the plugins angular and debt
crosslint: would move .config/ng-nudge/debt.tsv to .config/crosslint/debt.tsv, byte for byte, with 1 entry
crosslint: would drop $schema, which CrossLint doesn't read
crosslint: would set report-entries commented="none" in the debt plugin
crosslint: would set warnings "all"
```
<!-- SPDX-SnippetEnd -->

CrossLint lists every setting of `.config/ng-nudge/rc.json` and what it becomes, and changes nothing. When it can't carry something over with the same meaning, it lists each such setting, says what to write in its place, and exits with 2. Put those right in `rc.json`, and run it again.

A file in `.config/ng-nudge/artifacts` or `.config/ng-nudge/policies` stops the move too, since CrossLint can't run it. Declare the same check in [a local plugin](write-and-test-a-plugin.md), and move the file out of `.config/ng-nudge`. A file in `.config/ng-nudge/rules` stays where it is: ng-nudge never ran those.

## Move

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```console
$ npx crosslint init --from-ng-nudge
$ npx crosslint check
```
<!-- SPDX-SnippetEnd -->

The check can report violations that ng-nudge missed, such as a component with a `.scss` stylesheet and no `.css`. ng-nudge has that rule, and looks for the stylesheets in the wrong folder. The check also warns about each debt entry, because ng-nudge's entries don't say which violation of an artifact they are for. One update puts both right:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```console
$ npx crosslint debt update
```
<!-- SPDX-SnippetEnd -->

It keeps your entries and comments, gives each entry its detail, and accepts the other violations as debt. Write a comment on each entry it added, or fix the violation and update again. If `rc.json` had `withComment` for `has-debt`, CrossLint reports the entries too, as ng-nudge did, and the check can fail until each has a comment.

Then `npx crosslint check` passes.

## Take ng-nudge out

1. In the project's scripts, its Git hooks, and CI, replace `npx ng-nudge` with `npx crosslint check`. `--warnings`, `--quiet`, and `--silent` work as they did. `--update-debt` is the command `crosslint debt update`.
2. Run `npm uninstall ng-nudge`.
3. Delete `.config/ng-nudge`. CrossLint doesn't read it after the move.
4. Commit `.config/crosslint`, with the rest.

To go back before you commit, restore the project's files with Git.
