"""news.py 1.80.0: Damir's Linear tasks, read through Orca's CLI (read only), and the pull request each task has."""
import json
import os
import stat
import subprocess
import tempfile
import time
import urllib.parse
import unittest
from unittest import mock
from otok import load

n = load("news")
PR = "https://github.com/damir/horvind-admin/pull/%d"


def issue(ident, title="Naslov", prio=3, state="started", team=None, url=True, **over):
    team = team or ident.split("-")[0]
    d = {"identifier": ident, "title": title, "priority": prio, "state": {"name": "In Progress", "type": state}, "team": {"key": team},
         "url": "https://linear.app/horvind/issue/%s/naslov" % ident if url else "", "updatedAt": "2026-12-20T10:00:00.000Z"}
    d.update(over)
    return d


def answer(*issues, wrap=True):
    return {"ok": True, "result": {"issues": list(issues)}} if wrap else {"ok": True, "issues": list(issues)}


class Parse(unittest.TestCase):
    def test_order_is_importance_then_newer_number_and_none_last(self):
        got = n.parse_linear(answer(issue("H-99", prio=0), issue("H-100", prio=3), issue("H-98", prio=1), issue("H-102", prio=3), issue("H-101", prio=2)))
        self.assertEqual([t["id"] for t in got], ["H-98", "H-101", "H-102", "H-100", "H-99"])

    def test_the_shape_of_a_task(self):
        t = n.parse_linear(answer(issue("MUL-7", title="Tablica", prio=2, state="unstarted")))[0]
        self.assertEqual((t["id"], t["number"], t["title"], t["team"], t["state"], t["stateName"], t["priority"]), ("MUL-7", 7, "Tablica", "MUL", "unstarted", "In Progress", 2))
        self.assertEqual(t["url"], "https://linear.app/horvind/issue/MUL-7/naslov")
        self.assertGreater(t["updated"], 0)

    def test_the_list_may_stand_at_the_top_too(self):
        self.assertEqual([t["id"] for t in n.parse_linear(answer(issue("H-1"), wrap=False))], ["H-1"])

    def test_finished_tasks_are_not_listed(self):
        got = n.parse_linear(answer(issue("H-1", state="completed"), issue("H-2", state="canceled"), issue("H-3", state="backlog")))
        self.assertEqual([t["id"] for t in got], ["H-3"])

    def test_an_answer_that_is_not_whole_is_no_answer(self):
        for d in (None, [], {}, {"ok": False, "error": {"code": "runtime_unavailable"}}, {"ok": True}, {"ok": True, "result": {"issues": None}}, {"ok": True, "result": []}):
            self.assertIsNone(n.parse_linear(d), d)
        self.assertEqual(n.parse_linear(answer()), [], "an empty list is a whole answer")

    def test_a_bad_task_is_left_out_not_the_list(self):
        got = n.parse_linear(answer("x", None, issue("nonsense"), issue("H-5"), issue("H-5"), issue("lower-1"), dict(issue("H-6"), priority=None, state=None)))
        self.assertEqual([t["id"] for t in got], ["H-5", "H-6"], "twice the same one is once; priority None is none, so last")

    def test_a_strange_address_is_no_address(self):
        for u in ("http://linear.app/h/issue/H-1", "https://evil.example/h/issue/H-1", "https://linear.app/h/issue/H-2/x", "javascript:alert(1)",
                  "https://linear.app/h/issue/H-1/x y", "https://linear.app/h/issue/H-1/../../x", "https://linear.app.evil.com/h/issue/H-1", ""):
            self.assertEqual(n.parse_linear(answer(dict(issue("H-1"), url=u)))[0]["url"], "", u)
        self.assertEqual(n.parse_linear(answer(dict(issue("H-1"), url="https://linear.app/h/issue/H-1")))[0]["url"], "https://linear.app/h/issue/H-1")

    def test_the_title_is_cleaned_and_cut_and_stays_text(self):
        t = n.parse_linear(answer(issue("H-1", title="a\x00b\n\tc   $(rm -rf ~) `x` <b>d</b>" + "z" * 400)))[0]["title"]
        self.assertNotRegex(t, r"[\x00-\x1f]")
        self.assertLessEqual(len(t), 160)
        self.assertIn("$(rm -rf ~) `x` <b>d</b>", t, "it is text: nothing is taken out of it but the control characters")

    def test_an_answer_that_is_cut_short_is_no_answer(self):
        """Orca says it in result.truncated, in meta (partial, workspaceErrors), in result or at the top: such a list is not the whole one."""
        whole = lambda **m: {"ok": True, "result": {"issues": [issue("H-1")], "truncated": False, "meta": dict({"partial": False, "workspaceErrors": [], "hasMore": False}, **m)}}
        self.assertEqual([t["id"] for t in n.parse_linear(whole())], ["H-1"], "the usual whole answer passes")
        for d in ({"ok": True, "result": {"issues": [issue("H-1")], "truncated": True}},
                  whole(partial=True), whole(workspaceErrors=[{"workspace": "x", "error": "boom"}]),
                  {"ok": True, "issues": [issue("H-1")], "truncated": True},
                  {"ok": True, "issues": [issue("H-1")], "meta": {"partial": True}},
                  {"ok": True, "result": {"issues": [issue("H-1")]}, "meta": {"workspaceErrors": ["x"]}}):
            self.assertIsNone(n.parse_linear(d), d)

    def test_more_to_come_alone_keeps_what_there_is(self):
        """hasMore says only that Orca's page was full: the tasks that are there are real and are shown, so that the list never freezes."""
        d = {"ok": True, "result": {"issues": [issue("H-1")], "truncated": False, "meta": {"partial": False, "workspaceErrors": [], "hasMore": True}}}
        self.assertEqual([t["id"] for t in n.parse_linear(d)], ["H-1"])

    def test_a_title_has_no_invisible_or_direction_characters(self):
        t = n.parse_linear(answer(issue("H-1", title="a\u202eb\u200bc\u2066d\u2069e\ufeff[H-1] a_b")))[0]["title"]
        self.assertEqual(t, "a b c d e [H-1] a_b")
        self.assertNotRegex(t, "[\u202a-\u202e\u200b-\u200f\u2066-\u2069\ufeff]")
        self.assertEqual(n.parse_linear(answer(issue("H-1", title="[H-1] a_b")))[0]["title"], "[H-1] a_b", "markdown is left as it is")

    def test_state_name_and_team_are_cleaned_like_a_title_and_a_joiner_between_emoji_stays(self):
        man = "\U0001F469\u200d\U0001F4BB"
        d = issue("H-1", team="T\u202eE\u200bA", state="started")
        d["state"]["name"] = "a\u202eb\u200bc\u2066d " + man + " e\u200df"
        t = n.parse_linear(answer(d))[0]
        self.assertEqual(t["stateName"], "a b c d " + man + " e f")
        self.assertEqual(t["team"], "T E A")
        d2 = detail_answer("H-1", title="x " + man + " y\u200dz")
        d2["result"]["issue"]["state"]["name"] = "Do\u202ene\u200b " + man
        d2["result"]["issue"]["team"]["key"] = "H\u200bX"
        got = n.parse_linear_issue(d2, "H-1")
        self.assertEqual((got["stateName"], got["team"], got["title"]), ("Do ne " + man, "H X", "x " + man + " y z"))

    def test_plain_text_of_a_long_hostile_text_is_quick(self):
        """A comment may be huge: the text is cut before the patterns run, so that they cannot take seconds (they were quadratic)."""
        for bad in ("[" * 20000, "![" * 20000, "```" * 20000, "*" * 20000 + " ", "[a](" * 5000, " " * 20000 + "x", "\n" + " " * 20000 + "- x"):
            t0 = time.monotonic()
            n.plain_text(bad, 140)
            self.assertLess(time.monotonic() - t0, 0.3, repr(bad[:6]))
        self.assertEqual(n.plain_text("**a** [b](c) _d_", 140), "a b d")

    def test_at_most_a_hundred(self):
        self.assertEqual(len(n.parse_linear(answer(*[issue("H-%d" % i) for i in range(1, 140)]))), n.LINEAR_MAX)


