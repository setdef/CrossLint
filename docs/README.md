# CrossLint's documentation

Where to start depends on what you're doing:

- **New to CrossLint?** Work through [Getting started](getting-started.md). In about 15 minutes, it adds CrossLint to a project, writes one rule, and keeps the check passing with debt.
- **Adding CrossLint to a project?** [Add CrossLint to a project](how-to/add-to-a-project.md) puts it in the lockfile that the project has already, from RubyGems.org, npm, PyPI, or mise. [Install CrossLint for yourself](how-to/install.md) puts the command on your computer, from a package manager or from an archive. Each also says how to upgrade it and remove it.
- **Stuck on an installation?** [Fix an installation](how-to/fix-an-installation.md) lists the messages you can get, and what to do about each.
- **Adding a check to a project?** The [cookbook](cookbook/README.md) has one recipe per check, each with a plugin to copy and what it reports, such as [every Rails route has its action](cookbook/rails-routes.md) and [Vue components scope their styles](cookbook/scoped-vue-styles.md).
- **Doing a task?** The [how-to guides](how-to/README.md) each take one task from start to finish, such as [running CrossLint in CI](how-to/run-in-ci.md), [writing and testing a plugin](how-to/write-and-test-a-plugin.md), and [publishing a shared plugin](how-to/publish-a-shared-plugin.md).
- **Moving from ng-nudge?** [Move an Angular project from ng-nudge](how-to/move-from-ng-nudge.md) keeps the project's settings and its debt.
- **Wondering how it fits together?** [About CrossLint's packages](explanation/packages.md) discusses why a Ruby program is on npm and PyPI, which source to choose, and what makes a check give the same result on every computer.
- **Looking something up?** The references list everything:
  - [Command reference](reference/cli.md): every command, flag, and exit status, generated from [`crosslint.usage.kdl`](../crosslint.usage.kdl).
  - [Configuration reference](reference/configuration.md): everything `.config/crosslint/config.kdl` can hold, including the built-in plugins' settings.
  - [Plugin reference](reference/plugin.md): everything a `plugin.kdl` can declare, including helpers, which run a plugin's code in any language.
  - [Package reference](reference/packages.md): the systems CrossLint runs on, and what differs among the archive, the gem, and the packages on npm and PyPI.
  - [Versions](reference/versions.md): what a release keeps working, and what it may change.
  - [Deployment reference](reference/deployment.md): the files CrossLint reads and writes, the network it reaches, the programs it runs, and where its licenses are.
  - [Glossary](glossary.md): the words CrossLint's checking is made of, and the words it avoids.
  - [Glossary for plugin authors](reference/plugin-glossary.md): the words for writing a plugin.
  - The [debt plugin's](../plugins/debt/glossary.md) and the [Angular plugin's](../plugins/angular/glossary.md) glossaries: the words only those plugins use.
- **Working on CrossLint itself?** The pages for the people who change CrossLint are in [`contributors/`](contributors/README.md), and every other page in `docs/` is for its users. Start with [Contributor documentation](contributors/README.md), which sets up a clone and links the [design pages](contributors/design/README.md), the [decision log](contributors/decisions/README.md), and [CONTRIBUTING.md](../CONTRIBUTING.md), which has the rules for every change.

To report a mistake in any page, [post on the forum](https://forum.setdef.com/c/crosslint) naming the page.
