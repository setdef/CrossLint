# Run CrossLint in CI

In this guide, you add a job to a project's GitHub Actions workflows that installs CrossLint and runs `crosslint check` on every push to `main` and every pull request, so that a change with a new violation fails its checks, as a change with a failing test does. Start from a project that has a configuration and passes `crosslint check`, such as the `shop` at the end of [Getting started](../getting-started.md). [Other CI systems](#other-ci-systems) run the same steps.

If the project pins CrossLint in its `Gemfile.lock`, `package-lock.json`, or `uv.lock`, a job that installs the project's packages has CrossLint already: [run it there](#run-the-crosslint-that-the-project-pins) instead.

## Add the workflow

Create `.github/workflows/crosslint.yml`:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```yaml
# .github/workflows/crosslint.yml
name: CrossLint

on:
  push:
    branches: [main]
  pull_request:

permissions:
  contents: read

jobs:
  crosslint:
    runs-on: ubuntu-24.04
    steps:
      - uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1
        with:
          persist-credentials: false
      - name: Install CrossLint
        env:
          CROSSLINT_VERSION: 0.4.2
          CROSSLINT_SHA256: 269981876a7ad30cee0a67f275024df15c29e18ce85b78c27e7da38f68f0b020
        run: |
          cd "$RUNNER_TEMP"
          archive="crosslint-$CROSSLINT_VERSION-linux-x86_64.tar.gz"
          curl --fail --silent --show-error --location --remote-name \
            "https://github.com/setdef/CrossLint/releases/download/v$CROSSLINT_VERSION/$archive"
          echo "$CROSSLINT_SHA256  $archive" | sha256sum --check
          tar -xzf "$archive"
          echo "$RUNNER_TEMP/CrossLint-x86_64-linux" >> "$GITHUB_PATH"
      - name: Check
        run: crosslint check
```
<!-- SPDX-SnippetEnd -->

Each step does one thing:

