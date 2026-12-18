"""inbox.py: quick notes from the island into ~/Work/inbox.md (Brza bilješka, Damir, 14.12.2026.)."""
import os
import subprocess
import sys
import tempfile
import unittest
from otok import load

b = load("inbox")
NOW = 1797285600  # 2026-12-14 (local time differs by zone; only the format is checked)


class Inbox(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.old, b.INBOX = b.INBOX, os.path.join(self.tmp.name, "Work", "inbox.md")

    def tearDown(self):
        b.INBOX = self.old
        self.tmp.cleanup()

    def text(self):
        with open(b.INBOX, encoding="utf-8") as f:
            return f.read()

    def test_first_note_makes_the_file_with_a_head(self):
        b.add("pitati Karla za H-62", NOW)
        t = self.text()
        self.assertTrue(t.startswith("# Inbox"))
        self.assertRegex(t, r"\n- \[ \] \d{4}-\d\d-\d\d \d\d:\d\d pitati Karla za H-62\n$")

    def test_newest_first_and_only_open_ones(self):
        for i, n in enumerate(("prva", "druga", "treća")):
            b.add(n, NOW + 60 * i)
        (third, second, first) = b.notes(b.read())
        self.assertEqual([third["text"], first["text"]], ["treća", "prva"])
        b.done(second["id"])
        self.assertEqual([n["text"] for n in b.notes(b.read())], ["treća", "prva"])
        self.assertIn("- [x] ", self.text())

    def test_at_most_five_are_shown(self):
        for i in range(8):
            b.add("bilješka %d" % i, NOW)
        self.assertEqual(len(b.notes(b.read())), 5)

    def test_lines_it_did_not_write_stay_as_they_are(self):
        os.makedirs(os.path.dirname(b.INBOX))
        with open(b.INBOX, "w", encoding="utf-8") as f:
            f.write("# Moje\n\nslobodan tekst\n- [ ] bez vremena\n")
        b.add("nova", NOW)
        t = self.text()
        self.assertTrue(t.startswith("# Moje\n\nslobodan tekst\n- [ ] bez vremena\n- [ ] "))
        self.assertEqual([n["text"] for n in b.notes(b.read())], ["nova"])

    def test_control_characters_and_empty_text(self):
        b.add("  \n\t ", NOW)
        self.assertIsNone(b.read())
        b.add("a\nb\x1b[31mc", NOW)
        self.assertEqual(b.notes(b.read())[0]["text"], "a b [31mc")

    def test_done_of_an_unknown_note_changes_nothing(self):
        b.add("ostaje", NOW)
        before = self.text()
        b.done("2000-01-01 00:00 ostaje")
        self.assertEqual(self.text(), before)

    def test_many_at_once_lose_none(self):
        script = os.path.join(os.path.dirname(b.__file__), "inbox.py")
        env = dict(os.environ, OTOK_INBOX=b.INBOX)
        runs = [subprocess.Popen([sys.executable, "-I", script, "add", "n%d" % i], env=env, stdout=subprocess.DEVNULL,
                                 stderr=subprocess.PIPE) for i in range(8)]
        errors = [r.communicate()[1] for r in runs]
        self.assertEqual(errors, [b""] * 8)
        self.assertEqual(self.text().count("\n- [ ] "), 8)
        self.assertEqual([f for f in os.listdir(os.path.dirname(b.INBOX)) if f.endswith(".tmp")], [])

    def test_a_file_that_cannot_be_read_is_not_written_over(self):
        b.add("stara", NOW)
        os.chmod(b.INBOX, 0)
        try:
            if os.access(b.INBOX, os.R_OK):
                self.skipTest("root čita sve")
            with self.assertRaises(OSError):
                b.add("nova", NOW)
        finally:
            os.chmod(b.INBOX, 0o600)
        self.assertNotIn("nova", self.text())
        self.assertIn("stara", self.text())

    def run_cli(self, path, *args):
        return subprocess.run([sys.executable, "-I", b.__file__, *args], capture_output=True, text=True, env={"OTOK_INBOX": path, "HOME": self.tmp.name})

    def test_a_note_that_cannot_be_saved_is_told_by_the_exit_status(self):
        blocked = os.path.join(self.tmp.name, "file")
        open(blocked, "w").close()
        r = self.run_cli(os.path.join(blocked, "inbox.md"), "add", "nova")  # the folder of the note is a file
        self.assertEqual(r.returncode, 1)
        self.assertEqual(r.stdout.strip(), "[]")  # the list still comes
        self.assertIn("se ne da spremiti", r.stderr)

    def test_a_saved_note_ends_with_status_zero(self):
        r = self.run_cli(b.INBOX, "add", "nova")
        self.assertEqual(r.returncode, 0)
        self.assertEqual(self.run_cli(b.INBOX, "list").returncode, 0)

    def test_other_lines_stay_byte_for_byte(self):
        os.makedirs(os.path.dirname(b.INBOX))
        odd = b"# x\r\na\x0cb\n\xe2\x80\xa8c\n\xff\xfe bez UTF-8\n- [ ] 2025-01-01 10:00 windows\r\n"
        with open(b.INBOX, "wb") as f:
            f.write(odd)
        b.add("nova\u2028dva", NOW)
        with open(b.INBOX, "rb") as f:
            got = f.read()
        self.assertTrue(got.startswith(odd))
        self.assertTrue(got.endswith(b" nova dva\n"))
        (new, win) = b.notes(b.read())
        self.assertEqual(win["text"], "windows")
        b.done(win["id"])
        with open(b.INBOX, "rb") as f:
            self.assertIn(b"- [x] 2025-01-01 10:00 windows\r\n", f.read())


if __name__ == "__main__":
    unittest.main()
