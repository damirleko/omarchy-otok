"""watch.py with Orca closed or running: Orca is not asked while it is closed (Damir 6.12.2026.)."""
import json, os, subprocess, sys, tempfile, time, unittest
from unittest import mock
from otok import DIR, load

w = load("watch")
FAKE = """#!/bin/sh
echo "$*" >> "$HOME/calls"
echo '{"ok": true, "result": {"worktrees": [], "items": []}}'
"""
# watch.py as on a computer without Amp: one installed for the whole system has no login in the test's HOME, so its calls fail.
NO_SYSTEM_AMP = """
import os, runpy, sys
real = os.access
os.access = lambda p, *a, **k: str(p) not in ("/usr/bin/amp", "/bin/amp", "/usr/bin/amp-desktop", "/bin/amp-desktop", "/opt/amp/amp-desktop") and real(p, *a, **k)
runpy.run_path(sys.argv[1], run_name="__main__")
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


class Blind(unittest.TestCase):
    """Otok 1.67.0: Orca that runs but does not answer, and Amp whose calls fail, go out as `health` with the time they began.
    Orca that is closed is not blind (Damir 6.12.2026.)."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home = tmp.name
        for d in ("/.config/orca", "/.local/bin"):
            os.makedirs(self.home + d)

    def tool(self, name, body):
        path = self.home + "/.local/bin/" + name
        with open(path, "w") as f:
            f.write("#!/bin/sh\n" + body)
        os.chmod(path, 0o755)

    def runtime(self, pid):
        with open(self.home + "/.config/orca/orca-runtime.json", "w") as f:
            json.dump({"pid": pid}, f)

    def watch(self, steps):
        """watch.py with steps [(seconds to wait, then a line for its stdin, or a function to call)]; the snapshots it printed."""
        p = subprocess.Popen([sys.executable, "-I", "-c", NO_SYSTEM_AMP, os.path.join(DIR, "watch.py")], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                             stderr=subprocess.DEVNULL, text=True, env={"HOME": self.home, "PATH": "/usr/bin:/bin"})
        for seconds, line in steps:
            time.sleep(seconds)
            if callable(line):
                line()
            elif line:
                p.stdin.write(line + "\n")
                p.stdin.flush()
        p.stdin.close()
        out = p.stdout.read()
        p.stdout.close()
        p.wait(timeout=5)
        return [d for d in map(json.loads, filter(str.strip, out.splitlines())) if not d.get("beat")]

    def test_orca_that_runs_and_does_not_answer_is_blind_since_the_first_miss(self):
        self.tool("orca-ide", "echo not json\nexit 1\n")
        self.runtime(os.getpid())
        before = time.time() * 1000
        snaps = self.watch([(2, "")])
        self.assertTrue(snaps)
        since = snaps[-1]["health"]["orca"]
        self.assertTrue(before - 1000 <= since <= time.time() * 1000)

    def test_orca_that_answers_is_not_blind(self):
        self.tool("orca-ide", "echo '{\"ok\": true, \"result\": {\"worktrees\": []}}'\n")
        self.runtime(os.getpid())
        snaps = self.watch([(2, "")])
        self.assertTrue(snaps)
        self.assertTrue(all(s["health"] == {} for s in snaps))

    def test_orca_that_is_closed_is_not_blind(self):
        self.tool("orca-ide", "exit 1\n")  # no runtime file: nobody asks it
        snaps = self.watch([(2, "")])
        self.assertTrue(snaps)
        self.assertTrue(all("orca" not in s["health"] for s in snaps))

    def test_orca_that_stops_answering_and_is_closed_is_not_blind_any_more(self):
        self.tool("orca-ide", "exit 1\n")
        dead = subprocess.Popen(["sleep", "60"])
        self.addCleanup(dead.kill)
        self.runtime(dead.pid)
        p = subprocess.Popen([sys.executable, "-I", "-c", NO_SYSTEM_AMP, os.path.join(DIR, "watch.py")], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                             stderr=subprocess.DEVNULL, text=True, env={"HOME": self.home, "PATH": "/usr/bin:/bin"})
        time.sleep(1.5)
        dead.kill()
        dead.wait()
        self.runtime(dead.pid)  # the file changes: look at once
        time.sleep(2)
        p.stdin.close()
        snaps = [d for d in map(json.loads, filter(str.strip, p.stdout.read().splitlines())) if not d.get("beat")]
        p.stdout.close()
        p.wait(timeout=5)
        self.assertTrue(any("orca" in s["health"] for s in snaps))
        self.assertEqual(snaps[-1]["health"], {})

    def test_amp_that_fails_is_blind_and_is_not_when_a_call_works(self):
        self.tool("amp", 'if [ -f "$HOME/works" ]; then echo "[]"; else echo broken >&2; exit 1; fi\n')
        before = time.time() * 1000
        snaps = self.watch([(1.5, lambda: open(self.home + "/works", "w").close()), (0.2, "poke"), (1.5, "")])
        failed = [s for s in snaps if "amp" in s["health"]]
        self.assertTrue(failed)
        self.assertTrue(before - 1000 <= failed[0]["health"]["amp"] <= time.time() * 1000)
        self.assertEqual(snaps[-1]["health"], {})

    def test_amp_removed_while_watching_is_not_installed_and_is_followed_again_when_back(self):
        a, b = "T-01a26112-c1b5-77c2-b557-fc45ee5228d1", "T-01a26112-c1b5-77c2-b557-fc45ee5228d2"
        body = '''if [ "$2" = list ]; then
  now=$(date -u +%%Y-%%m-%%dT%%H:%%M:%%S.000Z)
  echo "[{\\"id\\": \\"%s\\", \\"updated\\": \\"$now\\"}, {\\"id\\": \\"%s\\", \\"updated\\": \\"$now\\"}]"
elif [ "$3" = %s ]; then
  echo '{"meta": {"lastKnownAgentState": {"state": "streaming"}}}'
else
  echo '{"meta": {"lastKnownAgentState": {"state": "error"}}}'
fi
''' % (a, b, a)
        self.tool("amp", body)
        path = self.home + "/.local/bin/amp"
        snaps = self.watch([(1.5, lambda: os.remove(path)), (0, "poke"), (1.5, ""), (0.3, lambda: self.tool("amp", body)),
                            (0, "poke"), (1.5, "")])
        chats = [({j["chat"] for j in s["active"]}, {j["chat"] for j in s["wait"]}) for s in snaps]
        there, none = ({a}, {b}), (set(), set())
        self.assertIn(there, chats)
        after = chats[chats.index(there):]
        # Gone from the island without a failed call, and back without a restart.
        self.assertIn(none, after, [s["health"] for s in snaps])
        gone = len(chats) - len(after) + after.index(none)
        self.assertEqual(chats[-1], there)
        self.assertTrue(all(s["health"] == {} for s in snaps), [s["health"] for s in snaps])
        self.assertFalse([e for s in snaps for e in s["events"] if e["k"] == "done"])
        self.assertFalse(snaps[gone]["tools"]["installed"]["amp"])
        self.assertTrue(snaps[-1]["tools"]["installed"]["amp"])


class AmpHealth(unittest.TestCase):
    def setUp(self):
        patch = mock.patch.dict(w.HEALTH, clear=True)
        patch.start()
        self.addCleanup(patch.stop)

    def test_the_first_failure_sets_the_time_and_a_list_that_comes_clears_it(self):
        w.amp_health(None)
        first = w.HEALTH["amp"]
        w.amp_health({})  # not a list of threads
        self.assertEqual(w.HEALTH["amp"], first)  # still the first miss
        w.amp_health([])
        self.assertNotIn("amp", w.HEALTH)

    def test_a_locked_screen_is_not_a_failure(self):
        with mock.patch.object(w, "SLEEPING", [True]):
            w.amp_health(None)
        self.assertNotIn("amp", w.HEALTH)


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
