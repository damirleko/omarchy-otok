"""watch.py: what it reads from Orca and Claude Code, and the events it makes of it."""
import json, os, subprocess, tempfile, time, unittest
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


class Tally(unittest.TestCase):
    """How many jobs each app did today, past the 50 that done.json keeps (Damir, 14.12.2026.)."""
    J = {"name": "Doktor", "app": "orca", "topic": "Otok"}

    def test_one_thing_is_one_job_and_apps_apart(self):
        t = {"day": w.today(NOW), "by": {}, "jobs": []}
        for j in (self.J, self.J, dict(self.J, topic="Drugo"), dict(self.J, name="Amp", app="amp"), dict(self.J, topic="novi chat")):
            t = w.count_done(t, j, NOW)
        self.assertEqual(t["by"], {"orca": 2, "amp": 1})

    def test_more_than_fifty(self):
        t = {"day": w.today(NOW), "by": {}, "jobs": []}
        for i in range(70):
            t = w.count_done(t, dict(self.J, topic="posao %d" % i), NOW)
        self.assertEqual(t["by"]["orca"], 70)

    def test_a_new_day_starts_at_zero(self):
        t = w.count_done({"day": w.today(NOW), "by": {}, "jobs": []}, self.J, NOW)
        self.assertEqual(w.count_done(t, dict(self.J, topic="Sutra"), NOW + w.DAY)["by"], {"orca": 1})

    def test_without_a_file_it_counts_what_done_has(self):
        done = w.add_done(w.add_done([], dict(self.J, ms=0, text="a"), NOW - w.DAY), dict(self.J, ms=0, text="b", topic="Novo"), NOW)
        with tempfile.TemporaryDirectory() as d:
            old, w.TALLY = w.TALLY, d + "/tally.json"
            try:
                self.assertEqual(w.load_tally(done, NOW)["by"], {"orca": 1})
                with open(w.TALLY, "w") as f:
                    f.write("{")
                self.assertEqual(w.load_tally([], NOW)["by"], {})
            finally:
                w.TALLY = old


if __name__ == "__main__":
    unittest.main()
