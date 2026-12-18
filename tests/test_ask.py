"""ask.py (hook for Claude's questions) with reply.sh, in a home of its own; and what watch.py makes of its file."""
import json, os, random, subprocess, sys, tempfile, time, unicodedata, unittest
from otok import DIR, load

w = load("watch")
SID = "11111111-2222-3333-4444-555555555555"
LONG = "Plava, ali samo na početnoj stranici i u izborniku (Recommended)"
Q = {"question": "Koja boja?", "header": "Boja", "multiSelect": False, "options": [{"label": "Crvena"}, {"label": LONG}]}


class Base(unittest.TestCase):
    def setUp(self):
        if w.in_orca(w.parents(os.getpid())):
            self.skipTest("hook u Orci ne pita; pokreni izvan Orce (README)")
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.home, self.asks = tmp.name, tmp.name + "/.cache/otok/ask/"
        self.file = self.asks + SID + ".json"
        self.addCleanup(setattr, w, "ASKS", w.ASKS)
        w.ASKS = self.asks

    def hook(self, *questions, tool="AskUserQuestion", given=None, sid=SID, **env):
        p = subprocess.Popen([sys.executable, "-I", DIR + "/ask.py"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             text=True, env={"HOME": self.home, "PATH": "/usr/bin:/bin", **env})
        self.addCleanup(lambda: (p.kill(), p.communicate()))
        p.stdin.write(json.dumps({"session_id": sid, "tool_name": tool, "tool_input": given if given is not None else {"questions": list(questions or [Q])}}))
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

    def bash(self, command=None, **more):
        return self.hook(tool="Bash", given=dict({"command": command or PUSH, "description": "x"}, **more))

    def decided(self, p, to, text, expect, left=()):
        self.assertEqual(self.reply("ask:" + to, text), "ok")
        out = p.communicate(timeout=5)[0]
        self.assertEqual(json.loads(out) if out else "", expect)
        self.assertEqual(os.listdir(self.asks), list(left))


class Ask(Base):
    def test_button_gives_the_whole_label(self):
        self.assertEqual(self.answered(w.short(LONG)), {"Koja boja?": LONG})

    def test_own_words(self):
        self.assertEqual(self.answered("-zelena $(id) `x`"), {"Koja boja?": "-zelena $(id) `x`"})

    def test_not_for_the_island(self):
        self.silent(self.hook(CLAUDE_CODE_ENTRYPOINT="orca"))
        self.silent(self.hook(ORCA_PANE_KEY="x"))
        for tool in ("Read", "Grep", "WebFetch", "MultiEdit", "NotebookEdit", "Task"):
            self.silent(self.hook(tool=tool, given={"command": "ls", "file_path": "/tmp/x"}))
        self.silent(self.hook(tool="Bash", given={"command": "ls"}, CLAUDE_CODE_ENTRYPOINT="orca"))
        self.silent(self.hook(tool="Bash", given={"command": "ls"}, ORCA_PANE_KEY="x"))
        self.silent(self.hook(Q, Q))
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


Q2 = {"question": "Kada ide na traku?", "header": "Kada", "multiSelect": False, "options": [{"label": "Odmah (Recommended)", "description": "Restart"}, {"label": "Navečer"}]}
QM = {"question": "Što ide u verziju?", "header": "Što", "multiSelect": True, "options": [{"label": "Limiti"}, {"label": "Bilješke, sve"}, {"label": "Podsjetnik"}]}


class Orca(Base):
    """reply.sh to a chat of Orca, with a stand-in for the CLI of Orca."""
    CHAT = "3540ecf3-47c3-4876-b825-81bf5d6b3595"

    def cli(self, script):
        path = self.home + "/.local/bin/orca-ide"
        os.makedirs(os.path.dirname(path))
        with open(path, "w") as f:
            f.write("#!/bin/sh\n" + script + "\n")
        os.chmod(path, 0o755)

    def test_a_warning_of_orca_next_to_a_message_that_went_is_not_an_error(self):
        self.cli("echo 'Warning: update available' >&2; echo '{\"ok\": true}'")
        self.assertEqual(self.reply(self.CHAT, "Pozdrav"), "ok")

    def test_the_end_of_two_thousand_characters_comes_after_the_line_about_the_item(self):
        sent = self.home + "/sent"
        self.cli('printf %s "$6" > "' + sent + '"; echo \'{"ok": true}\'')
        about = "Odgovor na stavku #1234: " + "p" * 120 + "\n\n"
        words = "č" * 1996 + "KRAJ"
        self.assertEqual(self.reply(self.CHAT, about + words), "ok")
        with open(sent, encoding="utf-8") as f:
            self.assertTrue(f.read().endswith("KRAJ"))

    def test_a_message_orca_did_not_take_is_an_error(self):
        self.cli("echo '{\"ok\": false}'")
        self.assertEqual(self.reply(self.CHAT, "Pozdrav"), "error: Orca nije primila poruku")


class Many(Base):
    """Several questions, or several answers to one (1.65.0): one JSON answer from the island, checked here, one answer for each question to Claude."""

    def many(self, answer, *questions):
        p = self.hook(*questions)
        a = self.asked()
        self.assertEqual(self.reply("ask:" + a["id"], answer if isinstance(answer, str) else json.dumps({"a": answer}, ensure_ascii=False)), "ok")
        out = p.communicate(timeout=5)[0]
        return a, (json.loads(out)["hookSpecificOutput"]["decision"] if out else None)

    def test_file_has_all_questions(self):
        self.hook(QM, Q2)
        a = self.asked()
        self.assertEqual([(q["question"], q["multi"], q["options"], q["best"]) for q in a["qs"]],
                         [(QM["question"], True, ["Limiti", "Bilješke, sve", "Podsjetnik"], -1), (Q2["question"], False, ["Odmah", "Navečer"], 0)])
        self.assertEqual(a["qs"][1]["notes"], ["Restart", ""])
        self.assertEqual((a["question"], a["options"]), (QM["question"], ["Limiti", "Bilješke, sve", "Podsjetnik"]))

    def test_one_question_with_one_answer_stays_as_it_was(self):
        self.hook()
        self.assertNotIn("qs", self.asked())

    def test_one_question_with_several_answers_is_asked(self):
        a, d = self.many([["Limiti", "Podsjetnik"]], QM)
        self.assertEqual(a["qs"][0]["multi"], True)
        self.assertEqual(d["behavior"], "allow")
        self.assertEqual(d["updatedInput"]["answers"], {QM["question"]: "Limiti, Podsjetnik"})
        self.assertEqual(d["updatedInput"]["questions"], [QM])

    def test_each_question_gets_its_answer(self):
        a, d = self.many([["Limiti", "Bilješke, sve"], ["Odmah"]], QM, Q2)
        self.assertEqual(d["updatedInput"]["answers"], {QM["question"]: "Limiti, Bilješke, sve", Q2["question"]: "Odmah (Recommended)"})
        self.assertEqual(os.listdir(self.asks), [])

    def test_own_words_for_any_question(self):
        a, d = self.many([["Limiti", "-nešto $(id)"], ["Možda sutra"]], QM, Q2)
        self.assertEqual(d["updatedInput"]["answers"], {QM["question"]: "Limiti, -nešto $(id)", Q2["question"]: "Možda sutra"})

    def test_the_answer_is_long_and_is_not_cut(self):
        words = "č" * 2000
        a, d = self.many([["Limiti", "Podsjetnik", words], [words]], QM, Q2)
        self.assertEqual(d["updatedInput"]["answers"], {QM["question"]: "Limiti, Podsjetnik, " + words, Q2["question"]: words})

    def test_a_wrong_answer_decides_nothing_and_leaves_the_question_to_claude(self):
        bad = ["{", "[]", "null", '{"a": 1}', '{"a": []}', '{"a": [["Odmah"]]}',
               '{"a": [["Limiti"], ["Odmah"], ["x"]]}',  # one answer too many
               '{"a": [[], ["Odmah"]]}', '{"a": [["Limiti"], []]}',  # nothing is answered
               '{"a": [["Limiti"], ["Odmah", "Navečer"]]}',  # two answers to one that takes one
               '{"a": [["Limiti"], [""]]}', '{"a": [["Limiti"], ["  "]]}', '{"a": [["Limiti"], [1]]}', '{"a": [["Limiti", "Limiti"], ["Odmah"]]}',
               '{"a": [["a", "b", "c", "d", "e"], ["Odmah"]]}',
               '{"a": [["Limiti", "svoje", "još svoje"], ["Odmah"]]}']  # words of his own only once
        for text in bad:
            p = self.hook(QM, Q2)
            a = self.asked()
            self.assertEqual(self.reply("ask:" + a["id"], text), "ok", text)
            time.sleep(0.4)
            self.assertIsNone(p.poll(), text)  # still waits: it never decided
            os.remove(self.file)
            self.silent(p)

    def test_a_question_Damir_cannot_see_whole_is_for_claude(self):
        self.silent(self.hook(QM, dict(Q2, question=QM["question"])))  # the same question twice
        self.silent(self.hook(QM, dict(Q2, options=[{"label": "Da"}, {"label": "Da (Recommended)"}])))  # two that look the same
        self.silent(self.hook(QM, dict(Q2, question="")))
        self.silent(self.hook(QM, Q2, Q2, Q2, Q2, Q2))  # more than Claude itself asks
        self.silent(self.hook(dict(QM, options=[{"label": "Da"}, {"label": "(Recommended)"}])))
        self.assertFalse(os.path.exists(self.asks))

    def test_a_number_of_options_that_is_odd_is_for_claude(self):
        self.silent(self.hook(QM, dict(Q2, options=[{"label": "Samo jedna"}])))
        self.silent(self.hook(QM, dict(Q2, options=[{"label": str(i)} for i in range(7)])))

    def test_a_plain_answer_to_a_plain_question_is_still_cut_at_2000(self):
        self.assertEqual(self.answered("x" * 5000), {"Koja boja?": "x" * 2000})

    def test_a_plain_answer_with_accents_is_cut_by_characters_not_bytes(self):
        # Quickshell starts reply.sh without a UTF-8 locale; bash would then count bytes and lose the end of "čćšž".
        self.assertEqual(self.answered("č" * 2000), {"Koja boja?": "č" * 2000})

    def test_island_reads_all_the_questions(self):
        self.hook(QM, Q2)
        a = self.asked()
        got = w.read_ask(SID, True, a["at"] + 300, a["at"] + 400)
        self.assertEqual(got["to"], "ask:" + a["id"])
        self.assertEqual([(q["multi"], q["options"], q["best"], q["notes"]) for q in got["qs"]],
                         [(True, ["Limiti", "Bilješke, sve", "Podsjetnik"], -1, ["", "", ""]), (False, ["Odmah", "Navečer"], 0, ["Restart", ""])])
        self.assertEqual([q["ask"] for q in got["qs"]], [QM["question"], Q2["question"]])

    def test_island_does_not_trust_an_odd_file(self):
        self.hook(QM, Q2)
        a = self.asked()
        for qs in ("x", [], [1], [{"question": "a"}], [{"question": "a", "options": "ab", "multi": False}], [{"question": 1, "options": ["a", "b"], "multi": False}]):
            with open(self.file, "w") as f:
                json.dump(dict(a, qs=qs), f)
            got = w.read_ask(SID, True, a["at"] + 300, a["at"] + 400)
            self.assertNotIn("qs", got, qs)
            self.assertEqual(got.get("options"), a["options"])


ALLOW = {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {"behavior": "allow"}}}
DENY = {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {"behavior": "deny", "message": "Odbijeno s otoka."}}}
PUSH = "git push -u origin damir/h-102"
SID2 = "99999999-2222-3333-4444-555555555555"