class Heads(unittest.TestCase):
    def test_a_branch_has_a_task_only_as_a_whole_identifier(self):
        self.assertTrue(n.head_has("damir/h-102-nemogucnost", "H-102"))
        self.assertTrue(n.head_has("H-102", "H-102"))
        self.assertFalse(n.head_has("damir/h-102-x", "H-10"))
        self.assertFalse(n.head_has("damir/h-1020-x", "H-102"))
        self.assertFalse(n.head_has("damir/ph-102-x", "H-102"))
        self.assertFalse(n.head_has("damir/mul-102", "H-102"))

    def test_open_wins_over_merged(self):
        heads = {"open": [("damir/h-5-a", PR % 1)], "merged": [("damir/h-5-old", PR % 2), ("damir/h-6-b", PR % 3)]}
        self.assertEqual(n.task_pr("H-5", heads), {"url": PR % 1, "kind": "open"})
        self.assertEqual(n.task_pr("H-6", heads), {"url": PR % 3, "kind": "merged"})
        self.assertIsNone(n.task_pr("H-7", heads))
        self.assertIsNone(n.task_pr("H-7", None))

    def test_the_heads_come_from_the_answer_of_github(self):
        d = {"data": {"search": {"nodes": [{"headRefName": "damir/h-1-x", "url": PR % 1}, {"url": PR % 2}, {"headRefName": "a", "url": "https://evil.example/pull/3"}]},
                      "merged": {"nodes": [{"headRefName": "damir/h-2-y", "url": PR % 4}]}}}
        self.assertEqual(n.parse_heads(d), {"open": [("damir/h-1-x", PR % 1)], "merged": [("damir/h-2-y", PR % 4)]})
        self.assertIsNone(n.parse_heads({}))

    def test_an_error_only_in_the_merged_query_keeps_karlos_part_and_the_last_merged_branches(self):
        knode = lambda k: {"number": k, "title": "t", "url": "https://github.com/karlocicko/horvind-admin/pull/%d" % k, "state": "OPEN", "isDraft": False,
                           "createdAt": "2026-12-20T10:00:00Z", "updatedAt": "2026-12-20T10:00:00Z", "author": {"login": "karlocicko"}}
        d = {"data": {"search": {"nodes": []}, "merged": None, "karlo": {"nodes": [knode(5)]}, "mine": {"nodes": []}, "user": {"avatarUrl": "https://x"}},
             "errors": [{"message": "timeout", "path": ["merged"]}]}
        self.assertEqual([p["number"] for p in n.parse_karlo(d)["prs"]], [5], "Karlo's part of the same round stays")
        self.assertIsNone(n.parse_karlo(dict(d, errors=[{"message": "x", "path": ["karlo"]}])), "an error in his own part is still no reading")
        heads = n.parse_heads(d)
        self.assertEqual(heads["open"], [])
        self.assertIsNone(heads["merged"], "not known is not empty")
        lin = n.Linear(lambda: None)
        lin.take_heads({"open": [], "merged": [("damir/h-2-y", PR % 4)]})
        lin.take_heads(heads)
        self.assertEqual(lin.heads["merged"], [("damir/h-2-y", PR % 4)], "the last known merged branches stay")
        lin.take_heads({"open": [], "merged": []})
        self.assertEqual(lin.heads["merged"], [], "an answer that says none is none")

    def test_a_merged_pull_request_is_no_row_of_the_list(self):
        node = lambda k: {"number": k, "title": "t", "url": PR % k, "headRefName": "damir/h-%d-x" % k, "createdAt": "2026-12-20T10:00:00Z", "updatedAt": "2026-12-20T10:00:00Z",
                          "isDraft": False, "mergeable": "MERGEABLE", "author": {"login": "damirleko"}, "reviewThreads": {"nodes": []}, "commits": {"nodes": []}}
        d = {"data": {"search": {"nodes": [node(1)]}, "merged": {"nodes": [node(9)]}, "others": {"nodes": []}}}
        self.assertEqual([p["url"] for p in n.parse_prs(d)], [PR % 1])


def fake_cli(directory, body):
    path = os.path.join(directory, "orca-ide")
    with open(path, "w") as f:
        f.write("#!/bin/sh\n" + body + "\n")
    os.chmod(path, os.stat(path).st_mode | stat.S_IXUSR)
    return path