- **The checkout** gives the job the project as a Git working tree, which CrossLint needs, since it lists a project's files with Git. A shallow checkout, as `actions/checkout` makes, is enough. With `persist-credentials: false`, the job's token isn't left in the checkout's Git settings, where every later step could read it.
- **Install CrossLint** downloads the Linux archive of one release, checks it against the SHA-256 the workflow holds, unpacks it in `$RUNNER_TEMP`, and puts its folder on the `PATH` of the later steps. Take the version from [the releases page](https://github.com/setdef/CrossLint/releases), and the SHA-256 from that release's `SHA256SUMS` file, on the line for `crosslint-VERSION-linux-x86_64.tar.gz`. With both in the workflow, a new release of CrossLint changes no job until you change the two lines, and a download that isn't the archive you chose fails the step.
- **Check** runs `crosslint check` in the project's root. It exits with 1 when a violation fails the check, which fails the job, and with 2 when CrossLint can't run, such as for a mistake in the configuration, which fails it too. [The command reference](../reference/cli.md#exit-status) lists every exit status. Give the step no secrets in its `env`: CrossLint passes its environment to every plugin's helper, as [the deployment reference](../reference/deployment.md#environment-variables) says.

The job runs on `ubuntu-24.04`, whose glibc, 2.39, meets what CrossLint needs on Linux: glibc 2.28 or later, as [the README's Compatibility table](../../README.md#compatibility) says.

> [!WARNING]
> **Unpack CrossLint outside the checkout.** CrossLint checks every file Git lists in the project, untracked files included, so an archive unpacked in the checkout becomes part of the project. In the `shop` with this workflow and the wishlist's catalog, CrossLint lists 18 files; with the archive unpacked in its root, it lists 3,566, and wherever a pattern such as `{path}.md` finds the archive's files, CrossLint checks them and reports their violations as the project's.
>
> <!--
> SPDX-SnippetBegin
> SPDX-License-Identifier: MIT-0
> SPDX-SnippetCopyrightText: 2026 setdef
> -->
> ```yaml
> # Wrong: with no cd "$RUNNER_TEMP", the archive unpacks into the checkout,
> # and CrossLint checks its files as the project's
> run: |
>   archive="crosslint-$CROSSLINT_VERSION-linux-x86_64.tar.gz"
>   curl --fail --silent --show-error --location --remote-name \
>     "https://github.com/setdef/CrossLint/releases/download/v$CROSSLINT_VERSION/$archive"
>   echo "$CROSSLINT_SHA256  $archive" | sha256sum --check
>   tar -xzf "$archive"
>   echo "$PWD/CrossLint-x86_64-linux" >> "$GITHUB_PATH"
> ```
> <!-- SPDX-SnippetEnd -->
>
> The workflow's `cd "$RUNNER_TEMP"` keeps the archive in the runner's temporary folder, outside the checkout.

## Run the CrossLint that the project pins

[The README](../../README.md#from-rubygemsorg-npm-or-pypi) shows how to add CrossLint to a project's development dependencies. The job that runs the project's tests then installs CrossLint with the other packages, at the version and with the checksum in the lockfile, so an upgrade of CrossLint is a change to the lockfile. Add one step to that job, after the step that installs the packages. For a Ruby project:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```yaml
      - name: CrossLint
        run: bundle exec crosslint check
```
<!-- SPDX-SnippetEnd -->

| The project pins CrossLint in | The step runs |
| --- | --- |
| `Gemfile.lock` | `bundle exec crosslint check` |
| `package-lock.json` | `npx crosslint check`, on macOS or Linux: [npm lacks the package for Windows](../../README.md#from-rubygemsorg-npm-or-pypi) |
| `uv.lock` | `uv run crosslint check` |

- **In a Ruby project, `Gemfile.lock` has to list the runner's system,** such as `x86_64-linux-gnu`, or `bundle install` fails in CI. [Add it](../../README.md#a-gemfilelock-for-each-system-your-team-uses) with `bundle lock --add-platform`.
- **From PyPI, the step downloads CrossLint from GitHub,** 50 to 70 MB, in each job that starts with an empty [cache folder](../reference/deployment.md#the-cache-folder). To skip the download, have the job restore that folder between runs, with a key made from `uv.lock`.

> [!WARNING]
> **Have Git ignore the folder that the packages go in.** CrossLint checks every file Git lists in the project, untracked files included. `ruby/setup-ruby` with `bundler-cache: true` installs the gems in `vendor/bundle` in the checkout, and `npm ci` installs in `node_modules`. If `.gitignore` lists neither, CrossLint checks the packages' files as the project's: in a project of 3 files with CrossLint as its one gem, it lists 4,780. Add the folder to `.gitignore`:
>
> <!--
> SPDX-SnippetBegin
> SPDX-License-Identifier: MIT-0
> SPDX-SnippetCopyrightText: 2027 setdef
> -->
> ```text
> /vendor/bundle
> ```
> <!-- SPDX-SnippetEnd -->

## What the job prints

Commit the workflow, and push it. On a push where the project passes, the Check step prints only CrossLint's summary, and the job passes:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```text
crosslint: checked 5 catalog artifacts: 2 accepted as debt
```
<!-- SPDX-SnippetEnd -->

A pull request that adds `locales/en/wishlist.json`, an English catalog with no translations, gets a failed job, whose Check step prints each violation and the summary:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```text
locales/en/wishlist.json: wishlist: no fr file at locales/fr/wishlist.json (translations/has-french)
locales/en/wishlist.json: wishlist: no de file at locales/de/wishlist.json (translations/has-german)
crosslint: checked 6 catalog artifacts: 2 errors, 2 accepted as debt
```
<!-- SPDX-SnippetEnd -->

The Install CrossLint step prints one line, `crosslint-0.4.2-linux-x86_64.tar.gz: OK`, when the download matches its SHA-256.

## Keep the job passing

The job fails for anything that fails `crosslint check` on your computer, so fix it there:

- **A new violation:** fix it, or accept it as debt with `crosslint debt update` and commit the debt file, with a comment on its entry that says why the violation is still there. [Getting started](../getting-started.md#accept-the-rest-as-debt) shows both.
- **A paid-off entry,** an entry in the debt file that no violation matches any more: run `crosslint debt update`, which removes it, and commit the debt file.
- **A warning** doesn't fail the job. To fail it on warnings too, run `crosslint check --warnings=error` in the Check step.

A script in a later step that reads the findings, such as one that posts them on the pull request, reads `crosslint check --json`, whose form [the command reference](../reference/cli.md#crosslint-check) gives, and not the lines, which [a minor release of CrossLint may change](../../README.md#versions).

## Plugins that need more than CrossLint

The workflow installs CrossLint and nothing else, which is all that local plugins of data, the built-in plugins but `angular`, and plugins whose helpers run on CrossLint's Ruby need. Two kinds of plugin need more from the job:

- **A shared plugin** is fetched from its Git repository, over `https`, by the first `crosslint check` that needs it, into CrossLint's cache folder, so the job has to reach that repository's host. Each run of the job starts with an empty cache and fetches the plugin again, unless the job restores [the cache folder](../reference/deployment.md#the-cache-folder) between runs. [The deployment reference](../reference/deployment.md#the-network) lists every request CrossLint makes.
- **A plugin whose helper runs on a program on the `PATH`,** such as `python3` or `node`, needs that program in the job, and so does the `angular` plugin, which runs on Node. Add the step that installs it, as the project's test job does, before the Check step. Without it, CrossLint stops with exit status 2 and names the plugin and the command it needs.

## Other CI systems

The job is three steps that any CI system can run in a job's script, on any platform CrossLint has an archive for: check out the project with Git, install the archive for the runner's platform from [the README's installation steps](../../README.md#from-an-archive) outside the checkout, and run `crosslint check`, whose exit status fails the job. Where the job installs the project's packages, and one of them is CrossLint, [run that one](#run-the-crosslint-that-the-project-pins).
