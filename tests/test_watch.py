"""watch.py: what it reads from Orca and Claude Code, and the events it makes of it."""
import datetime, json, os, subprocess, tempfile, time, unittest
from unittest import mock
from otok import DIR, load

w = load("watch")
U1 = "11111111-2222-3333-4444-555555555555"
U2 = "66666666-7777-8888-9999-aaaaaaaaaaaa"
NOW = 1_800_000_000_000


def ps(*worktrees):
    return {"worktrees": list(worktrees)}


def bot_home(bot, *agents):
    return {"bot": bot, "botHome": True, "displayName": bot, "worktreeId": "x::/home/" + bot, "agents": list(agents)}


def agent(sid, state, prompt="Popravi gumb", started=NOW - 60000, **kw):
    return dict(orcaSessionId=sid, state=state, prompt=prompt, stateStartedAt=started, agentType="claude", **kw)


class Plain(unittest.TestCase):
    def test_markdown_is_dropped(self):
        self.assertEqual(w.plain("✅ **Da**, vidi [ovo](#x) i `kod`\n- prvi\n- drugi"), "✅ Da, vidi ovo i kod prvi drugi")

    def test_underscore_inside_a_word_stays(self):
        self.assertEqual(w.plain("_kosi_ __jako__ snake_case foo__bar i `LIVE_DB_X`"), "kosi jako snake_case foo__bar i LIVE_DB_X")

    def test_no_reply_is_empty(self):
        self.assertEqual(w.plain("NO_REPLY"), "")
        for t in (" `NO_REPLY`\n", "_NO_REPLY_", "> NO_REPLY", "\tNO_REPLY\r\n"):
            self.assertEqual(w.plain(t), "")
        self.assertEqual(w.plain(None), "")

    def test_long_text_is_cut(self):
        self.assertLessEqual(len(w.plain("a " * 500)), w.SAID)

    def test_markup_stays_text(self):
        # The island shows it as plain text; here it only must not vanish or grow.
        self.assertIn("<img", w.plain('<img src="https://x.invalid/t">'))


class AskOf(unittest.TestCase):
    def test_card_with_one_question(self):
        q = {"text": "x", "ask": {"questions": [{"prompt": "Koja boja?", "options": [{"label": "Plava (recommended)"}, {"label": "Siva"}]}]}}
        self.assertEqual(w.ask_of(q), ("Koja boja?", ["Plava", "Siva"]))
        self.assertEqual(w.explain({"text": "x", "ask": {"context": "Zašto"}}, "Koja boja?"), "Zašto")
        self.assertEqual(w.explain({"text": "Zašto\n\nKoja?\n- Plava\n- Siva"}, "Koja?").strip(), "Zašto")
        self.assertEqual(w.explain({"text": "Gotovo.\n- a"}, ""), "Gotovo.\n- a")
        self.assertEqual(w.explain(None, ""), "")

    def test_long_answer_is_whole(self):
        a = "Snimanje ekrana i odbrojavanje: kao na Macu, srednji posao"
        self.assertEqual(w.ask_of({"ask": {"questions": [{"prompt": "Što?", "options": [a, "Ne"]}]}})[1], [a, "Ne"])

    def test_two_questions_give_no_buttons(self):
        q = {"ask": {"questions": [{"prompt": "A?", "options": ["1", "2"]}, {"prompt": "B?", "options": ["3"]}]}}
        self.assertEqual(w.ask_of(q), ("", []))

    def test_written_out_question(self):
        t = "Uvod.\n\nŽeliš li oblačić?\n   - Ne (recommended)\n   - Da, za sve"
        self.assertEqual(w.ask_of({"text": t}), ("Želiš li oblačić?", ["Ne", "Da, za sve"]))

    def test_text_after_answers_is_not_an_answer(self):
        t = "Želiš li?\n- Da\n- Ne\nJoš nešto napišem."
        self.assertEqual(w.ask_of({"text": t}), ("", []))

    def test_no_question(self):
        self.assertEqual(w.ask_of(None), ("", []))
        self.assertEqual(w.ask_of({"text": "Gotovo je."}), ("", []))

    def test_at_most_five_buttons(self):
        q = {"ask": {"questions": [{"prompt": "?", "options": [{"label": str(i)} for i in range(9)]}]}}
        self.assertEqual(len(w.ask_of(q)[1]), 5)


class SaidId(unittest.TestCase):
    def test_bot_chat(self):
        self.assertEqual(w.said_id({"key": "bot:Doktor:" + U1, "chat": U1}), U1)

    def test_own_agent_and_its_question(self):
        self.assertEqual(w.said_id({"key": "own:" + U1, "chat": ""}), U1)
        self.assertEqual(w.said_id({"key": "own:%s:%d" % (U1, NOW), "chat": ""}), U1)

    def test_pane_key_is_not_an_address(self):
        self.assertEqual(w.said_id({"key": "own:structured-agent-session-%s:%s" % (U1, U2), "chat": ""}), "")

    def test_bad_chat(self):
        self.assertEqual(w.said_id({"key": "bot:x", "chat": "../../etc"}), "")


class Items(unittest.TestCase):
    def item(self, **kw):
        base = {"uid": "u1", "number": 300, "status": "needs_you", "title": "Boja gumba", "owner": {"name": "Dizajner"},
                "chat": {"id": U1}, "question": {"text": "Koja?\n- Plava\n- Siva"}}
        base.update(kw)
        return base

    def test_needs_you_only(self):
        self.assertEqual(w.read_items([self.item(status="waiting")]), {})

    def test_answerable_card(self):
        (j,) = w.read_items([self.item()]).values()
        self.assertEqual((j["to"], j["options"], j["kind"], j["name"]), (U1, ["Plava", "Siva"], "need", "Dizajner"))
        self.assertTrue(j["about"].startswith("stavku #300"))

    def test_bad_chat_is_not_answerable(self):
        (j,) = w.read_items([self.item(chat={"id": "nije-uuid"})]).values()
        self.assertEqual(j["to"], "")

    def test_new_question_is_new_key(self):
        a = set(w.read_items([self.item()]))
        b = set(w.read_items([self.item(question={"text": "Druga?"})]))
        self.assertNotEqual(a, b)


class Turns(unittest.TestCase):
    def setUp(self):
        p = mock.patch.object(w, "workers", set())  # sessions once given an Orca task would not count as Damir's own
        p.start()
        self.addCleanup(p.stop)

    def test_each_chat_of_a_bot_is_its_own_job(self):
        active, blocked = w.read_turns(ps(bot_home("Doktor", agent(U1, "working"), agent(U2, "working"))), NOW)
        self.assertEqual(len(active), 2)
        self.assertEqual(blocked, {})

    def test_bot_waiting_is_active_and_needs(self):
        active, blocked = w.read_turns(ps(bot_home("Doktor", agent(U1, "waiting"))), NOW)
        self.assertEqual(len(active), 1)
        (j,) = blocked.values()
        self.assertEqual((j["kind"], j["chat"]), ("need", U1))

    def test_worker_under_a_bot_is_not_a_turn(self):
        active, _ = w.read_turns(ps(bot_home("Doktor", agent(U1, "working", parentPaneKey="p"))), NOW)
        self.assertEqual(active, {})

    def test_orca_worker_prompt_is_not_damirs_own(self):
        wt = {"displayName": "x", "worktreeId": "r::/p", "agents": [agent(U1, "working", prompt="You are working inside Orca ...")]}
        active, _ = w.read_turns(ps(wt), NOW)
        self.assertEqual(active, {})


    def test_own_claude_waiting_or_blocked_is_active_and_needs_an_answer(self):
        for state in ("waiting", "blocked"):
            wt = {"displayName": "x", "worktreeId": "r::/p", "agents": [agent(U1, state, started=NOW - 5000)]}
            active, blocked = w.read_turns(ps(wt), NOW)
            self.assertEqual(list(active), ["own:" + U1], state)
            (k, j), = blocked.items()
            self.assertEqual(k, "own:%s:%d" % (U1, NOW - 5000), state)
            self.assertEqual((j["kind"], j["text"]), ("need", "Čeka tvoj odgovor u chatu"), state)

    def test_own_claude_working_is_active_only(self):
        wt = {"displayName": "x", "worktreeId": "r::/p", "agents": [agent(U1, "working")]}
        active, blocked = w.read_turns(ps(wt), NOW)
        self.assertEqual(list(active), ["own:" + U1])
        self.assertEqual(blocked, {})

    def test_own_claude_idle_is_neither(self):
        wt = {"displayName": "x", "worktreeId": "r::/p", "agents": [agent(U1, "idle")]}
        self.assertEqual(w.read_turns(ps(wt), NOW), ({}, {}))


