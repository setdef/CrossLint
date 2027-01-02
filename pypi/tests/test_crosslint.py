"""Runs the launcher on an archive of these tests' own, which a server on this computer hands out."""

import contextlib
import functools
import hashlib
import http.server
import io
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import unittest
from pathlib import Path
from unittest import mock

import filelock

import crosslint

WINDOWS = os.name == "nt"
PROGRAM = "app/crosslint.cmd" if WINDOWS else "app/crosslint"
SCRIPT = "@echo ran %*\r\n@exit /b 7\r\n" if WINDOWS else '#!/bin/sh\necho "ran $*"\nexit 7\n'

ADVICE = """\
crosslint: If your network needs a proxy, set HTTPS_PROXY to its address, such as http://proxy.example.com:8080, and run crosslint again.
crosslint: To use CrossLint without this download, install it from RubyGems.org, or on macOS or Linux from npm, whose packages contain the app:
crosslint:   gem install crosslint --version 1.2.3
crosslint:   npm install --global crosslint@1.2.3
"""


class Files(http.server.SimpleHTTPRequestHandler):
    """Hands out a folder, and notes each address it was asked for, as a proxy gets it."""

    def do_GET(self):
        self.server.asked.append(self.path)
        self.path = "/" + self.path.rpartition("/")[2]
        super().do_GET()

    def log_message(self, *_):
        pass