class Permission(Base):
    """Claude asks for permission (Bash, Edit, Write): only the exact words of the two buttons decide."""

    def test_allow_and_deny_are_exact(self):
        p = self.bash()
        a = self.asked()
        self.assertEqual((a["question"], a["options"]), ("Želi pokrenuti naredbu", ["Dozvoli", "Odbij"]))
        self.assertEqual({k: a["perm"][k] for k in ("kind", "text", "fits")}, {"kind": "bash", "text": PUSH, "fits": True})
        self.decided(p, a["id"], "Dozvoli", ALLOW)
        p = self.bash()
        self.decided(p, self.asked()["id"], "Odbij", DENY)

    def test_anything_else_never_allows(self):
        for text in ("dozvoli", "Dozvoli ", " Dozvoli", "Dozvoli\nx", "Dopusti jednom", "Odbij!", "odbij", "Drugo", "da", "yes", "Dozvoli Dozvoli"):
            p = self.bash()
            a = self.asked()
            self.decided(p, a["id"], text, "")
        p = self.bash()
        a = self.asked()
        os.remove(self.file)  # answered in Claude
        self.silent(p)

    def test_edit_and_write_say_path_and_lines(self):
        p = self.hook(tool="Edit", given={"file_path": "/p/a.py", "old_string": "a\nb\nc", "new_string": "x\ny"})
        a = self.asked()
        self.assertEqual((a["question"], a["perm"]["kind"], a["perm"]["text"], a["perm"]["lines"]), ("Želi urediti datoteku", "edit", "/p/a.py", "+2 −3"))
        self.decided(p, a["id"], "Dozvoli", ALLOW)
        old = self.home + "/old.txt"
        with open(old, "w") as f:
            f.write("1\n2\n3\n4")
        p = self.hook(tool="Write", given={"file_path": old, "content": "a\n" * 12})
        a = self.asked()
        self.assertEqual((a["question"], a["perm"]["kind"], a["perm"]["lines"], a["perm"]["text"]), ("Želi zapisati datoteku", "write", "+12 −4", old))
        os.remove(self.file)
        self.silent(p)
        p = self.hook(tool="Write", given={"file_path": "/nova/datoteka.txt", "content": "x"})
        self.assertEqual(self.asked()["perm"]["lines"], "+1")
        os.remove(self.file)
        self.silent(p)

    def test_a_short_new_file_shows_its_content_and_can_be_allowed(self):
        p = self.hook(tool="Write", given={"file_path": "/p/nova.txt", "content": "kratko\n\nobično\n"})
        a = self.asked()
        v = a["perm"]
        self.assertEqual((a["question"], a["options"], v["fits"], v["rows"], v["lines"]), ("Želi zapisati datoteku", ["Dozvoli", "Odbij"], True, ["/p/nova.txt"], "+3"))
        self.assertEqual(v["diff"], [{"k": "+", "t": "kratko"}, {"k": "+", "t": ""}, {"k": "+", "t": "obično"}])
        self.decided(p, a["id"], "Dozvoli", ALLOW)
        # An extra empty line at the end is a row of its own, so it is seen.
        self.assertEqual([r["t"] for r in w.perm_view("Write", {"file_path": "/p/n", "content": "a\n\n"})[1]["diff"]], ["a", ""])

    def test_a_file_that_came_while_the_card_waited_is_not_written_over(self):
        path = self.home + "/nova.txt"
        p = self.hook(tool="Write", given={"file_path": path, "content": "x\n"})
        a = self.asked()
        self.assertEqual(a["options"], ["Dozvoli", "Odbij"])
        open(path, "w").close()
        self.decided(p, a["id"], "Dozvoli", "")  # Claude's own question stays
        p = self.hook(tool="Write", given={"file_path": self.home + "/druga.txt", "content": "x\n"})
        a = self.asked(a["id"])
        open(self.home + "/druga.txt", "w").close()
        self.decided(p, a["id"], "Odbij", DENY)

    def test_write_over_a_file_or_with_odd_content_can_only_be_refused(self):
        old, link = self.home + "/old.txt", self.home + "/link"
        open(old, "w").close()  # even an empty one is there already
        os.symlink(self.home + "/nowhere", link)
        for path in (old, link):
            self.unfit("Write", {"file_path": path, "content": "x"}, "other", reply=True)
        fit = w.PERM_LINES - 1  # the path takes a row
        self.assertTrue(w.perm_view("Write", {"file_path": "/p/n", "content": "a\n" * fit})[1]["fits"])
        self.unfit("Write", {"file_path": "/p/n", "content": "a\n" * (fit + 1)}, "long", reply=True)
        for content in ("", "a\tb", "a \n", "a\u200bb", "a\r\n"):
            self.unfit("Write", {"file_path": "/p/n", "content": content}, "other")

    def unfit(self, tool, given, why, reply=False):
        p = self.hook(tool=tool, given=given)
        a = self.asked()
        self.assertEqual((a["options"], a["perm"]["fits"], a["perm"]["why"]), (["Dozvoli", "Odbij"] if why == "long" else ["Odbij"], False, why), given)
        if reply:  # only what is too long is allowed, the rest never, whoever sends the exact word; refusing is safe
            self.decided(p, a["id"], "Dozvoli", ALLOW if why == "long" else "")
            p = self.hook(tool=tool, given=given)
            self.decided(p, self.asked(a["id"])["id"], "Odbij", DENY)
            return a
        os.remove(self.file)
        self.silent(p)
        return a

    def test_too_long_can_be_allowed_and_what_cannot_be_shown_can_only_be_refused(self):
        a = self.unfit("Bash", {"command": "echo " + "x" * 400}, "long", reply=True)
        self.assertEqual(a["perm"]["text"][:5], "echo ")
        self.unfit("Bash", {"command": "\n".join("l%d" % i for i in range(w.PERM_LINES + 1))}, "long")
        self.unfit("Bash", {"command": "ls\x1b[2J"}, "other")
        self.unfit("Bash", {"command": "ls\tfoo"}, "other")
        self.unfit("Bash", {"command": "ls\r\nrm x"}, "other")
        self.unfit("Bash", {"command": "echo ‮ txt.sh"}, "other")
        self.unfit("Bash", {"command": "echo a​b"}, "other")
        self.unfit("Bash", {"command": "echo x"}, "other")
        self.unfit("Bash", {"command": "echo ㅤx"}, "other")
        self.unfit("Bash", {"command": "echo é"}, "other")
        self.unfit("Bash", {"command": "ls", "dangerouslyDisableSandbox": True}, "other")
        self.unfit("Bash", {"command": "ls", "novo": 1}, "other")
        self.unfit("Bash", {"command": ["ls"]}, "other")
        self.unfit("Bash", {"command": ""}, "other")
        self.unfit("Bash", {"questions": []}, "other")
        self.unfit("Edit", {"file_path": "/p/a", "old_string": "a", "new_string": "b", "replace_all": True}, "other")
        self.unfit("Edit", {"file_path": "p/a", "old_string": "a", "new_string": "b"}, "other")
        self.unfit("Edit", {"file_path": "/p/a\nb", "old_string": "a", "new_string": "b"}, "other")
        self.unfit("Edit", {"file_path": "/p/a", "old_string": 5, "new_string": "b"}, "other")
        self.unfit("Write", {"file_path": "/" + "d/" * 300 + "f", "content": ""}, "long")
        self.unfit("Write", {"file_path": "/p/a"}, "other")

    def test_too_long_says_that_it_is_not_all(self):
        lines = lambda tool, **given: w.perm_view(tool, given)[1]["lines"]
        self.assertEqual(lines("Bash", command="ls\n" * 13 + "ls"), "Samo početak, ukupno 14 redaka")
        self.assertEqual(lines("Bash", command="ls\n" * 21 + "ls", run_in_background=True), "Radi u pozadini · Samo početak, ukupno 22 retka")
        self.assertEqual(lines("Bash", command="echo " + "x" * 400), "Samo početak")
        self.assertEqual(lines("Write", file_path="/p/n", content="a\n" * 40), "+40 · sadržaj nije prikazan")
        self.assertEqual(lines("Edit", file_path="/p/n", old_string="b\nc", new_string="a\n" * 40), "+40 −2 · sadržaj nije prikazan")
        # A long path to a file that is there: its path is the reason, but writing over it is still not allowed.
        old = self.home + "/" + "./" * 300 + "old.txt"
        open(old, "w").close()
        self.assertEqual(w.perm_view("Write", {"file_path": old, "content": "x"})[1]["why"], "other")
        far = "/" + "d/" * 300 + "f"
        self.assertEqual(w.perm_view("Write", {"file_path": far, "content": "x"})[1]["why"], "long")
        self.assertEqual(w.perm_view("Write", {"file_path": far, "content": "x\u200b"})[1]["why"], "other")
        self.assertEqual(w.perm_view("Edit", {"file_path": far, "old_string": "a", "new_string": "x\u200b"})[1]["why"], "other")
        # Long, but with something that cannot be seen: never allowed.
        for odd in ("\u200b", "\x1b", "\u202e"):
            self.assertEqual(w.perm_view("Bash", {"command": "ls\n" * 20 + "ls" + odd})[1]["why"], "other")
            self.assertEqual(w.perm_view("Write", {"file_path": "/p/n", "content": "a\n" * 9000 + odd})[1]["why"], "other")

    def test_the_sandbox_switch_off_may_be_false(self):
        p = self.bash(dangerouslyDisableSandbox=False)
        a = self.asked()
        self.assertTrue(a["perm"]["fits"])
        os.remove(self.file)
        self.silent(p)

    def test_the_command_is_kept_as_it_is(self):
        odd = "echo *.tmp _a_ **b** `c` [d](e) > f\n# \"x\" '$HOME'  y"
        p = self.bash(odd)
        a = self.asked()
        self.assertEqual(a["perm"]["text"], odd)
        os.remove(self.file)
        self.silent(p)

    def test_two_requests_of_one_session_answer_only_the_shown_one(self):
        a_hook = self.bash("rm -rf x")
        a = self.asked()
        b_hook = self.bash("ls")
        b = self.asked(a["id"])
        self.silent(a_hook)  # the older one gave way
        # An answer meant for the old card goes nowhere, and it does not touch the new one.
        self.assertIn("više ne čeka", self.reply("ask:" + a["id"], "Dozvoli"))
        self.assertEqual(os.listdir(self.asks), [SID + ".json"])
        self.assertIsNone(b_hook.poll())
        self.decided(b_hook, b["id"], "Dozvoli", ALLOW)

    def test_other_sessions_do_not_mix(self):
        a_hook = self.bash("rm -rf x")
        a = self.asked()
        b_hook = self.hook(tool="Bash", given={"command": "ls"}, sid=SID2)
        for _ in range(100):
            if os.path.exists(self.asks + SID2 + ".json"):
                break
            time.sleep(0.02)
        with open(self.asks + SID2 + ".json") as f:
            b = json.load(f)
        self.decided(b_hook, b["id"], "Dozvoli", ALLOW, [SID + ".json"])
        self.assertIsNone(a_hook.poll())
        os.remove(self.file)
        self.silent(a_hook)

    def test_watch_shows_a_permission(self):
        p = self.bash()
        a = self.asked()
        got = w.read_ask(SID, True, a["at"] + 300, a["at"] + 400)
        self.assertEqual((got["to"], got["options"], got["ask"], got["perm"]["text"]), ("ask:" + a["id"], ["Dozvoli", "Odbij"], "Želi pokrenuti naredbu", PUSH))
        os.remove(self.file)
        self.silent(p)

    def test_watch_offers_all_for_too_long_and_only_to_refuse_the_rest(self):
        p = self.bash("echo " + "x" * 400)
        a = self.asked()
        got = w.read_ask(SID, True, a["at"] + 300, a["at"] + 400)
        self.assertEqual((got.get("to"), got.get("options"), got["ask"]), ("ask:" + a["id"], ["Dozvoli", "Odbij"], "Želi pokrenuti naredbu"))
        self.assertEqual(got["perm"]["fits"], False)
        os.remove(self.file)
        self.silent(p)
        p = self.bash("ls\x1b")
        a = self.asked()
        got = w.read_ask(SID, True, a["at"] + 300, a["at"] + 400)
        self.assertEqual((got.get("to"), got["ask"], got["perm"]["text"]), ("ask:" + a["id"], "Ovo otvori u Claudeu", ""))
        os.remove(self.file)
        self.silent(p)

    def test_watch_does_not_trust_a_file_that_offers_odd_answers(self):
        os.makedirs(self.asks)
        base = {"id": "a" * 32, "at": 1000, "question": "Želi pokrenuti naredbu", "perm": {"kind": "bash", "text": "ls", "fits": True, "why": "", "lines": "", "limit": w.PERM_LINES}}
        for odd in (["Dozvoli", "Odbij", "Drugo"], ["Dozvoli"], ["Odbij"], ["Dopusti jednom", "Odbij"], ["Crvena", "Odbij"]):
            with open(self.file, "w") as f:
                json.dump(dict(base, options=odd), f)
            self.assertEqual(w.read_ask(SID, True, 1100, 1200).get("to"), None, odd)
        with open(self.file, "w") as f:  # says itself that it does not fit, yet offers to allow
            json.dump(dict(base, options=["Dozvoli", "Odbij"], perm=dict(base["perm"], fits=False)), f)
        self.assertEqual(w.read_ask(SID, True, 1100, 1200).get("to"), None)

    def test_a_new_request_is_a_new_card(self):
        """The card's key has the request in it, so what was open for the old one is not open for the new."""
        sessions = self.home + "/sessions/"
        os.makedirs(sessions)
        self.addCleanup(setattr, w, "SESSIONS", w.SESSIONS)
        w.SESSIONS = sessions
        path = sessions + "s.json"
        keys, last = [], None
        for cmd in ("ls", "rm x"):
            self.bash(cmd)
            a = self.asked(last)
            last = a["id"]
            with open(path, "w") as f:
                json.dump({"pid": os.getpid(), "sessionId": SID, "kind": "interactive", "status": "waiting", "statusUpdatedAt": a["at"], "cwd": "/p", "name": "h-102"}, f)
            _, needs, _ = w.read_sessions([path, self.file], a["at"] + 100)
            (k, job), = needs.items()
            keys.append(k)
            self.assertEqual((job["to"], job["perm"]["text"]), ("ask:" + a["id"], cmd))
        self.assertNotEqual(keys[0], keys[1])


