# Write and test a plugin for a project

In this guide, you write a local plugin for a JavaScript project, with a rule that a helper runs on Node, and check at each step what CrossLint finds with it: with `crosslint check --debug` on the project, with requests sent to the helper by hand, and with a test that runs `crosslint check --json` on a fixture project kept beside the plugin. The plugin is the `modules` plugin, which [the plugin reference](../reference/plugin.md) takes its examples from, and the reference has everything each line of it can hold.

It needs CrossLint and a configuration, as [Add CrossLint to a project](add-to-a-project.md) shows, and Node on the `PATH`, since the helper runs on it. Where the project's `package.json` has CrossLint, type `npx crosslint` for each `crosslint` in the commands. A helper in another language speaks the same line protocol, so every step but the test's code works the same.

## The project

The project keeps its modules under `src/`, each with a declaration file beside it and a test under `test/`:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```text
src/cart/total.js
src/cart/total.d.ts
src/format.js
src/format.d.ts
src/money.js
test/cart/total.test.js
test/format.test.js
```
<!-- SPDX-SnippetEnd -->

`src/money.js` has no declaration file and no test. `test/format.test.js` tests `money.js` by mistake, a mistake that the plugin's helper will find:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```js
// test/format.test.js
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { cents } from '../src/money.js';

test('formats a price', () => {
  assert.equal(cents(1.5), 150);
});
```
<!-- SPDX-SnippetEnd -->

## Declare the artifacts, and see what CrossLint finds

Create the plugin's manifest, `.config/crosslint/modules/plugin.kdl`, with the role `module` and two policies on it:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```kdl
// .config/crosslint/modules/plugin.kdl
artifact "module" {
  primary "src/{path}.js"
  piece "declaration" "src/{path}.d.ts"
  piece "test" "test/{path}.test.js"
}

policy "has-declaration" {
  applies-to "module"
  rule "piece-exists" piece="declaration"
}

policy "has-test" {
  applies-to "module"
  rule "piece-exists" piece="test" severity="warning"
}
```
<!-- SPDX-SnippetEnd -->

List it in `.config/crosslint/config.kdl`, below the plugins already there:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```kdl
// .config/crosslint/config.kdl
plugin "debt"
plugin ".config/crosslint/modules"
```
<!-- SPDX-SnippetEnd -->

Then check the project. In this guide's examples, `$` is the shell's prompt, followed by the command to type; the lines after it are what the command prints.

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ crosslint check
src/money.js: no declaration file at src/money.d.ts (modules/has-declaration)
src/money.js: warning: no test file at test/money.test.js (modules/has-test)
crosslint: checked 3 module artifacts: 1 error, 1 warning
```
<!-- SPDX-SnippetEnd -->

A check that reports what you expect can still have found the wrong artifacts, so look at what CrossLint found before you rely on it. With `--debug`, CrossLint prints what it does at each step on standard error, each line starting with `crosslint: debug:` and a word for what the line is about. The `role` line gives the number of artifacts CrossLint found with the primary pattern, and each `artifact` line gives an artifact's pieces and whether each exists:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ crosslint check --debug 2>&1 | grep -E 'debug: (role|artifact)'
crosslint: debug: role modules/module: 3 artifacts, from primary "src/{path}.js"
crosslint: debug: artifact modules/module src/cart/total.js: piece "declaration" at src/cart/total.d.ts exists; piece "test" at test/cart/total.test.js exists
crosslint: debug: artifact modules/module src/format.js: piece "declaration" at src/format.d.ts exists; piece "test" at test/format.test.js exists
crosslint: debug: artifact modules/module src/money.js: piece "declaration" at src/money.d.ts is missing; piece "test" at test/money.test.js is missing
```
<!-- SPDX-SnippetEnd -->

Each module is there once, and each piece's path is the one you meant. [The command reference](../reference/cli.md#global-flags) lists every kind of debug line, under `--debug`.

> [!WARNING]
> **A pattern with a typo passes the check.** With `primary "scr/{path}.js"`, CrossLint finds no module, so no policy reports anything, and `crosslint check` exits with 0. It warns on standard error, though: `crosslint: .config/crosslint/modules/plugin.kdl: artifact "module": warning: no file matches "scr/{path}.js", the primary pattern of role "module"`, and its summary says `checked 0 module artifacts`. Read the summary's count of artifacts whenever you change a pattern.

## Write a rule a helper runs

The built-in rules check only whether a piece exists. A rule that reads a piece is code, in a helper. This one, `test-imports-module`, reports a module whose test doesn't import it. It reads each import of a relative path in the test file, resolves the path from the test's folder, and answers with a violation when none is the module's path:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```js
// .config/crosslint/modules/rules/imports.mjs
import { readFileSync } from 'node:fs';
import { posix } from 'node:path';
import { createInterface } from 'node:readline';