class LauncherTest(unittest.TestCase):
    def setUp(self):
        folder = tempfile.TemporaryDirectory(prefix="crosslint-pypi-")
        self.addCleanup(folder.cleanup)
        self.root = Path(folder.name).resolve()
        program = self.root / "files" / PROGRAM
        program.parent.mkdir(parents=True)
        program.write_bytes(SCRIPT.encode())
        program.chmod(0o755)
        self.archive = Path(shutil.make_archive(self.root / "served/app", "zip" if WINDOWS else "gztar", self.root / "files"))
        self.server = self.serve()
        self.env = {**os.environ, "XDG_CACHE_HOME": str(self.root / "cache"), "LOCALAPPDATA": str(self.root / "cache"), "NO_PROXY": "127.0.0.1"}
        shutil.copytree(Path(crosslint.__file__).parent, self.root / "package/crosslint")
        self.describe()

    def serve(self):
        server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), functools.partial(Files, directory=self.root / "served"))
        server.asked = []
        threading.Thread(target=server.serve_forever, kwargs={"poll_interval": 0.01}, daemon=True).start()
        self.addCleanup(server.server_close)
        self.addCleanup(server.shutdown)
        return server

    def describe(self, **changes):
        data = self.archive.read_bytes()
        url = f"http://127.0.0.1:{self.server.server_port}/{self.archive.name}"
        self.release = {"version": "1.2.3", "url": url, "size": len(data), "sha256": hashlib.sha256(data).hexdigest(), "program": PROGRAM, **changes}
        (self.root / "package/crosslint/release.json").write_text(json.dumps(self.release))

    @property
    def folder(self):
        cache = self.root / "cache/crosslint"
        return (cache / "cache" if WINDOWS else cache) / "apps" / f"1.2.3-{self.release['sha256'][:12]}"

    def launch(self, *arguments):
        """The launcher in a process of its own, as the command that pip writes starts it."""
        command = [sys.executable, "-c", "import sys, crosslint; sys.exit(crosslint.main())", *arguments]
        environment = {**self.env, "PYTHONPATH": str(self.root / "package")}
        return subprocess.Popen(command, cwd=self.root, env=environment, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)

    def main(self, *arguments):
        """The launcher in this process, where coverage sees it: its status, and what it said."""
        said = io.StringIO()
        patches = [
            mock.patch.object(crosslint, "__file__", str(self.root / "package/crosslint/__init__.py")),
            mock.patch.object(crosslint, "cache_folder", functools.partial(crosslint.cache_folder, env=self.env)),
            mock.patch.object(crosslint, "start", lambda program, words: [program, *words]),
            mock.patch.object(sys, "argv", ["crosslint", *arguments]),
            mock.patch.dict(os.environ, self.env, clear=True),
            contextlib.redirect_stderr(said),
        ]
        handler = signal.getsignal(signal.SIGINT)
        try:
            with contextlib.ExitStack() as stack:
                for patch in patches:
                    stack.enter_context(patch)
                return crosslint.main(), said.getvalue()
        finally:
            signal.signal(signal.SIGINT, handler)

    def announcement(self):
        return f"crosslint: downloading CrossLint 1.2.3 (0 MB) from {self.release['url']} to {self.folder}\n"

    def test_downloads_the_app_once_and_gives_its_output_and_status(self):
        for said in (self.announcement(), ""):
            process = self.launch("check", "--json")
            self.assertEqual((("ran check --json\n", said), 7), (process.communicate(), process.returncode))

        self.assertEqual(1, len(self.server.asked))
        self.assertEqual(["app", "complete"], sorted(path.name for path in self.folder.iterdir()))

    def test_starts_the_program_of_the_app_with_the_arguments(self):
        self.assertEqual(([self.folder / PROGRAM, "check"], self.announcement()), self.main("check"))
        self.assertEqual(([self.folder / PROGRAM], ""), self.main())

    def test_two_that_start_at_once_download_once(self):
        both = [self.launch(), self.launch()]

        self.assertEqual(["ran", "ran"], [process.communicate()[0].strip() for process in both])
        self.assertEqual(1, len(self.server.asked))

    def test_waits_for_another_that_downloads_and_says_so(self):
        self.folder.mkdir(parents=True)
        lock = filelock.FileLock(f"{self.folder}.lock", thread_local=False)
        lock.acquire()

        def finish():
            (self.folder / "complete").touch()
            lock.release()

        threading.Timer(0.2, finish).start()

        self.assertEqual(([self.folder / PROGRAM], "crosslint: waiting for another crosslint to download the app\n"), self.main())
        self.assertEqual([], self.server.asked)

    def test_starts_over_where_a_run_was_stopped(self):
        (self.folder / "app").mkdir(parents=True)
        (self.folder / "app/partial").touch()

        self.main()

        self.assertEqual(["crosslint.cmd" if WINDOWS else "crosslint"], [path.name for path in (self.folder / "app").iterdir()])

    def test_refuses_other_bytes_and_keeps_none(self):
        expected = self.release["sha256"]
        self.archive.write_bytes(b"something else")

        status, said = self.main()

        got = hashlib.sha256(b"something else").hexdigest()
        self.assertEqual(2, status)
        self.assertEqual(f"{self.announcement()}crosslint: refused what {self.release['url']} sent: its SHA-256 is {got}, and CrossLint 1.2.3's is {expected}\n{ADVICE}", said)
        self.assertEqual([], list(self.folder.iterdir()))

    def assert_cant_download(self, reason):
        status, said = self.main()
        self.assertEqual(2, status)
        self.assertRegex(said, f"(?m)^crosslint: can't download {self.release['url']}: .*{reason}")
        self.assertTrue(said.endswith(ADVICE), said)

    def test_says_what_to_do_when_the_archive_isnt_there(self):
        self.archive.unlink()

        self.assert_cant_download("HTTP Error 404")

    def test_says_what_to_do_when_it_cant_connect(self):
        self.server.shutdown()
        self.server.server_close()

        self.assert_cant_download("")

    def test_gives_up_when_the_download_takes_too_long(self):
        with mock.patch.object(crosslint, "DOWNLOAD_SECONDS", -60):
            self.assert_cant_download("not done after -1 minutes")

    def test_downloads_through_the_proxy_of_the_environment(self):
        proxy = self.serve()
        self.describe(url=f"http://crosslint.test/{self.archive.name}")
        self.env["http_proxy"] = self.env["HTTP_PROXY"] = f"http://127.0.0.1:{proxy.server_port}"

        self.assertEqual([self.folder / PROGRAM], self.main()[0])
        self.assertEqual([self.release["url"]], proxy.asked)

    def test_says_why_it_cant_keep_the_app(self):
        (self.root / "cache").touch()

        status, said = self.main()

        self.assertEqual(2, status)
        self.assertRegex(said, "^crosslint: can't start CrossLint: .*cache")

    def test_leaves_ctrl_c_ignored_when_it_was(self):
        handler = signal.signal(signal.SIGINT, signal.SIG_IGN)
        self.addCleanup(signal.signal, signal.SIGINT, handler)
        with mock.patch.object(signal, "signal") as changed:
            self.main()

        self.assertNotIn(mock.call(signal.SIGINT, signal.SIG_DFL), changed.mock_calls)

    def test_keeps_the_app_where_crosslint_keeps_its_cache(self):
        home, other = Path.home(), str(self.root)
        for windows, env, folder in (
            (False, {"XDG_CACHE_HOME": other}, self.root / "crosslint"),
            (False, {"XDG_CACHE_HOME": "relative"}, home / ".cache/crosslint"),
            (False, {}, home / ".cache/crosslint"),
            (True, {"LOCALAPPDATA": other}, self.root / "crosslint/cache"),
            (True, {}, home / "AppData/Local/crosslint/cache"),
        ):
            with self.subTest(windows=windows, env=env):
                self.assertEqual(folder, crosslint.cache_folder(windows=windows, env=env))

    def test_waits_for_the_program_on_windows_and_becomes_it_elsewhere(self):
        with mock.patch.object(signal, "signal") as changed, mock.patch.object(os, "execv") as became:
            with mock.patch.object(signal, "SIGPIPE", "SIGPIPE", create=True), mock.patch.object(signal, "SIGXFSZ", "SIGXFSZ", create=True):
                crosslint.start("program", ["check"], windows=False)
            became.assert_called_once_with("program", ["program", "check"])
            self.assertEqual([mock.call("SIGPIPE", signal.SIG_DFL), mock.call("SIGXFSZ", signal.SIG_DFL)], changed.mock_calls)
            changed.reset_mock()

            self.assertEqual(7, crosslint.start(sys.executable, ["-c", "raise SystemExit(7)"], windows=True))
            self.assertEqual([mock.call(signal.SIGINT, signal.SIG_IGN)], changed.mock_calls)


if __name__ == "__main__":
    unittest.main()
