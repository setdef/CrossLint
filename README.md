# CrossLint

A linter for the rules that span files, for projects in any language.

[![Latest release](https://img.shields.io/github/v/release/setdef/CrossLint)](https://github.com/setdef/CrossLint/releases/latest)
[![CI](https://github.com/setdef/CrossLint/actions/workflows/ci.yml/badge.svg?branch=trunk)](https://github.com/setdef/CrossLint/actions/workflows/ci.yml)
[![MIT License](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

Every project has rules like these: each error code has a page in the docs, each component has a test, each route leads to an action that exists. Most linters look at one file at a time, so they can't see that a file is missing, or that two files disagree. Reviewers have to remember to look.

CrossLint checks those rules, on your computer and in CI. You describe what goes together in a few lines of data, and CrossLint lists everything in the project that breaks the rule. If a project breaks it in 200 places today, you can accept those and fail only on the 201st.

You may use other tools for a part of this:

- **A script in CI** can check any rule. With CrossLint, you write only the rule. CrossLint finds the files, reports every violation in one form, and keeps track of the ones you've accepted.
- **[dependency-cruiser](https://github.com/sverweij/dependency-cruiser) and [ArchUnit](https://www.archunit.org)** check what may depend on what: modules in JavaScript and TypeScript, and classes in Java. CrossLint checks which files a project should have, and whether they agree.
- **[ls-lint](https://ls-lint.org)** checks how files and folders are named. CrossLint checks that `cart.ts` has its `cart.test.ts`, in the same folder or another.

## Example

A shop's errors are in `src/errors.ts`, and each needs a page in `docs/errors/` that tells people what to do about it:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```ts
export const errors = {
  E001: 'The cart is empty',
  E002: 'The card was declined',
  E003: 'The coupon has expired',
};
```
<!-- SPDX-SnippetEnd -->

The rule is this one file, `.config/crosslint/errors/plugin.kdl`, written in [KDL](https://kdl.dev), a language for configuration files:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```kdl
artifact "error" {
  primary "src/errors.ts" regex=#"^  (?<code>E\d+):"#
  name "{code}"
  piece "page" "docs/errors/{code}.md"
}

policy "has-page" {
  applies-to "error"
  rule "piece-exists" piece="page"
}
```
<!-- SPDX-SnippetEnd -->

Only E001 has its page, so the check fails, with exit status 1:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```console
$ crosslint check
src/errors.ts:3: E002: no page file at docs/errors/E002.md (errors/has-page)
src/errors.ts:4: E003: no page file at docs/errors/E003.md (errors/has-page)
crosslint: checked 3 error artifacts: 2 errors
```
<!-- SPDX-SnippetEnd -->

A rule can also look inside both files, such as for a heading that the page needs. For what a pattern can't express, a rule runs your code, in any language.

## Compatibility

| System | Version | Processor |
| --- | --- | --- |
| macOS | 26 or later | Apple silicon |
| Linux | glibc 2.28 or later, as in Debian 10, Ubuntu 20.04, and AlmaLinux 8 | x86-64 |
| Windows | 11 or later | x86-64 |

CrossLint has no build for Macs with an Intel processor, for Linux on ARM, or for Alpine and other Linux systems with musl.

It lists your project's files with [Git](https://git-scm.com), so the project has to be a Git repository, and `git` has to be on the `PATH`. CrossLint runs on the Ruby it contains, and never uses your project's.

## Installation

CrossLint is the same whichever way you install it, and checks projects in any language. So pick a tool that you have already:

| With | In a project | Run it there as | For yourself |
| --- | --- | --- | --- |
| [npm](https://www.npmjs.com/package/crosslint) | `npm install --save-dev crosslint` | `npx crosslint` | `npm install --global crosslint` |
| [Bundler or RubyGems](https://rubygems.org/gems/crosslint) | `bundle add crosslint --group development` | `bundle exec crosslint` | `gem install crosslint` |
| [uv](https://pypi.org/project/crosslint/) | `uv add --dev crosslint` | `uv run crosslint` | `uv tool install crosslint` |

- **npm lacks the package for Windows.** Use another row there.
- **The package from PyPI,** which uv installs, needs Python 3.10 or later. It downloads CrossLint from GitHub, 50 to 70 MB, the first time you run it, and says so before it does. The other packages contain CrossLint.

You don't need any of these three. [mise](https://mise.jdx.dev) installs CrossLint too, [for a project](docs/how-to/add-to-a-project.md#use-mise) or [for yourself](docs/how-to/install.md), and each release has [an archive to unpack](docs/how-to/install.md#from-an-archive).

[Add CrossLint to a project](docs/how-to/add-to-a-project.md) has what a team needs, such as a `Gemfile.lock` for several systems, and how to upgrade. If a command here fails, look for its message in [Fix an installation](docs/how-to/fix-an-installation.md).

## Usage

In a project that has CrossLint, put the prefix from the table before each command, as in `npx crosslint check`.

### Write a configuration

In the project's root, run `crosslint init`. It writes `.config/crosslint/config.kdl`, which lists the plugins that CrossLint runs. A plugin is a folder of rules. The file starts with one plugin, `debt`, which keeps track of [the violations you accept](#accept-what-you-cant-fix-today).

### Add rules

List a plugin of yours by its folder, as the [example](#example) needs, or one from a Git repository by its URL and tag:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2027 setdef
-->
```kdl
plugin "debt"
plugin ".config/crosslint/errors"
plugin "https://github.com/setdef/CrossLint" ref="v0.10.1" path="plugins/markdown-links"
```
<!-- SPDX-SnippetEnd -->

Then run `crosslint check`. It prints each violation on one line, or all of them as JSON with `--json`.

### Accept what you can't fix today

Run `crosslint debt update`, and commit the file it writes, `.config/crosslint/debt.tsv`. The check then passes until someone adds a violation. It also fails once you've fixed one that you accepted, until you run `crosslint debt update` again, which takes it off the list.

### Check every change

[Run CrossLint in CI](docs/how-to/run-in-ci.md) has the job for GitHub Actions, and the steps for other CI systems.

## Plugins you can use today

| Plugin | Checks that |
| --- | --- |
| [markdown-links](plugins/markdown-links/README.md) | Each relative link in a Markdown file leads to a file and a heading that exist |
| [decision-log](plugins/decision-log/README.md) | The index of your decision records lists every record, and no Markdown file cites a record that doesn't exist |
| [agents-md](plugins/agents-md/README.md) | Each `AGENTS.md` has a `CLAUDE.md` beside it that imports it |
| [page-features](plugins/page-features/README.md) | Each page component has a Gherkin feature file |
| [angular](docs/reference/configuration.md#angular) | Each Angular component and service has a spec, and a component's stub has the component's inputs and outputs |

`angular` comes with CrossLint, runs on [Node](https://nodejs.org), and is listed as `plugin "angular"`. The others are in this repository, and the page of each has the line that lists it.

A plugin's code runs with your rights, and CrossLint doesn't sandbox it. List one only at a tag or a commit whose code you have read.

## Documentation

The [documentation site](https://setdef.github.io/CrossLint/latest/) has these pages for each minor version:

- [Getting started](docs/getting-started.md): a 15-minute tutorial, in which you write a rule for a project's translations.
- [Cookbook](docs/cookbook/README.md): whole plugins to copy, such as one that checks that [every Rails route has its action](docs/cookbook/rails-routes.md).
- [How-to guides](docs/how-to/README.md): one task each, such as [writing and testing a plugin](docs/how-to/write-and-test-a-plugin.md) or [sharing one](docs/how-to/publish-a-shared-plugin.md).
- References for [the commands](docs/reference/cli.md), [the configuration](docs/reference/configuration.md), [plugins](docs/reference/plugin.md), and [what CrossLint reads, writes, and downloads](docs/reference/deployment.md).
- [Changelog](CHANGELOG.md): what changed in each release, with each breaking change marked. [Versions](docs/reference/versions.md) says what a release may change.
- [Everything else](docs/README.md), by what you want to do.

## Questions and problems

Ask, or report a problem, in [the CrossLint category of the forum](https://forum.setdef.com/c/crosslint). For a problem, give the command you ran, everything it printed, and what `crosslint --version` prints. Report a security problem privately, as [the security policy](SECURITY.md) says.

## Contributing

[CONTRIBUTING.md](CONTRIBUTING.md) has the rules for a change, and [the contributor documentation](docs/contributors/README.md) says how to set up a clone and run the checks.

## License

CrossLint is under the [MIT License](LICENSE). The examples in its documentation, this page's included, are under [MIT No Attribution](LICENSES/MIT-0.txt), so you can copy them into your project without a notice. CrossLint also contains Ruby and other projects' software, whose [licenses and notices](docs/reference/deployment.md#licenses-notices-and-bills-of-materials) come with it.

## How this was made

I use three words for how code and prose comes to exist. Code or prose I wrote, I typed by hand, with nothing generated. Code or prose I wrought, an AI agent generated while I iterated with it, and I reviewed every change before committing it, so I take responsibility for every diff. Code or prose I requested, an agent built with little or no review from me, in the style of a "dark factory."

CrossLint's code, tests, and documentation, this README included, were requested. Agents built them from my goals and decisions, with little or no review of the diffs. In place of review, the project's rules require tests that run every line and branch of its Ruby, type checks, linters, a minimum score for code quality, and CrossLint's check of this repository, all with no errors or warnings. [declare-ai.org](https://declare-ai.org/1.0.0/total.html).