class Fetch(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.runtime = os.path.join(self.dir.name, "orca-runtime.json")
        with open(self.runtime, "w") as f:
            json.dump({"pid": os.getpid()}, f)
        self.patches = [mock.patch.object(n, "ORCA_RUNTIME", self.runtime), mock.patch.dict(os.environ, {"PATH": self.dir.name + ":/usr/bin:/bin"})]
        for p in self.patches:
            p.start()
            self.addCleanup(p.stop)

    def test_it_asks_the_cli_read_only_and_parses_the_answer(self):
        log = os.path.join(self.dir.name, "args")
        fake_cli(self.dir.name, 'echo "$@" > %s\ncat <<\'EOF\'\n%s\nEOF' % (log, json.dumps(answer(issue("H-1")))))
        got = n.fetch_linear()
        self.assertEqual([t["id"] for t in got], ["H-1"])
        with open(log) as f:
            said = f.read().split()
        self.assertEqual(said[:2], ["linear", "list"])
        self.assertFalse({"create", "update", "comment", "close"} & set(said), "only reading")

    def test_orca_closed_is_no_answer_and_the_cli_is_not_called(self):
        log = os.path.join(self.dir.name, "called")
        fake_cli(self.dir.name, "touch %s" % log)
        os.remove(self.runtime)
        self.assertIsNone(n.fetch_linear())
        with open(self.runtime, "w") as f:
            json.dump({"pid": 2 ** 22 + 12345}, f)
        self.assertIsNone(n.fetch_linear(), "a runtime file of a process that is gone")
        self.assertFalse(os.path.exists(log))

    def test_no_cli_bad_json_and_a_refusal_are_no_answer(self):
        with mock.patch.object(n, "orca_cli", return_value=None):
            self.assertIsNone(n.fetch_linear())
        fake_cli(self.dir.name, "echo 'not json'")
        self.assertIsNone(n.fetch_linear())
        fake_cli(self.dir.name, 'echo \'{"ok": false, "error": {"code": "runtime_unavailable"}}\'')
        self.assertIsNone(n.fetch_linear())

    def test_a_late_answer_is_no_answer(self):
        fake_cli(self.dir.name, "sleep 5\necho '%s'" % json.dumps(answer(issue("H-1"))))
        with mock.patch.object(n, "LINEAR_WAIT", 1):
            self.assertIsNone(n.fetch_linear())


class Fut:
    def __init__(self, v, done=True):
        self.v, self._done = v, done

    def done(self):
        return self._done

    def result(self):
        if isinstance(self.v, Exception):
            raise self.v
        return self.v


class Held(unittest.TestCase):
    def make(self, answers, saved=None):
        self.asked = 0
        it = iter(answers)

        def ask():
            self.asked += 1
            return Fut(next(it))
        return n.Linear(ask, saved)

    def task(self, i):
        return {"id": "H-%d" % i, "number": i, "title": "t", "url": "", "team": "H", "state": "started", "stateName": "", "priority": 1, "updated": 0}

    def test_it_asks_at_once_then_every_two_minutes(self):
        lin = self.make([[self.task(1)], [self.task(1)], [self.task(2)]])
        self.assertFalse(lin.update(0, 1000.0), "asked, nothing yet")
        self.assertTrue(lin.update(1, 1001.0), "taken")
        self.assertEqual((lin.at, self.asked), (1001.0, 1))
        lin.update(60, 1060.0)
        self.assertEqual(self.asked, 1)
        lin.update(n.LINEAR_EVERY + 1, 1200.0)
        self.assertEqual(self.asked, 2)

    def test_a_failed_reading_keeps_the_last_list_and_its_time(self):
        lin = self.make([[self.task(1)], None, RuntimeError("x")])
        lin.update(0, 1000.0); lin.update(1, 1001.0)
        lin.update(200, 1200.0); self.assertFalse(lin.update(201, 1201.0))
        lin.update(400, 1400.0); self.assertFalse(lin.update(401, 1401.0))
        self.assertEqual(([t["id"] for t in lin.issues], lin.at), (["H-1"], 1001.0))

    def test_poke_asks_sooner_but_at_most_once_a_minute(self):
        lin = self.make([[self.task(1)]] * 4)
        lin.update(0, 1000.0); lin.update(1, 1001.0)
        lin.poke(5)
        lin.update(6, 1006.0)
        self.assertEqual(self.asked, 1, "asked 6 s ago: not again")
        lin.poke(n.LINEAR_MIN + 10)
        lin.update(n.LINEAR_MIN + 11, 1071.0)
        self.assertEqual(self.asked, 2)
        lin.poke(n.LINEAR_MIN + 12)
        lin.update(n.LINEAR_MIN + 13, 1072.0)
        self.assertEqual(self.asked, 2, "again within a minute: no")

    def test_a_poke_while_asking_does_not_ask_twice(self):
        lin = n.Linear(lambda: Fut([], done=False))
        lin.update(0, 1.0)
        lin.poke(100)
        lin.update(101, 2.0)
        self.assertIsNotNone(lin.future)

    def test_the_saved_list_is_there_before_the_first_reading_and_a_bad_one_is_not(self):
        lin = self.make([None], {"issues": [self.task(3), {"id": "bad"}, "x"], "at": 77})
        self.assertEqual(([t["id"] for t in lin.issues], lin.at), (["H-3"], 77.0))
        self.assertEqual(n.Linear(lambda: Fut(None), "nonsense").view(), {"issues": [], "at": 0})

    def test_the_view_gives_each_task_its_pull_request(self):
        lin = self.make([[self.task(5), self.task(6)]])
        lin.update(0, 1000.0); lin.update(1, 1001.0)
        lin.take_heads({"open": [("damir/h-5-x", PR % 1)], "merged": []})
        v = lin.view()
        self.assertEqual([t["pr"] for t in v["issues"]], [{"url": PR % 1, "kind": "open"}, None])
        self.assertEqual(v["at"], 1001000)
        lin.take_heads(None)
        self.assertIsNotNone(lin.view()["issues"][0]["pr"], "no answer of GitHub: the last heads stay")


SCRIPT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "claude-window.sh")


