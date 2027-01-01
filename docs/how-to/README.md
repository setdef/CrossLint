# How-to guides

Each guide takes one task with CrossLint from start to finish, in a project that already has CrossLint and a configuration, as you set them up in [Getting started](../getting-started.md). Each links to [the references](../README.md) for everything a line it shows can hold.

- [Run CrossLint in CI](run-in-ci.md): a GitHub Actions job that installs one release of CrossLint, or a step that runs the one the project pins, and fails a push or a pull request with a new violation, and the same steps on other CI systems.
- [Write and test a plugin for a project](write-and-test-a-plugin.md): a local plugin with a rule that a helper runs on Node, checked with `--debug`, with requests sent to the helper by hand, and with a test that runs `crosslint check --json` on a fixture project.
- [Publish a shared plugin](publish-a-shared-plugin.md): a plugin moved to a Git repository that other projects list it from, released with version tags, and a project moved to each new version with `crosslint update`.
