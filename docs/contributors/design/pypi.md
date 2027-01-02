# The package for PyPI

The wheels of `crosslint` on PyPI hold no app. Each has a launcher in Python, `pypi/crosslint/__init__.py`, which downloads the app from the GitHub release of its version the first time a person runs `crosslint`, and starts it. PyPI limits the size of all of a project's files together, and the apps of some 50 releases would reach that limit ([#172](https://github.com/setdef/CrossLint/issues/172)).

## How it fits together

- **A wheel for each platform.** Its platform tag has pip and uv refuse a system that CrossLint has no build for, or one that is too old, so the launcher has no such check.
- **One archive for each wheel.** `tasks/pypi_wheels.rb` writes a wheel from a release archive that has passed its smoke test, with the archive's URL and SHA-256 in `release.json`. When somebody runs every job of a release's run again, CI writes the wheels from the archives on GitHub instead, since the archives that it builds then can have other SHA-256s. Each file in a wheel has a fixed date, so two builds on the same system write the same wheel from the same archive, and Cutter skips a wheel that PyPI has already. Another system can give the files other permissions, and so the wheel other bytes. A lockfile that pins the wheel's hash so pins the app.
- **The app in CrossLint's cache folder.** It is there once for each version and user, however many projects use it. The folder is ready when it has a file named `complete`, which the launcher writes last, and the launcher starts over in a folder that lacks it. A lock has a second `crosslint` wait for the first one's download.
- **CrossLint's process.** On macOS and Linux, the launcher becomes the app, so a signal or an exit status is the app's. Windows has no such call, so the launcher waits there, ignores Ctrl-C, which reaches the app too, and passes the status on.

## Why it is shaped this way

- **The download is at the first run, and not at installation.** A wheel runs nothing when it is installed. A source distribution could download in its build, but pip and uv hide what a build prints, so nobody would read of the download, and both can be set to refuse source distributions.
- **The launcher is ours.** [DotSlash](https://dotslash-cli.com) 0.5.8, the closest tool that exists, announces nothing, downloads twice when two start at once, has no time limit, and needs `curl`, which Python's slim container images lack. [pooch](https://www.fatiando.org/pooch/) unpacks into the final folder, where an interrupted run leaves half an app. Running pip to do it would make pip a dependency of every project that uses CrossLint.
- **The two dependencies do what Python's library can't.** truststore trusts the certificates the system trusts, as pip does; the Python from python.org doesn't on macOS. filelock locks a file on every system. Each has only a lower bound, so that CrossLint doesn't decide which version a project gets.

## Traps

- The launcher is another program than CrossLint, and writes as `crosslint:` too. It exits with 2 when it can't start CrossLint, since 1 means that a check failed.
- Python ignores SIGPIPE and SIGXFSZ, and the program it becomes would as well, so the launcher restores both first.
- When the locale is C and `LC_ALL` isn't set, Python sets `LC_CTYPE` to a UTF-8 locale in its environment, and CrossLint and its helpers get that.
- Windows limits a path to 259 characters, and the longest in the archive has 163, so keep the names of the folders around the app short.

## What it doesn't do

It doesn't delete the apps of older versions, read a proxy from pip's or uv's settings, or take the app from anywhere but the release.
