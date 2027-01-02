# Versions

CrossLint follows [Semantic Versioning](https://semver.org/). Before 1.0.0, any release may change anything.

## What stays the same from 1.0.0 on

A minor or patch release keeps each of these working as it did:

- the [commands, their flags, and the exit statuses](cli.md)
- [`config.kdl`](configuration.md)
- [`plugin.kdl`](plugin.md)
- the [helper protocol](plugin.md#rules-a-program-runs)
- the Ruby classes that [a helper on `(crosslint)"ruby"`](plugin.md#rules-in-crosslints-ruby) uses
- the output of [`crosslint check --json`](cli.md#crosslint-check)
- the format of [the debt file](configuration.md#debt)

## What may change

A minor or patch release may change these:

- the line format of findings
- any other text that CrossLint prints for people, on standard output or standard error
- the layout of [the cache folder](deployment.md#the-cache-folder)

## CrossLint's Ruby

A `(crosslint)"ruby"` helper runs on the Ruby that its CrossLint carries, which is the third line of `crosslint --version`.

## Finding what changed

[The changelog](../../CHANGELOG.md) lists each release's changes. An entry that starts with **Breaking:** is for a change that can break something you rely on.
