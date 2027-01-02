# Configuration reference

A project's configuration is `.config/crosslint/config.kdl` in its root, in [KDL](https://kdl.dev/). It lists the plugins CrossLint runs, and settings for their policies. `crosslint init` writes one with the recommended plugins; this page lists everything it can hold.

An Angular project that tracks debt and keeps one local plugin might have:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```kdl
plugin "angular" {
  src-dir "src"
}
plugin "debt" {
  report-entries commented="warning"
}
plugin ".config/crosslint/modules"

policy "angular/prefer-css-over-scss" severity="error"
policy "modules/has-test" enabled=#false

warnings "all"
```
<!-- SPDX-SnippetEnd -->

CrossLint finds the configuration by looking in the current folder and then in each folder above it, or from `-C`'s folder. A project with no configuration, or one that lists no plugin, stops CrossLint with exit status 2, since no check would run. Any node or property this page doesn't list stops CrossLint the same way, with the nearest valid spelling where one is close. The message starts with the file, then names the node with each node it is inside, by its name and its first argument as the file has them, and a `plugin` by its `path` too:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```text
crosslint: .config/crosslint/config.kdl: plugin "debt": unknown setting "fiel", did you mean "file"?
```
<!-- SPDX-SnippetEnd -->

A configuration that isn't valid KDL stops CrossLint with exit status 2 too, and the message gives the file and what the KDL reader found wrong.

## `crosslint`

