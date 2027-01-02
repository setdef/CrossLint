# About CrossLint's packages

CrossLint is a Ruby program. You can install it from npm without having Ruby, and from RubyGems.org without its ever using the Ruby you have. This page is about why that is, what it means for a team, and how to choose among the sources. To install CrossLint, read [Add CrossLint to a project](../how-to/add-to-a-project.md) or [Install CrossLint for yourself](../how-to/install.md). For the differences as a table, read [the package reference](../reference/packages.md).

## One program, four ways to get it

CrossLint checks projects in any language, so it can't count on finding Ruby. Each build therefore contains all that it runs on: a Ruby, the libraries, and the built-in plugins. That is why it takes 150 to 200 MB.

The packages exist so that you don't need another tool to get it. A project's developers already have a package manager, and with it a lockfile, an install command that everyone runs, and a CI job that runs it too. A tool that isn't in that lockfile needs a second way to be installed, and sooner or later somebody has an old one. So the gem, the npm package, and the package on PyPI bring the program to where a project's other tools are. They don't make it a Ruby, a JavaScript, or a Python tool: each has a few lines in its language that find the program and start it.

Two things follow that surprise people who know one of these ecosystems well:

- **The gem isn't a library.** Your code can't `require` it, it doesn't bring other gems into your bundle, and its Ruby isn't yours. Upgrading your Ruby doesn't change how CrossLint behaves.
- **The package manager's language isn't the language of what you check.** A Python project with a `package.json` for its front end can take CrossLint from either, and every check gives the same result.

## Why PyPI's package downloads

The gem and npm's packages contain the program. PyPI limits the size of [all of a project's files together](https://docs.pypi.org/project-management/storage-limits/) to 10 GB, and the builds of one release take up about 180 MB, so some 50 releases would reach the limit. The package there is 15 KB instead, and brings the program from CrossLint's GitHub release.

A package can also download while it is installed. But pip and uv hide what it prints then, and nobody would read that 60 MB were on the way, or from where. So this one waits for the first run, says what it is about to do, and keeps the result for every project you have.

The cost is a second server. A company's mirror of PyPI isn't enough, since the first run has to reach GitHub. Installing in a container image isn't enough either, until something has run `crosslint` once. Where that matters, the gem or the npm package is the better choice.

What the download doesn't cost is certainty. The package contains the SHA-256 of one archive, and its program deletes any other file it gets, and never runs it. A lockfile that pins the package's bytes pins the program's too.

## What makes a check give the same result everywhere

A lockfile answers one question: which CrossLint runs. A check's result rests on three more things, each written down in another place:

| What can differ | Where the project pins it |
| --- | --- |
| CrossLint | The project's lockfile, whichever package manager wrote it |
| A shared plugin | `ref=` in `.config/crosslint/config.kdl`: [a tag or a commit, never a branch](../reference/configuration.md#plugin) |
| A local plugin | The repository, since its files are in it |
| The Node, Python, or Ruby that [a helper](../reference/plugin.md#helpers) runs on | Wherever the project pins that runtime |

The last row is easy to miss. Most plugins are data, or run on the Ruby inside CrossLint, and are as fixed as CrossLint is. The Angular plugin, and any plugin with a helper on `node` or `python3`, uses the one on the `PATH`, and no source of CrossLint brings that.

Without a lockfile, a configuration can still ask for a minimum: [`crosslint min="1.2"`](../reference/configuration.md#crosslint) makes an older CrossLint stop and say so. That is a floor and not a pin. It suits a project whose people each install CrossLint for themselves, and it can't promise that any two of them run the same one.

## Choosing a source

Start from the people, and not from the language. Take the source whose install command everybody on the project runs anyway, because then nobody has to remember anything. Few projects need to think further, and these are the ones that do:

- **Some of the team use Windows.** That rules out npm, which lacks CrossLint's package for Windows. A JavaScript project then needs a source that its developers don't otherwise use, and mise asks the least of them, since it needs neither Ruby nor Python.
- **The network is closed.** The gem and the npm package come whole from a mirror. PyPI's needs GitHub as well.
- **The project has none of the three package managers.** Don't add one for CrossLint's sake. From mise or from the archive, CrossLint starts without Ruby, Node, or Python.
- **You want to try it, or check projects that aren't yours.** Install it for yourself. In a project that pins CrossLint, run the pinned one through the project's package manager, since its version is the one that CI runs.

The archive is what every other source is made from. In CI, it takes more lines than a package does, and in return the workflow itself says which file may run.
