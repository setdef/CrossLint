"""Starts CrossLint, which it downloads from GitHub the first time it runs."""

import hashlib
import http.client
import json
import os
import shutil
import signal
import ssl
import subprocess
import sys
import tarfile
import time
import urllib.error
import urllib.request
from pathlib import Path

DOWNLOAD_SECONDS = 600
SILENCE_SECONDS = 30

ADVICE = """\
If your network needs a proxy, set HTTPS_PROXY to its address, such as http://proxy.example.com:8080, and run crosslint again.
To use CrossLint without this download, install it from RubyGems.org, or on macOS or Linux from npm, whose packages contain the app:
  gem install crosslint --version {version}
  npm install --global crosslint@{version}"""


class Failure(Exception):
    """Why the app can't be downloaded, as the person reads it."""


def main():
    # Ctrl-C ends this process as it would end any other, with no traceback,
    # unless whoever started it had it ignore Ctrl-C.
    if signal.getsignal(signal.SIGINT) is signal.default_int_handler:
        signal.signal(signal.SIGINT, signal.SIG_DFL)
    release = json.loads(Path(__file__).with_name("release.json").read_text("utf-8"))
    try:
        folder = cache_folder() / "apps" / f"{release['version']}-{release['sha256'][:12]}"
        if not is_complete(folder):
            install(release, folder)
        return start(folder / release["program"], sys.argv[1:])
    except Failure as failure:
        say(failure)
        say(ADVICE.format(version=release["version"]))
    except (OSError, RuntimeError) as error:
        say(f"can't start CrossLint: {error}")
    return 2


def say(message):
    for line in str(message).splitlines():
        print(f"crosslint: {line}", file=sys.stderr, flush=True)


def cache_folder(windows=os.name == "nt", env=os.environ):
    """The folder where CrossLint keeps shared plugins (docs/reference/deployment.md)."""
    if windows:
        return Path(env.get("LOCALAPPDATA") or Path.home() / "AppData/Local") / "crosslint/cache"
    chosen = env.get("XDG_CACHE_HOME", "")
    return (Path(chosen) if os.path.isabs(chosen) else Path.home() / ".cache") / "crosslint"


def is_complete(folder):
    return (folder / "complete").exists()


def install(release, folder):
    # Loaded here, since every later run does without them.
    from filelock import FileLock, Timeout

    folder.parent.mkdir(parents=True, exist_ok=True)
    lock = FileLock(f"{folder}.lock")
    try:
        held = lock.acquire(timeout=0)
    except Timeout:
        say("waiting for another crosslint to download the app")
        held = lock.acquire(timeout=DOWNLOAD_SECONDS + SILENCE_SECONDS)
    with held:
        if is_complete(folder):
            return
        # What a run that was stopped left.
        shutil.rmtree(folder, ignore_errors=True)
        folder.mkdir()
        archive = folder / release["url"].rpartition("/")[2]
        say(f"downloading CrossLint {release['version']} ({release['size'] / 1e6:.0f} MB) from {release['url']} to {folder}")
        download(release, archive)
        # Before Python 3.10.12 and 3.11.4, tarfile has no filters.
        options = {"filter": "data"} if archive.suffix == ".gz" and hasattr(tarfile, "data_filter") else {}
        shutil.unpack_archive(archive, folder, **options)
        archive.unlink()
        (folder / "complete").touch()


def download(release, archive):
    digest = hashlib.sha256()
    with archive.open("wb") as file:
        for chunk in received(release["url"]):
            digest.update(chunk)
            file.write(chunk)
    if digest.hexdigest() != release["sha256"]:
        archive.unlink()
        raise Failure(
            f"refused what {release['url']} sent: its SHA-256 is {digest.hexdigest()}, and CrossLint {release['version']}'s is {release['sha256']}"
        )


def received(url):
    import truststore

    deadline = time.monotonic() + DOWNLOAD_SECONDS
    try:
        context = truststore.SSLContext(ssl.PROTOCOL_TLS_CLIENT)
        with urllib.request.urlopen(url, timeout=SILENCE_SECONDS, context=context) as response:
            while chunk := response.read1(1 << 16):
                if time.monotonic() > deadline:
                    raise TimeoutError(f"not done after {DOWNLOAD_SECONDS // 60} minutes")
                yield chunk
    except (OSError, http.client.HTTPException) as error:
        if isinstance(error, urllib.error.HTTPError):
            error.close()
        reason = error.reason if type(error) is urllib.error.URLError else error
        raise Failure(f"can't download {url}: {reason}") from error


def start(program, arguments, windows=os.name == "nt"):
    command = [str(program), *arguments]
    if windows:
        # Ctrl-C reaches both processes, and is CrossLint's to act on.
        signal.signal(signal.SIGINT, signal.SIG_IGN)
        return subprocess.run(command).returncode
    # Python ignores these two, and the program it becomes would, too.
    for ignored in (signal.SIGPIPE, signal.SIGXFSZ):
        signal.signal(ignored, signal.SIG_DFL)
    os.execv(program, command)