In `crosslint min=VERSION`, `VERSION` is the configuration's minimum version, the oldest CrossLint that reads it. Write the line as the file's first line, once, when the configuration uses something an older CrossLint doesn't have, so that everyone who runs the project's check with an older CrossLint learns to [upgrade it](../how-to/add-to-a-project.md#upgrade-crosslint), in place of a mistake on a line their CrossLint can't read. A configuration for CrossLint 1.2.0 or later starts:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```kdl
crosslint min="1.2"

plugin "debt"
```
<!-- SPDX-SnippetEnd -->

CrossLint reads this line before any other line of the file. A CrossLint older than `VERSION` stops there with exit status 2, before it reads or fetches anything else, and names both versions, whatever the other lines are, as long as the file is valid KDL:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```text
crosslint: .config/crosslint/config.kdl: crosslint: needs CrossLint 1.2 or later, and this is CrossLint 1.1.0; upgrade CrossLint
```
<!-- SPDX-SnippetEnd -->

- `VERSION` is a string of one to three numbers between dots, such as `"1"`, `"1.2"`, or `"1.2.0"`, and a number left out is 0, so `"1.2"` is 1.2.0. It takes no operator, such as `>=` or `~>`, since it is always a minimum version, and no pre-release part, such as `-rc.1`.
- Without the line, a CrossLint reads the configuration when it reads each of its other lines.
- A `crosslint` line after another line, a second `crosslint` line, and a line with an argument, a block, or any property but `min` stop CrossLint with exit status 2.

A [`plugin.kdl`](plugin.md#crosslint) takes the same line, for the plugin's minimum version.

## `plugin`

`plugin NAME { ... }` runs a plugin. List each plugin once. No plugin runs unless the configuration lists it, the built-in ones included.

- A name that starts with `.` or `/` is a local plugin: the folder at that path, relative to the project's root, with a `plugin.kdl` in it ([plugin reference](plugin.md)).
- A name that starts with `https://` is a shared plugin: a Git repository, at the tag or full commit SHA its `ref` property gives, such as `plugin "https://github.com/OWNER/REPO" ref="v1.2.0"`. A branch is refused, so a plugin's version changes only when the configuration does. The plugin's name is the repository's name, the URL's last segment without `.git`, and its `plugin.kdl` is at the repository's root. A `path` property lists the plugin from a folder of the repository instead, such as `plugin "https://github.com/OWNER/REPO" ref="v1.2.0" path="plugins/links"`: its `plugin.kdl` is in that folder, and its name is the folder's last part. `path` is relative to the repository's root, with `/` between folders, and an absolute path, a `..`, a `\`, a drive letter, an empty path, and a folder with no `plugin.kdl` at that commit are mistakes, with exit status 2. Folders of one repository at one ref are fetched once, and `crosslint update` moves the `ref` and keeps `path`. The first time `crosslint check` needs a shared plugin, it prints a line on standard error, fetches that commit into the user's [cache folder](deployment.md#the-cache-folder), and uses that copy from then on. `crosslint update` moves each shared plugin whose `ref` is a plain version tag to the newest version tag that is compatible with it, and writes a line on standard error for each plugin, which names the newer versions that aren't compatible, the highest tag of each, and the highest tag, which `crosslint update --latest` moves to, or, when that tag's minimum version is newer than this CrossLint, to the newest tag below it that this CrossLint reads; `crosslint update --latest` moves to the highest version tag, even when it isn't compatible with the `ref`. Either skips a tag whose `plugin.kdl` [has a minimum version newer than this CrossLint](plugin.md#crosslint), and moves to the newest tag below it that this CrossLint reads; to learn which, it fetches each tag it would move to, the highest first, and stops at the first one this CrossLint reads. A tag whose `plugin.kdl` it can't read a minimum version from because of a mistake, in the `crosslint` line or in KDL that doesn't parse, is skipped too, and the plugin's line says what the mistake is. It leaves other refs alone.

  > **Warning:** a shared plugin's helpers run with your rights, on CrossLint's Ruby as on any other runtime, and CrossLint doesn't sandbox them. List only a plugin you would run as a script, at a ref you have read.
- Any other name is a built-in plugin: `angular` or `debt`.

A name with an `@`, a `?`, or a `#` is refused, with exit status 2, unless it is the path of a local plugin's folder, since a URL can hold a password or a token there. A URL with one of them for another reason, such as an `@` in a folder's name, is refused too. CrossLint refuses the name before any request and doesn't print it: the message gives the node as `plugin` alone, so search the configuration for `@`, `?`, and `#`. Give Git the credentials with a Git credential helper.

A configuration that lists a built-in plugin, a local one, a shared plugin from its repository's root, and another from a folder of the same repository has:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```kdl
plugin "debt"
plugin ".config/crosslint/modules"
plugin "https://github.com/OWNER/REPO" ref="v1.2.0"
plugin "https://github.com/OWNER/REPO" ref="v1.2.0" path="plugins/links"
```
<!-- SPDX-SnippetEnd -->

The block holds the settings the plugin's `plugin.kdl` declares, and can be left out when there are none. A setting the plugin doesn't declare stops CrossLint with exit status 2, naming it.

### `angular`

ng-nudge's checks for Angular projects: a spec for every component, directive, pipe, service, guard, resolver, and interceptor; a stub and an interface for a component that has either, with the same inputs and outputs as the component; and a warning for a `.scss` stylesheet with no `.css`. It reads TypeScript with a helper that runs on [Node 22 or later](packages.md#systems), with the ts-morph the plugin carries, which reads TypeScript 6.0. Its six policies have the names of ng-nudge's rules: `spec-exists`, `stub-exists`, `interface-exists`, `stub-matches-component`, `interface-matches-component`, and `prefer-css-over-scss`. It compares a component's inputs and outputs with its stub's and its interface's by their public names, aliases included, and reads TypeScript only for a component that has a stub or an interface. Its words, such as stub and base path, are in [its glossary](../../plugins/angular/glossary.md).

| Setting | Meaning | Default |
| --- | --- | --- |
| `src-dir PATH` | The folder the plugin's artifacts are found in, relative to the project's root. A file or folder below it whose name starts with `.` is skipped, as ng-nudge skips them. | `src` |
| `tsconfig PATH` | The `tsconfig.json` the helper reads, relative to the project's root, once a component has a stub or an interface. | `tsconfig.json` |
| `role NAME files=PATTERN { expects PIECE ... }` | Find each artifact of the role by this [path pattern](plugin.md#artifact) for its primary piece, which ends in `.ts`, relative to `src-dir`, in place of `{path}.NAME.ts`; for a role the plugin doesn't have, add it. Each piece is at the primary piece's path with `.ts` replaced, such as `.spec.ts`. `expects` takes only `spec`; without a block, the role expects a spec. | |

The plugin finds a component's inputs and outputs as Angular's compiler does: properties with `@Input()` or `@Output()`, and properties whose value is a call of `input()`, `input.required()`, `model()`, `model.required()`, `output()`, or `outputFromObservable()`, alone, in parentheses, or with `as`. Each name has to come from an import from `@angular/core`, or `@angular/core/rxjs-interop` for `outputFromObservable()`, under any name or through a namespace, as `ng.input()`. It adds those of each class the component extends, through a mixin too, and those of a directive or component from a package, which it reads in the definition Angular's compiler wrote into the package's `.d.ts` file. A subclass's property without `@Input()` in place of a base's input keeps the input, since Angular's compiler adds each class's inputs to its base's.

**Known limits.** The plugin doesn't count these as inputs or outputs, because Angular's compiler doesn't either:

- a property whose value reaches one of those functions any other way, such as through `satisfies` or a function of the project, or that has only a type, as `value!: InputSignal<number>`;
- a property that calls a function or decorator the project declares, even one named `input` or `Input`;
- a property with a computed name, as `['label'] = input('')`;
- a property of a class a function makes, such as a mixin's class, or the base in `extends makeBase()`, since Angular's compiler compiles class declarations alone.

Angular's compiler reports an error for an alias in the options of `input()`, `model()`, or `output()` that isn't a string written there, such as a constant; the plugin reads such an input or output by its property's name.

### `debt`

Debt tracking: violations listed in the debt file don't fail the check, and an entry no violation matches does, because its debt is paid off. Its words, such as entry and paid-off entry, are in [its glossary](../../plugins/debt/glossary.md).

| Setting | Meaning | Default |
| --- | --- | --- |
| `file PATH` | The debt file, relative to the project's root. | `.config/crosslint/debt.tsv` |
| `report-entries commented=SEVERITY matching=REGEX` | Also report each entry as a finding on the debt file, `line N lists PLUGIN/POLICY on ARTIFACT as debt: COMMENT`, from the policy `debt/has-debt`: an entry with a comment at `commented` (`error`, `warning`, or `none`; without it, the policy's severity), and one without at the policy's severity. With `matching`, only a comment the regular expression matches counts as one. | entries aren't reported |

The debt file is tab-separated, in ng-nudge's format, so a file moved from ng-nudge reads unchanged: a header row `Rule`, `Artifact`, `Comment`, and an optional fourth column `Detail`, then one entry per line. `Rule` is `PLUGIN/POLICY`, or a bare policy name, which stands for the policy of that name when exactly one listed plugin has one. `Artifact` is the artifact's name, which is its primary piece's path unless its declaration has a [`name`](plugin.md#artifact), or its [key](plugin-glossary.md#declaring), such as ng-nudge's base path `app/card/card`, alone or as `NAME.ROLE`. A field holding a tab, a newline, or `"` is wrapped in `"`, with each `"` doubled. Paths are written with `/` on every system, a path read with `\` is read as `/`, and the file keeps the line endings it had. An entry with no rule or no artifact stops CrossLint with exit status 2, naming the file and the line. The detail of a violation of the built-in `piece-exists` and `piece-absent` is the name of the piece, such as `test`. An entry with no `Detail` matches every violation of its policy on its artifact that one of those rules reported, except a violation whose detail another entry has, with a warning, until `crosslint debt update` writes one entry for each, with its detail. A violation a plugin's helper reported matches only an entry with its detail, or, when it has none, an entry with none.

An entry for a plugin the configuration doesn't list, for a disabled policy, or for a plugin that stopped at a fault is kept as it is. The check doesn't count it as paid off, which would fail the check, and `report-entries` doesn't report it. `crosslint debt update` keeps it with its comment.

The debt plugin adds one command:

| Command | What it does |
| --- | --- |
| `crosslint debt update` | Runs the check, then rewrites the debt file to list exactly the current violations: keeps each entry that still matches, with its comment, drops paid-off entries, and adds one entry with an empty comment for each new violation, warnings included. Then reports the state the update left, and exits with 0. It takes the global flags, such as `-C`, and `-n`/`--dry-run`, which lists each entry it would add, remove, or replace, and the summary, writes nothing, and exits with 0. |

## `policy`

`policy PLUGIN/POLICY ...` changes one listed plugin's policy, with these properties:

| Property | Meaning |
| --- | --- |
| `enabled=#false` | Don't run the policy. Its entries in the debt file are kept. They aren't paid-off entries, which would fail the check, and `report-entries` doesn't report them. |
| `severity="error"` or `severity="warning"` | Report the policy's violations at this severity, in place of what its plugin declares. |

A policy that no listed plugin has stops CrossLint with exit status 2.

## `warnings` and `verbosity`

`warnings MODE` sets the default for `crosslint check --warnings`: `all`, `none`, or `error`. `verbosity MODE` sets the default output: `normal`, `quiet` as for `--quiet`, or `silent` as for `--silent`. A flag on the command line wins over either. A project whose check fails on warnings too, and prints only what fails it, has:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```kdl
plugin "debt"

warnings "error"
verbosity "quiet"
```
<!-- SPDX-SnippetEnd -->

A second `warnings` line, or a second `verbosity` line, stops CrossLint with exit status 2.

## The schema

[`config-kdl.schema.kdl`](config-kdl.schema.kdl) describes the nodes this page lists in [KDL Schema 1.0.0](https://github.com/kdl-org/kdl/blob/main/SCHEMA-SPEC.md), so that a tool that reads KDL Schema can check a configuration before CrossLint runs. It lists each node's values and properties, the text each value takes, and how many of each node the file may hold. Its header says how to read its patterns and its nodes with no name. Take the schema from the tag of the CrossLint you run, since each release's schema describes that release.

KDL Schema has no way to state a rule between nodes, such as that `crosslint` comes first, or between properties, such as that a `policy` line has `enabled=` or `severity=`, so the schema leaves those rules out, with the ones CrossLint checks against the plugins the file lists, such as a plugin's settings and whether a `policy` line is for a policy of a listed plugin. A configuration the schema accepts can still stop CrossLint with exit status 2 at one of them.
