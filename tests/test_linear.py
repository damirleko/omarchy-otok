"""news.py 1.81.0: Damir's Linear tasks, read straight from Linear's API (read only), and the pull request each task has."""
import http.server
import json
import os
import subprocess
import tempfile
import threading
import time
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
        lin.update(200, 1200.0); self.assertTrue(lin.update(201, 1201.0), "only the reason changed: it is told")
        lin.update(400, 1400.0); self.assertFalse(lin.update(401, 1401.0), "the same reason again: nothing changed")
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
        self.assertEqual(n.Linear(lambda: Fut(None), "nonsense").view(), {"issues": [], "at": 0, "why": "", "states": {}})

    def test_the_view_gives_each_task_its_pull_request(self):
        lin = self.make([[self.task(5), self.task(6)]])
        lin.update(0, 1000.0); lin.update(1, 1001.0)
        lin.take_heads({"open": [("damir/h-5-x", PR % 1)], "merged": []})
        v = lin.view()
        self.assertEqual([t["pr"] for t in v["issues"]], [{"url": PR % 1, "kind": "open"}, None])
        self.assertEqual(v["at"], 1001000)
        lin.take_heads(None)
        self.assertIsNotNone(lin.view()["issues"][0]["pr"], "no answer of GitHub: the last heads stay")


KEY = "lin_api_FAKE0key1for2tests3only4abcdefgh"  # a made-up key: the tests never see a real one


class FakeLinear:
    """A made-up api.linear.app on 127.0.0.1: it answers the two questions of news.py from `nodes` (the list) and `details` (ident -> API shaped issue with
    "comments", "history", newest first), a page at a time, and records every request. `script` holds canned answers (status, headers, body) that go first."""

    def __init__(self):
        self.log, self.script, self.nodes, self.details = [], [], [], {}
        self.db, self.teams, self.mutations, self.mut_script, self.on_write = {}, {}, [], [], None  # 1.82.0: the tasks as Linear holds them, the states of the teams, what was written
        self.descs, self.files = {}, {}  # 1.83.0: ident -> {"description", "updatedAt", "comments": how many}; path -> (status, type, bytes) of a picture
        self.order = "desc"  # "asc": the connections come oldest first (to see that nothing depends on the order being the one that is usual)
        outer = self

        class Handler(http.server.BaseHTTPRequestHandler):
            def log_message(self, *a):
                pass

            def do_GET(self):
                outer.log.append({"path": self.path, "method": "GET", "headers": dict(self.headers), "body": ""})
                status, ctype, raw = outer.files.get(self.path, (404, "text/plain", b"no"))
                self.send_response(status)
                self.send_header("Content-Type", ctype)
                if status in (301, 302):
                    self.send_header("Location", "http://127.0.0.1:1/elsewhere.png")
                self.send_header("Content-Length", str(len(raw)))
                self.end_headers()
                self.wfile.write(raw)

            def do_POST(self):
                body = self.rfile.read(int(self.headers.get("Content-Length") or 0)).decode()
                outer.log.append({"path": self.path, "method": "POST", "headers": dict(self.headers), "body": body})
                status, headers, data = outer.script.pop(0) if outer.script else outer.answer(body)
                raw = data if isinstance(data, bytes) else json.dumps(data).encode()
                self.send_response(status)
                for k, v in dict({"Content-Type": "application/json"}, **headers).items():
                    self.send_header(k, v)
                self.send_header("Content-Length", str(len(raw)))
                self.end_headers()
                try:
                    self.wfile.write(raw)
                except OSError:  # the one who asked gave up (a late answer)
                    pass


        self.server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.url = "http://127.0.0.1:%d/graphql" % self.server.server_address[1]
        threading.Thread(target=self.server.serve_forever, daemon=True).start()

    def close(self):
        self.server.shutdown()
        self.server.server_close()

    def answer(self, body):
        q = json.loads(body)
        v = q.get("variables") or {}
        text = q["query"]
        if text.lstrip().startswith("mutation"):
            return self.mutate(v)
        if "viewer" in text:
            return 200, {}, {"data": {"viewer": {"id": ME}, "issue": self.db.get(v.get("id"))}}
        if "description" in text:  # 1.83.0: the details the island shows
            d = self.descs.get(v.get("id"))
            if d is None:
                return 200, {}, {"data": {"issue": None}}
            return 200, {}, {"data": {"issue": {"identifier": v["id"], "updatedAt": d.get("updatedAt", "2026-12-20T10:00:00.000Z"), "description": d.get("description"),
                                                "comments": {"nodes": [{"id": "c%d" % i} for i in range(min(d.get("comments", 0), 50))],
                                                             "pageInfo": {"hasNextPage": d.get("comments", 0) > 50}}}}}
        if "teams(" in text:
            return 200, {}, {"data": teams_data(self.teams)}
        if "issues(" in q["query"]:
            for nd in self.nodes:  # what was written shows in the list
                i = isinstance(nd, dict) and self.db.get(nd.get("identifier"))
                if i:
                    nd["state"], nd["priority"] = dict(i["state"]), i["priority"]
            return 200, {}, {"data": {"issues": {"nodes": self.nodes[: v.get("n", 100)]}}}
        det = self.details.get(v.get("id"))
        if det is None:
            return 200, {}, {"data": {"issue": None}}
        out = {k: det[k] for k in det if k not in ("comments", "history")}
        for key, on, after in (("comments", v.get("c"), v.get("ca")), ("history", v.get("h"), v.get("ha"))):
            if on:
                rows = sorted(det[key], key=lambda x: x["createdAt"], reverse=self.order == "desc")
                at = int(after or 0)
                page = rows[at: at + v["n"]]
                out[key] = {"nodes": page, "pageInfo": {"hasNextPage": at + v["n"] < len(rows), "endCursor": str(at + v["n"])}}
        return 200, {}, {"data": {"issue": out}}

    def mutate(self, v):
        """issueUpdate as Linear does it: by the id of the task, what is in `input` is set, and the task is answered as it is then."""
        self.mutations.append(v)
        if self.mut_script:
            return self.mut_script.pop(0)
        i = next((x for x in self.db.values() if x["id"] == v["id"]), None)
        if i is None:
            return 200, {}, {"errors": [{"message": "Entity not found"}], "data": None}
        inp = v["input"]
        if "stateId" in inp:
            i["state"] = next(dict(x) for st in self.teams.values() for x in st if x["id"] == inp["stateId"])
        if "priority" in inp:
            i["priority"] = inp["priority"]
        if self.on_write:
            self.on_write(i, inp)
        return 200, {}, {"data": {"issueUpdate": {"success": True, "issue": i}}}

    def set_detail(self, orca):
        """The answer of a task in Orca's shape (detail_answer) becomes the answer of Linear's API."""
        res = orca["result"]
        det = dict(res["issue"], comments=[dict(c) for c in res["comments"]],
                   history=[{"id": a["id"], "createdAt": a["createdAt"], "actor": a["actor"], "fromAssignee": a["changes"][0]["from"], "toAssignee": a["changes"][0]["to"]}
                            for a in res["activity"]])
        self.details[res["issue"]["identifier"]] = det


class Wire(unittest.TestCase):
    """What the tests of the way to Linear share: a made-up secret-tool with a made-up key and a made-up Linear; no real network, no real key."""

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.bin = os.path.join(self.dir.name, "bin")
        os.makedirs(self.bin)
        self.store = os.path.join(self.dir.name, "key")
        self.argv = os.path.join(self.dir.name, "argv")
        self.keyring(KEY)
        self.srv = FakeLinear()
        self.addCleanup(self.srv.close)
        for p in (mock.patch.object(n, "LINEAR_API", self.srv.url), mock.patch.dict(os.environ, {"PATH": self.bin + ":/usr/bin:/bin"}), mock.patch.object(n, "GATE", n.LinearGate())):
            p.start()
            self.addCleanup(p.stop)

    def keyring(self, key=None, mode="ok"):
        """What the made-up secret-tool does: gives the key, finds none (exit 1, no words), is locked (exit 1 and a complaint) or never answers."""
        if key is not None:
            with open(self.store, "w") as f:
                f.write(key + "\n")
        body = {"ok": 'echo "$@" >> %s\ncat %s' % (self.argv, self.store), "none": "exit 1", "locked": "echo 'Cannot get secret of a locked collection' >&2\nexit 1", "slow": "sleep 5"}[mode]
        path = os.path.join(self.bin, "secret-tool")
        with open(path, "w") as f:
            f.write("#!/bin/sh\n" + body + "\n")
        os.chmod(path, 0o755)

    def why(self, fn, *a):
        with self.assertRaises(n.LinearError) as c:
            fn(*a)
        return c.exception

    def node(self, ident, **over):
        d = issue(ident, assignee={"id": ME})
        d.update(over)
        return d