class Draft(unittest.TestCase):
    """claude-window.sh draft <H|MUL> <text>: the link of a new session in the folder of the team, the text in the box of it, nothing sent."""

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        d = self.dir.name
        for sub in ("Projekti/horvind-admin", "bin"):
            os.makedirs(os.path.join(d, sub))
        self.got = os.path.join(d, "got")
        fake_cli(os.path.join(d, "bin"), "")
        with open(os.path.join(d, "bin", "claude-desktop"), "w") as f:
            f.write('#!/bin/sh\necho "$1" >> %s\n' % self.got)
        with open(os.path.join(d, "bin", "hyprctl"), "w") as f:
            f.write("#!/bin/sh\necho '[]'\n")
        for x in ("claude-desktop", "hyprctl"):
            os.chmod(os.path.join(d, "bin", x), 0o755)

    def run_draft(self, *args):
        env = dict(os.environ, HOME=self.dir.name, PATH=os.path.join(self.dir.name, "bin") + ":/usr/bin:/bin")
        r = subprocess.run(["bash", SCRIPT, "draft", *args], env=env, capture_output=True, timeout=20)
        time.sleep(0.8)
        lines = []
        if os.path.exists(self.got):
            with open(self.got) as f:
                lines = f.read().splitlines()
        return r.returncode, lines

    def test_the_link_has_the_folder_and_the_whole_text_encoded(self):
        text = "H-100 Potencijalna greška #1 & \"x\" $(touch /tmp/pwned) `y`\nhttps://linear.app/horvind/issue/H-100/x"
        code, links = self.run_draft("H", text)
        self.assertEqual(code, 0)
        self.assertEqual(len(links), 1)
        self.assertRegex(links[0], r"^claude://code/new\?folder=[A-Za-z0-9%._~-]+&q=[A-Za-z0-9%._~-]+$", "every value is encoded")
        self.assertIn("folder=%s" % urllib.parse.quote(self.dir.name + "/Projekti/horvind-admin", safe=""), links[0])
        self.assertEqual(urllib.parse.unquote(links[0].split("&q=")[1]), text)
        self.assertFalse(os.path.exists("/tmp/pwned"), "the title is never run")

    def test_only_the_two_teams_and_only_a_folder_that_is_there(self):
        for args in (("X", "H-1 a"), ("h", "H-1 a"), ("MUL", "MUL-1 a"), ("H",), ("H", ""), ("H", "/etc/passwd"), ("H", "x" * 601)):
            self.assertEqual(self.run_draft(*args), (1, []), args)
        self.assertEqual(self.run_draft("H", "x" * 600)[0], 0)


# ---- 1.80.0, part 2: what happens to the tasks (LinearWatch), its rows in the trail, and its details through Orca ----
import datetime
import sys

NOW = 1800000000.0  # the first reading
ME, OTHER, THIRD = "u-me", "u-ana", "u-ivo"
NAMES = {ME: "dm", OTHER: "ana.baric", THIRD: "ivo.ivic"}


