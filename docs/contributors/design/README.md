# Design

How each part of CrossLint works, and why: its concepts, how its pieces fit, why it is shaped this way, its traps, and what it deliberately doesn't do, for the people who change it. What CrossLint does for its users is in [the README](../../../README.md) and the [references](../../reference/); what the code does is in its tests; the decisions these pages rest on are in [the decision log](../decisions/).

- [Architecture](architecture.md): the core, its ports and adapters, the command line, the composition root, and what each may depend on.
- [Checking](checking.md): finding the project and its files, running plugins, output and exit status, and reading KDL, with the schemas of `config.kdl` and `plugin.kdl`.
- [Plugins](plugins.md): the engine and its plugins, plugin commands, helpers that a program runs, how the Angular plugin's JavaScript is typed and checked, helpers on CrossLint's Ruby, and shared plugins.
- [Public Ruby](public-ruby.md): the classes a helper on CrossLint's Ruby can use, how every other class stays private, and how to make one public.
- [Debt](debt.md): the debt file's format, matching violations to entries, and updating.
- [The package for PyPI](pypi.md): how a wheel without the app brings it from the GitHub release, and why.
- [Replacing ng-nudge](ng-nudge.md): what must carry over from ng-nudge, and its defects CrossLint doesn't copy.

To report a mistake in any of these pages, [post on the forum](https://forum.setdef.com/c/crosslint).