class Link(Wire):
    """The way to Linear: the key from the keyring, the question, every way that it fails."""

    def test_the_list_is_asked_with_the_key_in_the_header_only_and_only_reading(self):
        self.srv.nodes = [self.node("H-1", priority=3), self.node("H-2", priority=1), self.node("H-3", state={"name": "Done", "type": "completed"}),
                          self.node("H-4", state={"name": "Dup", "type": "duplicate"}), self.node("H-5", state={"name": "No", "type": "canceled"})]
        self.assertEqual([t["id"] for t in n.fetch_linear()], ["H-2", "H-1"], "most urgent first; completed, canceled and duplicate are gone")
        r = self.srv.log[0]
        self.assertEqual((r["method"], r["path"], r["headers"]["Authorization"]), ("POST", "/graphql", KEY), "the key as it is, without Bearer")
        q = json.loads(r["body"])
        self.assertNotIn("mutation", q["query"].lower())
        self.assertNotIn(KEY, r["body"], "never in the body")
        self.assertNotIn(KEY, r["path"], "never in the address")
        with open(self.argv) as f:
            self.assertEqual(f.read().split(), ["lookup", "service", "otok", "account", "linear"])
        self.assertIn("isMe", q["query"], "the tasks of the owner of the key")
        for s in ("completed", "canceled", "duplicate"):
            self.assertIn(s, q["query"])

    def test_the_key_is_asked_of_the_keyring_once_and_kept_in_memory_only(self):
        n.fetch_linear(); n.fetch_linear()
        with open(self.argv) as f:
            self.assertEqual(len(f.read().splitlines()), 1)
        self.assertEqual(len(self.srv.log), 2)

    def test_no_key_is_no_key_and_nothing_is_asked_of_linear(self):
        for mode in ("none", "locked", "slow"):
            self.keyring(mode=mode)
            with mock.patch.object(n, "SECRET_WAIT", 1):
                self.assertEqual(self.why(n.fetch_linear).why, "nokey", mode)
        self.assertEqual(self.srv.log, [])
        os.environ["PATH"] = "/nonexistent"
        self.assertEqual(self.why(n.fetch_linear).why, "nokey", "no secret-tool at all")

    def test_a_locked_keyring_is_not_remembered_as_no_key(self):
        self.keyring(mode="locked")
        self.assertEqual(self.why(n.fetch_linear).why, "nokey")
        self.keyring(KEY)  # unlocked
        self.srv.nodes = [self.node("H-1")]
        self.assertEqual([t["id"] for t in n.fetch_linear()], ["H-1"])

    def test_a_key_that_is_not_a_plain_word_is_no_key(self):
        for bad in ("short", "has space in it 12345", "line\nbreak-123456789", "\u010dir_ilica_12345678"):
            self.keyring(bad)
            self.assertEqual(self.why(n.fetch_linear).why, "nokey", bad)
        self.assertEqual(self.srv.log, [])

    def test_a_key_that_linear_does_not_take_is_refused_and_asked_of_the_keyring_again(self):
        auth = {"errors": [{"message": "Authentication required", "extensions": {"type": "authentication error", "code": "AUTHENTICATION_ERROR"}}]}
        for status in (401, 403, 400, 200):
            n.GATE.key = None
            self.srv.script = [(status, {}, auth)]
            self.assertEqual(self.why(n.fetch_linear).why, "refused", status)
            self.assertIsNone(n.GATE.key, "a refused key is not kept")
        self.srv.script = [(401, {}, b"not even json")]
        self.assertEqual(self.why(n.fetch_linear).why, "refused")
        self.srv.nodes = [self.node("H-1")]
        self.keyring("lin_api_ANOTHER0KEY0AFTER0A0CHANGE00")
        self.assertEqual([t["id"] for t in n.fetch_linear()], ["H-1"])
        self.assertEqual(self.srv.log[-1]["headers"]["Authorization"], "lin_api_ANOTHER0KEY0AFTER0A0CHANGE00")

    def test_a_limit_is_waited_out_and_nothing_is_asked_meanwhile(self):
        e = self.why_of([(429, {"Retry-After": "7"}, {"errors": []})])
        self.assertEqual((e.why, e.wait), ("limited", 7))
        asked = len(self.srv.log)
        self.assertEqual(self.why(n.fetch_linear).why, "limited")
        self.assertEqual(len(self.srv.log), asked, "not a request while Linear says wait")
        self.assertGreater(self.why(n.fetch_linear).wait, 0)
        n.GATE.until = 0
        e = self.why_of([(400, {"Retry-After": "30"}, {"errors": [{"message": "x", "extensions": {"code": "RATELIMITED", "type": "ratelimited"}}]})])
        self.assertEqual((e.why, e.wait), ("limited", 30), "Linear says it also as an error of the answer")
        n.GATE.until = 0
        e = self.why_of([(429, {}, b"")])
        self.assertEqual((e.why, e.wait), ("limited", n.LINEAR_EVERY), "no word of how long: the usual time")
        n.GATE.until = 0
        e = self.why_of([(429, {"X-RateLimit-Requests-Reset": str(int((time.time() + 40) * 1000))}, b"")])
        self.assertTrue(30 <= e.wait <= 41, e.wait)
        n.GATE.until = 0
        self.assertEqual(self.why_of([(429, {"Retry-After": "999999"}, b"")]).wait, 3600, "at most an hour")

    def why_of(self, script):
        self.srv.script = script
        return self.why(n.fetch_linear)

    def test_no_answer_or_not_a_whole_one_is_a_failure_never_an_empty_list(self):
        whole = {"data": {"issues": {"nodes": [self.node("H-1")]}}}
        for what, script in (("500", [(500, {}, {"data": {"issues": {"nodes": []}}})]), ("html", [(200, {}, b"<html>")]), ("empty body", [(200, {}, b"")]),
                             ("not an object", [(200, {}, [])]), ("errors with data", [(200, {}, dict(whole, errors=[{"message": "boom"}]))]),
                             ("errors alone", [(200, {}, {"errors": [{"message": "boom"}]})]), ("no data", [(200, {}, {})]),
                             ("data null", [(200, {}, {"data": None})]), ("no nodes", [(200, {}, {"data": {"issues": {}}})]), ("nodes not a list", [(200, {}, {"data": {"issues": {"nodes": "x"}}})]),
                             ("graphql error with 400", [(400, {}, {"errors": [{"message": "Syntax Error"}]})])):
            self.assertEqual(self.why_of(script).why, "network", what)
        with mock.patch.object(n, "LINEAR_BYTES", 50):
            self.srv.script = [(200, {}, whole)]
            self.assertEqual(self.why(n.fetch_linear).why, "network", "an answer that is too big")
        self.srv.nodes = []
        self.assertEqual(n.fetch_linear(), [], "an empty list that Linear really gave is a whole answer")

    def test_no_connection_and_a_late_answer_are_the_network(self):
        with mock.patch.object(n, "LINEAR_API", "http://127.0.0.1:1/graphql"):
            self.assertEqual(self.why(n.fetch_linear).why, "network")
        slow = FakeLinear()
        self.addCleanup(slow.close)
        orig = slow.answer
        slow.answer = lambda body: (time.sleep(3), orig(body))[1]
        with mock.patch.object(n, "LINEAR_API", slow.url), mock.patch.object(n, "LINEAR_WAIT", 1):
            self.assertEqual(self.why(n.fetch_linear).why, "network")

    def test_a_redirect_is_refused_and_the_key_goes_nowhere_else(self):
        other = FakeLinear()
        self.addCleanup(other.close)
        for code in (301, 302, 307, 308):
            self.srv.script = [(code, {"Location": other.url}, b"")]
            self.assertEqual(self.why(n.fetch_linear).why, "network", code)
        self.assertEqual(other.log, [], "the other address was never asked, so it never saw the key")

    def test_the_key_is_in_no_error_and_no_trace(self):
        import traceback
        cases = [[(401, {}, {"errors": [{"extensions": {"code": "AUTHENTICATION_ERROR"}}]})], [(429, {"Retry-After": "5"}, b"")], [(500, {}, b"x")], [(302, {"Location": "http://127.0.0.1:1/"}, b"")]]
        for script in cases:
            self.srv.script = list(script)
            n.GATE.until = 0
            try:
                n.fetch_linear()
            except n.LinearError as e:
                text = "".join(traceback.format_exception(type(e), e, e.__traceback__)) + repr(e) + str(e) + repr(vars(e))
                self.assertNotIn(KEY, text)
                self.assertNotIn("Authorization", text)
        with mock.patch.object(n, "linear_opener", side_effect=RuntimeError("boom")):
            e = self.why(n.fetch_linear)
        self.assertEqual(e.why, "network", "whatever goes wrong inside is the network, and says nothing more")
        self.assertNotIn(KEY, "".join(traceback.format_exception(type(e), e, e.__traceback__)))

    def test_a_task_answered_with_things_that_are_not_a_task_is_left_out_not_the_list(self):
        self.srv.nodes = [self.node("H-1"), {"identifier": "bad id"}, "x", None, self.node("H-2", url="https://evil.example/x")]
        got = n.fetch_linear()
        self.assertEqual([(t["id"], t["url"]) for t in got], [("H-2", ""), ("H-1", "https://linear.app/horvind/issue/H-1/naslov")])

    def comments(self, count, user="u-ana"):
        start = NOW + 1
        return [{"id": "c%03d" % i, "body": "b%d" % i, "createdAt": iso(start + i), "user": person(user)} for i in range(count)]

    def api_detail(self, ident, comments=(), history=()):
        det = dict(detail_answer(ident)["result"]["issue"], comments=list(comments), history=list(history))
        self.srv.details[ident] = det
        return det

    def test_the_details_have_the_shape_the_rest_of_the_code_knows_whichever_the_source(self):
        orca = detail_answer("H-7", creator=OTHER, created=NOW - 500, comments=[("c1", OTHER, NOW + 10, "tekst"), ("c2", ME, NOW + 20, "moje")], assigns=[("a1", THIRD, NOW + 5, ME)])
        self.srv.set_detail(orca)
        got, want = n.fetch_linear_issue("H-7"), n.parse_linear_issue(orca, "H-7")
        for d in (got, want):
            d["comments"].sort(key=lambda c: c["id"])
        self.assertEqual(got, want, "the same ids, people, times and words from Linear's API as from Orca (the order of the comments is Linear's)")
        r = json.loads(self.srv.log[0]["body"])
        self.assertNotIn("mutation", r["query"].lower())
        self.assertEqual(r["variables"]["id"], "H-7")
        self.assertEqual(self.srv.log[0]["headers"]["Authorization"], KEY)

    def test_the_real_shape_of_an_assignment_is_the_one_that_is_read(self):
        """Taken from a real answer of 20.12.2026. (H-101: karlo gave it to damir): Linear's history with fromAssignee and toAssignee, the actor, the id of the entry."""
        self.api_detail("H-101", history=[{"id": "2a43e3bd-3730-49b8-a5a8-6c6766430f89", "createdAt": "2026-12-15T07:19:48.848Z", "actor": {"id": "0c94bb4f", "name": "Karlo Čičko", "displayName": "karlo"},
                                          "fromAssignee": {"id": "0c94bb4f", "name": "Karlo Čičko", "displayName": "karlo"}, "toAssignee": {"id": "07aff9ea", "name": "Damir Leko", "displayName": "damir"}},
                                         {"id": "state", "createdAt": "2026-12-16T07:19:48.848Z", "actor": {"id": "07aff9ea", "displayName": "damir"}, "fromAssignee": None, "toAssignee": None}])
        d = n.fetch_linear_issue("H-101")
        self.assertEqual(len(d["assigns"]), 1, "an entry of the history that is no change of the assignee is no assignment")
        a = d["assigns"][0]
        self.assertEqual((a["id"], a["by"]["id"], a["by"]["name"], a["to"], int(a["at"])), ("2a43e3bd-3730-49b8-a5a8-6c6766430f89", "0c94bb4f", "karlo", {"07aff9ea", "damir", "damir leko"}, 1797319188))

    def test_an_assignment_by_somebody_else_is_news_and_one_by_himself_is_not(self):
        both = lambda ident, who: self.api_detail(ident, history=[{"id": "h-" + ident, "createdAt": iso(NOW + 30), "actor": person(who), "fromAssignee": None, "toAssignee": person(ME)}])
        both("H-1", THIRD)
        both("H-2", ME)
        w = n.LinearWatch(lambda i: Fut(n.fetch_linear_issue(i, NOW)), {"since": NOW, "me": {"horvind": ME}, "me_name": {"horvind": "dm"}, "seen": {}, "told": []})
        w.reading([listed("H-1", updated=NOW + 31), listed("H-2", updated=NOW + 31)], NOW + 40)
        ev = w.poll(1.0, NOW + 41) + w.poll(2.0, NOW + 41)  # asked, then answered
        self.assertEqual([(e["job"]["kind"], e["job"]["ident"], e["job"]["author"]) for e in ev], [("linearnew", "H-1", "ivo.ivic")], "his own assignment of H-2 is no card")

    def test_more_comments_than_one_page_none_is_lost(self):
        for order in ("desc", "asc"):
            self.srv.order = order
            self.api_detail("H-1", comments=self.comments(130))
            d = n.fetch_linear_issue("H-1")  # no `since`: all that there is
            self.assertEqual(sorted(c["id"] for c in d["comments"]), ["c%03d" % i for i in range(130)], order)
            self.assertEqual(len(self.srv.log), 3, "3 pages of 50 for 130 comments, in either order")
            self.srv.log.clear()
            d = n.fetch_linear_issue("H-1", NOW + 120.5)  # a comment is new only when it is after `since`: the newest page is enough when the order is the usual one
            self.assertTrue({"c125", "c129"} <= {c["id"] for c in d["comments"]}, order)
            self.srv.log.clear()

    def test_a_new_comment_behind_a_full_page_is_never_hidden_and_what_cannot_be_reached_is_no_answer(self):
        self.api_detail("H-1", comments=self.comments(130))
        got = n.fetch_linear_issue("H-1", NOW + 1)
        self.assertEqual(len(got["comments"]), 130, "since is before all of them: the pages go to the end")
        with mock.patch.object(n, "LINEAR_PAGES", 2):
            self.assertIsNone(n.fetch_linear_issue("H-1", NOW), "130 comments all newer than since do not fit 2 pages of 50: not a whole answer, and so no silence about the rest")
        with mock.patch.object(n, "LINEAR_PAGES", 2):
            got = n.fetch_linear_issue("H-1", NOW + 110.5)
            self.assertIsNotNone(got, "the page that shows a comment older than since is as far as it needs to go")
            self.assertIn("c129", [c["id"] for c in got["comments"]])

    def test_the_history_is_paged_too_and_an_assignment_behind_the_first_page_is_found(self):
        hist = [{"id": "h%03d" % i, "createdAt": iso(NOW + 100 + i), "actor": person(OTHER), "fromAssignee": None, "toAssignee": person(THIRD)} for i in range(60)]
        hist.append({"id": "mine", "createdAt": iso(NOW + 5), "actor": person(THIRD), "fromAssignee": None, "toAssignee": person(ME)})
        self.api_detail("H-1", history=hist)
        got = n.fetch_linear_issue("H-1", NOW)
        self.assertIn("mine", [a["id"] for a in got["assigns"]])
        self.assertEqual(len(got["assigns"]), 61)

    def test_a_task_that_is_not_there_or_has_a_wrong_name_is_no_answer(self):
        self.assertIsNone(n.fetch_linear_issue("H-404"))
        self.assertIsNone(n.fetch_linear_issue("--help"))
        self.assertIsNone(n.fetch_linear_issue("h-5"))
        self.api_detail("H-6")
        self.srv.details["H-5"] = self.srv.details["H-6"]
        self.assertIsNone(n.fetch_linear_issue("H-5"), "the answer is for another task")
        self.srv.script = [(200, {}, {"data": {"issue": {"identifier": "H-1"}}})]
        self.assertIsNone(n.fetch_linear_issue("H-1"), "no comments in the answer")
        self.srv.script = [(401, {}, {"errors": [{"extensions": {"code": "AUTHENTICATION_ERROR"}}]})]
        self.assertIsNone(n.fetch_linear_issue("H-1"))
        self.assertIsNone(n.GATE.key, "also here a refused key is dropped")

    def test_the_old_state_of_orca_times_means_the_same_and_tells_nothing_false(self):
        """A state saved by 1.80.x (since, seen by the updatedAt of the list, told) with the list of Linear: nothing is asked, nothing is told again, only new things are."""
        saved = {"since": NOW, "me": {"horvind": ME}, "me_name": {"horvind": "dm"}, "seen": {"H-1": NOW - 1000, "H-2": NOW - 1000}, "told": ["comment:H-1:c1", "new:H-2:created"]}
        self.srv.nodes = [self.node("H-1", updatedAt=iso(NOW - 1000)), self.node("H-2", updatedAt=iso(NOW - 1000))]
        self.srv.set_detail(detail_answer("H-1", comments=[("c1", OTHER, NOW + 10, "told before"), ("c2", OTHER, NOW + 20, "new")]))
        w = n.LinearWatch(lambda i: Fut(n.fetch_linear_issue(i, w.since)), saved)
        w.reading(n.fetch_linear(), NOW + 60)
        self.assertEqual((w.poll(1.0, NOW + 61), len(self.srv.log)), ([], 1), "the same updatedAt: no question about the details, so no event")
        self.srv.nodes = [self.node("H-1", updatedAt=iso(NOW + 30)), self.node("H-2", updatedAt=iso(NOW - 1000))]
        w.reading(n.fetch_linear(), NOW + 70)
        ev = w.poll(2.0, NOW + 71) + w.poll(3.0, NOW + 71)
        self.assertEqual([e["job"]["text"] for e in ev], ["new"], "what was told stays told; what is new is told")
        self.assertEqual(w.me_of("multiforge"), "", "the saved id is of the workspace it was told in; the list says the rest")


