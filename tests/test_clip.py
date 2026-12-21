"""clip.py (1.87.0): what of the clipboard the overview may keep in memory, and what never."""
import io
import json
import os
import subprocess
import sys
import unittest
from unittest import mock
from otok import DIR, load

c = load("clip")


class Keep(unittest.TestCase):
    def test_blank_huge_or_binary_text_is_not_kept(self):
        self.assertIsNone(c.kept(""))
        self.assertIsNone(c.kept("  \n\t"))
        self.assertIsNone(c.kept("x" * (c.MOST + 1)))
        self.assertIsNone(c.kept("PNG\0\0data"))
        self.assertEqual(c.kept("omarchy restart shell"), "omarchy restart shell")

    def test_a_line_is_json_with_the_whole_text(self):
        line = c.line("a\nb \"c\"")
        self.assertEqual(json.loads(line), {"text": "a\nb \"c\""})
        self.assertNotIn("\n", line)


class Main(unittest.TestCase):
    """The text comes from the offer itself on stdin; the clipboard is never asked again."""

    def run_main(self, state, data):
        out = io.StringIO()
        stdin = mock.Mock(buffer=io.BytesIO(data))
        env = {} if state is None else {"CLIPBOARD_STATE": state}
        with mock.patch.dict(c.os.environ, env, clear=True), mock.patch.object(c.sys, "stdin", stdin), \
                mock.patch.object(c.sys, "stdout", out), mock.patch.object(subprocess, "run") as run:
            c.main()
        self.assertFalse(run.called, "never wl-paste again")
        return out.getvalue(), stdin.buffer

    def test_text_is_said_once_from_stdin(self):
        out, _ = self.run_main("data", "tests/sve.sh tst_186 \u017e".encode())
        self.assertEqual(json.loads(out), {"text": "tests/sve.sh tst_186 \u017e"})

    def test_a_sensitive_offer_says_nothing(self):
        out, buf = self.run_main("sensitive", b"hunter2")
        self.assertEqual(out, "")
        self.assertEqual(buf.read(), b"", "drained, so wl-paste is not stuck")

    def test_an_empty_or_cleared_clipboard_says_nothing(self):
        for state in ("nil", "clear", None):
            out, _ = self.run_main(state, b"")
            self.assertEqual(out, "", state)

    def test_bytes_that_are_not_text_say_nothing(self):
        out, _ = self.run_main("data", b"\x89PNG\r\n\x1a\n\xff\xfe")
        self.assertEqual(out, "")

    def test_too_long_says_nothing_and_drains(self):
        out, buf = self.run_main("data", b"x" * (4 * c.MOST + 50))
        self.assertEqual(out, "")
        self.assertEqual(buf.read(), b"")

    def test_as_a_process_a_password_never_comes_out(self):
        script = os.path.join(DIR, "clip.py")
        for state, want in (("sensitive", b""), ("data", b'{"text": "abc"}\n')):
            r = subprocess.run([sys.executable, "-I", script], input=b"abc", capture_output=True,
                               env={"CLIPBOARD_STATE": state, "PATH": os.environ.get("PATH", "")}, timeout=10)
            self.assertEqual(r.stdout, want, state)
            self.assertEqual(r.stderr, b"", "nothing on stderr")


if __name__ == "__main__":
    unittest.main()
