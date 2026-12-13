"""ask.py (hook for Claude's questions) with reply.sh, in a home of its own; and what watch.py makes of its file."""
import json, os, subprocess, sys, tempfile, time, unittest
from otok import DIR, load

w = load("watch")
SID = "11111111-2222-3333-4444-555555555555"
LONG = "Plava, ali samo na početnoj stranici i u izborniku (Recommended)"
Q = {"question": "Koja boja?", "header": "Boja", "multiSelect": False, "options": [{"label": "Crvena"}, {"label": LONG}]}


class Ask(unittest.TestCase):
    def setUp(self):
        if w.in_orca(w.parents(os.getpid())):
            self.skipTest("hook u Orci ne pita; pokreni izvan Orce (README)")
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home, self.asks = tmp.name, tmp.name + "/.cache/otok/ask/"
        self.file = self.asks + SID + ".json"
        self.addCleanup(setattr, w, "ASKS", w.ASKS)
        w.ASKS = self.asks

    def hook(self, *questions, tool="AskUserQuestion", **env):
        p = subprocess.Popen([sys.executable, "-I", DIR + "/ask.py"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             text=True, env={"HOME": self.home, "PATH": "/usr/bin:/bin", **env})
        self.addCleanup(lambda: (p.kill(), p.communicate()))
        p.stdin.write(json.dumps({"session_id": SID, "tool_name": tool, "tool_input": {"questions": list(questions or [Q])}}))
        p.stdin.close()
        p.stdin = None
        return p

    def asked(self, old=None):
        for _ in range(100):
            try:
                with open(self.file) as f:
                    a = json.load(f)
                if a["id"] != old:
                    return a
            except OSError:
                pass
            time.sleep(0.02)
        self.fail("hook nije ništa pitao")

    def reply(self, to, text):
        return subprocess.run(["bash", DIR + "/reply.sh", to, text], capture_output=True, text=True, env={"HOME": self.home, "PATH": "/usr/bin:/bin"}).stdout.strip()

    def answered(self, text):
        p = self.hook()
        a = self.asked()
        self.assertEqual(self.reply("ask:" + a["id"], text), "ok")
        out = json.loads(p.communicate(timeout=5)[0])["hookSpecificOutput"]
        self.assertEqual((out["hookEventName"], out["decision"]["behavior"]), ("PermissionRequest", "allow"))
        self.assertEqual(out["decision"]["updatedInput"]["questions"], [Q])
        self.assertEqual(os.listdir(self.asks), [])
        return out["decision"]["updatedInput"]["answers"]

    def silent(self, p):
        self.assertEqual(p.communicate(timeout=5), ("", ""))

    def test_button_gives_the_whole_label(self):
        self.assertEqual(self.answered(w.short(LONG)), {"Koja boja?": LONG})

    def test_own_words(self):
        self.assertEqual(self.answered("-zelena $(id) `x`"), {"Koja boja?": "-zelena $(id) `x`"})

    def test_not_for_the_island(self):
        self.silent(self.hook(CLAUDE_CODE_ENTRYPOINT="orca"))
        self.silent(self.hook(ORCA_PANE_KEY="x"))
        self.silent(self.hook(tool="Bash"))
        self.silent(self.hook(Q, Q))
        self.silent(self.hook(dict(Q, multiSelect=True)))
        self.silent(self.hook(dict(Q, options=[{"label": "Da"}, {"label": "(Recommended)"}])))
        self.silent(self.hook(dict(Q, options=[{"label": "Da"}, {"label": "Da (Recommended)"}])))
        self.assertFalse(os.path.exists(self.asks))

    def test_answered_in_claude(self):
        p = self.hook()
        a = self.asked()
        os.remove(self.file)
        self.silent(p)
        self.assertIn("više ne čeka", self.reply("ask:" + a["id"], "Crvena"))
        self.assertEqual(os.listdir(self.asks), [])

    def test_newer_question_ends_the_old_one(self):
        p = self.hook()
        first = self.asked()["id"]
        self.hook()
        self.asked(first)
        self.silent(p)
        self.assertTrue(os.path.exists(self.file))

    def test_private_and_odd_addresses(self):
        self.hook()
        self.asked()
        self.assertEqual([os.stat(p).st_mode & 0o777 for p in (self.asks, self.file)], [0o700, 0o600])
        for to in ("ask:../x", "ask:" + "A" * 32, "ask:", "x"):
            self.assertEqual(self.reply(to, "Crvena"), "error: chat nije pronađen")

    def test_question_of_a_gone_session_is_cleared(self):
        p = self.hook()
        a = self.asked()
        w.read_sessions([self.file], a["at"] + 100)
        self.assertTrue(os.path.exists(self.file))
        w.read_sessions([self.file], a["at"] + 6000)
        self.silent(p)

    @unittest.skipUnless(hasattr(w, "extras"), "otok bez opisa uz odgovore")
    def test_notes_reach_the_island(self):
        self.hook(dict(Q, options=[{"label": "Crvena", "description": "topla"}, {"label": LONG}]))
        a = self.asked()
        got = w.read_ask(SID, True, a["at"] + 300, a["at"] + 400)
        self.assertEqual((got["notes"], got["best"]), (["topla", ""], 1))

    def test_watch_reads_and_clears(self):
        self.hook()
        a = self.asked()
        got = w.read_ask(SID, True, a["at"] + 300, a["at"] + 400)
        self.assertEqual((got["to"], got["options"], got["text"]), ("ask:" + a["id"], ["Crvena", w.short(LONG)], "Koja boja?"))
        # Answered in Claude, which at once waits for something else: never under the old question.
        self.assertEqual(w.read_ask(SID, True, a["at"] + 2000, a["at"] + 2100), {})
        self.assertFalse(os.path.exists(self.file))

    def test_quick_answer_in_claude_clears(self):
        self.hook()
        a = self.asked()
        self.assertEqual(w.read_ask(SID, False, a["at"] - 900, a["at"] + 100), {})  # Claude's file is a moment behind
        self.assertTrue(os.path.exists(self.file))
        self.assertEqual(w.read_ask(SID, False, a["at"] + 900, a["at"] + 1000), {})
        self.assertFalse(os.path.exists(self.file))