class Why(unittest.TestCase):
    """Linear (the list held) and why a reading failed."""

    def setUp(self):
        self.results = []
        self.asked = 0

        def ask():
            self.asked += 1
            return Fut(self.results.pop(0))
        self.lin = n.Linear(ask)

    def task(self, i):
        return {"id": "H-%d" % i, "number": i, "title": "t", "url": "", "team": "H", "state": "started", "stateName": "", "priority": 1, "updated": 0}

    def step(self, mono, now=None):
        self.lin.update(mono, now or 1000.0 + mono)

    def test_why_is_empty_after_a_good_reading_and_tells_the_reason_after_a_bad_one_and_the_list_stays(self):
        self.results = [[self.task(1)], n.LinearError("refused"), n.LinearError("nokey"), n.LinearError("limited", 500), RuntimeError("x"), None, [self.task(1), self.task(2)]]
        self.step(0); self.step(1)
        self.assertEqual((self.lin.view()["why"], len(self.lin.issues), self.lin.at), ("", 1, 1001.0))
        for why, mono in (("refused", 1000), ("nokey", 2000), ("limited", 3000), ("network", 4000), ("network", 5000)):
            self.step(mono); self.step(mono + 1)
            self.assertEqual(self.lin.view()["why"], why, mono)
            self.assertEqual(([t["id"] for t in self.lin.issues], self.lin.at), (["H-1"], 1001.0), "the last list and the time it was read stay")
        self.step(6000); self.step(6001)
        self.assertEqual((self.lin.view()["why"], len(self.lin.issues), self.lin.at), ("", 2, 7001.0))

    def test_without_a_key_or_with_a_refused_one_it_is_asked_rarely_but_the_overview_opening_asks(self):
        for why in ("nokey", "refused"):
            self.asked, self.results, self.lin = 0, [n.LinearError(why)] * 5, n.Linear(lambda: (setattr(self, "asked", self.asked + 1), Fut(self.results.pop(0)))[1])
            self.step(0); self.step(1)
            for t in range(130, 600, 130):
                self.step(t)
            self.assertEqual(self.asked, 1, "no question every two minutes (%s)" % why)
            self.step(n.LINEAR_SLOW + 2)
            self.assertEqual(self.asked, 2, "but once in a while")
            self.step(n.LINEAR_SLOW + 3)
            self.lin.poke(n.LINEAR_SLOW + 100)
            self.step(n.LINEAR_SLOW + 101)
            self.assertEqual(self.asked, 3, "and when the overview opens")

    def test_a_limit_is_waited_out(self):
        self.results = [n.LinearError("limited", 900), [self.task(1)]]
        self.step(0); self.step(1)
        self.step(500)
        self.assertEqual(self.asked, 1)
        self.step(902)
        self.assertEqual(self.asked, 2)

    def test_a_network_failure_is_asked_again_as_usual(self):
        self.results = [None, [self.task(1)]]
        self.step(0); self.step(1); self.step(n.LINEAR_EVERY + 1)
        self.assertEqual(self.asked, 2)

    def test_an_unknown_reason_is_the_network(self):
        self.results = [n.LinearError("something")]
        self.step(0); self.step(1)
        self.assertEqual(self.lin.view()["why"], "network")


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