def back(rows):
    """The text a card's rows say: a row with the mark goes on in the next one, any other ends the line."""
    out = ""
    for r in rows:
        out += r[:-1] if r.endswith(w.PERM_MORE) else r + "\n"
    return out[:-1]


class Waiting(Base):
    """What the card of a permission is, while its session stays in one waiting (same statusUpdatedAt)."""

    def session(self, at, status="waiting"):
        sessions = self.home + "/sessions/"
        os.makedirs(sessions, exist_ok=True)
        self.addCleanup(setattr, w, "SESSIONS", w.SESSIONS)
        w.SESSIONS = sessions
        self.addCleanup(w.perms.clear)
        path = sessions + "s.json"
        with open(path, "w") as f:
            json.dump({"pid": os.getpid(), "sessionId": SID, "kind": "interactive", "status": status, "statusUpdatedAt": at, "cwd": "/p", "name": "h-102"}, f)
        return path

    def needs(self, path, now):
        files = [path] + ([self.file] if os.path.exists(self.file) else [])
        return w.read_sessions(files, now)[1]

    def test_claude_is_called_claude_in_the_terminal_and_in_the_desktop(self):
        self.bash("ls")
        a = self.asked()
        path = self.session(a["at"])
        (_, j), = self.needs(path, a["at"] + 50).items()
        self.assertEqual((j["app"], j["name"]), ("terminal", "Claude"))
        with open(path) as f:
            d = json.load(f)
        with open(path, "w") as f:
            json.dump(dict(d, entrypoint="claude-desktop"), f)
        (_, j), = self.needs(path, a["at"] + 50).items()
        self.assertEqual((j["app"], j["name"]), ("claude", "Claude"))

    def test_a_new_request_in_the_same_waiting_is_a_new_card_even_when_late(self):
        self.bash("ls")
        a = self.asked()
        path = self.session(a["at"])
        (ka, ja), = self.needs(path, a["at"] + 50).items()
        self.bash("rm x")
        b = self.asked(a["id"])
        with open(self.file) as f:
            late = json.load(f)
        late["at"] = a["at"] + 60000  # a minute into the same waiting: not "near" any more
        with open(self.file, "w") as f:
            json.dump(late, f)
        (kb, jb), = self.needs(path, a["at"] + 61000).items()
        self.assertNotEqual(ka, kb)
        self.assertEqual((jb["to"], jb["perm"]["text"]), ("ask:" + b["id"], "rm x"))

    def test_answered_or_timed_out_is_the_same_card_not_a_new_alert(self):
        p = self.bash("ls")
        a = self.asked()
        path = self.session(a["at"])
        (ka, _), = self.needs(path, a["at"] + 50).items()
        self.decided(p, a["id"], "Dozvoli", ALLOW)  # answered: the hook took the file away
        (kb, jb), = self.needs(path, a["at"] + 900).items()
        self.assertEqual(kb, ka, "no new alert for the same request")
        self.assertEqual((jb.get("to"), jb.get("options"), jb["perm"]["text"]), (None, None, "ls"), "only to open")
        self.assertEqual(self.needs(path, a["at"] + 2000).keys(), {ka}, "still the same shortly after")
        (kc, jc), = self.needs(path, a["at"] + 10000).items()  # still waiting after the grace: an ordinary new alert
        self.assertEqual((kc, "perm" in jc, jc.get("to")), ("cc:%s:%s" % (SID, a["at"]), False, None))

    def test_a_request_that_waits_on_is_not_hidden_by_the_memory(self):
        p = self.bash("ls A")
        a = self.asked()
        path = self.session(a["at"])
        self.needs(path, a["at"] + 50)
        pb = self.bash("ls B")  # B takes the place of A in the file, while A still waits in Claude
        b = self.asked(a["id"])
        (kb, jb), = self.needs(path, a["at"] + 100).items()
        self.assertEqual((jb["perm"]["text"], jb["to"]), ("ls B", "ask:" + b["id"]))
        self.decided(pb, b["id"], "Dozvoli", ALLOW)  # Damir allows B; A is still waiting
        self.assertEqual(len(self.needs(path, a["at"] + 900)), 1)
        (k2, j2), = self.needs(path, a["at"] + 8000).items()
        self.assertEqual(("perm" in j2, k2), (False, "cc:%s:%s" % (SID, a["at"])), "A is not left out of sight")

    def test_a_question_file_with_another_id_does_not_carry_the_old_perm(self):
        self.bash("ls A")
        a = self.asked()
        path = self.session(a["at"])
        self.needs(path, a["at"] + 50)
        os.remove(self.file)
        with open(self.file, "w") as f:
            json.dump({"id": "q1", "at": a["at"] + 1000, "question": "Koji?", "options": ["a", "b"]}, f)
        (k, j), = self.needs(path, a["at"] + 1100).items()
        self.assertEqual(("perm" in j, j.get("to")), (False, "ask:q1"))
        with open(self.file, "w") as f:  # a question of a later moment of the same waiting: not shown, and it does not bring ls A back
            json.dump({"id": "q2", "at": a["at"] + 30000, "question": "Koji?", "options": ["a", "b"]}, f)
        (k, j), = self.needs(path, a["at"] + 31000).items()
        self.assertEqual(("perm" in j, j.get("to")), (False, None))
        os.remove(self.file)  # nor does its end
        (k, j), = self.needs(path, a["at"] + 31100).items()
        self.assertEqual((k.count(":"), "perm" in j), (2, False))

    def test_a_file_that_goes_while_it_is_read_keeps_the_card(self):
        self.bash("ls A")
        a = self.asked()
        path = self.session(a["at"])
        before = list(self.needs(path, a["at"] + 50))
        os.remove(self.file)  # still in the list of files, like when the hook ends between the two
        self.assertEqual(list(w.read_sessions([path, self.file], a["at"] + 2000)[1]), before)

    def test_a_huge_command_is_decided_fast(self):
        import time
        for text in ("x" * 120000, "ab " * 40000 + "c", "x" * 60000 + "\n" + "y" * 60000):
            t = time.monotonic()
            v = w.perm_view("Bash", {"command": text})[1]
            self.assertLess(time.monotonic() - t, 0.5)
            self.assertEqual((v["fits"], v["why"]), (False, "long"))

    def test_it_is_forgotten_when_the_waiting_ends_and_does_not_grow(self):
        self.bash("ls")
        a = self.asked()
        path = self.session(a["at"])
        self.needs(path, a["at"] + 50)
        self.assertEqual(list(w.perms), [SID])
        os.remove(self.file)
        self.session(a["at"] + 5000)  # a new waiting, nothing asked: an ordinary card
        (k, j), = self.needs(path, a["at"] + 5100).items()
        self.assertEqual((k.count(":"), "perm" in j), (2, False))
        self.session(a["at"] + 5000, "busy")
        self.needs(path, a["at"] + 5200)
        self.assertEqual(w.perms, {})
        self.bash("ls")
        a = self.asked(a["id"])
        self.session(a["at"])
        self.needs(path, a["at"] + 50)
        os.remove(path)  # the session is gone
        w.read_sessions([], a["at"] + 100)
        self.assertEqual(w.perms, {})

    def test_a_session_file_read_while_it_is_written_is_read_as_it_was(self):
        self.addCleanup(w.last_whole.clear)
        path = self.session(1000, "waiting")
        self.assertEqual(list(w.read_sessions([path], 1100)[0]), ["cc:" + SID])
        with open(path, "w") as f:
            f.write('{"pid": 1, "sessionI')  # Claude rewrites the file in place: half of it is there
        active, needs, idle = w.read_sessions([path], 1200)
        self.assertEqual((list(active), len(needs), idle), (["cc:" + SID], 1, set()), "neither the question nor the turn is lost")

    def test_a_file_cut_in_the_middle_of_a_letter_is_read_as_it_was(self):
        self.addCleanup(w.last_whole.clear)
        path = self.session(1000, "waiting")
        w.read_sessions([path], 1100)
        with open(path, "wb") as f:
            f.write('{"pid": 1, "name": "\u0107'.encode("utf-8").replace(b"\\u0107", "ć".encode())[:-1])  # the first byte of "ć" and no more
        active, needs, idle = w.read_sessions([path], 1200)
        self.assertEqual((list(active), len(needs)), (["cc:" + SID], 1), "the session is not lost")

    def test_a_half_written_file_that_was_never_whole_is_left_out(self):
        self.addCleanup(w.last_whole.clear)
        path = self.session(1000)
        with open(path, "w") as f:
            f.write("{")
        self.assertEqual(w.read_sessions([path], 1100)[:2], ({}, {}))

    def test_what_was_read_of_a_file_that_is_gone_is_forgotten(self):
        self.addCleanup(w.last_whole.clear)
        path = self.session(1000)
        w.read_sessions([path], 1100)
        self.assertEqual(list(w.last_whole), [path])
        os.remove(path)
        w.read_sessions([], 1200)
        self.assertEqual(w.last_whole, {})

    def test_a_card_that_gave_way_is_not_answered(self):
        import io, contextlib
        ask = load("ask")
        os.makedirs(self.asks)
        mine = self.asks + "x.json"
        with open(mine, "w") as f:
            f.write("new")
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            self.assertFalse(ask.deliver(ALLOW, True, mine, "old"))
            self.assertTrue(ask.deliver(ALLOW, True, mine, "new"))
            self.assertTrue(ask.deliver(ALLOW, False, mine, "old"), "a question is as before")
        self.assertEqual(out.getvalue().count("allow"), 2)


