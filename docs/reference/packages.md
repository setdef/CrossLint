# Package reference

CrossLint comes as an archive in each [GitHub release](https://github.com/setdef/CrossLint/releases), and as the package `crosslint` on RubyGems.org, npm, and PyPI. This page lists what differs among the four. Once CrossLint has started, they don't differ: each release has one build for each system, and every source has that build. mise installs the archive.

## Systems

| System | Processor | Needs |
| --- | --- | --- |
| macOS 26 or later | Apple silicon | |
| Linux | x86-64 | glibc 2.28 or later, as on Debian 10, Ubuntu 20.04, and AlmaLinux 8 |
| Windows 11 or later | x86-64 | |

No source has CrossLint for a Mac with an Intel processor, for Linux on ARM, or for Alpine Linux and others with musl.

To check a project, CrossLint also needs these, whichever source it is from:

- **Git on the `PATH`,** and a project in a Git working tree. CrossLint doesn't check the files inside a submodule.
- **Node 22 or later,** for [the Angular plugin](configuration.md#angular) alone.
- **Whatever program a plugin's [helper](plugin.md#helpers) runs on,** such as Python.

## What each source has

| | Archive | RubyGems.org | npm | PyPI |
| --- | --- | --- | --- | --- |
| Systems | All three | All three | macOS and [Linux, but not Windows](#npm-on-windows) | All three |
| What starts CrossLint needs, beside it | Nothing else | Ruby | Node | Python 3.10 or later |
| What you install | CrossLint | A gem for your system, which contains CrossLint | `crosslint`, and the package for your system, which contains CrossLint | A program that downloads the archive at its first run, and two Python packages it needs, `filelock` and `truststore` |
| Download | 50 to 70 MB | 50 to 70 MB | 50 to 70 MB | 15 KB, and 50 to 70 MB at the first run |
| Installed size | 150 to 200 MB | 150 to 200 MB in each Ruby or `BUNDLE_PATH` | 150 to 200 MB in each project | 150 to 200 MB for each user |
| Where it downloads from | `github.com` | The gem source in the `Gemfile` or your settings | The registry in npm's settings | The index in uv's or pip's settings, then `github.com` |
| What a lockfile pins | | The gem's version, and its SHA-256 when `Gemfile.lock` has a `CHECKSUMS` section | The version and the SHA-512 of `crosslint` and of each system's package | The version and the SHA-256 of each system's package, which contains the SHA-256 of the archive it downloads |

- CrossLint runs on the Ruby that it contains, whichever source it comes from. The Ruby, Node, or Python in the table only starts it.
- Nothing compiles when you install it. RubyGems.org also has a gem named for no system, which stops its installation with a message on a computer that no other gem is for.
- The gem has no library, so `require "crosslint"` fails, and `Bundler.require` skips it.

### npm on Windows

npm lacks `crosslint-win32-x64`, the package for Windows. `npm install crosslint` succeeds there, and the command stops with exit status 127 and says that the package isn't installed.

## CrossLint's folder

CrossLint's folder has the program, its Ruby, the built-in plugins, and the [licenses and notices](deployment.md#licenses-notices-and-bills-of-materials). Where it is depends on the source:

| From | CrossLint's folder |
| --- | --- |
| An archive | The folder that the archive unpacks to |
| RubyGems.org | `libexec` in the gem's folder, which `bundle info crosslint --path` prints in a project that pins CrossLint |
| npm | `app` in the folder of the package for your system in `node_modules`, such as `crosslint-linux-x64` |
| PyPI | The folder whose name starts with `CrossLint-`, in `apps/VERSION-DIGITS` in the [cache folder](deployment.md#the-cache-folder) |

## Exit statuses before CrossLint starts

[The command reference](cli.md#exit-status) lists CrossLint's exit statuses, and every source passes them on. These come from what starts CrossLint, with a message on standard error that begins with `crosslint:`. [Fix an installation](../how-to/fix-an-installation.md) says what to do about each.

| Code | From | Meaning |
| --- | --- | --- |
| `2` | PyPI | The package couldn't download CrossLint or start it. |
| `70` | Any | CrossLint's Ruby can't load, such as on Linux with a glibc that is too old. |
| `126` | RubyGems.org, npm | CrossLint is there, and can't start. |
| `127` | RubyGems.org, npm | CrossLint isn't there, or on npm, there is no build for the system. A shell also gives 127 for a command it can't find. |

## What a helper's environment has

[A helper that a program runs](plugin.md#rules-a-program-runs) gets the environment CrossLint was started with, and finds its program on that `PATH`. How you run CrossLint changes that environment:

| Run as | A helper gets |
| --- | --- |
| `bundle exec crosslint` | The environment from before `bundle exec`, without `RUBYOPT` and `BUNDLE_GEMFILE`. A helper on `ruby` runs outside the bundle; one on `bundle exec ruby` runs in it. |
| `npx crosslint`, or from a script in `package.json` | `node_modules/.bin` of the project first on the `PATH`, and npm's `npm_*` variables. |
| `uv run crosslint` | The programs of `.venv` first on the `PATH`, so `python` is the project's, and `VIRTUAL_ENV`. |
| The package from PyPI, in any way | `LC_CTYPE` set to a UTF-8 locale by Python, when the locale is `C` and `LC_ALL` isn't set. |