class Whole(unittest.TestCase):
    """news.py as a process, with a made-up Linear and a made-up keyring: the list and the tasks are what the test sets in the made-up Linear."""

    RUN = ("import sys; sys.path.insert(0, %r); from otok import load; n = load('news'); n.LINEAR_EVERY, n.LINEAR_MIN, n.LINEAR_RETRY, n.LINEAR_SLOW = 1, 0, 1, 2; n.LINEAR_API = %%r; n.main()"
           % os.path.dirname(os.path.abspath(__file__)))

    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        d = self.dir.name
        os.makedirs(os.path.join(d, "bin"))
        self.home = os.path.join(d, "home")
        os.makedirs(self.home)
        self.argv = os.path.join(d, "argv")
        self.store = os.path.join(d, "key")  # outside the home of the process: that is where the key is looked for afterwards
        self.keyring(KEY)
        self.srv = FakeLinear()
        self.addCleanup(self.srv.close)
        self.procs, self.out, self.err = [], [], []
        self.addCleanup(lambda: [self.stop(p) for p in self.procs])

    def keyring(self, key):
        if key is not None:
            with open(self.store, "w") as f:
                f.write(key + "\n")
        path = os.path.join(self.dir.name, "bin", "secret-tool")
        with open(path, "w") as f:
            f.write('#!/bin/sh\necho "$@" >> %s\n[ -s %s ] && cat %s || exit 1\n' % (self.argv, self.store, self.store))
        os.chmod(path, 0o755)

    def put(self, name, data):
        if name == "list.json":
            self.srv.nodes = data["result"]["issues"]
        else:
            self.srv.set_detail(data)

    def start(self):
        p = subprocess.Popen([sys.executable, "-B", "-c", self.RUN % self.srv.url], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                             env=dict(os.environ, HOME=self.home, PATH=os.path.join(self.dir.name, "bin") + ":/usr/bin:/bin"))
        self.procs.append(p)
        return p

    def stop(self, p):
        if p.poll() is None:
            p.stdin.close()
            try:
                p.wait(5)
            except subprocess.TimeoutExpired:
                p.kill()
        if not p.stdout.closed:
            self.err.append(p.stderr.read().decode("utf-8", "replace"))
            p.stdout.close()
            p.stderr.close()

    def until(self, p, ok, wait=15):
        import select
        end, seen = time.monotonic() + wait, []
        while time.monotonic() < end:
            if select.select([p.stdout], [], [], 1)[0]:
                line = p.stdout.readline()
                self.out.append(line.decode("utf-8", "replace"))
                got = json.loads(line)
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
        self.assertEqual((got["events"], got["trail"], got["linear"]["why"]), ([], [], ""), "the first reading is quiet")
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
                line = p.stdout.readline()
                self.out.append(line.decode("utf-8", "replace"))
                quiet.append(json.loads(line))
        self.assertEqual([e for g in [got] + quiet for e in g["events"]], [])
        self.assertTrue(all(g["trail"] == [] for g in quiet))
        self.stop(p)
        self.assertNoKey()

    def test_a_failed_details_call_is_made_up_for_and_does_not_hold_back_the_list(self):
        now = time.time()
        later = now + 3600  # what happens after the first reading, however slow the machine is
        task = lambda i, upd: issue("H-%d" % i, updatedAt=iso(upd), assignee={"id": ME})
        self.put("list.json", answer(task(1, now - 100)))
        p = self.start()
        self.until(p, lambda g: g["linear"]["issues"])
        time.sleep(2.5)
        self.put("list.json", answer(task(1, now - 100), task(9, later + 8)))  # nothing about H-9 yet: the call has no answer
        got = self.until(p, lambda g: len(g["linear"]["issues"]) == 2)
        self.assertEqual(got["events"], [], "the list is there, nothing wrong is told")
        self.put("issue-H-9.json", detail_answer("H-9", creator=OTHER, created=later))
        got = self.until(p, lambda g: g["events"], wait=20)
        self.assertEqual([e["job"]["ident"] for e in got["events"]], ["H-9"])

    def test_no_key_then_a_key_and_a_refused_one_say_why_and_keep_the_list(self):
        task = issue("H-1", assignee={"id": ME}, updatedAt=iso(time.time() - 100))
        self.put("list.json", answer(task))
        with open(self.store, "w"):
            pass  # an empty store: the made-up secret-tool finds nothing
        p = self.start()
        got = self.until(p, lambda g: g["linear"]["why"] == "nokey")
        self.assertEqual((got["linear"]["issues"], got["linear"]["at"]), ([], 0))
        self.assertEqual(self.srv.log, [], "Linear was not asked")
        self.keyring(KEY)
        self.say(p, "poke")
        got = self.until(p, lambda g: g["linear"]["issues"])
        self.assertEqual(got["linear"]["why"], "")
        at = got["linear"]["at"]
        self.srv.script = [(401, {}, {"errors": [{"extensions": {"code": "AUTHENTICATION_ERROR"}}]})] * 3
        got = self.until(p, lambda g: g["linear"]["why"] == "refused")
        self.assertEqual(([t["id"] for t in got["linear"]["issues"]], got["linear"]["at"]), (["H-1"], at), "the last list and its time stay")
        self.stop(p)
        self.assertNoKey()

    def test_a_change_from_the_island_is_written_once_and_shown_at_once(self):
        now = time.time()
        self.put("list.json", answer(self.task("H-1", now - 100), self.task("H-2", now - 100)))
        self.srv.teams, self.srv.db = TEAMS, {"H-1": dbissue("H-1"), "H-2": dbissue("H-2")}
        p = self.start()
        got = self.until(p, lambda g: g["linear"]["issues"] and g["linear"]["states"])
        self.assertEqual([s["name"] for s in got["linear"]["states"]["t-H"]], ["Backlog", "Todo", "In Progress", "Done"], "no Canceled, no Duplicate, no Triage")
        self.assertEqual(set(got["linear"]["states"]["t-H"][0]), {"id", "name", "type", "color"})
        first = next(t for t in got["linear"]["issues"] if t["id"] == "H-1")
        self.assertEqual((first["stateId"], first["teamId"]), ("s-prog", "t-H"))
        self.assertEqual(got["linear"]["ops"], [])
        move = {"op": "o1", "id": "H-1", "field": "state", "to": "s-todo", "seen": "s-prog"}
        for line in ("linear set not json", "linear set []", "linear set " + "x" * 5000, "linear set " + json.dumps(dict(move, op="o9", id="Z-9")),
                     "linear set " + json.dumps(dict(move, op="o8", field="title")), "linear", "linear nonsense {}", "linear set " + json.dumps(dict(move, op="o7", to=True))):
            self.say(p, line)
        self.say(p, "linear set " + json.dumps(move))
        self.say(p, "linear set " + json.dumps(move))
        self.say(p, "linear set " + json.dumps(dict(move, op="o2", id="H-2", field="priority", to=1, seen=3)))
        got = self.until(p, lambda g: {o["op"]: o["result"] for o in g["linear"]["ops"]}.get("o1") == "ok" and {o["op"]: o["result"] for o in g["linear"]["ops"]}.get("o2") == "ok")
        self.assertEqual(sorted(o["op"] for o in got["linear"]["ops"]), ["o1", "o2", "o9"], "bad lines say nothing; a task that is not there says failed; the same op once")
        self.assertEqual(next(o for o in got["linear"]["ops"] if o["op"] == "o9")["result"], "failed")
        got = self.until(p, lambda g: {t["id"]: t["stateId"] for t in g["linear"]["issues"]}.get("H-1") == "s-todo" and {t["id"]: t["priority"] for t in g["linear"]["issues"]}.get("H-2") == 1)
        self.assertEqual(len(self.srv.mutations), 2, "the same op never twice")
        self.assertEqual(sorted((m["input"] for m in self.srv.mutations), key=repr), [{"priority": 1}, {"stateId": "s-todo"}], "two tasks, two threads: no order between them (one task is in order: Desc)")
        self.assertIsNone(p.poll(), "the loop is alive")
        self.stop(p)
        self.assertNoKey()

    def test_a_key_without_the_right_to_write_is_told_and_reading_goes_on(self):
        now = time.time()
        self.put("list.json", answer(self.task("H-1", now - 100)))
        self.srv.teams, self.srv.db = TEAMS, {"H-1": dbissue("H-1")}
        self.srv.mut_script = [(403, {}, {"errors": [{"message": "forbidden", "extensions": {"type": "forbidden", "code": "FORBIDDEN"}}]})]
        p = self.start()
        self.until(p, lambda g: g["linear"]["issues"] and g["linear"]["states"])
        self.say(p, "linear set " + json.dumps({"op": "r1", "id": "H-1", "field": "priority", "to": 1, "seen": 3}))
        got = self.until(p, lambda g: g["linear"]["ops"] and g["linear"]["ops"][0]["result"] != "busy")
        self.assertEqual((got["linear"]["ops"][0]["result"], got["linear"]["why"]), ("readonly", ""))
        self.say(p, "poke")
        got = self.until(p, lambda g: g["linear"]["issues"] and g["linear"]["why"] == "")
        self.assertEqual(self.srv.log[-1]["headers"]["Authorization"], KEY)
        self.stop(p)
        self.assertNoKey()

    def task(self, ident, upd):
        return dict(issue(ident, updatedAt=iso(upd), assignee={"id": ME}), state={"id": "s-prog", "name": "In Progress", "type": "started"}, team={"id": "t-H", "key": "H"})

    def assertNoKey(self):
        """The key is nowhere but in the header: not in what the process wrote, not in its errors, not in a file of its home, not in an argument."""
        self.assertTrue(self.srv.log, "Linear was asked")
        for r in self.srv.log:
            self.assertEqual(r["headers"]["Authorization"], KEY)
            self.assertNotIn(KEY, r["body"] + r["path"])
        only_writes(self.srv)
        for text in self.out + self.err:
            self.assertNotIn(KEY, text)
        for root, _, files in os.walk(self.home):
            for f in files:
                with open(os.path.join(root, f), "rb") as h:
                    self.assertNotIn(KEY.encode(), h.read(), f)
        with open(self.argv) as f:
            self.assertNotIn(KEY, f.read())


