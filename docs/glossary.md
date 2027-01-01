# Glossary

The words CrossLint's checking is made of, with the meaning each has here. A word only one plugin uses, such as the debt plugin's entries or the Angular plugin's stubs, is defined in that plugin's glossary, and the words for writing a plugin are in [the glossary for plugin authors](reference/plugin-glossary.md).

| Word | Meaning | Avoid |
| --- | --- | --- |
| **artifact** | A logical unit of a project, such as an Angular component, an entity in a C# domain model, a Rails route, or the project's list of debt. An artifact has a name, such as `lib/invoices/total.rb` or `GET /cart`, and CrossLint calls it by that name in every message and debt entry. It has pieces, and it is not a file. | file, set of files |
| **piece** | One of an artifact's files, or a part of a file, any of which may be missing: an Angular component's `.component.ts`, `.component.html`, and `.spec.ts`, or a Vue component's `<template>`, `<script>`, and `<style>`. One piece is primary: the one where the artifact is declared, such as a route's line in `config/routes.rb`, by which CrossLint usually finds it. | part, companion |
| **role** | What kind of artifact one is, such as a component, a service, or a route. | |
| **policy** | When rules apply: to which artifacts of a role, such as every component whose stub exists. | |
| **rule** | One check of one artifact, such as "the stub exists" or "the stub has every input the component has". | |
| **violation** | What a rule reports when an artifact fails it, with its severity: CrossLint fails the check for an error, and for a warning only under `--warnings=error`. | offense, problem |
| **plugin** | Roles, policies, and rules that belong together, in a folder with a `plugin.kdl` that declares them. To use a plugin, list it in the project's configuration. | extension, preset |
| **place** | Where a mistake is, or what was read from a file. In a configuration or a manifest, it is the file, then the node with each node it is inside, outermost first, each by its name and its first argument, and a `plugin` by its `path` too, such as `plugin.kdl: policy "has-test": rule "piece-exists"`, or the file alone for the whole file. In any other file, it is the file and the line, such as `.config/crosslint/debt.tsv:3`. In a shared plugin's `plugin.kdl`, the plugin's URL and ref come first, as `URL at REF: FILE`, where `FILE` is the file's path in the plugin's repository. A message about a mistake starts with its place. | |
| **debug output** | What CrossLint writes to standard error under `--debug`, or when `DEBUG` is set, to show what it does at each step, such as each file Git lists, each artifact a role found with its pieces, where a fault was raised, or what a helper wrote to its standard error. Each line of a step begins with `crosslint: debug:`. It is never part of the findings or of `--json`. | log, trace (a fault's trace is the place it was raised) |