const RELATIVE_IMPORT = /^\s*import\s[^'"]*['"](\.\.?\/[^'"]+)['"]/gm;

const rules = {
  'test-imports-module'(artifact) {
    const test = artifact.pieces.test.path;
    const imported = [...readFileSync(test, 'utf8').matchAll(RELATIVE_IMPORT)]
      .map((match) => posix.join(posix.dirname(test), match[1]));
    if (imported.includes(artifact.path)) return [];
    return [{ message: `${test} doesn't import ${artifact.path}` }];
  },
};

for await (const line of createInterface({ input: process.stdin })) {
  const { rule, artifact } = JSON.parse(line);
  let answer;
  try {
    answer = { violations: rules[rule](artifact) };
  } catch (error) {
    answer = { error: error.message };
  }
  process.stdout.write(`${JSON.stringify(answer)}\n`);
}
```
<!-- SPDX-SnippetEnd -->

The loop at the end is the line protocol: CrossLint writes a request to the helper's standard input as one line of JSON, for each artifact a policy runs the rule on, and the helper writes its answer as one line of JSON. [Rules a program runs](../reference/plugin.md#rules-a-program-runs) gives every field of both. CrossLint runs the helper in the project's root, so the helper reads the test at the path the request gives.

Add the helper, its rule, and a policy that runs the rule to `plugin.kdl`:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```kdl
// .config/crosslint/modules/plugin.kdl, after the policies
helper "imports" command="node" file="rules/imports.mjs"
rule "test-imports-module" helper="imports"

policy "tests-its-module" {
  applies-to "module"
  when piece-exists "test"
  rule "test-imports-module"
}
```
<!-- SPDX-SnippetEnd -->

`when piece-exists "test"` runs the rule only on a module whose test exists, since the helper reads that file. Check the project again:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ crosslint check
src/format.js: test/format.test.js doesn't import src/format.js (modules/tests-its-module)
src/money.js: no declaration file at src/money.d.ts (modules/has-declaration)
src/money.js: warning: no test file at test/money.test.js (modules/has-test)
crosslint: checked 3 module artifacts: 2 errors, 1 warning
```
<!-- SPDX-SnippetEnd -->

> [!WARNING]
> **Without the `when`, CrossLint stops the plugin at the first module with no test.** CrossLint sends the helper `src/money.js` too, the helper fails to read `test/money.test.js` and answers with an error, and CrossLint stops the plugin at that fault, reports none of its violations, and exits with 2:
>
> <!--
> SPDX-SnippetBegin
> SPDX-License-Identifier: MIT-0
> SPDX-SnippetCopyrightText: 2026 setdef
> -->
> ```console
> $ crosslint check
> crosslint: fault in plugin modules: rule test-imports-module on src/money.js failed in helper "imports": ENOENT: no such file or directory, open 'test/money.test.js'
> crosslint: run it again with --debug to see where each fault was raised
> crosslint: checked 3 module artifacts: 1 fault
> ```
> <!-- SPDX-SnippetEnd -->

## Send the helper a request by hand

A helper is a program that reads lines and writes lines, so you can run it without CrossLint, with a request you write or copy. Under `--debug`, CrossLint prints each request a helper gets and each answer, whole, on `helper` lines:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ crosslint check --debug 2>&1 | grep 'debug: helper'
crosslint: debug: helper modules/imports gets {"rule":"test-imports-module","artifact":{"path":"src/cart/total.js","name":"src/cart/total.js","role":"module","line":null,"match":{"path":"cart/total"},"key":null,"pieces":{"declaration":{"path":"src/cart/total.d.ts","exists":true},"test":{"path":"test/cart/total.test.js","exists":true}}}}
crosslint: debug: helper modules/imports answers {"violations":[]}
crosslint: debug: helper modules/imports gets {"rule":"test-imports-module","artifact":{"path":"src/format.js","name":"src/format.js","role":"module","line":null,"match":{"path":"format"},"key":null,"pieces":{"declaration":{"path":"src/format.d.ts","exists":true},"test":{"path":"test/format.test.js","exists":true}}}}
crosslint: debug: helper modules/imports answers {"violations":[{"message":"test/format.test.js doesn't import src/format.js"}]}
```
<!-- SPDX-SnippetEnd -->

Copy the JSON after `gets`, and send it to the helper from the project's root, where CrossLint runs it:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ echo '{"rule":"test-imports-module","artifact":{"path":"src/format.js","name":"src/format.js","role":"module","line":null,"match":{"path":"format"},"key":null,"pieces":{"declaration":{"path":"src/format.d.ts","exists":true},"test":{"path":"test/format.test.js","exists":true}}}}' | node .config/crosslint/modules/rules/imports.mjs
{"violations":[{"message":"test/format.test.js doesn't import src/format.js"}]}
```
<!-- SPDX-SnippetEnd -->

The helper answers as it answered CrossLint. Now change the request to try a case the project doesn't have, such as a module whose test imports another module. The helper reads only the fields it uses, so a request can leave out the rest:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ echo '{"rule":"test-imports-module","artifact":{"path":"src/format.js","pieces":{"test":{"path":"test/cart/total.test.js","exists":true}}}}' | node .config/crosslint/modules/rules/imports.mjs
{"violations":[{"message":"test/cart/total.test.js doesn't import src/format.js"}]}
```
<!-- SPDX-SnippetEnd -->

To debug the helper, run it the same way under the language's debugger, or print to standard error, which CrossLint shows under `--debug` as `wrote to standard error` lines. A helper on [CrossLint's Ruby](../reference/plugin.md#rules-in-crosslints-ruby) speaks no line protocol, since CrossLint calls it inside CrossLint's process, so test it through `crosslint check`; under `--debug`, CrossLint shows where each fault in it was raised.

## Keep a fixture project

The project's files change, so a check of the project shows what CrossLint finds there today, not whether every case gives the violation it should. A fixture project is a project of a few files, kept beside the plugin, with one module for each case. Make its folder `.config/crosslint/modules/test/fixture`, with a configuration that lists the plugin by its path from the fixture's root:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```kdl
// .config/crosslint/modules/test/fixture/.config/crosslint/config.kdl
plugin "../.."
```
<!-- SPDX-SnippetEnd -->

Give it one module that passes every policy, and one for each violation, named for its case. Its modules can be empty files, since the helper reads only the tests, and each test is one import line: `test/complete.test.js` and `test/misimported.test.js` hold `import '../src/complete.js';`, and `test/undeclared.test.js` holds `import '../src/undeclared.js';`:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ find .config/crosslint/modules/test/fixture -type f | sort
.config/crosslint/modules/test/fixture/.config/crosslint/config.kdl
.config/crosslint/modules/test/fixture/src/complete.d.ts
.config/crosslint/modules/test/fixture/src/complete.js
.config/crosslint/modules/test/fixture/src/misimported.d.ts
.config/crosslint/modules/test/fixture/src/misimported.js
.config/crosslint/modules/test/fixture/src/undeclared.js
.config/crosslint/modules/test/fixture/src/untested.d.ts
.config/crosslint/modules/test/fixture/src/untested.js
.config/crosslint/modules/test/fixture/test/complete.test.js
.config/crosslint/modules/test/fixture/test/misimported.test.js
.config/crosslint/modules/test/fixture/test/undeclared.test.js
```
<!-- SPDX-SnippetEnd -->

CrossLint finds the fixture's configuration from its folder, as from any folder of a project, and lists the fixture's files with Git, from the project's repository, so the fixture is no Git repository apart from the project's. Check it there:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ cd .config/crosslint/modules/test/fixture
$ crosslint check
src/misimported.js: test/misimported.test.js doesn't import src/misimported.js (modules/tests-its-module)
src/undeclared.js: no declaration file at src/undeclared.d.ts (modules/has-declaration)
src/untested.js: warning: no test file at test/untested.test.js (modules/has-test)
crosslint: checked 4 module artifacts: 2 errors, 1 warning
```
<!-- SPDX-SnippetEnd -->

Each case gives its one violation, and `complete.js` gives none. A check of the project doesn't reach the fixture's modules, since `src/{path}.js` starts at the project's root, where the fixture's `src/` isn't.

## Test the plugin with the project's tests

A test turns the fixture into a check that runs with the project's other tests. This one, in Node's test runner, runs `crosslint check --json` in the fixture and compares the findings with the ones the fixture should give, and sends the helper one request:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```js
// .config/crosslint/modules/test/plugin.test.js
import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const fixture = fileURLToPath(new URL('fixture/', import.meta.url));
const helper = fileURLToPath(new URL('../rules/imports.mjs', import.meta.url));

test('reports each case of the fixture, and nothing for the complete module', () => {
  // The shell finds crosslint.cmd or crosslint.bat on Windows, where Node alone looks for an .exe.
  const run = spawnSync('crosslint check --json', { cwd: fixture, encoding: 'utf8', shell: true });
  assert.notEqual(run.status, 2, run.stderr);
  const findings = JSON.parse(run.stdout).findings
    .map((finding) => `${finding.path}: ${finding.severity}: ${finding.message} (${finding.plugin}/${finding.policy})`);
  assert.deepEqual(findings, [
    "src/misimported.js: error: test/misimported.test.js doesn't import src/misimported.js (modules/tests-its-module)",
    'src/undeclared.js: error: no declaration file at src/undeclared.d.ts (modules/has-declaration)',
    'src/untested.js: warning: no test file at test/untested.test.js (modules/has-test)',
  ]);
  assert.equal(run.status, 1);
});

test('the helper answers a request with one line', () => {
  const request = {
    rule: 'test-imports-module',
    artifact: { path: 'src/misimported.js', pieces: { test: { path: 'test/misimported.test.js', exists: true } } },
  };
  const run = spawnSync(process.execPath, [helper], { cwd: fixture, input: `${JSON.stringify(request)}\n`, encoding: 'utf8' });
  assert.equal(run.stdout, `${JSON.stringify({ violations: [{ message: "test/misimported.test.js doesn't import src/misimported.js" }] })}\n`);
});
```
<!-- SPDX-SnippetEnd -->

- The test reads `--json`, not the lines `crosslint check` prints, since [a minor release of CrossLint may change the lines](../reference/versions.md#what-may-change) and keeps the JSON's keys. [The command reference](../reference/cli.md#crosslint-check) gives every key. CrossLint sorts the findings the same way on every computer, so the list compares as it is.
- An exit status of 2 means CrossLint couldn't run, such as for a mistake in the manifest, so the test fails with what CrossLint printed on standard error, rather than with the JSON it didn't print.
- The test runs the `crosslint` it finds on the `PATH`. When only the project's `package.json` has CrossLint, npm puts it on the `PATH` for the scripts in that file, so run the test from the `test` script, with `npm test`.
- The second test runs the helper as CrossLint does, in the fixture's root, and checks its answer line, newline included.

Back in the project's root, run the test by its path:

<!--
SPDX-SnippetBegin
SPDX-License-Identifier: MIT-0
SPDX-SnippetCopyrightText: 2026 setdef
-->
```console
$ node --test .config/crosslint/modules/test/plugin.test.js
✔ reports each case of the fixture, and nothing for the complete module (554.312158ms)
✔ the helper answers a request with one line (75.514789ms)
ℹ tests 2
ℹ suites 0
ℹ pass 2
ℹ fail 0
ℹ cancelled 0
ℹ skipped 0
ℹ todo 0
ℹ duration_ms 800.924351
```
<!-- SPDX-SnippetEnd -->

> [!WARNING]
> **Name the test file, not its folder.** `node --test .config/crosslint/modules/test/` fails with `Cannot find module`, since Node reads each path as a file or a glob and never searches a folder. A glob such as `'.config/crosslint/modules/test/**/*.test.js'` runs the fixture's tests too: files the helper reads, not tests. And `node --test` with no path runs no test under `.config/`. Add the command, with the test file's path, to the project's `test` script.

Break the helper, such as by making it answer no violations, and both tests fail, which shows they test it.

## What CrossLint doesn't do

CrossLint has no command that tests a plugin, and no format for the findings a fixture should give. A plugin's tests are the project's, in its test framework, as this guide's are, and reach CrossLint only through `crosslint check --json` and its exit status. To share the plugin with other projects, with its fixture and its test, read [Publish a shared plugin](publish-a-shared-plugin.md).