def teams_data(teams):
    return {"teams": {"nodes": [{"id": t, "states": {"nodes": list(st), "pageInfo": {"hasNextPage": False}}} for t, st in teams.items()], "pageInfo": {"hasNextPage": False}}}


def only_writes(srv):
    """Every question that reached the made-up Linear is a reading (no mutation) or the one stable issueUpdate with exactly stateId or priority."""
    for r in srv.log:
        q = json.loads(r["body"])
        if "mutation" in q["query"].lower():
            assert q["query"] == n.LINEAR_WRITE, q["query"]
            assert set(q["variables"]) == {"id", "input"} and len(q["variables"]["input"]) == 1 and set(q["variables"]["input"]) <= {"stateId", "priority"}, q["variables"]


TEAMS = {"t-H": [{"id": "s-tri", "name": "Triage", "type": "triage", "color": "#aaaaaa", "position": 0}, {"id": "s-back", "name": "Backlog", "type": "backlog", "color": "#bbbbbb", "position": 1},
                 {"id": "s-todo", "name": "Todo", "type": "unstarted", "color": "#cccccc", "position": 2}, {"id": "s-prog", "name": "In Progress", "type": "started", "color": "#f2c94c", "position": 3},
                 {"id": "s-done", "name": "Done", "type": "completed", "color": "#5e6ad2", "position": 5}, {"id": "s-canc", "name": "Canceled", "type": "canceled", "color": "#95a2b3", "position": 6},
                 {"id": "s-dup", "name": "Duplicate", "type": "duplicate", "color": "#95a2b3", "position": 7}],
         "t-M": [{"id": "m-todo", "name": "Todo", "type": "unstarted", "color": "#cccccc", "position": 1}]}


def dbissue(ident, state="s-prog", prio=3, assignee=None):
    st = next(x for x in TEAMS["t-H"] if x["id"] == state)
    return {"id": "id-" + ident, "identifier": ident, "priority": prio, "state": dict(st), "team": {"id": "t-H"}, "assignee": {"id": assignee or ME}}


class Write(Wire):
    """1.82.0: the one way Linear is written to: linear_write, and linear_set around it (read first, write once, read what happened)."""

    def setUp(self):
        super().setUp()
        self.srv.teams, self.srv.db = TEAMS, {"H-1": dbissue("H-1"), "H-2": dbissue("H-2", assignee=THIRD), "M-1": dict(dbissue("M-1"), team={"id": "t-M"})}
        self.cmd = lambda **o: dict({"op": "x", "id": "H-1", "field": "state", "to": "s-todo", "seen": "s-prog"}, **o)
        self.states = n.parse_states(n.linear_call(n.LINEAR_STATES, {}))
        self.srv.log.clear()

    def mutations(self):
        return [json.loads(r["body"]) for r in self.srv.log if "mutation" in json.loads(r["body"])["query"].lower()]

    def test_a_reading_can_never_send_a_mutation(self):
        for q in (n.LINEAR_WRITE, "mutation{x}", " mutation($a:Int){x}", "subscription{x}", ""):
            with self.assertRaises(n.LinearError):
                n.linear_call(q, {"id": "x", "input": {"priority": 1}})
        self.assertEqual(self.srv.log, [])
        n.linear_call(n.LINEAR_NOW, {"id": "H-1"})
        only_writes(self.srv)

    def test_one_stable_mutation_with_values_as_variables_and_exactly_one_field(self):
        self.assertEqual(self.cmd()["to"], "s-todo")
        self.assertEqual(n.linear_set(self.cmd(), self.states)[0], "ok")
        self.assertEqual(n.linear_set(self.cmd(op="y", field="priority", to=1, seen=3), self.states)[0], "ok")
        m = self.mutations()
        self.assertEqual([x["query"] for x in m], [n.LINEAR_WRITE] * 2)
        self.assertEqual([x["variables"] for x in m], [{"id": "id-H-1", "input": {"stateId": "s-todo"}}, {"id": "id-H-1", "input": {"priority": 1}}])
        self.assertEqual(n.LINEAR_WRITE.lower().count("mutation"), 1)
        self.assertEqual(n.LINEAR_WRITE.count("issueUpdate"), 1)
        for k in ("title", "description", "assigneeId", "delegate", "labelIds"):
            self.assertNotIn(k, n.LINEAR_WRITE)
        only_writes(self.srv)

    def test_linear_write_takes_no_other_field_and_no_value_that_is_not_one(self):
        for args in (("id-H-1", "title", "x"), ("id-H-1", "state", ""), ("id-H-1", "state", "a b"), ("id-H-1", "state", 3), ("id-H-1", "priority", True), ("id-H-1", "priority", 5), ("id-H-1", "priority", -1),
                     ("id-H-1", "priority", 1.0), ("id-H-1", "priority", "1"), ("a b", "priority", 1), ("", "priority", 1), (None, "priority", 1)):
            with self.assertRaises(n.LinearError, msg=args):
                n.linear_write(*args)
        self.assertEqual(self.srv.log, [], "nothing was sent")
        for ok in (0, 4):
            n.linear_write("id-H-1", "priority", ok)

    def test_the_states_of_a_team_are_read_and_kept_apart_from_the_list(self):
        self.assertEqual([s["id"] for s in self.states["t-H"]], ["s-tri", "s-back", "s-todo", "s-prog", "s-done", "s-canc", "s-dup"])
        self.assertEqual(set(self.states["t-H"][0]), {"id", "name", "type", "color", "position"})
        self.assertEqual([s["id"] for s in n.offered(self.states)["t-H"]], ["s-back", "s-todo", "s-prog", "s-done"], "in the order backlog, unstarted, started, completed")
        self.assertEqual(list(n.offered(self.states)), ["t-H", "t-M"])
        self.assertIsNone(n.parse_states({"teams": {"nodes": [{"id": "t", "states": {"nodes": [], "pageInfo": {"hasNextPage": True}}}], "pageInfo": {"hasNextPage": False}}}), "not whole")
        self.assertIsNone(n.parse_states({"teams": None}))
        self.srv.script = [(500, {}, b"x")]
        with self.assertRaises(n.LinearError):
            n.fetch_linear_states()
        self.srv.nodes = [self.node("H-1")]
        self.assertEqual([t["id"] for t in n.fetch_linear()], ["H-1"], "the list does not wait for the states")

    def test_a_task_that_is_not_the_one_that_was_seen_is_not_written(self):
        self.srv.db["H-1"]["state"] = dict(TEAMS["t-H"][2])
        got = n.linear_set(self.cmd(), self.states)
        self.assertEqual((got[0], got[1]["stateId"], got[1]["priority"]), ("changed", "s-todo", 3), "the state really read comes back")
        self.assertEqual(n.linear_set(self.cmd(field="priority", to=1, seen=2), self.states)[0], "changed")
        self.assertEqual(n.linear_set(self.cmd(id="H-2"), self.states)[0], "changed", "no more his")
        self.assertEqual(self.mutations(), [])

    def test_a_state_of_another_team_or_canceled_or_duplicate_is_not_written(self):
        for to in ("m-todo", "s-canc", "s-dup", "nonsense-id"):
            self.assertEqual(n.linear_set(self.cmd(to=to), self.states)[0], "failed", to)
        self.assertEqual(self.mutations(), [])
        self.assertEqual(n.linear_set(self.cmd(to="s-tri"), self.states)[0], "ok", "back into Triage is allowed (Vrati)")
        self.assertEqual(n.linear_set(self.cmd(to="s-prog", seen="s-tri"), self.states)[0], "ok")
        self.assertEqual(n.linear_set(self.cmd(id="M-1", to="m-todo"), self.states)[0], "ok", "his own team's")
        self.assertEqual(n.linear_set(self.cmd(to="s-todo"), {})[0], "failed", "no states known: nothing is written")

    def test_no_right_to_write_is_readonly_and_the_key_stays(self):
        forb = {"errors": [{"message": "x", "extensions": {"type": "forbidden", "code": "FORBIDDEN"}}]}
        for status, body in ((403, forb), (400, forb), (200, dict(forb, data=None)), (403, {"errors": [{"message": "Insufficient permissions"}]}), (403, b"")):
            self.srv.mut_script = [(status, {}, body)]
            got = n.linear_set(self.cmd(), self.states)
            self.assertEqual(got[0], "readonly", (status, body))
            self.assertIsNotNone(n.GATE.key, "the key is not thrown away")
            self.assertEqual(n.GATE.until, 0)
        self.assertEqual(n.linear_set(self.cmd(), self.states)[0], "ok", "and writing works when it is allowed")

    def test_a_key_that_is_not_valid_is_refused_and_forgotten_other_failures_are_told(self):
        auth = {"errors": [{"message": "Authentication required", "extensions": {"type": "authentication error", "code": "AUTHENTICATION_ERROR"}}]}
        self.srv.mut_script = [(401, {}, auth)]
        self.assertEqual(n.linear_set(self.cmd(), self.states)[0], "refused")
        self.assertIsNone(n.GATE.key)
        for status, body in ((400, {"errors": [{"message": "Argument Validation Error"}]}), (200, {"errors": [{"message": "Entity not found"}], "data": None}),
                             (200, {"data": {"issueUpdate": {"success": False, "issue": None}}})):
            self.srv.mut_script = [(status, {}, body)]
            self.assertEqual(n.linear_set(self.cmd(), self.states)[0], "failed", (status, body))
        self.srv.mut_script = [(200, {}, {"data": {"issueUpdate": {"success": True, "issue": dbissue("H-1", state="s-back")}}})]
        self.assertEqual(n.linear_set(self.cmd(), self.states)[0], "failed", "success, but not what was asked for")

    def test_a_limit_is_told_and_reading_waits_too(self):
        self.srv.mut_script = [(429, {"Retry-After": "30"}, {"errors": []})]
        self.assertEqual(n.linear_set(self.cmd(), self.states)[0], "limited")
        self.assertGreater(n.GATE.until, time.monotonic())
        self.assertEqual(n.linear_set(self.cmd(), self.states)[0], "limited")
        self.assertEqual(len(self.mutations()), 1)

    def test_an_answer_that_never_came_is_read_back_and_told_as_it_is_never_written_again(self):
        applied = []
        self.srv.on_write = lambda i, inp: (applied.append(1), time.sleep(2.5))
        with mock.patch.object(n, "LINEAR_WAIT", 1):
            got = n.linear_set(self.cmd(), self.states)
        self.assertEqual((got[0], got[1]["stateId"]), ("ok", "s-todo"), "it was written: the reading back says so")
        self.assertEqual(len(self.mutations()), 1, "no second write")
        # not written: the answer is lost before Linear did anything
        self.srv.db["H-1"]["state"] = dict(TEAMS["t-H"][3])
        self.srv.mut_script = [(502, {}, b"bad gateway")]
        got = n.linear_set(self.cmd(), self.states)
        self.assertEqual((got[0], got[1]["stateId"]), ("network", "s-prog"))
        for body in (b"<html>", b"", {"data": {"issueUpdate": {"success": True, "issue": dbissue("H-1")}}, "errors": [{"message": "partial"}]}):
            self.srv.mut_script = [(200, {}, body)]
            self.assertEqual(n.linear_set(self.cmd(), self.states)[0], "network", body)
        self.assertEqual(len(self.mutations()), 5, "each op wrote once")

    def test_when_even_the_reading_back_fails_nothing_is_claimed(self):
        self.srv.mut_script = [(502, {}, b"x")]
        orig = self.srv.answer
        self.srv.answer = lambda body: (500, {}, b"x") if "viewer" in body and len(self.srv.mutations) else orig(body)
        self.assertEqual(n.linear_set(self.cmd(), self.states), ("network", None))

    def test_something_else_changed_it_meanwhile_is_told_as_changed(self):
        real = self.srv.mutate

        def other(v):
            self.srv.mutations.append(v)
            self.srv.db["H-1"]["state"] = dict(TEAMS["t-H"][1])  # somebody else moved it to Backlog; the answer to us is lost
            return 502, {}, b"x"
        self.srv.mutate = other
        got = n.linear_set(self.cmd(), self.states)
        self.assertEqual((got[0], got[1]["stateId"]), ("changed", "s-back"))
        self.srv.mutate = real

    def test_no_key_nothing_is_asked(self):
        self.keyring(mode="none")
        n.GATE.key = None
        self.assertEqual(n.linear_set(self.cmd(), self.states), ("nokey", None))
        self.assertEqual(self.srv.log, [])