class Rows(unittest.TestCase):
    """What is drawn is what is allowed: rows cut by Python, and nothing that two commands could share."""

    def view(self, command, **more):
        return w.perm_view("Bash", dict({"command": command}, **more))[1]

    def test_the_same_look_for_two_commands_never_happens(self):
        a = "rm -rf /home/damir/" + "a" * 60 + " /etc"
        b = "rm -rf /home/damir/" + "a" * 60 + "/etc"
        va, vb = self.view(a), self.view(b)
        self.assertNotEqual(va["rows"], vb["rows"])
        self.assertEqual((back(va["rows"]), back(vb["rows"])), (a, b))
        spaces = self.view("ls" + " " * 150 + "; rm x")
        self.assertEqual((spaces["fits"], spaces["why"]), (False, "other"), "no place to cut that does not hide a space")

    def test_a_real_newline_after_a_full_row_does_not_look_like_a_cut(self):
        full = "x" * w.PERM_COLS
        one, two = self.view(full + "y"), self.view(full + "\ny")
        self.assertNotEqual(one["rows"], two["rows"])
        self.assertEqual((back(one["rows"]), back(two["rows"])), (full + "y", full + "\ny"))
        self.assertTrue(one["rows"][0].endswith(w.PERM_MORE) and not two["rows"][0].endswith(w.PERM_MORE))

    def test_blanks_at_the_end_and_the_mark_itself_never_fit(self):
        for cmd in ("ls ", "ls\n", "ls  \nrm", "ls\nrm ", "echo ↩", "a" * 80 + "↩"):
            v = self.view(cmd)
            self.assertEqual((v["fits"], v["why"]), (False, "other"), repr(cmd))
        self.assertTrue(self.view("ls\n\nrm")["fits"], "an empty line in the middle is seen")
        self.assertEqual(w.perm_view("Edit", {"file_path": "/p/a ", "old_string": "a", "new_string": "b"})[1]["fits"], False)
        self.assertEqual(w.perm_view("Edit", {"file_path": "/p/a b", "old_string": "a", "new_string": "b"})[1]["fits"], True)

    def test_paths_are_cut_the_same_way(self):
        path = "/home/damir/" + "d" * 50 + "/file.py"
        v = w.perm_view("Edit", {"file_path": path, "old_string": "a", "new_string": "b"})[1]
        self.assertEqual((v["fits"], back(v["rows"])), (True, path))
        self.assertTrue(all(len(r) <= w.PERM_COLS for r in v["rows"]))

    def test_writing_that_runs_right_to_left_never_fits(self):
        for ch in ("א", "ا", "١"):  # R, AL, AN
            self.assertEqual(self.view("echo " + ch)["fits"], False, hex(ord(ch)))
            self.assertEqual(w.perm_view("Edit", {"file_path": "/p/" + ch, "old_string": "a", "new_string": "b"})[1]["fits"], False, hex(ord(ch)))
        self.assertTrue(self.view("echo čćžšđ é ü")["fits"])

    def test_random_commands_come_back_exactly_and_never_collide(self):
        rnd = random.Random(7)
        alphabet = ["a", "b", "/", "-", " ", " ", "\n", "é", "日", "x", "↩"]
        seen = {}
        for _ in range(4000):
            text = "".join(rnd.choice(alphabet) for _ in range(rnd.randint(1, 140)))
            v = self.view(text)
            if not v["fits"]:
                self.assertEqual(v["rows"], [])
                continue
            rows = v["rows"]
            self.assertLessEqual(len(rows), w.PERM_LINES)
            self.assertEqual(back(rows), text)
            for r in rows:
                width = sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in r)
                self.assertLessEqual(width, w.PERM_COLS, r)
            shown = "\n".join(rows)
            self.assertEqual(seen.setdefault(shown, text), text, "two commands with one look")

    def test_background_is_said_and_timeout_is_not(self):
        v = self.view("sleep 5", run_in_background=True, timeout=5000)
        self.assertEqual((v["fits"], v["lines"]), (True, "Radi u pozadini"))
        self.assertEqual(self.view("sleep 5", timeout=5000, run_in_background=False)["lines"], "")
        self.assertEqual(self.view("sleep 5", run_in_background="yes")["fits"], False)