class Seen(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        p = mock.patch.object(w, "SEEN", tmp.name + "/otok/seen.json")
        p.start()
        self.addCleanup(p.stop)

    def test_keys_come_back_after_a_restart(self):
        seen = []
        t = w.Tracker(seen)
        t.mark("a")
        t.mark("b")
        w.save(w.SEEN, seen)
        self.assertEqual(w.load_seen(), ["a", "b"])

    def test_only_the_last_300_are_kept(self):
        seen = []
        t = w.Tracker(seen)
        for i in range(305):
            t.mark("k%d" % i)
        self.assertEqual(seen, ["k%d" % i for i in range(5, 305)])
        w.save(w.SEEN, seen)
        self.assertEqual(w.load_seen(), seen)
        w.save(w.SEEN, ["x%d" % i for i in range(301)])  # a longer file is cut on loading too
        self.assertEqual(w.load_seen(), ["x%d" % i for i in range(1, 301)])

    def test_missing_file_is_empty(self):
        self.assertEqual(w.load_seen(), [])

    def test_broken_file_is_empty(self):
        os.makedirs(os.path.dirname(w.SEEN))
        for text in ("{nije json", "", "null", "5"):
            with open(w.SEEN, "w") as f:
                f.write(text)
            self.assertEqual(w.load_seen(), [], text)


class Watching(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.dir = tmp.name
        p = mock.patch.object(w, "ASKS", tmp.name + "/")
        p.start()
        self.addCleanup(p.stop)

    def spawn(self, *argv):
        p = subprocess.Popen(argv, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        self.addCleanup(lambda: (p.kill(), p.wait()))
        return p

    def pidfile(self, text):
        with open(self.dir + "/pid", "w") as f:
            f.write(str(text))

    def test_true_only_for_a_running_watch_py(self):
        with open(self.dir + "/watch.py", "w") as f:
            f.write("import time\ntime.sleep(30)\n")
        self.pidfile(self.spawn("python3", self.dir + "/watch.py").pid)
        self.assertTrue(w.watching())

    def test_another_process_is_not_watching(self):
        self.pidfile(self.spawn("sleep", "30").pid)
        self.assertFalse(w.watching())

    def test_another_python_process_is_not_watching(self):
        self.pidfile(self.spawn("python3", "-c", "import time; time.sleep(30)").pid)
        self.assertFalse(w.watching())

    def test_a_process_that_ended_is_not_watching(self):
        with open(self.dir + "/watch.py", "w") as f:
            f.write("pass\n")
        p = subprocess.Popen(["python3", self.dir + "/watch.py"])
        p.wait()
        self.pidfile(p.pid)
        self.assertFalse(w.watching())

    def test_no_file_or_rubbish_in_it(self):
        self.assertFalse(w.watching())
        for text in ("", "abc", "12 34", "-1", "99999999999"):
            self.pidfile(text)
            self.assertFalse(w.watching(), text)


class AskQuestions(unittest.TestCase):
    def q(self, **kw):
        return dict({"question": "Koja boja?", "options": ["Plava", "Siva"], "multi": False}, **kw)

    def test_one_to_four_questions_pass(self):
        for n in (1, 4):
            got = w.ask_questions([self.q(question="P%d?" % i) for i in range(n)])
            self.assertEqual([g["options"] for g in got], [["Plava", "Siva"]] * n)
            self.assertEqual(got[-1]["ask"], w.paras("P%d?" % (n - 1), w.ASK))

    def test_no_or_too_many_questions_give_nothing(self):
        self.assertEqual(w.ask_questions([]), [])
        self.assertEqual(w.ask_questions([self.q()] * 5), [])

    def test_not_a_list_gives_nothing(self):
        for x in (None, {}, "x", 3, self.q()):
            self.assertEqual(w.ask_questions(x), [])

    def test_two_to_four_answers_pass(self):
        for n in (2, 4):
            (got,) = w.ask_questions([self.q(options=[str(i + 1) for i in range(n)])])
            self.assertEqual(len(got["options"]), n)

    def test_one_or_five_answers_give_nothing(self):
        for n in (0, 1, 5):
            self.assertEqual(w.ask_questions([self.q(options=[str(i + 1) for i in range(n)])]), [], n)

    def test_bad_answers_give_nothing(self):
        for o in (["a", ""], ["a", 1], ["a", None], "ab", None, ("a", "b")):
            self.assertEqual(w.ask_questions([self.q(options=o)]), [], repr(o))

    def test_bad_question_or_multi_gives_nothing(self):
        for kw in ({"question": ""}, {"question": 5}, {"question": None}, {"multi": 1}, {"multi": "true"}, {"multi": None}):
            self.assertEqual(w.ask_questions([self.q(**kw)]), [], repr(kw))
        bad = self.q()
        del bad["multi"]
        self.assertEqual(w.ask_questions([bad]), [])
        bad = self.q()
        del bad["question"]
        self.assertEqual(w.ask_questions([bad]), [])

    def test_one_bad_question_spoils_the_whole_list(self):
        self.assertEqual(w.ask_questions([self.q(), self.q(options=["a"]), self.q()]), [])
        self.assertEqual(w.ask_questions([self.q(), "nije pitanje"]), [])

    def test_best_must_be_a_number(self):
        for best, want in ((1, 1), (0, 0), (True, -1), (False, -1), ("1", -1), (None, -1), (1.5, -1)):
            (got,) = w.ask_questions([self.q(best=best)])
            self.assertEqual(got["best"], want, repr(best))
        (got,) = w.ask_questions([self.q()])
        self.assertEqual(got["best"], -1)

    def test_notes_are_cut_to_the_number_of_answers(self):
        (got,) = w.ask_questions([self.q(notes=["a", "b", "c", "d"])])
        self.assertEqual(got["notes"], ["a", "b"])
        (got,) = w.ask_questions([self.q(notes=["a"])])
        self.assertEqual(got["notes"], ["a"])
        (got,) = w.ask_questions([self.q(notes="a")])
        self.assertEqual(got["notes"], [])


class Track(unittest.TestCase):
    def setUp(self):
        self.t = w.Tracker([])

    def job(self, key, chat=U1, **kw):
        return dict({"key": key, "chat": chat, "since": NOW - 1000, "name": "Doktor", "app": "orca"}, **kw)

    def test_first_reading_is_quiet(self):
        changed, events = self.t.update({"bot:a": self.job("bot:a")}, {}, {}, NOW)
        self.assertTrue(changed)
        self.assertEqual(events, [])

    def test_start_then_done(self):
        self.t.update({}, {}, {}, NOW)
        _, ev = self.t.update({"bot:a": self.job("bot:a")}, {}, {}, NOW)
        self.assertEqual([e["k"] for e in ev], ["start"])
        _, ev = self.t.update({}, {}, {}, NOW + 5000)
        self.assertEqual([e["k"] for e in ev], ["done"])
        self.assertEqual(ev[0]["job"]["ms"], 6000)

    def test_turn_ending_in_a_question_is_not_done(self):
        self.t.update({"bot:a": self.job("bot:a")}, {}, {}, NOW)
        need = {"ask:1": self.job("ask:1", kind="need")}
        _, ev = self.t.update({}, need, {}, NOW + 1000)
        self.assertEqual([e["k"] for e in ev], ["alert"])

    def test_claude_session_done_only_when_idle(self):
        self.t.update({"cc:1": self.job("cc:1", chat="")}, {}, {}, NOW, set())
        _, ev = self.t.update({}, {}, {}, NOW + 1000, set())  # file gone, not idle: killed
        self.assertEqual(ev, [])

    def test_seen_question_stays_away(self):
        self.t.seen.append("ask:1")
        self.t.update({}, {}, {}, NOW)
        _, ev = self.t.update({}, {"ask:1": self.job("ask:1", kind="need")}, {}, NOW)
        self.assertEqual(ev, [])

    def test_failed_worker_is_an_error(self):
        self.t.update({}, {}, {}, NOW)
        work = {"work:1": self.job("work:1", chat="", state="failed", since=NOW - 1000)}
        _, ev = self.t.update({}, {}, work, NOW)
        self.assertEqual((ev[0]["k"], ev[0]["job"]["kind"]), ("alert", "error"))

    def test_old_failure_is_not_news(self):
        self.t.update({}, {}, {}, NOW)
        work = {"work:1": self.job("work:1", chat="", state="failed", since=NOW - 2 * w.DAY)}
        _, ev = self.t.update({}, {}, work, NOW)
        self.assertEqual(ev, [])

    def test_turn_keeps_its_start(self):
        self.t.update({"bot:a": self.job("bot:a", since=NOW - 9000)}, {}, {}, NOW)
        self.t.update({"bot:a": self.job("bot:a", since=NOW)}, {}, {}, NOW + 1)
        self.assertEqual(self.t.active["bot:a"]["since"], NOW - 9000)

    def test_new_reply_is_reported(self):
        self.t.update({"bot:a": self.job("bot:a", said="prvo")}, {}, {}, NOW)
        changed, ev = self.t.update({"bot:a": self.job("bot:a", said="drugo")}, {}, {}, NOW)
        self.assertTrue(changed)
        self.assertEqual(ev, [])


class ToldTopic(unittest.TestCase):
    def test_damirs_message_is_never_told(self):
        self.assertEqual(w.told_topic("ali izgubili smo klik"), "")
        self.assertEqual(w.told_topic("popravi gumb na početnoj", "popravi gumb"), "")

    def test_mail_and_chat_title(self):
        self.assertEqual(w.told_topic("──── From: X\nSubject: Re: Pregled otoka\n"), "Pregled otoka")
        self.assertEqual(w.told_topic("nastavi", "Prijava i uloge"), "Prijava i uloge")
        self.assertEqual(w.told_topic("nastavi", "Claude Code", ("Claude Code",)), "")

    def test_a_subject_cut_by_orca_ends_with_a_whole_word(self):
        # Orca gives a prompt as one line of at most 200 characters: the subject runs into the letter and stops anywhere.
        def cut(subject, length):
            head, end = "──── From: ", " ──── Subject: " + subject
            return head + "X" * (length - len(head) - len(end)) + end
        said = "H-102: operacija dotjerana, 27/27 prolazi Dotjerao sam"
        self.assertEqual(w.topic(cut(said + " dvij", 200)), said + "…")
        self.assertEqual(w.topic(cut(said, 199)), said + "…")  # the cut fell on a space, which is gone: the last word is whole
        self.assertEqual(w.topic(cut(said, 198)), said)  # shorter than the cut: all of it
        self.assertEqual(w.topic(cut("a" * 50, 200)), "a" * 50 + "…")  # one long word stays
        self.assertEqual(w.told_topic(cut(said + " dvij", 200)), said + "…")

    def test_a_whole_subject_stays_as_it_is(self):
        self.assertEqual(w.topic("──── From: X ──── Subject: Pregled otoka gotov"), "Pregled otoka gotov")
        self.assertEqual(w.topic("──── From: X\nSubject: Pregled otoka\n" + "tekst " * 60), "Pregled otoka")

    def test_an_item_title_is_cut_only_without_its_closing_quote(self):
        def item(end, length):
            return "[Orca: " + "x" * (length - 7 - len(end)) + end
        for length in (198, 199, 200):
            self.assertEqual(w.topic(item(' (item 3 "Pregled otoka gotov"', length)), "Pregled otoka gotov")
        self.assertEqual(w.topic(item(' (item 3 "Pregled otoka got', 200)), "Pregled otoka…")

    def test_the_mark_of_an_image_is_not_in_a_title(self):
        self.assertEqual(w.topic("[Image #1] idemo na otok"), "idemo na otok")
        self.assertEqual(w.topic("vidi [Image #2] i [Image #13] ovo"), "vidi i ovo")
        self.assertEqual(w.topic("[Image #1]"), "Slika")
        self.assertEqual(w.topic("[Image #1] [Image #2]"), "Slika")
        self.assertEqual(w.topic(""), "")
        self.assertEqual(w.topic("popravi [Image] i polje[1]"), "popravi [Image] i polje[1]")
        self.assertEqual(w.told_topic("nastavi", "[Image #1] Pilula skače"), "Pilula skače")
        self.assertEqual(w.told_topic("[Image #1] zašto ovo", "[Image #1] zašto"), "")  # still his own message


def use(name, **given):
    """A turn of Claude that calls one tool"""
    return json.dumps({"type": "assistant", "message": {"content": [{"type": "tool_use", "id": "t1", "name": name, "input": given}]}})


def prompt(text="Napravi to"):
    return json.dumps({"type": "user", "message": {"content": text}})


def plan(*steps, **kw):
    return use("mcp__ccd_turn__update_plan", items=[{"content": t, "status": s} for t, s in steps], **kw)


class Doing(unittest.TestCase):
    """1.71.0: what a Claude session does now (a sign) and where in its plan it is; never what is in a command or a file."""

    def write(self, lines, end="\n"):
        f = tempfile.NamedTemporaryFile("w", suffix=".jsonl", delete=False)
        f.write("\n".join(lines) + end)
        f.close()
        self.addCleanup(os.unlink, f.name)
        return f.name

    def doing(self, *lines):
        return w.file_doing(self.write(lines))[0]

    def test_the_sign_follows_the_last_tool(self):
        for name, given, sign in (
            ("Edit", {"file_path": "/a/b.py"}, "write"), ("Write", {"file_path": "/a/b.py"}, "write"),
            ("MultiEdit", {"file_path": "/a/b.py"}, "write"), ("NotebookEdit", {"notebook_path": "/a/b.ipynb"}, "write"),
            ("Read", {"file_path": "/a/b.py"}, "read"), ("Grep", {"pattern": "x"}, "read"), ("Glob", {"pattern": "*"}, "read"),
            ("WebSearch", {"query": "x"}, "read"), ("WebFetch", {"url": "https://x.y"}, "read"),
            ("Bash", {"command": "make build"}, "run"), ("Bash", {"command": "rm -rf build"}, "run"),
        ):
            with self.subTest(name=name, given=given):
                self.assertEqual(self.doing(prompt(), use(name, **given)), sign)

    def test_a_shell_command_that_only_reads_is_looking(self):
        for cmd in ("grep -n foo *.py", "rg foo | head -5", "cat a.txt", "sed -n 1,20p a.py", "ls -la", "find . -name '*.qml'", "wc -l a.py",
                    "git log --oneline -5", "git show HEAD", "git diff", "git status --short", "cd /tmp/x && grep -rn a . | wc -l", "tail -n 20 log"):
            with self.subTest(cmd=cmd):
                self.assertEqual(self.doing(prompt(), use("Bash", command=cmd)), "read")
        for cmd in ("sed -i s/a/b/ a.py", "git commit -m x", "git push", "echo a > b.txt", "cat a | tee b", "ls && rm a", "grep a b; make"):
            with self.subTest(cmd=cmd):
                self.assertEqual(self.doing(prompt(), use("Bash", command=cmd)), "run")

    def test_a_command_that_writes_or_runs_through_a_reading_tool_is_not_looking(self):
        for cmd in ("find . -name '*.pyc' -delete", "find . -type f -exec rm {} +", "find . -execdir sh -c x ;", "find . -ok rm {} ;", "find . -fprint out.txt",
                    "git branch new-branch", "git branch -d old", "git branch -D old", "git branch -m a b", "git branch --set-upstream-to=origin/x",
                    "sort -o out.txt in.txt", "sort -ro out.txt in.txt", "sort --output=out.txt in.txt", "sort in.txt -ofile"):
            with self.subTest(cmd=cmd):
                self.assertEqual(self.doing(prompt(), use("Bash", command=cmd)), "run")
        for cmd in ("find . -name '*.py' -print", "find src -type f | wc -l", "git branch", "git branch -a", "git branch --show-current", "git branch -vv",
                    "git branch --list 'damir/*'", "git branch --contains abc123", "sort -u names.txt", "sort -k2 -n data | uniq -c"):
            with self.subTest(cmd=cmd):
                self.assertEqual(self.doing(prompt(), use("Bash", command=cmd)), "read")

    def test_a_test_run_is_testing(self):
        for cmd in ("python3 -B -m unittest discover -s tests", "pytest -q", "cd x && QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/a.qml",
                    "php artisan test --compact", "cargo test", "pnpm run test"):
            with self.subTest(cmd=cmd):
                self.assertEqual(self.doing(prompt(), use("Bash", command=cmd)), "test")

    def test_another_tool_keeps_the_sign_and_a_new_message_takes_it(self):
        self.assertEqual(self.doing(prompt(), use("Edit", file_path="/a"), use("TaskCreate", subject="x"), use("mcp__x__y")), "write")
        self.assertEqual(self.doing(prompt(), use("Edit", file_path="/a"), prompt("Dalje")), "")
        self.assertEqual(self.doing(), "")

    def test_a_helper_agent_is_not_the_session(self):
        side = json.loads(use("Edit", file_path="/a"))
        side["isSidechain"] = True
        self.assertEqual(self.doing(prompt(), use("Read", file_path="/a"), json.dumps(side)), "read")

    def test_steps_come_from_the_plan(self):
        path = self.write([prompt(), plan(("Plan", "completed"), ("Test", "completed"), ("Pokrenuti testove", "in_progress"), ("a", "pending"), ("b", "pending"), ("c", "pending"))])
        self.assertEqual(w.file_doing(path)[1], {"n": 3, "of": 6, "text": "Pokrenuti testove"})

    def test_advance_done_and_start_move_the_step(self):
        base = plan(("A", "in_progress"), ("B", "pending"), ("C", "pending"))
        for later, n, text in ((use("mcp__ccd_turn__update_plan", advance=True), 2, "B"),
                               (use("mcp__ccd_turn__update_plan", advance=True) + "\n" + use("mcp__ccd_turn__update_plan", advance=True), 3, "C"),
                               (use("mcp__ccd_turn__update_plan", done=[1], start=3), 3, "C"),
                               (use("mcp__ccd_turn__update_plan", done=[1, 2]), 3, "C")):
            with self.subTest(n=n):
                path = self.write([prompt(), base, later])
                self.assertEqual(w.file_doing(path)[1], {"n": n, "of": 3, "text": text})

    def test_a_todo_list_is_a_plan_too(self):
        todos = [{"content": "Prvo", "status": "completed", "activeForm": "Radim prvo"}, {"content": "Drugo", "status": "in_progress", "activeForm": "Radim drugo"}, {"content": "Treće", "status": "pending", "activeForm": "Radim treće"}]
        self.assertEqual(w.file_doing(self.write([prompt(), use("TodoWrite", todos=todos)]))[1], {"n": 2, "of": 3, "text": "Drugo"})

    def test_a_new_message_clears_the_steps_and_one_step_is_not_shown(self):
        lines = [prompt(), plan(("A", "in_progress"), ("B", "pending"))]
        self.assertEqual(w.file_doing(self.write(lines))[1]["of"], 2)
        self.assertIsNone(w.file_doing(self.write(lines + [prompt("Nešto drugo")]))[1])
        self.assertIsNone(w.file_doing(self.write([prompt(), plan(("Jedino", "in_progress"))]))[1])
        self.assertIsNone(w.file_doing(self.write([prompt(), plan(("A", "completed"), ("B", "completed"))]))[1])

    def test_nothing_of_a_command_or_a_file_is_told(self):
        path = self.write([prompt(), use("Bash", command="curl -H 'Authorization: tajna123' https://x"), use("Edit", file_path="/home/damir/.env", new_string="LOZINKA=abc")])
        self.assertNotIn("tajna123", json.dumps(w.file_doing(path)))
        self.assertNotIn("LOZINKA", json.dumps(w.file_doing(path)))

    def test_the_plan_far_from_the_end_is_found_and_only_what_was_added_is_read(self):
        filler = json.dumps({"type": "assistant", "message": {"content": [{"type": "text", "text": "x" * 1000}]}})
        path = self.write([prompt(), plan(("A", "completed"), ("Daleko", "in_progress"), ("C", "pending"))] + [filler] * 3000)  # 3 MB after it
        self.assertEqual(w.file_doing(path)[1], {"n": 2, "of": 3, "text": "Daleko"})
        with open(path, "a") as f:
            f.write(use("Edit", file_path="/a") + "\n")
        before = w.doing_state[path]["pos"]
        with mock.patch.object(w, "take_turns", wraps=w.take_turns) as taken:
            self.assertEqual(w.file_doing(path), ("write", {"n": 2, "of": 3, "text": "Daleko"}, 0))
        self.assertEqual(len(taken.call_args[0][1]), os.stat(path).st_size - before, "samo dodano je pročitano")
        self.assertEqual(w.doing_state[path]["pos"], os.stat(path).st_size)

    def test_a_plan_older_than_what_is_read_the_first_time_is_not_shown(self):
        filler = json.dumps({"type": "assistant", "message": {"content": [{"type": "text", "text": "x" * 1000}]}})
        path = self.write([prompt(), plan(("A", "in_progress"), ("B", "pending"))] + [filler] * 5000)  # 5 MB after it
        self.assertIsNone(w.file_doing(path)[1])

    def test_half_a_line_waits_for_the_rest(self):
        path = self.write([prompt(), use("Read", file_path="/a")])
        self.assertEqual(w.file_doing(path)[0], "read")
        whole = use("Edit", file_path="/a")
        with open(path, "a") as f:
            f.write(whole[:30])
        self.assertEqual(w.file_doing(path)[0], "read")
        with open(path, "a") as f:
            f.write(whole[30:] + "\n")
        self.assertEqual(w.file_doing(path)[0], "write")

    def test_a_shorter_or_replaced_file_is_read_again(self):
        path = self.write([prompt(), use("Edit", file_path="/a"), use("Edit", file_path="/b")])
        self.assertEqual(w.file_doing(path)[0], "write")
        with open(path, "w") as f:
            f.write(prompt() + "\n" + use("Grep", pattern="x") + "\n")
        self.assertEqual(w.file_doing(path)[0], "read")

    def test_a_strange_file_is_no_sign_and_no_steps(self):
        self.assertEqual(w.file_doing("/nema/ovoga.jsonl"), ("", None, 0))
        self.assertEqual(w.file_doing(""), ("", None, 0))
        odd = ['[1,2]', '"x"', 'null', '{"type":"assistant","message":5}', '{"type":"assistant","message":{"content":[7,null,{"type":"tool_use","name":5,"input":3}]}}',
               '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"mcp__a__update_plan","input":{"items":"x","done":"y","start":{}}}]}}',
               use("TodoWrite", todos=[1, None, {"status": 5}]), '{pokvaren', ""]
        self.assertEqual(w.file_doing(self.write(odd)), ("", None, 0))

    def result(self, ident, error=False):
        return json.dumps({"type": "user", "message": {"content": [{"type": "tool_result", "tool_use_id": ident, "is_error": error, "content": "ok"}]}})

    def use_id(self, ident, name, **given):
        return json.dumps({"type": "assistant", "message": {"content": [{"type": "tool_use", "id": ident, "name": name, "input": given}]}})

    def made(self, *lines):
        return w.file_doing(self.write(lines))[2]

    def test_a_pull_request_made_by_the_session_is_counted_when_the_result_comes(self):
        create = self.use_id("a", "Bash", command="git push -u origin x && gh pr create --draft --title T --body B")
        self.assertEqual(self.made(prompt(), create, self.result("a")), 1)
        self.assertEqual(self.made(prompt(), create), 0, "poziv koji još traje ne troši pitanje")
        self.assertEqual(self.made(prompt(), create, self.result("a", error=True)), 0, "ni onaj koji nije uspio")
        self.assertEqual(self.made(prompt(), create, self.result("a"), self.use_id("b", "Bash", command="gh pr create -t U"), self.result("b")), 2)
        self.assertEqual(self.made(prompt(), self.use_id("c", "Bash", command="gh pr view 5"), self.result("c")), 0, "samo gh pr create")
        self.assertEqual(self.made(prompt(), create, self.result("a"), prompt("Dalje")), 1, "nova poruka ne vraća brojač na 0 (1.71.0)")

    def test_a_pull_request_in_the_same_reading_as_a_new_message_is_the_second(self):
        c1 = self.use_id("a", "Bash", command="gh pr create --title A")
        c2 = self.use_id("b", "Bash", command="gh pr create --title B")
        self.assertEqual(self.made(prompt(), c1, self.result("a"), prompt("Još jedan"), c2, self.result("b")), 2, "1 pa 1 bi bilo isto: sad je 2")

    def test_a_call_that_is_still_running_at_a_new_message_is_counted_when_its_answer_comes(self):
        create = self.use_id("a", "Bash", command="gh pr create --title A")
        path = self.write([prompt(), create, prompt("Nova poruka")])
        self.assertEqual(w.file_doing(path)[2], 0)
        with open(path, "a") as f:
            f.write(self.stamped(self.result("a"), 5) + "\n")
        self.assertEqual(w.file_doing(path)[2], 1, "poziv koji je trajao preko nove poruke")

    def stamped(self, line, ago):
        d = json.loads(line)
        d["timestamp"] = datetime.datetime.fromtimestamp(time.time() - ago, datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")
        return json.dumps(d)

    def test_a_pull_request_from_before_is_not_new_when_a_session_is_read_the_first_time(self):
        c1 = self.use_id("a", "Bash", command="gh pr create --title A")
        old = [self.stamped(c1, 3600), self.stamped(self.result("a"), 3599)]
        self.assertEqual(self.made(prompt(), *old), 0, "stari PR ne pokreće pitanje")
        fresh = [self.stamped(c1, 20), self.stamped(self.result("a"), 10)]
        self.assertEqual(self.made(prompt(), *fresh), 1, "onaj od prije par sekundi da")

    def test_the_result_that_comes_later_is_counted_too(self):
        path = self.write([prompt(), self.use_id("a", "Bash", command="gh pr create")])
        self.assertEqual(w.file_doing(path)[2], 0)
        with open(path, "a") as f:
            f.write(self.result("a") + "\n")
        self.assertEqual(w.file_doing(path)[2], 1)
        self.assertEqual(w.file_doing(path)[2], 1, "jednom")

    def test_a_session_job_carries_the_sign_and_the_steps(self):
        sid, cwd = U1, "/home/damir/Projekti/x"
        tx = self.write([prompt(), plan(("A", "in_progress"), ("B", "pending")), use("Edit", file_path="/a")])
        with mock.patch.object(w, "transcript", lambda d: tx):
            job = w.session_job({"cwd": cwd, "sessionId": sid, "name": "x"}, 123, False, "cc:" + sid, 1)
        self.assertEqual((job["doing"], job["steps"]), ("write", {"n": 1, "of": 2, "text": "A"}))


class Transcript(unittest.TestCase):
    def write(self, lines):
        f = tempfile.NamedTemporaryFile("w", suffix=".jsonl", delete=False)
        f.write("\n".join(lines))
        f.close()
        self.addCleanup(os.unlink, f.name)
        return f.name

    def test_last_text_reply(self):
        path = self.write([
            json.dumps({"type": "assistant", "message": {"content": [{"type": "text", "text": "Prvo"}]}}),
            json.dumps({"type": "assistant", "message": {"content": [{"type": "text", "text": "**Gotovo** je"}]}}),
            json.dumps({"type": "assistant", "message": {"content": [{"type": "tool_use", "name": "Bash"}]}}),
            json.dumps({"type": "user", "message": {"content": "assistant"}}),
            "{pokvaren redak \"assistant\"",
        ])
        self.assertEqual(w.file_said(path), "Gotovo je")

    def test_missing_file(self):
        self.assertEqual(w.file_said("/nema/ovoga.jsonl"), "")
        self.assertEqual(w.file_said(""), "")

    def test_path_from_session(self):
        d = {"cwd": "/home/damir/Projekti/horvind-admin", "sessionId": U1}
        self.assertTrue(w.transcript(d).endswith("/.claude/projects/-home-damir-Projekti-horvind-admin/%s.jsonl" % U1))
        self.assertEqual(w.transcript({"cwd": "/x", "sessionId": "../../etc/passwd"}), "")


class Done(unittest.TestCase):
    J = {"key": "bot:Doktor:" + U1, "name": "Doktor", "text": "poruka", "topic": "Otok", "ms": 60000, "chat": U1}

    def test_turns_on_one_thing_are_one_job(self):
        d = w.add_done([], self.J, NOW)
        d = w.add_done(d, dict(self.J, topic="", text="Nešto drugo"), NOW + 1)
        d = w.add_done(d, self.J, NOW + 2)
        self.assertEqual([(j["text"], j["ms"], j["at"]) for j in d], [("Otok", 120000, NOW + 2), ("Nešto drugo", 60000, NOW + 1)])

    def test_yesterday_and_nameless_are_left_out(self):
        d = w.add_done([], self.J, NOW - 2 * w.DAY)
        d = w.add_done(d, dict(self.J, topic="Novo"), NOW)
        self.assertEqual([j["text"] for j in w.add_done(d, dict(self.J, topic=w.GOES_ON), NOW)], ["Novo"])

    def test_a_step_keeps_the_last_reply_short_and_the_newer_one_wins(self):
        d = w.add_done([], dict(self.J, said="Prvi odgovor"), NOW)
        self.assertEqual(d[0]["said"], "Prvi odgovor")
        d = w.add_done(d, dict(self.J, said="Drugi odgovor"), NOW + 1)
        self.assertEqual([(j["said"], j["ms"]) for j in d], [("Drugi odgovor", 120000)])
        d = w.add_done(d, dict(self.J), NOW + 2)  # a turn with no reply keeps the older one
        self.assertEqual(d[0]["said"], "Drugi odgovor")
        long = w.add_done([], dict(self.J, said="riječ " * 200), NOW)
        self.assertLessEqual(len(long[0]["said"]), w.DONE_SAID)

    def test_a_late_reply_goes_to_the_newest_step_of_its_chat(self):
        a, b = "11111111-2222-3333-4444-555555555555", "66666666-7777-8888-9999-aaaaaaaaaaaa"
        d = w.add_done([], dict(self.J, chat=a, key="bot:A:" + a, said="usred rada"), NOW)
        d = w.add_done(d, dict(self.J, chat=b, key="bot:B:" + b, name="Drugi", topic="Tuđe", said="tuđe"), NOW + 1)
        d = w.late_said(d, a, "pravi kraj")
        self.assertEqual([(j["name"], j["said"]) for j in d], [("Drugi", "tuđe"), ("Doktor", "pravi kraj")])
        self.assertEqual(w.late_said(d, "nepoznat", "x"), d)

    def test_old_steps_without_a_reply_work_and_a_job_has_the_last_steps_reply(self):
        old = [{"at": NOW, "ms": 6, "name": "Doktor", "text": "Zadatak"}]
        self.assertEqual(w.done_jobs(old)[0]["said"], "")
        steps = [dict(self.J, at=NOW + 5, text="H-102: b", said="kraj", app="orca"), dict(self.J, at=NOW, text="H-102: a", said="početak", app="orca")]
        j = w.done_jobs(steps)[0]
        self.assertEqual((j["said"], [s["said"] for s in j["steps"]]), ("kraj", ["kraj", "početak"]))

    def test_claude_is_one_name_and_old_steps_are_shown_as_claude(self):
        old = [{"at": NOW, "ms": 6, "name": n, "text": "Zadatak " + n, "app": a, "said": ""}
               for n, a in (("Claude Work", "terminal"), ("Claude Desktop", "claude"), ("Claude Code", "orca"), ("Doktor", "orca"))]
        with tempfile.TemporaryDirectory() as d:
            was, w.DONE = w.DONE, d + "/done.json"
            try:
                with open(w.DONE, "w") as f:
                    json.dump(old, f)
                self.assertEqual([j["name"] for j in w.load_done()], ["Claude", "Claude", "Claude Code", "Doktor"])
            finally:
                w.DONE = was

    def test_two_chats_of_one_bot_on_the_same_topic_are_two_jobs(self):
        other = "99999999-8888-7777-6666-555555555555"
        d = w.add_done(w.add_done([], self.J, NOW), dict(self.J, chat=other, key="bot:Doktor:" + other), NOW + 1)
        self.assertEqual([(j["chat"], j["ms"]) for j in d], [(other, 60000), (U1, 60000)])
        d = w.add_done(d, self.J, NOW + 2)  # the first chat again: its own job grows
        self.assertEqual(sorted((j["chat"], j["ms"]) for j in d), sorted([(U1, 120000), (other, 60000)]))

    def test_two_sessions_of_one_app_on_the_same_topic_are_two_jobs(self):
        a = {"key": "cc:a", "app": "terminal", "name": "Claude", "text": "isto", "ms": 1000, "chat": ""}
        d = w.add_done(w.add_done([], a, NOW), dict(a, key="cc:b"), NOW + 1)
        self.assertEqual([j["key"] for j in d], ["cc:b", "cc:a"])

    def test_two_claude_sessions_are_not_one_step_because_they_share_a_name(self):
        a = {"key": "cc:a", "app": "claude", "name": "Claude", "text": "isto", "ms": 1000}
        b = dict(a, key="cc:b", app="terminal")
        d = w.add_done(w.add_done([], a, NOW), b, NOW + 1)
        self.assertEqual([(j["app"], j["ms"]) for j in d], [("terminal", 1000), ("claude", 1000)])
        d = w.add_done(d, a, NOW + 2)  # the same session again is the same step
        self.assertEqual(sorted((j["app"], j["ms"]) for j in d), [("claude", 2000), ("terminal", 1000)])

    def test_a_broken_file_is_not_believed(self):
        good = w.add_done([], self.J, NOW)
        with tempfile.TemporaryDirectory() as d:
            old, w.DONE = w.DONE, d + "/done.json"
            try:
                for text, want in ((json.dumps([{"at": 1}, 5, *good]), good), ("{", []), ("5", [])):
                    with open(w.DONE, "w") as f:
                        f.write(text)
                    self.assertEqual(w.load_done(), want)
            finally:
                w.DONE = old

    def test_generic_done_titles_are_filtered(self):
        d = []
        for bad in ("", "   ", "novi chat", "Novi Chat", "new chat", "Untitled", w.GOES_ON):
            d = w.add_done(d, dict(self.J, topic="", text=bad), NOW)
        self.assertEqual(d, [])
        d = w.add_done(d, dict(self.J, topic="", text="Pravi zadatak"), NOW)
        self.assertEqual([j["text"] for j in d], ["Pravi zadatak"])

    def test_universal_dynamic_avatars_and_no_bot_list(self):
        self.assertFalse(hasattr(w, "bot_list"))
        self.assertFalse(hasattr(w, "AVATARS"))
        self.assertFalse(hasattr(w, "LABELS"))
        self.assertEqual(w.who("NepoznatiBot")["avatar"], "")
        self.assertEqual(w.who("NepoznatiBot")["name"], "NepoznatiBot")
        self.assertEqual(w.avatar_of("../etc/passwd"), "")
        with tempfile.TemporaryDirectory() as d:
            old = w.ASSETS
            w.ASSETS = d
            try:
                self.assertEqual(w.avatar_of("Custom"), "")
                with open(os.path.join(d, "Custom.png"), "wb") as f:
                    f.write(b"png")
                self.assertEqual(w.avatar_of("Custom"), "Custom")
                self.assertEqual(w.who("Custom")["avatar"], "Custom")
            finally:
                w.ASSETS = old

    def test_orca_cli_fallback_to_shim_in_watch_and_reply(self):
        with tempfile.TemporaryDirectory() as d:
            shim_dir = os.path.join(d, ".config", "orca", "linux-orca-cli-shim")
            os.makedirs(shim_dir)
            shim = os.path.join(shim_dir, "orca-ide")
            with open(shim, "w") as f:
                f.write('#!/bin/sh\necho \'{"ok": true}\'\n')
            os.chmod(shim, 0o755)
            old_home, old_orca = w.HOME, w.ORCA
            w.HOME, w.ORCA = d, os.path.join(d, ".config", "orca") + "/"
            try:
                with mock.patch.object(w.shutil, "which", return_value=None):
                    self.assertEqual(w.find_orca_cli(), shim)
            finally:
                w.HOME, w.ORCA = old_home, old_orca
            out = subprocess.run(["bash", os.path.join(DIR, "reply.sh"), U1, "Bok"],
                                 capture_output=True, text=True,
                                 env={"HOME": d, "PATH": "/usr/bin:/bin"}).stdout.strip()
            self.assertEqual(out, "ok")


TID = "T-01a26112-c1b5-77c2-b557-fc45ee5228df"


def iso(ms):
    return time.strftime("%Y-%m-%dT%H:%M:%S", time.gmtime(ms / 1000)) + ".%03dZ" % (ms % 1000)


def tool(name, id, **inp):
    return {"type": "tool_use", "name": name, "id": id, "input": inp}


def said(text):
    return {"role": "assistant", "content": [{"type": "text", "text": text}], "createdAt": iso(NOW - 1000)}


def export(state="idle", status="", waiting=False, status_at=NOW - 5000, msgs=None, mid="M-1", executor=None):
    """A thread as `amp threads export` gives it."""
    meta = {"lastKnownAgentState": {"state": state, "messageID": mid, "updatedAt": iso(NOW - 2000)}}
    if state is None:
        meta = {}
    if executor:
        meta["executorType"] = executor
    if status:
        meta["statusMessage"] = dict({"text": status, "updatedAt": iso(status_at)}, **({"waitingOnInput": True} if waiting else {}))
    start = {"role": "user", "content": [{"type": "text", "text": "Napravi"}], "createdAt": iso(NOW - 60000)}
    return {"meta": meta, "messages": [start] + (msgs if msgs is not None else [said("Gotovo.")])}


class AmpThreads(unittest.TestCase):
    """What the island makes of an Amp thread: working, done, or needing Damir."""

    def read(self, ex, old=None):
        got = w.amp_thread(ex, NOW)
        if got is not None:
            w.amp_settle(old, got)
        return got

    def need(self, ex):
        return (w.amp_thread(ex, NOW) or {}).get("need")

    def test_popup_question_is_whole_with_its_answers(self):
        q = "Koju granu da dignem? " + "x" * 120
        ex = export("tool_use", msgs=[{"role": "assistant", "content": [tool("ask_user_choice", "TU-1", question=q, options=["Da", "Ne (recommended)"])]}])
        n = self.need(ex)
        self.assertEqual((n["kind"], n["id"], n["ask"]), ("ask", "TU-1", q))
        self.assertEqual(n["options"], ["Da", "Ne"])

    def test_answered_popup_question_is_no_need(self):
        ex = export("running_tools", msgs=[{"role": "assistant", "content": [tool("ask_user_choice", "TU-1", question="?", options=["a"])]},
                                           {"role": "user", "content": [{"type": "tool_result", "toolUseID": "TU-1"}]}])
        self.assertIsNone(self.need(ex))

    def test_question_in_text_is_a_need_when_the_thread_waits_on_input(self):
        n = self.need(export("idle", "Odobriti plan za H-98?", waiting=True, msgs=[said("Plan je tu.\n\n➡️ Napiši odobravaš li plan.")]))
        self.assertEqual((n["kind"], n["ask"], n["said"]), ("text", "Odobriti plan za H-98?", "➡️ Napiši odobravaš li plan."))

    def test_finished_thread_without_a_question_is_no_need(self):
        self.assertIsNone(self.need(export("idle", "Gotov popravak", waiting=False)))

    def test_status_from_before_damirs_last_message_is_stale(self):
        ex = export("idle", "Stara čeka", waiting=True, status_at=NOW - 90000)
        self.assertIsNone(self.need(ex))

    def test_a_working_thread_does_not_ask_in_text(self):
        self.assertIsNone(self.need(export("running_tools", "Čeka", waiting=True)))

    def test_suggested_replies_become_answers_and_leave_the_text(self):
        body = "Što dalje?\n\n<suggested-replies>\n**Da, dopuni test** i pokreni types\nNe\n</suggested-replies>"
        got = w.amp_thread(export("idle", "Dopuniti test?", waiting=True, msgs=[said(body)]), NOW)
        self.assertEqual(got["need"]["options"], ["Da, dopuni test i pokreni types", "Ne"])
        self.assertNotIn("suggested", got["said"] + got["need"]["said"])
        self.assertNotIn("suggested", w.amp_thread(export("idle", msgs=[said(body)]), NOW)["said"])

    def test_error_is_a_need(self):
        n = self.need(export("error"))
        self.assertEqual((n["kind"], n["text"]), ("error", "Nit je stala na grešci"))

    def test_approval_names_the_tool_and_its_command(self):
        ex = export("awaiting_approval", msgs=[{"role": "assistant", "content": [tool("shell_command", "TU-9", command="rm -rf /tmp/x")]}])
        n = self.need(ex)
        self.assertEqual((n["kind"], n["id"]), ("approval", "TU-9"))
        self.assertIn("shell_command", n["text"])
        self.assertIn("rm -rf /tmp/x", n["ask"])

    def test_export_without_a_state_is_not_a_finished_thread(self):
        self.assertIsNone(w.amp_thread(export(None), NOW))

    def test_thread_that_just_stopped_is_not_done_yet(self):
        working = self.read(export("running_tools"))
        once = self.read(export("idle"), working)
        twice = self.read(export("idle"), once)
        self.assertEqual((working["ended"], once["ended"], twice["ended"]), (0, 1, 2))
        self.assertEqual(self.read(export("idle"))["ended"], 2)  # first seen finished: finished

    def rounds(self, *exports, tracker=None):
        """What the island reports after each reading of a thread: the events of Tracker."""
        tracker = tracker or w.Tracker([])
        info, out = {}, []
        for ex in exports:
            got = self.read(ex, info.get(TID))
            if got:
                info[TID] = got
            active, needs, idle = w.read_amp([{"id": TID, "title": "Nit"}], info, NOW)
            changed, events = tracker.update(active, needs, {}, NOW, idle)
            out.append([(e["k"], e["job"].get("kind")) for e in events])
        return out

    def test_done_only_after_two_readings_in_a_row(self):
        r = self.rounds(export("idle"), export("running_tools"), export("idle"), export("idle"))
        self.assertEqual(r, [[], [("start", None)], [], [("done", None)]])

    def test_a_blip_of_idle_in_a_long_turn_is_not_done(self):
        r = self.rounds(export("idle"), export("running_tools"), export("idle"), export("running_tools"), export("idle"), export("idle"))
        self.assertEqual([k for e in r for k, _ in e], ["start", "done"])

    def test_question_in_text_alerts_and_is_not_done(self):
        ask = export("idle", "Odobriti?", waiting=True)
        r = self.rounds(export("idle"), export("running_tools"), ask)
        self.assertEqual(r[2], [("alert", "need")])

    def test_error_alerts_only_when_it_holds(self):
        r = self.rounds(export("idle"), export("running_tools"), export("error"), export("error"))
        self.assertEqual(r, [[], [("start", None)], [], [("alert", "error")]])

    def test_error_that_passes_alerts_nothing(self):
        r = self.rounds(export("idle"), export("running_tools"), export("error"), export("running_tools"), export("idle"), export("idle"))
        self.assertEqual([k for e in r for k, _ in e], ["start", "done"])

    def test_approval_alerts_when_it_holds(self):
        ex = export("awaiting_approval", msgs=[{"role": "assistant", "content": [tool("shell_command", "TU-9", command="ls")]}])
        r = self.rounds(export("idle"), export("running_tools"), ex, ex)
        self.assertEqual(r[2:], [[], [("alert", "need")]])

    def test_question_on_the_first_picture_is_not_news(self):
        self.assertEqual(self.rounds(export("idle", "Odobriti?", waiting=True)), [[]])

    def test_each_question_is_its_own_key(self):
        a = self.rounds(export("idle", "A?", waiting=True, mid="M-1"), tracker=(tr := w.Tracker([])))
        b = self.rounds(export("idle", "B?", waiting=True, mid="M-2"), tracker=tr)
        self.assertEqual(len({*tr.wait}), 1)
        self.assertTrue(tr.wait and next(iter(tr.wait)).endswith("M-2"))


class AmpDue(unittest.TestCase):
    """Which listed threads are read again."""

    def got(self, **kw):
        base = {"seen": "u1", "read": 100.0, "working": False, "ended": 2, "same": 5, "need": None, "since": NOW - 60000}
        return dict(base, **kw)

    def due(self, got, t=200.0, failed=None, updated="u1", now=NOW):
        return w.amp_due({"id": TID, "updated": updated}, got, failed, t, now)

    def test_unknown_or_changed_thread(self):
        self.assertTrue(self.due(None))
        self.assertTrue(self.due(self.got(), t=100.5, updated="u2"))

    def test_finished_thread_is_still_read_now_and_then(self):
        # This is what lost a thread that went on after it looked finished: its list entry did not change.
        self.assertFalse(self.due(self.got(), t=130))
        self.assertFalse(self.due(self.got(), t=270))  # a finished one is read every 3 minutes, not every minute
        self.assertTrue(self.due(self.got(), t=281))

    def test_long_finished_thread_is_left_alone(self):
        self.assertFalse(self.due(self.got(since=NOW - 3 * 3600_000), t=500))

    def test_thread_that_just_stopped_is_read_at_once_again(self):
        self.assertTrue(self.due(self.got(ended=1), t=105))

    def test_error_or_approval_is_confirmed_at_once(self):
        self.assertTrue(self.due(self.got(need={"kind": "error"}, same=1, ended=1), t=105))
        self.assertTrue(self.due(self.got(need={"kind": "approval"}, same=1, working=True), t=105))

    def test_working_thread_every_minute(self):
        self.assertFalse(self.due(self.got(working=True), t=150))
        self.assertTrue(self.due(self.got(working=True), t=161))

    def test_working_thread_with_a_changing_entry_is_read_every_16_s(self):
        # It changes its list entry all the time; reading it each time costs more than it tells.
        self.assertFalse(self.due(self.got(working=True), t=110, updated="u2"))
        self.assertFalse(self.due(self.got(working=True), t=115.9, updated="u2"))
        self.assertTrue(self.due(self.got(working=True), t=116.1, updated="u2"))

    def test_working_thread_with_an_unchanged_entry_is_not_read_within_16_s(self):
        # A working thread has ended == 0, which must not count as "just stopped".
        got = self.got(working=True, ended=0)
        self.assertFalse(self.due(got, t=110))
        self.assertFalse(self.due(got, t=115.9))
        self.assertTrue(self.due(got, t=161))

    def test_a_question_is_read_at_once_whatever_the_16_s(self):
        self.assertTrue(self.due(self.got(working=True, need={"kind": "text"}), t=101, updated="u2"))

    def test_changed_thread_that_is_not_working_is_read_at_once(self):
        self.assertTrue(self.due(self.got(), t=101, updated="u2"))

    def test_opening_the_overview_reads_working_threads_again(self):
        got = self.got(working=True)
        self.assertFalse(self.due(got, t=110))
        self.assertTrue(w.amp_due({"id": TID, "updated": "u1"}, got, None, 110.0, NOW, True))
        # but not one that rests: the list says when it changes
        self.assertFalse(w.amp_due({"id": TID, "updated": "u1"}, self.got(), None, 110.0, NOW, True))

    def test_a_failed_reading_waits_before_trying_again(self):
        self.assertFalse(self.due(None, t=130, failed=100.0))
        self.assertTrue(self.due(None, t=170, failed=100.0))


class AmpPace(unittest.TestCase):
    """Where a thread works (exec) and how often the list of threads is asked."""

    def test_executor_type_becomes_exec(self):
        for kind, want in (("sandbox", "orb"), ("local-client", "runner"), ("virtual", "space"), ("neki-novi", ""), (None, "")):
            self.assertEqual(w.amp_thread(export("running_tools", executor=kind), NOW)["exec"], want, kind)

    def test_exec_is_on_the_working_job_and_on_its_question(self):
        ex = export("tool_use", msgs=[{"role": "assistant", "content": [tool("ask_user_choice", "TU-1", question="Koju granu?", options=["A", "B"])]}], executor="sandbox")
        got = w.amp_thread(ex, NOW)
        active, needs, _ = w.read_amp([{"id": TID, "title": "Nit"}], {TID: got}, NOW)
        self.assertEqual([j["exec"] for j in active.values()], ["orb"])
        self.assertEqual([j["exec"] for j in needs.values()], ["orb"])

    def info(self, **kw):
        return {TID: {"working": False, "ended": 2, "since": NOW - 3600_000, **kw}}

    def test_list_is_asked_every_60_s_for_two_hours_and_300_s_when_cold(self):
        self.assertEqual(w.amp_gap({}, NOW), 300)
        self.assertEqual(w.amp_gap(self.info(), NOW), 60)  # finished an hour ago (within AMP_WATCH)
        self.assertEqual(w.amp_gap(self.info(since=NOW - 2 * 3600_000), NOW), 60)  # right on 2 h boundary
        self.assertEqual(w.amp_gap(self.info(since=NOW - 2 * 3600_000 - 1), NOW), 300)  # older than 2 h

    def test_list_is_asked_every_8_s_until_the_first_picture_is_whole(self):
        # Rounds of 6 threads read the rest later; a long wait between them would delay startup.
        self.assertEqual(w.amp_gap(self.info(), NOW, whole=False), 8)
        self.assertEqual(w.amp_gap({}, NOW, whole=False), 8)
        self.assertEqual(w.amp_gap(self.info(since=NOW - 3 * 3600_000), NOW, whole=False), 8)
        self.assertEqual(w.amp_gap(self.info(), NOW, whole=True), 60)
        self.assertEqual(w.amp_gap({}, NOW, whole=True), 300)

    def test_list_is_asked_every_8_s_while_a_thread_works_or_changed_lately(self):
        self.assertEqual(w.amp_gap(self.info(working=True), NOW), 8)
        self.assertEqual(w.amp_gap(self.info(ended=1), NOW), 8)
        self.assertEqual(w.amp_gap(self.info(since=NOW - 100_000), NOW), 8)
        self.assertEqual(w.amp_gap(self.info(since=NOW - 130_000), NOW), 60)


class Run(unittest.TestCase):
    def test_a_hanging_orca_does_not_hang_this(self):
        with tempfile.TemporaryDirectory() as d:
            with open(d + "/orca", "w") as f:
                f.write("#!/bin/bash\nsetsid sleep 5 & sleep 5 & sleep 5\n")
            os.chmod(d + "/orca", 0o755)
            old, (w.CLI, w.WAIT), t = (w.CLI, w.WAIT), (d + "/orca", 0.3), time.monotonic()
            try:
                self.assertIsNone(w.run("x"))
            finally:
                w.CLI, w.WAIT = old
            self.assertLess(time.monotonic() - t, 2)

    def test_a_transcript_is_read_again_only_when_it_changed(self):
        line = lambda t: json.dumps({"type": "assistant", "message": {"content": [{"type": "text", "text": t}]}}) + "\n"
        with tempfile.NamedTemporaryFile("w", suffix=".jsonl") as f:
            f.write(line("Prvo")); f.flush()
            self.assertEqual(w.file_said(f.name), "Prvo")
            old, w.read_said = w.read_said, lambda p: self.fail("read again")
            try:
                self.assertEqual(w.file_said(f.name), "Prvo")
            finally:
                w.read_said = old
            f.write(line("Drugo")); f.flush()
            self.assertEqual(w.file_said(f.name), "Drugo")


class Jobs(unittest.TestCase):
    """done_jobs: the steps of done.json are jobs, joined by a mark in the words or by the chat."""
    NOON = int(time.mktime((2026, 12, 16, 12, 0, 0, 0, 0, -1)) * 1000)
    MIN = 60000

    def step(self, at, text, app="orca", chat="", ms=1, **kw):
        return dict({"key": "k:" + (chat or text), "app": app, "name": "Doktor", "avatar": "", "bot": "", "chat": chat,
                     "selector": "", "pids": [], "text": text, "at": self.NOON + at * self.MIN, "ms": ms * self.MIN}, **kw)

    def jobs(self, *steps):  # as done.json has them: newest first
        return w.done_jobs(sorted(steps, key=lambda s: -s["at"]))

    def test_a_mark_joins_apps_and_any_case(self):
        j = self.jobs(self.step(0, "H-102: paleta", chat="a"), self.step(5, "karlo h102 grana", app="claude", chat="b"),
                      self.step(9, "podsjetnik h-102.", app="amp", chat="c"), self.step(11, "Sat je 1h", chat="d"))
        self.assertEqual([(x["id"], len(x["steps"])) for x in j], [("chat:d", 1), ("mark:h-102", 3)])

    def test_a_job_has_the_last_step_the_time_together_and_steps_newest_first(self):
        j = self.jobs(self.step(0, "H-102: prvo", ms=3), self.step(10, "h-102 drugo", ms=4, key="zadnji", pids=[7]))[0]
        self.assertEqual((j["key"], j["pids"], j["at"], j["ms"], [s["text"] for s in j["steps"]]),
                         ("zadnji", [7], self.NOON + 10 * self.MIN, 7 * self.MIN, ["h-102 drugo", "H-102: prvo"]))

    def test_version_marks_only_with_otok(self):
        j = self.jobs(self.step(0, "Otok 1.60.0: popisi", chat="a"), self.step(3, "dorada otok 1.60.0", chat="b", app="claude"),
                      self.step(4, "otok 1.60 x", chat="g"), self.step(5, "Opus 5.5 pita", chat="c"), self.step(6, "Opus 5.5 pita opet", chat="d"),
                      self.step(7, "Datum 16.12.2026", chat="e"), self.step(8, "Datum 16.12.2026", chat="f"),
                      self.step(9, "Node 22.1.0", chat="h"), self.step(10, "Sat 12.30.15", chat="i"))
        self.assertEqual(sorted((x["id"], len(x["steps"])) for x in j),
                         [("chat:c", 1), ("chat:d", 1), ("chat:e", 1), ("chat:f", 1), ("chat:h", 1), ("chat:i", 1), ("mark:otok 1.60.0", 3)])

    def test_otok_version_is_x_y_z_or_1_nn(self):
        mark = lambda t: (w.mark_of(t) or (0, None))[1]
        for text, want in (("otok 1.60.0 x", "otok 1.60.0"), ("Otok 1.59.12", "otok 1.59.12"), ("otok v1.60", "otok 1.60.0"), ("otok 1.60.", "otok 1.60.0"),
                           ("otok 2.0.0 novi", "otok 2.0.0"), ("otok 1.9.0", "otok 1.9.0"),
                           ("otok 16.12.2026", None), ("otok 16.12. gotovo", None), ("otok 3.5 puta", None), ("otok 1.6", None),
                           ("otok 1.60.0.1", None), ("otok 16.12.26", None)):
            self.assertEqual(mark(text), want, text)
        j = self.jobs(self.step(0, "otok 16.12.2026", chat="a", app="claude"), self.step(1, "otok 16.12.2026", chat="b", app="claude"))
        self.assertEqual(len(j), 2)

    def test_ticket_marks(self):
        mark = lambda t: (w.mark_of(t) or (0, None))[1]
        for text, want in (("H-102 x", "h-102"), ("h102 x", "h-102"), ("h-7 x", "h-7"), ("h-1234", "h-1234"), ("h-12345", None),
                           ("h12", "h-12"), ("h24", None), ("h-24", "h-24"), ("h1", None), ("<h2>", None), ("kodek h264 i h265", None), ("h1234", None), ("sat je 1h", None)):
            self.assertEqual(mark(text), want, text)

    def test_bare_otok_of_orca_goes_to_the_nearest_version_of_the_day(self):
        j = self.jobs(self.step(0, "Otok 1.59.0: obavijesti", chat="a"), self.step(60, "Otok 1.60.0: popisi", chat="b"),
                      self.step(100, "otoku treba rub", chat="c"), self.step(400, "otok opet", chat="d"),
                      self.step(30, "otok u Claudeu", app="claude", chat="e"))
        by = {x["id"]: [s["text"] for s in x["steps"]] for x in j}
        self.assertEqual(by["mark:otok 1.60.0"], ["otoku treba rub", "Otok 1.60.0: popisi"])
        self.assertEqual(by["mark:otok"], ["otok opet"])
        self.assertEqual(by["chat:e"], ["otok u Claudeu"])  # only Orca has the weak mark

    def test_orca_step_without_a_mark_keeps_the_last_mark_of_its_chat(self):
        j = self.jobs(self.step(0, "H-102: paleta", chat="a"), self.step(5, "i jos nesto", chat="a"), self.step(7, "samo tako", chat="b"),
                      self.step(8, "bez oznake", app="claude", chat="a"))
        self.assertEqual(sorted((x["id"], len(x["steps"])) for x in j), [("chat:a", 1), ("chat:b", 1), ("mark:h-102", 2)])

    def test_title(self):
        j = self.jobs(self.step(0, "H-102: prvi", chat="a"), self.step(5, "nastavak", chat="a"),
                      self.step(6, "Naziv sesije", app="claude", chat="b", name="C"), self.step(7, "Noviji naziv h-102", app="terminal", chat="c"))
        self.assertEqual(j[0]["text"], "Noviji naziv h-102")
        j = self.jobs(self.step(0, "H-102: prvi", chat="a"), self.step(5, "nastavak h-102", chat="a"), self.step(8, "bez toga", chat="a"))
        self.assertEqual(j[0]["text"], "H-102: prvi")
        j = self.jobs(self.step(0, "stari", chat="a"), self.step(5, "novi", chat="a"))
        self.assertEqual(j[0]["text"], "novi")

    def test_without_a_mark_a_chat_or_else_the_key_is_one_job(self):
        j = self.jobs(self.step(0, "a", chat="x"), self.step(1, "b", chat="x"), self.step(2, "c", chat="", key="k1"),
                      self.step(3, "d", chat="", key="k1"), self.step(4, "e", app="amp", chat="x"))
        self.assertEqual(sorted((x["id"], len(x["steps"])) for x in j), [("chat:k1", 2), ("chat:x", 3)])

    def test_newest_job_first_and_an_old_file_works(self):
        old = [{"at": self.NOON + 5, "ms": 6, "name": "Doktor", "text": "Zadatak"}]  # no key, no chat, no app
        self.assertEqual([(j["text"], len(j["steps"])) for j in w.done_jobs(old)], [("Zadatak", 1)])
        j = self.jobs(self.step(0, "a", chat="1"), self.step(9, "b", chat="2"), self.step(4, "H-1", chat="3"))
        self.assertEqual([x["text"] for x in j], ["b", "H-1", "a"])
        self.assertEqual(w.done_jobs([]), [])

    def test_done_json_keeps_two_hundred(self):
        done = []
        for i in range(230):
            done = w.add_done(done, dict(Done.J, topic="posao %d" % i), NOW + i)
        self.assertEqual(len(done), 200)


if __name__ == "__main__":
    unittest.main()