def cur(state="s-todo", typ="unstarted", name="Todo", prio=3):
    return {"stateId": state, "state": typ, "stateName": name, "priority": prio}


class Kept(unittest.TestCase):
    """1.82.0: what the list holds when a task was written to: a late reading never brings the old value back; Done stays a while; reading goes on at once."""

    def setUp(self):
        self.futs = []

        def ask():
            f = Fut(None, False)
            self.futs.append(f)
            return f
        t = lambda i, **o: dict({"id": "H-%d" % i, "number": i, "title": "t", "url": "", "team": "H", "teamId": "t-H", "state": "started", "stateId": "s-prog", "stateName": "In Progress",
                                 "priority": 3, "updated": 0, "assignee": ME}, **o)
        self.t = t
        self.lin = n.Linear(ask, {"issues": [t(1), t(2)], "at": 5})

    def give(self, i, issues, mono, now=1000.0):
        self.futs[i].v, self.futs[i]._done = issues, True
        self.lin.update(mono, now)

    def test_a_reading_that_began_before_the_write_never_brings_the_old_value_back(self):
        self.lin.update(0, 1000.0)
        self.assertEqual(len(self.futs), 1)
        self.lin.note("H-1", cur(), 5.0)
        self.give(0, [self.t(1), self.t(2)], 6.0)
        got = {x["id"]: x for x in self.lin.issues}
        self.assertEqual((got["H-1"]["stateId"], got["H-1"]["state"], got["H-1"]["stateName"]), ("s-todo", "unstarted", "Todo"), "the value that was written, not the late one")
        self.assertEqual(got["H-2"]["stateId"], "s-prog")
        self.assertEqual(len(self.futs), 2, "and Linear is asked again at once")
        self.give(1, [self.t(1, stateId="s-back", state="backlog", stateName="Backlog"), self.t(2)], 7.0)
        self.assertEqual({x["id"]: x["stateId"] for x in self.lin.issues}["H-1"], "s-back", "a reading that began after the write is believed")

    def test_after_a_write_it_is_read_at_once_even_within_a_minute_but_never_while_linear_says_wait(self):
        self.lin.update(0, 1000.0)
        self.give(0, [self.t(1)], 1.0)
        self.lin.update(2.0, 1002.0)
        self.assertEqual(len(self.futs), 1, "the usual: not twice within the time")
        self.lin.note("H-1", cur(), 3.0)
        self.lin.update(3.0, 1003.0)
        self.assertEqual(len(self.futs), 2, "after a write at once")
        self.give(1, n.LinearError("limited", 500), 4.0)
        self.lin.note("H-1", cur(prio=1), 5.0)
        self.lin.update(5.0, 1005.0)
        self.lin.update(30.0, 1030.0)
        self.assertEqual(len(self.futs), 2, "Linear says wait: the limit is kept")

    def test_a_task_moved_to_done_stays_for_the_time_of_vrati_and_then_goes(self):
        self.lin.update(0, 1000.0)
        self.give(0, [self.t(1), self.t(2)], 1.0)
        self.lin.note("H-1", cur("s-done", "completed", "Done"), 2.0)
        self.assertEqual({x["id"]: x["stateName"] for x in self.lin.view()["issues"]}["H-1"], "Done", "at once, before the reading")
        self.lin.update(2.0, 1002.0)
        self.give(1, [self.t(2)], 3.0)  # the reading that began after: Done is no open task
        self.assertEqual(sorted((x["id"], x["state"]) for x in self.lin.issues), [("H-1", "completed"), ("H-2", "started")])
        self.assertTrue(n.LINEAR_DONE_HOLD >= 8, "6 s of Vrati and some more")
        self.lin.update(2.0 + n.LINEAR_DONE_HOLD + 0.5, 1020.0)
        self.assertEqual([x["id"] for x in self.lin.issues], ["H-2"], "then it is gone")

    def test_a_task_brought_back_from_done_is_an_ordinary_one_also_when_an_earlier_reading_comes_without_it(self):
        self.lin.update(0, 1000.0)
        self.give(0, [self.t(1)], 1.0)
        self.lin.note("H-1", cur("s-done", "completed", "Done"), 2.0)
        self.lin.update(2.0, 1002.0)  # a reading begins (1)
        self.lin.note("H-1", cur("s-prog", "started", "In Progress"), 4.0)  # Vrati, while that reading goes on
        self.give(1, [], 4.5)  # it comes without the task (it was Done when Linear read it)
        self.assertEqual([(x["id"], x["state"]) for x in self.lin.issues], [("H-1", "started")])
        self.assertEqual(len(self.futs), 3, "and another reading begins at once")
        self.give(2, [self.t(1)], 5.0)
        self.assertEqual([(x["id"], x["state"]) for x in self.lin.issues], [("H-1", "started")])
        self.lin.update(5.0 + n.LINEAR_DONE_HOLD + 1, 1030.0)
        self.assertEqual([x["id"] for x in self.lin.issues], ["H-1"], "not held: an ordinary task")

    def test_the_states_are_asked_after_a_good_reading_kept_and_a_failure_changes_nothing_else(self):
        asked = []
        lin = n.Linear(lambda: Fut([]), None, lambda: (asked.append(1), Fut(n.parse_states(teams_data(TEAMS))))[1])
        lin.update(0, 1000.0)
        self.assertEqual(asked, [], "not before there is a reading")
        lin.update(1, 1001.0)
        lin.update(2, 1002.0)
        self.assertEqual(len(asked), 1)
        self.assertEqual([s["name"] for s in lin.view()["states"]["t-H"]], ["Backlog", "Todo", "In Progress", "Done"])
        bad = n.Linear(lambda: Fut([]), None, lambda: Fut(RuntimeError("x")))
        bad.update(0, 1000.0); bad.update(1, 1001.0); bad.update(2, 1002.0)
        self.assertEqual((bad.why, bad.view()["states"]), ("", {}), "the list is fine without the states")


