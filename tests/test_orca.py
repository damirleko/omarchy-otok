"""watch.py with Orca closed or running: Orca is not asked while it is closed (Damir 6.12.2026.)."""
import json, os, subprocess, sys, tempfile, time, unittest
from otok import DIR, load

w = load("watch")
FAKE = """#!/bin/sh
echo "$*" >> "$HOME/calls"
echo '{"ok": true, "result": {"worktrees": [], "items": []}}'
"""


class Running(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = tmp.name
        os.makedirs(self.home + "/.config/orca")
        os.makedirs(self.home + "/.local/bin")
        cli = self.home + "/.local/bin/orca-ide"
        with open(cli, "w") as f:
            f.write(FAKE)
        os.chmod(cli, 0o755)
        self.addCleanup(setattr, w, "ORCA", w.ORCA)
        w.ORCA = self.home + "/.config/orca/"

    def runtime(self, pid):
        with open(self.home + "/.config/orca/orca-runtime.json", "w") as f:
            json.dump({"pid": pid}, f)

    def watch(self, seconds=2.5):
        p = subprocess.Popen([sys.executable, "-I", os.path.join(DIR, "watch.py")], stdin=subprocess.PIPE,
                             stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True,
                             env={"HOME": self.home, "PATH": "/usr/bin:/bin"})
        time.sleep(seconds)
        p.stdin.close()
        err = p.stderr.read()
        p.stderr.close()
        p.wait(timeout=5)
        try:
            with open(self.home + "/calls") as f:
                return f.read(), err
        except FileNotFoundError:
            return "", err

    def test_up_needs_a_living_process(self):
        self.assertFalse(w.orca_up())  # no file
        self.runtime(os.getpid())
        self.assertTrue(w.orca_up())
        dead = subprocess.Popen(["true"])
        dead.wait()
        self.runtime(dead.pid)
        self.assertFalse(w.orca_up())
        with open(self.home + "/.config/orca/orca-runtime.json", "w") as f:
            f.write("{pola")
        self.assertFalse(w.orca_up())

    def test_closed_orca_is_not_asked(self):
        calls, err = self.watch()
        self.assertEqual(calls, "")
        self.assertEqual(err.count("ugašena"), 1)

    def test_dead_process_counts_as_closed(self):
        dead = subprocess.Popen(["true"])
        dead.wait()
        self.runtime(dead.pid)
        calls, _ = self.watch()
        self.assertEqual(calls, "")

    def test_running_orca_is_asked(self):
        self.runtime(os.getpid())
        calls, err = self.watch()
        self.assertIn("worktree ps", calls)
        self.assertNotIn("ugašena", err)

    def test_orca_that_starts_is_seen_at_once(self):
        p = subprocess.Popen([sys.executable, "-I", os.path.join(DIR, "watch.py")], stdin=subprocess.PIPE,
                             stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True,
                             env={"HOME": self.home, "PATH": "/usr/bin:/bin"})
        time.sleep(1.5)
        self.runtime(os.getpid())  # Orca starts: its runtime file changes
        time.sleep(2)
        p.stdin.close()
        err = p.stderr.read()
        p.stderr.close()
        p.wait(timeout=5)
        with open(self.home + "/calls") as f:
            self.assertIn("worktree ps", f.read())
        self.assertIn("ugašena", err)
        self.assertIn("opet upaljena", err)

    def test_ends_at_once_when_stdin_closes(self):
        start = time.monotonic()
        self.watch(seconds=0.5)
        self.assertLess(time.monotonic() - start, 2.5)

    def test_uninstalled_orca_skips_polling_and_emits_tools_without_bots(self):
        os.remove(self.home + "/.local/bin/orca-ide")
        p = subprocess.Popen([sys.executable, "-I", os.path.join(DIR, "watch.py")], stdin=subprocess.PIPE,
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
                             env={"HOME": self.home, "PATH": "/usr/bin:/bin"})
        time.sleep(1.2)
        p.stdin.close()
        out, err = p.communicate(timeout=5)
        self.assertNotIn("ugašena", err)
        lines = [json.loads(l) for l in out.splitlines() if l.strip()]
        snaps = [l for l in lines if not l.get("beat")]
        self.assertTrue(snaps)
        self.assertNotIn("bots", snaps[0])
        self.assertIn("tools", snaps[0])
        self.assertFalse(snaps[0]["tools"]["installed"]["orca"])
        self.assertFalse(snaps[0]["tools"]["orcaUp"])


class Save(unittest.TestCase):
    def test_a_folder_that_cannot_be_written_does_not_kill(self):
        with tempfile.TemporaryDirectory() as d:
            os.chmod(d, 0o500)
            try:
                w.save(d + "/x/y.json", [1])  # prints a warning, does not raise
            finally:
                os.chmod(d, 0o700)


class AskRace(unittest.TestCase):
    def test_a_newer_question_is_not_removed(self):
        with tempfile.TemporaryDirectory() as d:
            self.addCleanup(setattr, w, "ASKS", w.ASKS)
            w.ASKS = d + "/"
            path = d + "/s1.json"
            now = int(time.time() * 1000)
            with open(path, "w") as f:
                json.dump({"id": "old", "at": now - 60000, "question": "q", "options": ["a"]}, f)
            real = json.load

            def swap(f):
                v = real(f)
                if v.get("id") == "old":  # ask.py puts a newer question there right after the read
                    with open(path, "w") as g:
                        real_dump({"id": "new", "at": now, "question": "q2", "options": ["b"]}, g)
                return v
            real_dump = json.dump
            w.json.load = swap
            try:
                w.read_ask("s1", False, now, now)
            finally:
                w.json.load = real
            self.assertTrue(os.path.exists(path))


if __name__ == "__main__":
    unittest.main()


AMP = """#!/bin/sh
echo "$*" >> "$HOME/amp-calls"
echo '[]'
"""


# Five threads changed just now, each export takes a second: after "sleep" none that is still queued may start.
AMP_MANY = """#!/bin/sh
echo "$*" >> "$HOME/amp-calls"
if [ "$2" = list ]; then
  now=$(date -u +%Y-%m-%dT%H:%M:%S.000Z)
  echo "[$(for i in 1 2 3 4 5; do printf '{"id": "T-01a26112-c1b5-77c2-b557-fc45ee5228d%s", "title": "Nit", "updated": "%s"},' $i $now; done | sed 's/,$//')]"
else
  sleep 1
  echo '{}'
fi
"""


class AmpSleeps(unittest.TestCase):
    """The screen is locked: watch.py asks Amp nothing; wake and poke ask at once (Damir 12.12.2026.)."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = tmp.name
        os.makedirs(self.home + "/.local/bin")
        with open(self.home + "/.local/bin/amp", "w") as f:
            f.write(AMP)
        os.chmod(self.home + "/.local/bin/amp", 0o755)

    def calls(self):
        try:
            with open(self.home + "/amp-calls") as f:
                return f.read().count("threads list")
        except FileNotFoundError:
            return 0

    def test_sleep_wake_poke(self):
        p = subprocess.Popen([sys.executable, "-I", os.path.join(DIR, "watch.py")], stdin=subprocess.PIPE,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True,
                             env={"HOME": self.home, "PATH": "/usr/bin:/bin"})
        try:
            send = lambda c: (p.stdin.write(c + "\n"), p.stdin.flush())
            time.sleep(1.5)
            self.assertEqual(self.calls(), 1)  # it starts awake, and with nobody at work the next list is 30 s away
            send("sleep")
            time.sleep(0.5)
            send("poke")  # a poke while it sleeps is let go
            time.sleep(2.5)
            self.assertEqual(self.calls(), 1)
            send("wake")
            time.sleep(1.5)
            self.assertEqual(self.calls(), 2)
            send("poke")
            time.sleep(1.5)
            self.assertEqual(self.calls(), 3)
        finally:
            p.stdin.close()
            p.wait(timeout=5)

    def test_exports_still_queued_do_not_start_after_sleep(self):
        with open(self.home + "/.local/bin/amp", "w") as f:
            f.write(AMP_MANY)
        p = subprocess.Popen([sys.executable, "-I", os.path.join(DIR, "watch.py")], stdin=subprocess.PIPE,
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, text=True,
                             env={"HOME": self.home, "PATH": "/usr/bin:/bin"})
        try:
            time.sleep(0.7)  # the list is read, three exports run, two wait for a place in the pool
            p.stdin.write("sleep\n")
            p.stdin.flush()
            time.sleep(3)
            with open(self.home + "/amp-calls") as f:
                exports = f.read().count("threads export")
            self.assertEqual(exports, 3)
        finally:
            p.stdin.close()
            p.wait(timeout=5)
