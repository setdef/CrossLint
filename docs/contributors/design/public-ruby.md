# Public Ruby

Which of CrossLint's Ruby classes other code can use, how the rest stay private, and how to make a class public. CrossLint is a command, and nobody installs it to `require` it. Its Ruby meets other code in one place: [a helper on `command=(crosslint)"ruby"`](plugins.md#helpers-on-crosslints-ruby), which runs in CrossLint's process.

## What is public

A helper can use what [the plugin reference](../../reference/plugin.md#rules-in-crosslints-ruby) gives it, and the class of every object it gets that way:

- `CrossLint::Rule` and `CrossLint::Artifacts`, which a helper's classes inherit from.
- `CrossLint::Rule::Artifact`, `CrossLint::Rule::Piece`, and `CrossLint::Setting`, which a helper reads.
- `CrossLint::Rule::Violation`, `CrossLint::ArtifactDeclaration`, and `CrossLint::Mistake`, which a helper makes with a method it inherits, and gives back to CrossLint.

The error that `artifact` or a helper's `call` raises is the exception: its class stays private, and the reference gives a helper only that it is a `StandardError` whose message says what was wrong.

From 1.0.0 on, [CrossLint keeps what it documents working](../../../README.md#versions), so each public method is one that every later 1.x release has to have. Every other class is private: a helper that names one gets a `NameError`, and the code can change without a changelog entry.

Some methods of a public class serve CrossLint alone, such as `Setting#place`. Ruby lets a helper call them, but the documentation site doesn't show them, and no release has to keep them.

## Making a class public

1. Give the class or the method to plugin authors in the plugin reference. That is a change to the product, so [the maintainer decides it](../../../CONTRIBUTING.md#what-the-maintainer-decides).
2. Put the class directly in `CrossLint` or inside a public class, never in `Core`, and add its name to the list in `lib/cross_lint/namespace.rb` when it is directly in `CrossLint`.
3. Declare it in `sig/cross_lint/`, at the path its file has in `lib/`, with only the methods a helper calls. Write their doc comments for a plugin's author, and name no private class there. Declare a class that is inside a public class in the public class's signature file, such as `sig/cross_lint/rule.rbs` for one inside `Rule`, since the site's settings leave out the folders under `sig/cross_lint/`.
4. Declare the rest of the class at the same path in `sig/_internal/`, where RBS adds the two declarations together.

To make one more method of a public class public, move its declaration from `sig/_internal/` to `sig/`.

The gate fails when the three disagree. `PublicNamesTest` compares the constants Ruby lets other code reach with the signatures outside `sig/_internal/`. `rake site` fails when a version on the site has a class page that those signatures don't declare, or trunk lacks one they do. `rake rbs:validate` checks that those signatures are valid without the private ones.

## How the rest stay private

- **A class is private from the moment Ruby defines it.** `lib/cross_lint/namespace.rb` defines a `const_added` hook that makes each constant of `CrossLint` private, except the ones it lists, so a class someone adds later needs nothing to be private. Ruby calls the hook only for constants defined after it, so `lib/cross_lint.rb` and `lib/cross_lint/core.rb`, which a program can load first, require that file before any other. Alibi and Poka-Yoke Mutation do the same.
- **Only the constants directly in `CrossLint` are private.** Ruby refuses a qualified name such as `CrossLint::Core` from anywhere, and never refuses a bare name that it finds in the modules around the code. So CrossLint's code goes from `Core` on with qualified names, such as `Core::Place`, while other code can't take the first step. Making the constants inside `Core` private too would break every reference from one part to another. Inside a public class, `private_constant` makes a constant private, as `Rule` does with `REFUSED`.
- **Code outside the module can't use a private class.** The tests are inside `module CrossLint` for that reason, and so is the code of `exe/crosslint`. The Rakefile and the tools in `tasks/` use `CrossLint.const_get`, which ignores privacy.
- **RBS has no private class,** so the folder says it. Steep, RBS's runtime checker, and the checks of the doc comments read all of `sig/`, `sig/_internal/` included, so a private class has its signature and its contract like any other.
- **An example in a doc comment runs where its reader is.** `rake doctest` runs the examples in `sig/_internal/` inside the module, so they write `Core::Place`, and every other example outside it, as a helper's file runs.
- **The documentation site leaves out `lib/` and `sig/_internal/`.** RDoc gives a page to every class it reads in a `.rb` file, `private_constant` or not. A release from before `sig/_internal/` has every signature in `sig/`, so the site has no class pages for it, and its plugin reference describes the classes.

These lost:

- **A `private_constant` in each file:** a file without one would leave its class public, and nothing in the file would show it.
- **A public class that wraps each private one:** it would keep methods such as `Setting#place` out of a helper's reach, with five classes whose code only converts.
- **A page for the old releases' `Rule` and `Artifacts`:** the site's settings would have to list some forty files of the old `sig/`, for versions before 1.0.0.

## What it doesn't do

It doesn't stop a plugin's author who means to reach in: `CrossLint.const_get(:Core)` works, and so does reopening the module. [A plugin is trusted code](plugins.md#known-limits). Private means that any release can change it.