class Desc(unittest.TestCase):
    """LinearWrites: what comes from the island, in what order it is done, and what is told."""

    def setUp(self):
        self.runs, self.own = [], []

        def run(c, states):
            f = Fut(None, False)
            self.runs.append((c, f))
            return f
        t = lambda i: {"id": "H-%d" % i, "number": i, "title": "t", "url": "", "team": "H", "teamId": "t-H", "state": "started", "stateId": "s-prog", "stateName": "In Progress",
                       "priority": 3, "updated": 0, "assignee": ME}
        self.lin = n.Linear(lambda: Fut(None, False), {"issues": [t(1), t(2)], "at": 5})
        self.w = n.LinearWrites(run, self.lin, lambda i, m: self.own.append(i))
        self.mono = 100.0

    def say(self, **o):
        c = dict({"op": "o1", "id": "H-1", "field": "state", "to": "s-todo", "seen": "s-prog"}, **o)
        self.w.command(json.dumps(c), self.mono, 1000.0)

    def finish(self, i, result, cur_=None):
        self.runs[i][1].v, self.runs[i][1]._done = (result, cur_), True
        self.mono += 1
        return self.w.update(self.mono, 1000.0 + self.mono)

    def test_the_same_op_is_done_once_even_long_after(self):
        self.say(); self.say()
        self.w.update(self.mono, 1000.0)
        self.assertEqual(len(self.runs), 1)
        self.finish(0, "ok", cur())
        self.say()
        self.mono += n.LINEAR_OPS_KEEP + 5
        self.w.update(self.mono, 1100.0)
        self.say()
        self.w.update(self.mono, 1100.0)
        self.assertEqual((len(self.runs), self.w.view()), (1, []))

    def test_a_line_that_is_not_right_does_nothing_and_breaks_nothing(self):
        for line in ("", "x", "[]", "null", "1", '{"op":"a"}', json.dumps({"op": "a b", "id": "H-1", "field": "state", "to": "s-x", "seen": "s-y"}), "{" * 100000,
                     json.dumps({"op": "a", "id": "H-1", "field": "state", "to": ["s-x"], "seen": "s-y"}), json.dumps({"op": "a", "id": "H-1", "field": "priority", "to": 5, "seen": 1}),
                     json.dumps({"op": "a", "id": "H-1", "field": "priority", "to": True, "seen": 1}), json.dumps({"op": "a", "id": "H-1", "field": "priority", "to": 2.0, "seen": 1}),
                     json.dumps({"op": "a", "id": "H-1", "field": "priority", "to": 2, "seen": None}), json.dumps({"op": "a", "id": "h-1", "field": "priority", "to": 2, "seen": 1}),
                     json.dumps({"op": "a", "id": "H-1", "field": "state", "to": "s x", "seen": "s-y"}), json.dumps({"op": "a", "id": "H-1", "field": "state", "to": 1, "seen": 2})):
            self.w.command(line, self.mono, 1000.0)
        self.w.update(self.mono, 1000.0)
        self.assertEqual((self.runs, self.w.view()), ([], []))

    def test_a_task_that_is_not_there_is_failed_and_nothing_is_sent(self):
        self.say(op="q", id="H-77")
        self.w.update(self.mono, 1000.0)
        self.assertEqual((self.runs, [(o["op"], o["result"]) for o in self.w.view()]), ([], [("q", "failed")]))

    def test_one_task_is_done_in_order_and_two_tasks_do_not_wait_for_each_other(self):
        self.say(op="a"); self.say(op="b", to="s-back", seen="s-todo"); self.say(op="c", id="H-2")
        self.w.update(self.mono, 1000.0)
        self.assertEqual([c["op"] for c, _ in self.runs], ["a", "c"], "b waits for a; c is another task")
        self.assertEqual([o["result"] for o in self.w.view()], ["busy"] * 3)
        self.finish(0, "ok", cur())
        self.assertEqual([c["op"] for c, _ in self.runs], ["a", "c", "b"])
        self.finish(1, "readonly")
        self.finish(2, "changed", cur("s-back", "backlog", "Backlog"))
        self.assertEqual({o["op"]: o["result"] for o in self.w.view()}, {"a": "ok", "b": "changed", "c": "readonly"})
        self.assertEqual(set(self.own), {"H-1", "H-2"}, "the watch is told that it was his own doing")
        self.assertEqual(set(self.w.view()[0]), {"op", "id", "field", "to", "seen", "result", "at"})

    def test_vrati_that_is_still_going_when_the_time_of_done_ends_does_not_lose_the_task(self):
        self.say(op="d", to="s-done", seen="s-prog")
        self.w.update(self.mono, 1000.0)
        self.finish(0, "ok", cur("s-done", "completed", "Done"))  # t=101: Done, held for 10 s
        self.mono = 105.5
        self.say(op="v", to="s-prog", seen="s-done")
        self.w.update(self.mono, 1000.0)
        self.assertEqual(len(self.runs), 2, "Vrati is going")
        self.lin.update(111.5, 1011.5)  # the hold has ended, the write has not
        self.assertEqual(sorted(t["id"] for t in self.lin.issues), ["H-1", "H-2"], "not let go while a write for it goes on")
        self.mono = 111.9
        self.finish(1, "ok", cur("s-prog", "started", "In Progress"))
        self.assertEqual(sorted(t["id"] for t in self.lin.issues), ["H-1", "H-2"])
        self.assertEqual(next(t for t in self.lin.issues if t["id"] == "H-1")["stateId"], "s-prog")
        self.lin.update(self.mono + n.LINEAR_DONE_HOLD + 1, 1030.0)
        self.assertIn("H-1", [t["id"] for t in self.lin.issues], "an ordinary task again")

    def test_a_job_that_broke_is_failed_and_the_result_goes_after_a_while(self):
        self.say()
        self.w.update(self.mono, 1000.0)
        self.runs[0][1].v, self.runs[0][1]._done = RuntimeError("x"), True
        self.assertTrue(self.w.update(self.mono + 1, 1001.0))
        self.assertEqual(self.w.view()[0]["result"], "failed")
        self.assertTrue(self.w.update(self.mono + 1 + n.LINEAR_OPS_KEEP + 1, 1100.0))
        self.assertEqual(self.w.view(), [])

    def test_a_good_write_shows_in_the_list_and_a_failed_one_with_the_real_state_too(self):
        self.say()
        self.w.update(self.mono, 1000.0)
        self.finish(0, "ok", cur())
        self.assertEqual({x["id"]: x["stateId"] for x in self.lin.issues}["H-1"], "s-todo")
        self.say(op="z", to="s-done", seen="s-todo")
        self.w.update(self.mono, 1000.0)
        self.finish(1, "changed", cur("s-back", "backlog", "Backlog"))
        self.assertEqual({x["id"]: x["stateId"] for x in self.lin.issues}["H-1"], "s-back", "the state that was really read")
        self.say(op="y", field="priority", to=1, seen=3)
        self.w.update(self.mono, 1000.0)
        self.finish(2, "network", None)
        self.assertEqual({x["id"]: x["priority"] for x in self.lin.issues}["H-1"], 3, "not known: nothing is claimed")

    def test_a_refused_write_does_not_make_reading_hurry(self):
        self.lin.next_at = 500.0
        self.say()
        self.w.update(self.mono, 1000.0)
        self.finish(0, "readonly", cur("s-prog", "started", "In Progress"))
        self.assertEqual(self.lin.next_at, 500.0)
        self.say(op="o2")
        self.w.update(self.mono, 1000.0)
        self.finish(1, "ok", cur())
        self.assertEqual(self.lin.next_at, 0.0, "a good one does")


class Own(unittest.TestCase):
    """LinearWatch: Damir's own change is no news, and what somebody else did meanwhile is never lost."""

    def setUp(self):
        self.d = Desk({"since": NOW, "me": {"horvind": ME}, "me_name": {"horvind": "dm"}, "seen": {"H-1": NOW - 1000}, "told": []})

    def test_somebody_elses_comment_while_a_task_is_done_by_him_is_told_after_it_is_back(self):
        d = self.d
        d.read(listed("H-1", updated=NOW + 50))
        d.w.own("H-1", d.mono)
        d.answers["H-1"] = detail_answer("H-1", state="completed", comments=[("c1", OTHER, NOW + 10, "tuđe")])
        self.assertEqual(d.poll(3), [], "judged while it is Done by his own hand: not now")
        self.assertNotIn("comment:H-1:c1", d.w.told, "and not marked as told")
        d.answers["H-1"] = detail_answer("H-1", state="started", comments=[("c1", OTHER, NOW + 10, "tuđe")])
        got = d.poll(2, step=n.LINEAR_RETRY + 1)
        self.assertEqual([(e["job"]["kind"], e["job"]["ident"], e["job"]["text"]) for e in got], [("linearcomment", "H-1", "tuđe")])

    def test_without_his_own_change_a_finished_task_stays_quiet_as_before(self):
        d = self.d
        d.read(listed("H-1", updated=NOW + 50))
        d.answers["H-1"] = detail_answer("H-1", state="completed", comments=[("c1", OTHER, NOW + 10, "x")])
        self.assertEqual(d.poll(3), [])
        self.assertIn("comment:H-1:c1", d.w.told)


PNG = b"\x89PNG\r\n\x1a\n" + b"\0" * 40