def iso(s):
    return datetime.datetime.fromtimestamp(s, datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")


def person(uid, kind="user"):
    return {"id": uid, "displayName": NAMES[uid], "avatarUrl": None, "kind": kind} if uid else None


def detail_answer(ident, creator=OTHER, created=NOW - 500, comments=(), assigns=(), state="started", assignee=ME, partial=False, title="Naslov"):
    """Orca's answer for one task: comments (id, user, at, body), assigns (id, actor, at, to)."""
    res = {"issue": {"id": "x", "identifier": ident, "title": title, "url": "https://linear.app/horvind/issue/%s/x" % ident, "priority": 2, "createdAt": iso(created),
                     "updatedAt": iso(NOW), "state": {"name": "Todo", "type": state}, "team": {"key": ident.split("-")[0]}, "creator": person(creator), "assignee": person(assignee)},
           "meta": {"partial": partial, "includeErrors": ["comments"] if partial else []},
           "comments": [{"id": c, "body": b, "createdAt": iso(at), "user": person(u)} for c, u, at, b in comments],
           "activity": [{"id": a, "createdAt": iso(at), "actor": person(who), "changes": [{"field": "assignee", "from": None, "to": {"id": to, "name": NAMES[to]}}]} for a, who, at, to in assigns]}
    return {"ok": True, "result": res}


def listed(ident, updated=NOW - 1000, assignee=ME, **over):
    t = dict(n.parse_linear(answer(issue(ident, updatedAt=iso(updated), assignee={"id": assignee})))[0])
    t.update(over)
    return t


class Desk:
    """A LinearWatch with a made-up Orca: what it is asked about is answered from `answers` (a dict, an Exception or None for no answer)."""

    def __init__(self, saved=None):
        self.answers, self.asked, self.mono = {}, [], 0.0
        self.w = n.LinearWatch(self.ask, saved)

    def ask(self, ident):
        self.asked.append(ident)
        v = self.answers.get(ident)
        return Fut(n.parse_linear_issue(v, ident) if isinstance(v, dict) else v)

    def read(self, *tasks, at=NOW):
        self.w.reading(list(tasks), at)

    def poll(self, steps=3, step=1.0):
        out = []
        for _ in range(steps):
            self.mono += step
            out += self.w.poll(self.mono, NOW + 1)
        return out


class Watch(unittest.TestCase):
    def test_the_first_reading_only_remembers(self):
        d = Desk()
        d.answers = {"H-1": detail_answer("H-1", comments=[("c1", OTHER, NOW + 5, "x")])}
        d.read(listed("H-1"), listed("H-2"))
        self.assertEqual(d.poll(), [])
        self.assertEqual(d.asked, [], "nothing is asked at the first reading")
        self.assertEqual((d.w.since, sorted(d.w.seen), d.w.me_of("horvind")), (NOW, ["H-1", "H-2"], ME))

    def test_a_new_task_that_somebody_else_made_is_news(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-9": detail_answer("H-9", creator=OTHER, created=NOW + 30, title="Tablica\nprikaza")}
        d.read(listed("H-1"), listed("H-9", updated=NOW + 31), at=NOW + 40)
        ev = d.poll()
        self.assertEqual(len(ev), 1)
        job = ev[0]["job"]
        self.assertEqual(ev[0]["k"], "linear")
        self.assertEqual((job["kind"], job["ident"], job["number"], job["title"], job["priority"], job["state"], job["team"], job["author"], job["initials"], job["avatar"], job["text"], job["made"]),
                         ("linearnew", "H-9", 9, "Tablica prikaza", 2, "started", "H", "ana.baric", "AB", "", "", int((NOW + 30) * 1000)))
        self.assertEqual(job["url"], "https://linear.app/horvind/issue/H-9/naslov")
        self.assertFalse(job["critical"])

    def test_a_task_that_damir_made_or_gave_himself_is_not_news(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-8": detail_answer("H-8", creator=ME, created=NOW + 30),
                     "H-9": detail_answer("H-9", creator=OTHER, created=NOW - 900, assigns=[("a1", ME, NOW + 30, ME)]),
                     "H-7": detail_answer("H-7", creator=None, created=NOW + 30)}
        d.read(listed("H-1"), listed("H-8", updated=NOW + 31), listed("H-9", updated=NOW + 31), listed("H-7", updated=NOW + 31), at=NOW + 40)
        self.assertEqual(d.poll(), [], "his own, given to himself, and one whose maker is not known")
        self.assertEqual(sorted(d.w.seen), ["H-1", "H-7", "H-8", "H-9"], "judged: not asked again")

    def test_a_task_given_to_him_by_somebody_else_is_news_with_that_person(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-9": detail_answer("H-9", creator=ME, created=NOW - 900, assigns=[("a1", THIRD, NOW + 30, ME)])}
        d.read(listed("H-1"), listed("H-9", updated=NOW + 31), at=NOW + 40)
        ev = d.poll()
        self.assertEqual([(e["job"]["kind"], e["job"]["author"], e["job"]["initials"], e["job"]["made"]) for e in ev], [("linearnew", "ivo.ivic", "II", int((NOW + 30) * 1000))])

    def test_an_old_assignment_or_a_task_made_before_the_first_reading_is_not_news(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-9": detail_answer("H-9", creator=OTHER, created=NOW - 900, assigns=[("a1", OTHER, NOW - 800, ME)]),
                     "H-8": detail_answer("H-8", creator=OTHER, created=NOW - 900)}
        d.read(listed("H-1"), listed("H-9", updated=NOW + 31), listed("H-8", updated=NOW + 31), at=NOW + 40)
        self.assertEqual(d.poll(), [])

    def test_a_comment_of_somebody_else_is_news_each_one_and_his_own_is_not(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-1": detail_answer("H-1", comments=[("c0", OTHER, NOW - 50, "old"), ("c1", OTHER, NOW + 10, "**Prvi** [veza](http://x.example) ![s](http://y.example/a.png)"),
                                                           ("c2", ME, NOW + 20, "moj"), ("c3", THIRD, NOW + 30, "treći\x00\u202e tekst"), ("c4", None, NOW + 35, "bez autora")])}
        d.read(listed("H-1", updated=NOW + 31), at=NOW + 40)
        ev = d.poll()
        self.assertEqual([(e["job"]["kind"], e["job"]["author"], e["job"]["text"]) for e in ev], [("linearcomment", "ana.baric", "Prvi veza"), ("linearcomment", "ivo.ivic", "treći tekst")])
        self.assertEqual([e["job"]["made"] for e in ev], [int((NOW + 10) * 1000), int((NOW + 30) * 1000)])

    def test_the_text_of_a_comment_is_cut_and_stays_text(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-1": detail_answer("H-1", comments=[("c1", OTHER, NOW + 10, "# Naslov\n> citat `$(rm -rf ~)` <b>x</b> " + "z" * 500)])}
        d.read(listed("H-1", updated=NOW + 31), at=NOW + 40)
        text = d.poll()[0]["job"]["text"]
        self.assertLessEqual(len(text), 140)
        self.assertNotRegex(text, r"[\x00-\x1f]")
        self.assertTrue(text.startswith("Naslov citat $(rm -rf ~) <b>x</b> "), text)

    def test_the_same_thing_is_told_once_also_after_a_restart(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-1": detail_answer("H-1", comments=[("c1", OTHER, NOW + 10, "a")])}
        d.read(listed("H-1", updated=NOW + 31), at=NOW + 40)
        self.assertEqual(len(d.poll()), 1)
        d.read(listed("H-1", updated=NOW + 31), at=NOW + 160)
        self.assertEqual((d.poll(), d.asked), ([], ["H-1"]), "the same updatedAt is not asked again")
        d.answers["H-1"] = detail_answer("H-1", comments=[("c1", OTHER, NOW + 10, "a"), ("c2", OTHER, NOW + 200, "b")])
        d.read(listed("H-1", updated=NOW + 201), at=NOW + 210)
        self.assertEqual([e["job"]["text"] for e in d.poll()], ["b"], "only the new one")
        saved = json.loads(json.dumps(d.w.state()))
        e = Desk(saved)
        e.answers = d.answers
        e.read(listed("H-1", updated=NOW + 201), at=NOW + 400)
        self.assertEqual((e.poll(), e.asked), ([], []), "after a restart: nothing again, and nothing asked")
        self.assertEqual(e.w.since, NOW, "the first reading stays the first")

    def test_after_a_long_pause_what_really_is_new_is_told(self):
        d = Desk()
        d.read(listed("H-1"))
        saved = json.loads(json.dumps(d.w.state()))
        e = Desk(saved)
        e.answers = {"H-1": detail_answer("H-1", comments=[("c1", OTHER, NOW + 3600, "a"), ("c2", OTHER, NOW + 7200, "b")])}
        e.read(listed("H-1", updated=NOW + 7201), at=NOW + 86400)
        self.assertEqual([x["job"]["text"] for x in e.poll()], ["a", "b"])

    def test_a_failed_reading_of_a_task_is_asked_again_and_tells_nothing_wrong_meanwhile(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-9": None}
        d.read(listed("H-1"), listed("H-9", updated=NOW + 31), at=NOW + 40)
        self.assertEqual(d.poll(), [])
        self.assertEqual(d.asked, ["H-9"], "and not at every step")
        self.assertNotIn("H-9", d.w.seen)
        d.answers = {"H-9": RuntimeError("x")}
        d.poll(steps=1, step=n.LINEAR_RETRY)
        self.assertEqual((d.asked, d.w.seen.get("H-9")), (["H-9", "H-9"], None))
        d.answers = {"H-9": detail_answer("H-9", creator=OTHER, created=NOW + 30)}
        ev = d.poll(steps=3, step=n.LINEAR_RETRY)
        self.assertEqual([e["job"]["ident"] for e in ev], ["H-9"], "it came, late, and is told")
        self.assertIn("H-9", d.w.seen)

    def test_the_title_of_an_event_has_no_invisible_characters_either(self):
        got = n.parse_linear_issue(detail_answer("H-1", title="x\u202ey\u200bz [H-1] a_b"), "H-1")["title"]
        self.assertEqual(got, "x y z [H-1] a_b")

    def test_a_partial_or_foreign_answer_is_not_whole(self):
        self.assertIsNone(n.parse_linear_issue(detail_answer("H-1", partial=True), "H-1"))
        self.assertIsNone(n.parse_linear_issue(detail_answer("H-2"), "H-1"), "another task")
        self.assertIsNone(n.parse_linear_issue({"ok": False}, "H-1"))
        bad = detail_answer("H-1")
        del bad["result"]["comments"]
        self.assertIsNone(n.parse_linear_issue(bad, "H-1"))
        self.assertIsNotNone(n.parse_linear_issue(detail_answer("H-1"), "H-1"))

    def test_a_task_that_is_finished_or_not_his_any_more_tells_nothing_and_stays_quiet_when_it_comes_back(self):
        d = Desk()
        d.read(listed("H-1"), listed("H-2"))
        d.answers = {"H-1": detail_answer("H-1", state="completed", comments=[("c1", OTHER, NOW + 10, "a")]),
                     "H-2": detail_answer("H-2", assignee=THIRD, comments=[("c2", OTHER, NOW + 10, "a")])}
        d.read(listed("H-1", updated=NOW + 31), listed("H-2", updated=NOW + 31), at=NOW + 40)
        self.assertEqual(d.poll(), [])
        d.read(at=NOW + 160)
        self.assertEqual((d.w.seen, d.w.asking), ({}, {}), "left the list: forgotten")
        d.answers = {"H-2": detail_answer("H-2", creator=ME, created=NOW - 900, comments=[("c2", OTHER, NOW + 10, "a")])}
        d.read(listed("H-2", updated=NOW + 300), at=NOW + 310)
        self.assertEqual(d.poll(), [], "back on him: the comment of before is not told now")

    def test_at_most_a_few_are_asked_at_once_the_newest_first(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-%d" % i: Fut(None, done=False) for i in range(2, 12)}
        d.ask = lambda ident: (d.asked.append(ident), Fut(None, done=False))[1]
        d.w.ask = d.ask
        d.read(*[listed("H-%d" % i, updated=NOW + i) for i in range(1, 12)], at=NOW + 40)
        d.poll(steps=3)
        self.assertEqual(d.asked, ["H-11", "H-10", "H-9", "H-8"][: n.LINEAR_DETAILS])
        self.assertEqual(len(d.w.asking), n.LINEAR_DETAILS)

    def test_a_flood_after_a_long_pause_is_limited_in_what_is_told_at_once(self):
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-1": detail_answer("H-1", comments=[("c%d" % i, OTHER, NOW + 10 + i, "t%d" % i) for i in range(80)])}
        d.read(listed("H-1", updated=NOW + 500), at=NOW + 600)
        ev = d.poll()
        self.assertEqual(len(ev), n.LINEAR_FLOOD)
        self.assertEqual(ev[-1]["job"]["text"], "t79", "the newest are kept")

    def test_nobody_is_told_while_it_is_not_known_who_damir_is(self):
        d = Desk()
        d.read(listed("H-1", assignee=""))
        d.answers = {"H-1": detail_answer("H-1", assignee=None, comments=[("c1", OTHER, NOW + 10, "a")])}
        d.read(listed("H-1", updated=NOW + 31, assignee=""), at=NOW + 40)
        self.assertEqual((d.poll(), d.w.me_of("horvind"), d.w.seen["H-1"]), ([], "", NOW - 1000), "not judged: it stays to be asked about")

    def test_damir_is_learned_from_the_task_when_the_list_does_not_say(self):
        d = Desk()
        d.read(listed("H-1", assignee=""))
        d.answers = {"H-1": detail_answer("H-1", comments=[("c1", OTHER, NOW + 10, "a"), ("c2", ME, NOW + 11, "b")])}
        d.read(listed("H-1", updated=NOW + 31, assignee=""), at=NOW + 40)
        self.assertEqual([e["job"]["text"] for e in d.poll()], ["a"])
        self.assertEqual(d.w.me_of("horvind"), ME)

    def test_he_is_somebody_else_in_each_workspace(self):
        """His id is the id of a workspace: the same list holds tasks of two, and a comment of his own in one is not news, but the same id in the other is."""
        NAMES["u-oth"] = "dm.drugi"
        self.addCleanup(NAMES.pop, "u-oth")
        other = lambda ident, **kw: listed(ident, assignee="u-oth", url="https://linear.app/drugi/issue/%s/x" % ident, **kw)
        d = Desk()
        d.read(listed("H-1"), listed("H-2"), other("X-1"), other("X-2"), other("X-3"))
        d.answers = {"X-1": detail_answer("X-1", assignee="u-oth", comments=[("c1", "u-oth", NOW + 10, "own"), ("c2", ME, NOW + 11, "of the other workspace's namesake")]),
                     "H-1": detail_answer("H-1", comments=[("c3", ME, NOW + 12, "own in the first"), ("c4", "u-oth", NOW + 13, "foreign id")])}
        d.read(listed("H-1", updated=NOW + 31), listed("H-2"), other("X-1", updated=NOW + 31), other("X-2"), other("X-3"), at=NOW + 40)
        self.assertEqual(sorted(e["job"]["text"] for e in d.poll()), ["foreign id", "of the other workspace's namesake"])
        self.assertEqual(d.w.state()["me"], {"horvind": ME, "drugi": "u-oth"})

    def test_the_old_saved_form_with_one_id_loads_without_false_events(self):
        d = Desk({"since": NOW, "me": ME, "me_name": "dm", "seen": {"H-1": NOW - 1000}, "told": []})
        d.answers = {"H-1": detail_answer("H-1", comments=[("c1", ME, NOW + 10, "own"), ("c2", OTHER, NOW - 5, "before")])}
        d.read(listed("H-1"), at=NOW + 20)
        self.assertEqual(d.poll(), [], "nothing that was before, nothing of his own")
        self.assertEqual(d.w.state()["me"], {"horvind": ME})

    def test_his_name_alone_is_not_what_makes_him_him(self):
        """By id: another person with the same display name is somebody else."""
        d = Desk()
        d.read(listed("H-1"))
        d.answers = {"H-1": detail_answer("H-1", comments=[("c1", OTHER, NOW + 10, "a")])}
        d.answers["H-1"]["result"]["comments"][0]["user"]["id"] = "u-other-dm"
        d.answers["H-1"]["result"]["comments"][0]["user"]["displayName"] = "dm"
        d.read(listed("H-1", updated=NOW + 31), at=NOW + 40)
        self.assertEqual(len(d.poll()), 1, "the same name with another id is somebody else")

    def test_karlo_has_his_picture_the_others_their_initials(self):
        with mock.patch.object(n, "cached_avatar", return_value=n.CACHE + "/avatar-karlocicko.png"):
            d = Desk()
            d.read(listed("H-1"))
            NAMES["u-karlo"], NAMES["u-karlov"] = "Karlo", "karlo.kovac"
            self.addCleanup(NAMES.pop, "u-karlo")
            self.addCleanup(NAMES.pop, "u-karlov")
            d.answers = {"H-1": detail_answer("H-1", comments=[("c1", "u-karlo", NOW + 10, "a"), ("c2", OTHER, NOW + 11, "b"), ("c3", "u-karlov", NOW + 12, "c")])}
            d.read(listed("H-1", updated=NOW + 31), at=NOW + 40)
            ev = d.poll()
        self.assertEqual([(e["job"]["initials"], bool(e["job"]["avatar"])) for e in ev], [("KA", True), ("AB", False), ("KK", False)], "only the name karlo (or karlocicko), whatever the case")
        self.assertEqual([n.initials(x) for x in ("antonijo.belina", "karlo", "", "!!", "Ana Marija Kos")], ["AB", "KA", "", "", "AM"])

    def test_the_state_is_what_a_restart_needs_and_nothing_bad_gets_in(self):
        w = n.LinearWatch(lambda i: None, {"since": "x", "me": "a b", "seen": {"H-1": 5, "bad": 1}, "told": [1, "t"]})
        self.assertEqual((w.since, w.me, w.seen, w.told), (None, {}, {}, ["t"]))
        w = n.LinearWatch(lambda i: None, {"since": 7, "seen": {"H-1": 5, "bad": 1, "H-2": True}})
        self.assertEqual(w.seen, {"H-1": 5.0})


class Rows(unittest.TestCase):
    """The rows of the trail for Linear: one per task, apart from the rows of pull requests."""

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.t = n.Trail(os.path.join(self.dir.name, "trail.json"))

    def job(self, ident="H-1", kind="linearcomment", made=1000, **over):
        j = {"kind": kind, "ident": ident, "title": "Naslov", "text": "tekst", "url": "https://linear.app/horvind/issue/%s/x" % ident, "priority": 1, "state": "started",
             "stateName": "Todo", "team": ident.split("-")[0], "author": "ana.baric", "initials": "AB", "avatar": "", "made": made}
        j.update(over)
        return j

    def pr(self, i):
        return {"kind": "karlomerged", "url": PR % i, "repo": "horvind-admin", "number": i, "title": "T", "text": "x", "made": 1000 + i}

    def test_the_row_has_everything_the_card_needs(self):
        self.assertTrue(self.t.add(self.job()))
        r = self.t.read()[0]
        self.assertEqual({k: r[k] for k in r if k != "at"}, {"id": "linear:H-1", "kind": "linearcomment", "ident": "H-1", "number": 1, "team": "H", "url": "https://linear.app/horvind/issue/H-1/x",
                                                              "title": "Naslov", "text": "tekst", "priority": 1, "state": "started", "stateName": "Todo", "author": "ana.baric",
                                                              "initials": "AB", "avatar": "", "made": 1000})

    def test_one_row_per_task_the_newest_and_an_older_one_does_not_replace_it(self):
        self.t.add(self.job("H-1", "linearnew", 1000))
        self.t.add(self.job("H-1", "linearcomment", 3000, text="treći"))
        self.t.add(self.job("H-1", "linearcomment", 2000, text="drugi"))
        self.assertEqual([(r["kind"], r["text"]) for r in self.t.read()], [("linearcomment", "treći")])

    def test_a_bad_address_picture_or_identifier_is_not_taken(self):
        self.t.add(self.job("H-1", url="https://evil.example/h/issue/H-1", avatar="/etc/passwd"))
        self.assertEqual((self.t.read()[0]["url"], self.t.read()[0]["avatar"]), ("", ""))
        self.assertFalse(self.t.add(self.job("nonsense")))
        self.assertEqual(len(self.t.read()), 1)

    def test_one_event_goes_when_looked_at_and_a_newer_one_of_the_task_stays(self):
        self.t.add(self.job("H-1", made=1000))
        self.t.seen("linear:H-1", "linearcomment", 999)
        self.assertEqual(len(self.t.read()), 1, "another event")
        self.t.seen("linear:H-1", "linearcomment", 1000)
        self.assertEqual(self.t.read(), [])
        self.t.add(self.job("H-2"))
        self.t.seen("linear:H-2")
        self.assertEqual(self.t.read(), [])

    def test_the_rows_of_linear_go_one_by_one_and_all_of_the_pull_requests_leaves_them(self):
        self.t.add(self.pr(1))
        self.t.add(self.job("H-1"))
        self.t.add(self.job("H-2"))
        rows = {r["id"]: r for r in self.t.read()}
        pr_id = next(k for k in rows if not k.startswith("linear:"))
        self.t.seen("linear:H-1", rows["linear:H-1"]["kind"], rows["linear:H-1"]["made"])
        self.assertEqual(sorted(r["id"] for r in self.t.read()), sorted([pr_id, "linear:H-2"]))
        self.t.add(self.job("H-3"))
        self.t.seen_all()
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["linear:H-2", "linear:H-3"], "'all' is the pull requests' own")
        self.assertFalse(hasattr(self.t, "seen_linear"), "no call takes a row that the island has not shown")

    def test_linear_never_pushes_a_pull_request_out(self):
        for i in range(1, n.TRAIL_MAX + 1):
            self.t.add(self.pr(i))
        full = self.t.read()
        for i in range(1, 30):
            self.t.add(self.job("H-%d" % i, made=1000 + i))
        rows = self.t.read()
        self.assertEqual([r for r in rows if r["kind"] == "karlomerged"], full)
        self.assertEqual(len([r for r in rows if r["kind"].startswith("linear")]), n.TRAIL_LINEAR_MAX)
        self.assertEqual(rows[0]["id"], "linear:H-29", "newest first")

    def test_a_pull_request_never_pushes_linear_out(self):
        for i in range(1, 6):
            self.t.add(self.job("H-%d" % i))
        for i in range(1, 40):
            self.t.add(self.pr(i))
        self.assertEqual(len([r for r in self.t.read() if r["kind"].startswith("linear")]), 5)


class Details(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.runtime = os.path.join(self.dir.name, "orca-runtime.json")
        with open(self.runtime, "w") as f:
            json.dump({"pid": os.getpid()}, f)
        for p in (mock.patch.object(n, "ORCA_RUNTIME", self.runtime), mock.patch.dict(os.environ, {"PATH": self.dir.name + ":/usr/bin:/bin"})):
            p.start()
            self.addCleanup(p.stop)

    def test_it_asks_for_comments_and_activity_and_reads_only(self):
        log = os.path.join(self.dir.name, "args")
        fake_cli(self.dir.name, 'echo "$@" > %s\ncat <<\'EOF\'\n%s\nEOF' % (log, json.dumps(detail_answer("H-5"))))
        got = n.fetch_linear_issue("H-5")
        self.assertEqual((got["title"], got["creator"]["id"]), ("Naslov", OTHER))
        with open(log) as f:
            said = f.read().split()
        self.assertEqual(said[:3], ["linear", "issue", "H-5"])
        self.assertTrue({"--comments", "--activity", "--json"} <= set(said))
        self.assertFalse({"create", "update", "comment", "close", "set", "save-issue"} & set(said))

    def test_closed_orca_a_strange_identifier_bad_json_and_a_late_answer_are_no_answer(self):
        log = os.path.join(self.dir.name, "called")
        fake_cli(self.dir.name, "touch %s" % log)
        self.assertIsNone(n.fetch_linear_issue("--help"))
        self.assertIsNone(n.fetch_linear_issue("h-5"))
        os.remove(self.runtime)
        self.assertIsNone(n.fetch_linear_issue("H-5"))
        self.assertFalse(os.path.exists(log), "Orca closed: the CLI is not called")
        with open(self.runtime, "w") as f:
            json.dump({"pid": os.getpid()}, f)
        fake_cli(self.dir.name, "echo 'not json'")
        self.assertIsNone(n.fetch_linear_issue("H-5"))
        fake_cli(self.dir.name, "sleep 5\necho '{}'")
        with mock.patch.object(n, "LINEAR_DETAIL_WAIT", 1):
            self.assertIsNone(n.fetch_linear_issue("H-5"))


class Whole(unittest.TestCase):
    """news.py as a process, with a made-up Orca: the list and the tasks are files that the test changes."""

    RUN = ("import sys; sys.path.insert(0, %r); from otok import load; n = load('news'); n.LINEAR_EVERY, n.LINEAR_MIN, n.LINEAR_RETRY = 1, 0, 1; n.main()"
           % os.path.dirname(os.path.abspath(__file__)))

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        d = self.dir.name
        os.makedirs(os.path.join(d, ".config/orca"))
        os.makedirs(os.path.join(d, "bin"))
        self.procs = []
        self.addCleanup(lambda: [self.stop(p) for p in self.procs])
        fake_cli(os.path.join(d, "bin"), 'if [ "$2" = list ]; then cat "$HOME/list.json"; else cat "$HOME/issue-$3.json" 2>/dev/null || echo \'{"ok":false}\'; fi')

    def put(self, name, data):
        with open(os.path.join(self.dir.name, name), "w") as f:
            json.dump(data, f)

    def start(self):
        d = self.dir.name
        self.put(".config/orca/orca-runtime.json", {"pid": os.getpid()})
        p = subprocess.Popen([sys.executable, "-B", "-c", self.RUN], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                             env=dict(os.environ, HOME=d, PATH=os.path.join(d, "bin") + ":/usr/bin:/bin"))
        self.procs.append(p)
        return p

    def stop(self, p):
        if p.poll() is None:
            p.stdin.close()
            try:
                p.wait(5)
            except subprocess.TimeoutExpired:
                p.kill()
        p.stdout.close()

    def until(self, p, ok, wait=15):
        import select
        end, seen = time.monotonic() + wait, []
        while time.monotonic() < end:
            if select.select([p.stdout], [], [], 1)[0]:
                got = json.loads(p.stdout.readline())
                seen.append(got)
                if ok(got):
                    return got
        self.fail("očekivanog retka nema; zadnji: %s" % (seen[-1]["linear"] if seen else None))

    def say(self, p, text):
        p.stdin.write(text.encode() + b"\n")
        p.stdin.flush()

    def test_the_whole_way_from_the_list_to_the_trail_and_back(self):
        now = time.time()
        later = now + 3600  # what happens after the first reading, however slow the machine is
        task = lambda i, upd: issue("H-%d" % i, updatedAt=iso(upd), assignee={"id": ME})
        self.put("list.json", answer(task(1, now - 100)))
        p = self.start()
        got = self.until(p, lambda g: g["linear"]["issues"])
        self.assertEqual((got["events"], got["trail"]), ([], []), "the first reading is quiet")
        time.sleep(2.5)
        self.put("issue-H-9.json", detail_answer("H-9", creator=OTHER, created=later))
        self.put("issue-H-1.json", detail_answer("H-1", comments=[("c1", OTHER, later, "pogledaj"), ("c0", ME, later + 1, "moje")]))
        self.put("list.json", answer(task(1, later + 7), task(9, later + 8)))
        got = self.until(p, lambda g: g["events"])
        self.assertEqual(sorted((e["job"]["kind"], e["job"]["ident"]) for e in got["events"] if e["k"] == "linear"),
                         [("linearcomment", "H-1"), ("linearnew", "H-9")])
        got = self.until(p, lambda g: len(g["trail"]) == 2)
        self.assertEqual(sorted(r["id"] for r in got["trail"]), ["linear:H-1", "linear:H-9"])
        row = next(r for r in got["trail"] if r["id"] == "linear:H-1")
        self.say(p, "trail seen linear:H-1 linearcomment %d" % row["made"])
        got = self.until(p, lambda g: len(g["trail"]) == 1)
        self.assertEqual(got["trail"][0]["id"], "linear:H-9")
        self.say(p, "trail seen linear:H-9 linearnew %d" % next(r for r in got["trail"] if r["id"] == "linear:H-9")["made"])
        self.until(p, lambda g: g["trail"] == [])
        self.stop(p)
        p = self.start()  # a restart: the same things are not told again
        got = self.until(p, lambda g: g["linear"]["issues"])
        time.sleep(3)
        self.say(p, "poke")
        quiet = []
        end = time.monotonic() + 4
        import select
        while time.monotonic() < end:
            if select.select([p.stdout], [], [], 1)[0]:
                quiet.append(json.loads(p.stdout.readline()))
        self.assertEqual([e for g in [got] + quiet for e in g["events"]], [])
        self.assertTrue(all(g["trail"] == [] for g in quiet))

    def test_a_failed_details_call_is_made_up_for_and_does_not_hold_back_the_list(self):
        now = time.time()
        later = now + 3600  # what happens after the first reading, however slow the machine is
        task = lambda i, upd: issue("H-%d" % i, updatedAt=iso(upd), assignee={"id": ME})
        self.put("list.json", answer(task(1, now - 100)))
        p = self.start()
        self.until(p, lambda g: g["linear"]["issues"])
        time.sleep(2.5)
        self.put("list.json", answer(task(1, now - 100), task(9, later + 8)))  # no issue-H-9.json yet: the call fails
        got = self.until(p, lambda g: len(g["linear"]["issues"]) == 2)
        self.assertEqual(got["events"], [], "the list is there, nothing wrong is told")
        self.put("issue-H-9.json", detail_answer("H-9", creator=OTHER, created=later))
        got = self.until(p, lambda g: g["events"], wait=20)
        self.assertEqual([e["job"]["ident"] for e in got["events"]], ["H-9"])


if __name__ == "__main__":
    unittest.main()