def unsee(diff):
    """The two texts a diff says, with its cut rows joined; None as soon as a row is a mark for what was left out."""
    old, new, buf = [], [], ""
    for r in diff:
        if r["k"] not in ("-", "+", " "):
            return None
        more = r["t"].endswith(w.PERM_MORE)
        buf += r["t"][:-1] if more else r["t"]
        if more:
            continue
        if r["k"] in (" ", "-"):
            old.append(buf)
        if r["k"] in (" ", "+"):
            new.append(buf)
        buf = ""
    return "\n".join(old), "\n".join(new)


class Diff(unittest.TestCase):
    """The change of a file on the card (1.62.0): what goes (red), what comes (green), what stays; whole, or no answer from the island."""

    def view(self, old, new, path="/p/a.py", **more):
        return w.perm_view("Edit", dict({"file_path": path, "old_string": old, "new_string": new}, **more))[1]

    def kinds(self, v):
        return [(r["k"], r["t"]) for r in v["diff"]]

    def test_what_goes_and_what_comes_are_said_by_the_row(self):
        v = self.view("if ($a > 0) {", "if ($a > 0 && !$b) {\n    check();")
        self.assertEqual((v["fits"], v["rows"], v["lines"]), (True, ["/p/a.py"], "+2 −1"))
        self.assertEqual(v["diff"], [{"k": "-", "t": "if ($a > 0) {"}, {"k": "+", "t": "if ($a > 0 && !$b) {"}, {"k": "+", "t": "    check();"}])

    def test_unchanged_rows_stay_between_without_a_sign_of_change(self):
        v = self.view("a\nb\nc", "a\nB\nc")
        self.assertEqual(self.kinds(v), [(" ", "a"), ("-", "b"), ("+", "B"), (" ", "c")])
        self.assertEqual(v["lines"], "+1 −1")
        self.assertEqual(self.view("a", "a\nb")["lines"], "+1")
        self.assertEqual(self.view("a\nb", "a")["lines"], "−1")

    def test_the_sign_is_data_not_the_text(self):
        # A line that itself starts with + or − is only its text; the kind of the row is what the card draws.
        v = self.view("+ a\n− b\n- c", "+ a\n− b\n- d")
        self.assertEqual(self.kinds(v), [(" ", "+ a"), (" ", "− b"), ("-", "- c"), ("+", "- d")])
        self.assertEqual(self.kinds(self.view("x", "+ x")), [("-", "x"), ("+", "+ x")])
        self.assertNotEqual(self.view("a\n+ b", "a\nc")["diff"], self.view("a\n  b", "a\nc")["diff"])

    def test_only_what_is_whole_has_an_answer(self):
        for old, new, why in (("a ", "a", "other"), ("a", "a ", "other"), ("a\nb ", "a\nc", "other"), ("a\tb", "a b", "other"), ("a\r\nb", "a\nb", "other"),
                              ("a", "a\x1b[0m", "other"), ("a", "\u202eb", "other"), ("a", "b\u200bc", "other"), ("a", "b\u00a0c", "other"),
                              ("a", "a", "other"), ("x ↩", "y", "other"), ("a", "א", "other"), ("a", "é", "")):
            v = self.view(old, new)
            self.assertEqual((v["fits"], v["why"]), (not why, why), repr((old, new)))
            if why:
                self.assertEqual((v["rows"], v["diff"]), ([], []), "nothing of it is offered")

    def test_a_change_of_the_end_of_the_text_is_not_nothing(self):
        v = self.view("a", "a\n")
        self.assertEqual(self.kinds(v), [(" ", "a"), ("+", "")], "an empty line that comes is a row")
        self.assertEqual(v["lines"], "+1")
        self.assertEqual(self.view("a\n", "a")["diff"][-1], {"k": "-", "t": ""})

    def test_replace_all_has_no_answer(self):
        v = self.view("a", "b", replace_all=True)
        self.assertEqual((v["fits"], v["diff"]), (False, []))
        self.assertTrue(self.view("a", "b", replace_all=False)["fits"])

    def test_path_and_change_share_the_rows_the_card_has(self):
        rows = w.PERM_LINES - 1
        self.assertTrue(self.view("a", "\n".join("n%d" % i for i in range(rows - 1)))["fits"], "one row of path, one that goes, the rest comes")
        v = self.view("a", "\n".join("n%d" % i for i in range(rows)))
        self.assertEqual((v["fits"], v["why"], v["diff"]), (False, "long", []))
        path = "/" + "d" * 50 + "/f.py"  # two rows of path
        self.assertEqual(len(self.view("a", "b", path=path)["rows"]), 2)
        self.assertEqual(self.view("a", "\n".join("n%d" % i for i in range(w.PERM_LINES - 2)), path=path)["fits"], False)

    def test_long_lines_are_cut_and_come_back_exactly(self):
        old, new = "x" * 100, "y" * 20 + "é" * 50
        v = self.view(old, new)
        self.assertTrue(v["fits"])
        self.assertEqual(unsee(v["diff"]), (old, new))
        self.assertEqual({r["k"] for r in v["diff"]}, {"-", "+"})
        for r in v["diff"]:
            self.assertLessEqual(sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in r["t"]), w.PERM_COLS - 2, r)
        v = self.view("日本" * 40, "x")
        self.assertEqual(unsee(v["diff"])[0], "日本" * 40)

    def test_what_is_left_out_is_marked_and_only_what_is_unchanged(self):
        same = ["u%d" % i for i in range(30)]
        v = self.view("\n".join(same + ["old"] + same), "\n".join(same + ["new"] + same))
        self.assertTrue(v["fits"])
        self.assertEqual(self.kinds(v), [("…", "29 nepromijenjenih redaka"), (" ", "u29"), ("-", "old"), ("+", "new"), (" ", "u0"), ("…", "29 nepromijenjenih redaka")])
        one = self.view("a\nb\nc\nd\ne", "a\nb\nX\nd\ne")
        self.assertEqual([r["k"] for r in one["diff"]], [" ", " ", "-", "+", " ", " "], "a stretch of two rows is shown, not marked as left out")
        for n, word in ((3, "nepromijenjena retka"), (4, "nepromijenjena retka"), (5, "nepromijenjenih redaka"), (21, "nepromijenjen redak"), (22, "nepromijenjena retka"), (25, "nepromijenjenih redaka")):
            rows = ["r%d" % i for i in range(n + 1)]
            v = self.view("\n".join(rows + ["a"]), "\n".join(rows + ["b"]))
            self.assertEqual(v["diff"][0], {"k": "…", "t": "%d %s" % (n, word)}, n)

    def test_hidden_marks_in_what_is_left_out_still_stop_it(self):
        same = ["u%d" % i for i in range(30)]
        same[5] = "u\u200b5"
        self.assertFalse(self.view("\n".join(same + ["a"]), "\n".join(same + ["b"]))["fits"])
        same[5] = "u5 "
        self.assertFalse(self.view("\n".join(same + ["a"]), "\n".join(same + ["b"]))["fits"])

    def test_the_shown_text_is_capped_and_is_quick(self):
        big = "\n".join("řádek %d" % i for i in range(20000))  # 120000 characters
        t = time.monotonic()
        v = self.view(big, big.replace("řádek 9999", "x"))
        self.assertLess(time.monotonic() - t, 1.0)
        self.assertEqual((v["fits"], v["why"], v["diff"]), (False, "long", []))
        t = time.monotonic()
        self.view("a\n" * 3000, "b\n" * 3000)
        self.assertLess(time.monotonic() - t, 1.0)
        t = time.monotonic()
        self.view("\n".join("a%d" % (i % 7) for i in range(390)), "\n".join("a%d" % (i % 5) for i in range(390)))
        self.assertLess(time.monotonic() - t, 1.0)

    def test_random_changes_come_back_exactly_when_nothing_is_left_out(self):
        rnd = random.Random(11)
        alphabet = ["a", "b", " ", "+", "-", "−", "é", "日", "x", "\n", "\n"]
        fits = 0
        for _ in range(3000):
            old = "".join(rnd.choice(alphabet) for _ in range(rnd.randint(1, 50)))
            new = "".join(rnd.choice(alphabet) for _ in range(rnd.randint(1, 50)))
            v = self.view(old, new)
            if not v["fits"]:
                continue
            fits += 1
            self.assertLessEqual(len(v["rows"]) + len(v["diff"]), w.PERM_LINES)
            seen = unsee(v["diff"])
            if seen:
                self.assertEqual(seen, (old, new), repr((old, new)))
        self.assertGreater(fits, 100)