class DescText(unittest.TestCase):
    """1.83.0: the description of a task as the island shows it."""

    def test_markdown_becomes_words_and_lines_stay(self):
        raw = "## Što treba\n\nPogledaj [ovaj ekran](https://x.y/z) i **brzo** popravi `zbroj`.\n\n\n\n- prvo\n* drugo\n- [x] gotovo\n> citat\n```sql\nselect 1\n```"
        self.assertEqual(n.desc_text(raw), "Što treba\n\nPogledaj ovaj ekran i brzo popravi zbroj.\n\n• prvo\n• drugo\n• gotovo\ncitat\n\nselect 1")

    def test_lt_and_gt_and_amp_stay_as_they_are(self):
        self.assertEqual(n.desc_text("a < b & c > d <b>x</b>"), "a < b & c > d <b>x</b>")

    def test_pictures_are_left_out_and_control_characters_go(self):
        self.assertEqual(n.desc_text("prije ![slika](https://uploads.linear.app/a/b) poslije\x07\u202e kraj"), "prije poslije kraj")

    def test_a_long_one_is_cut_with_an_ellipsis(self):
        got = n.desc_text("riječ " * 2000)
        self.assertEqual(len(got), n.LINEAR_DESC)
        self.assertTrue(got.endswith("…"))
        self.assertEqual(n.desc_text(None), "")

    def test_only_pictures_of_linear_uploads_each_once(self):
        u1, u2 = "https://uploads.linear.app/a1/b2/c3", "https://uploads.linear.app/d4/e5"
        raw = "![a](%s) ![b](https://evil.example/x.png) ![c](%s \"naslov\") ![a again](%s) ![d](https://uploads.linear.app/../x) ![e](http://uploads.linear.app/f)" % (u1, u2, u1)
        self.assertEqual(n.desc_pictures(raw), [u1, u2])


class Detail(Wire):
    """1.83.0: `linear detail H-1`: the description, the number of comments and the pictures, read only, the key only in the header and only to Linear."""

    def setUp(self):
        super().setUp()
        self.cache = tempfile.TemporaryDirectory()
        self.addCleanup(self.cache.cleanup)
        up = self.srv.url.replace("/graphql", "/up/")
        for p in (mock.patch.object(n, "CACHE", self.cache.name), mock.patch.object(n, "LINEAR_UPLOADS", up)):
            p.start()
            self.addCleanup(p.stop)
        self.up = up

    def test_the_description_comments_and_pictures(self):
        self.srv.files = {"/up/a/1": (200, "image/png", PNG), "/up/a/2": (200, "image/png", b"<html>not a picture</html>"), "/up/a/3": (200, "text/html", PNG),
                          "/up/a/4": (200, "image/png", PNG + b"\0" * n.LINEAR_PIC_BYTES), "/up/a/5": (302, "image/png", b""), "/up/a/6": (200, "image/jpeg", b"\xff\xd8\xff\xe0" + b"\0" * 20)}
        pics = "".join("![s](%sa/%d) " % (self.up, i) for i in range(1, 7))
        self.srv.descs["H-1"] = {"description": "Opis < > " + pics + "![x](https://evil.example/p.png)", "comments": 3}
        d = n.fetch_linear_detail("H-1")
        self.assertEqual((d["desc"], d["comments"], d["more"], d["picsAll"]), ("Opis < >", 3, False, 6))
        self.assertEqual([os.path.splitext(p)[1] for p in d["pics"]], [".png", ".jpg"], "only a real PNG and a real JPEG; not a page, a wrong type, too big or a redirect")
        for p in d["pics"]:
            self.assertTrue(p.startswith(os.path.join(self.cache.name, "linear") + "/"))
            with open(p, "rb") as f:
                self.assertIn(f.read()[:3], (PNG[:3], b"\xff\xd8\xff"))
        gets = [r for r in self.srv.log if r["method"] == "GET"]
        self.assertEqual(sorted(r["path"] for r in gets), ["/up/a/%d" % i for i in range(1, 7)], "nothing from anywhere else")
        self.assertTrue(all(r["headers"]["Authorization"] == KEY for r in gets))
        self.assertNotIn("mutation", self.srv.log[0]["body"])
        for root, _, files in os.walk(self.cache.name):
            for f in files:
                with open(os.path.join(root, f), "rb") as fh:
                    self.assertNotIn(KEY.encode(), fh.read())
        n.fetch_linear_detail("H-1")
        self.assertEqual(len([r for r in self.srv.log if r["method"] == "GET"]), 6 + 4, "a picture that is there is not fetched again; the refused ones are asked again")

    def test_more_than_a_page_of_comments_and_no_description(self):
        self.srv.descs["H-2"] = {"description": None, "comments": 70}
        d = n.fetch_linear_detail("H-2")
        self.assertEqual((d["desc"], d["comments"], d["more"], d["pics"]), ("", 50, True, []))

    def test_another_task_or_none_is_no_answer(self):
        self.assertEqual(self.why(n.fetch_linear_detail, "H-3").why, "network")
        self.assertEqual(self.why(n.fetch_linear_detail, "h-3; drop").why, "failed")
        self.keyring(mode="none")
        n.GATE.key = None
        self.assertEqual(self.why(n.fetch_linear_detail, "H-3").why, "nokey")


class Details(unittest.TestCase):
    """1.83.0: LinearDetails: asked once per change of the task, only for a task on the list; a failure keeps what was there."""

    def setUp(self):
        self.asked = []

        def ask(i):
            f = Fut(None, False)
            self.asked.append((i, f))
            return f
        self.d = n.LinearDetails(ask)
        self.list = [{"id": "H-1", "updated": 100.0}, {"id": "H-2", "updated": 100.0}]

    def answer(self, k, **o):
        i, f = self.asked[k]
        f.v, f._done = dict({"desc": "opis", "comments": 1, "more": False, "pics": [], "picsAll": 0, "updated": 100.0}, **o), True

    def test_asked_once_and_again_only_when_the_task_changed(self):
        self.d.command("H-1", self.list)
        self.d.command("H-1", self.list)
        self.assertEqual([i for i, _ in self.asked], ["H-1"], "not twice while it is asked")
        self.assertTrue(self.d.view()["H-1"]["busy"])
        self.answer(0)
        self.assertTrue(self.d.update(self.list))
        self.assertEqual(self.d.view()["H-1"], {"desc": "opis", "comments": 1, "more": False, "pics": [], "picsAll": 0, "updated": 100.0, "why": "", "busy": False})
        self.d.command("H-1", self.list)
        self.d.update(self.list)
        self.assertEqual(len(self.asked), 1, "nothing changed: not asked again")
        self.list[0]["updated"] = 150.0
        self.d.update(self.list)
        self.assertEqual(len(self.asked), 2, "the list says it changed: asked again while it is open")
        self.answer(1, updated=140.0)  # Linear's own time of the task may lag the list's
        self.d.update(self.list)
        self.d.update(self.list)
        self.assertEqual(len(self.asked), 2, "and not again and again")

    def test_more_open_than_are_kept_while_all_are_still_asked_does_not_stop_news(self):
        many = [{"id": "H-%d" % i, "updated": 100.0} for i in range(1, n.LINEAR_DETAIL_KEEP + 3)]
        for t in many:
            self.d.command(t["id"], many)
        self.d.update(many)  # it raised StopIteration, and news.py stopped
        self.assertEqual(len(self.d.view()), n.LINEAR_DETAIL_KEEP + 2, "none is dropped while it is asked")
        for i in range(len(self.asked)):
            self.answer(i)
        self.d.update(many)
        self.assertEqual(len(self.d.view()), n.LINEAR_DETAIL_KEEP)

    def test_only_a_task_on_the_list(self):
        for x in ("H-9", "nonsense", "h-1"):
            self.d.command(x, self.list)
        self.assertEqual(self.asked, [])

    def test_a_failure_keeps_what_was_there_and_says_why(self):
        self.d.command("H-1", self.list)
        self.answer(0)
        self.d.update(self.list)
        self.list[0]["updated"] = 150.0
        self.d.update(self.list)
        i, f = self.asked[1]
        f.v, f._done = n.LinearError("limited"), True
        self.d.update(self.list)
        v = self.d.view()["H-1"]
        self.assertEqual((v["desc"], v["why"], v["busy"]), ("opis", "limited", False))
        self.d.command("H-1", self.list)
        self.assertEqual(len(self.asked), 3, "opening it again after a failure asks again")


class BranchName185(unittest.TestCase):
    """Otok 1.85.0: branchName is requested in LINEAR_LIST, validated in parse_linear and forwarded by Linear.view()."""

    def test_linear_list_requests_branch_name(self):
        self.assertIn("branchName", n.LINEAR_LIST)

    def test_parse_linear_keeps_valid_branch_and_clears_missing_or_unsafe(self):
        valid = "damir/h-102-nemogucnost-brisanja-paleta"
        self.assertEqual(n.parse_linear(answer(issue("H-102", branchName=valid)))[0]["branchName"], valid)
        self.assertEqual(n.parse_linear(answer(issue("H-103", branchName="  damir/h-103-test  ")))[0]["branchName"], "damir/h-103-test")
        for bad in (None, "", "   ", 123, "-leading", "a..b", "has space", "bad\x00char", "bad~1", "bad^2", "bad:ref", "bad?q", "bad*g", "bad[0]", "bad\\x", "a" * (n.HEAD_MAX + 1)):
            with self.subTest(bad=bad):
                self.assertEqual(n.parse_linear(answer(issue("H-104", branchName=bad)))[0]["branchName"], "")
        self.assertEqual(n.parse_linear(answer(issue("H-105")))[0]["branchName"], "")

    def test_linear_view_forwards_branch_name(self):
        got = n.parse_linear(answer(issue("H-100", branchName="damir/h-100-skart")))
        lin = n.Linear(lambda: Fut(got))
        lin.update(0.0, 100.0)
        lin.future._done = True
        lin.update(1.0, 101.0)
        self.assertEqual(lin.view()["issues"][0]["branchName"], "damir/h-100-skart")


if __name__ == "__main__":
    unittest.main()
