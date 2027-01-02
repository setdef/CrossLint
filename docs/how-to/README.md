# How-to guides

Each guide takes one task with CrossLint from start to finish. The first four are about getting CrossLint, and the others are for a project that already has it, and a configuration. Each links to [the references](../README.md) for everything a line it shows can hold.

- [Add CrossLint to a project](add-to-a-project.md): CrossLint in the project's lockfile, from RubyGems.org, npm, PyPI, or mise, for every system that the team uses, and how to upgrade it or take it out.
- [Install CrossLint for yourself](install.md): the command on your computer, from a package manager or an archive, and how to upgrade it or remove it.
- [Fix an installation](fix-an-installation.md): what to do about each message when `crosslint` doesn't install, doesn't start, or is another version than you expect.
- [Move an Angular project from ng-nudge](move-from-ng-nudge.md): ng-nudge's settings and debt entries in CrossLint, and ng-nudge out of the project.
- [Run CrossLint in CI](run-in-ci.md): a step that runs the CrossLint the project pins, or a GitHub Actions workflow that installs one release's archive, and fails a change with a new violation, and the same steps on other CI systems.
- [Write and test a plugin for a project](write-and-test-a-plugin.md): a local plugin with a rule that a helper runs on Node, checked with `--debug`, with requests sent to the helper by hand, and with a test that runs `crosslint check --json` on a fixture project.
- [Publish a shared plugin](publish-a-shared-plugin.md): a plugin moved to a Git repository that other projects list it from, released with version tags, and a project moved to each new version with `crosslint update`.
