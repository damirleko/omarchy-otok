"""news.py: limits from Omarchy's usage files, and the checks of open pull requests."""
import json
import os
import tempfile
import unittest
from unittest import mock
from datetime import datetime, timedelta, timezone
from otok import load

n = load("news")
NOW = datetime(2026, 12, 6, 12, 0, tzinfo=timezone.utc).timestamp()
URL = "https://github.com/damir/horvind-admin/pull/7"


def iso(ts):
    return datetime.fromtimestamp(ts, timezone.utc).isoformat()


def usage(*limits):
    return {"claude": {"limits": [{"label": l, "percent": p, "resetsAt": iso(r)} for l, p, r in limits]}}


class Limits(unittest.TestCase):
    def test_percent_and_group(self):
        (s, wk) = n.read_limits(usage(("Session (5-hour)", 0.074, NOW + 3600), ("Weekly (7-day)", 0.775, NOW + 3 * 86400)), NOW)
        self.assertEqual((s["pct"], s["short"], s["group"]), (7, "5h", "Claude"))
        self.assertEqual(wk["pct"], 78)

    def test_after_reset_the_old_number_is_zero(self):
        (s,) = n.read_limits(usage(("Session (5-hour)", 0.9, NOW - 10)), NOW)
        self.assertEqual((s["pct"], s["resets"]), (0, ""))

    def test_five_hours_shows_the_hour_weekly_the_day(self):
        s, wk = n.read_limits(usage(("Session (5-hour)", 0.1, NOW + 86400 - 60), ("Weekly (7-day)", 0.1, NOW + 2 * 86400)), NOW)
        self.assertRegex(s["resets"], r"^\d\d:\d\d$")
        self.assertIn(wk["resets"], n.DAYS)

    def test_odd_files(self):
        self.assertEqual(n.read_limits({}, NOW), [])
        self.assertEqual(n.read_limits({"claude": {"limits": [{"label": "Weekly (7-day)", "percent": "77"}]}}, NOW), [])
        (l,) = n.read_limits({"claude": {"limits": [{"label": "Weekly (7-day)", "percent": 1.7}]}}, NOW)
        self.assertEqual(l["pct"], 100)


    def test_old_number_is_marked_and_tells_nothing(self):
        files = usage(("Weekly (7-day)", 0.97, NOW + 86400))
        for stale, age, want in ((True, 3600, True), (True, 60, False), (False, 3600, False)):
            files["claude"].update(limitsStale=stale, limitsFetchedAt=(NOW - age) * 1000)
            (l,) = n.read_limits(files, NOW)
            self.assertEqual(l["stale"], want)
            self.assertEqual(len(n.limit_events([l], {})), 0 if want else 1)
        files["claude"].update(limitsStale=True, limitsFetchedAt=None)
        self.assertTrue(n.read_limits(files, NOW)[0]["stale"])

    def test_a_day_without_refresh_is_not_shown(self):
        # An ended subscription (Damir, 8.12.2026.): a limit not refreshed for a day goes away.
        files = usage(("Weekly (7-day)", 0.5, NOW + 86400))
        files["claude"].update(limitsStale=True, limitsFetchedAt=(NOW - 2 * 86400) * 1000)
        self.assertEqual(n.read_limits(files, NOW), [])
        files["claude"].update(limitsFetchedAt=(NOW - 3600) * 1000)
        self.assertEqual(len(n.read_limits(files, NOW)), 1)

    def test_two_claude_accounts_and_blocked_5h_and_dynamic_providers(self):
        files = {
            "codex": {
                "name": "Codex", "ready": True, "limitsFetchedAt": (NOW - 60) * 1000,
                "limits": [{"label": "Session (5-hour)", "percent": 0.25, "resetsAt": iso(NOW + 3600)}]
            },
            "empty": {"name": "Empty", "ready": False, "limits": []},
            "agy": {
                "name": "Gemini", "ready": True, "limitsFetchedAt": (NOW - 60) * 1000,
                "limits": [{"label": "Session (5-hour)", "percent": 0.44, "resetsAt": iso(NOW + 3600)}]
            },
            "claude": {
                "name": "Claude", "ready": True,
                "accounts": [
                    {
                        "id": "claude-drugi", "label": "Claude Drugi", "plan": "Pro",
                        "active": False, "primary": False, "stale": True,
                        "usageStatusText": "Limits paused",
                        "fetchedAt": (NOW - 5 * 86400) * 1000,  # older than GONE, must still stay
                        "limits": [
                            {"label": "Session (5-hour)", "percent": 0.0, "resetsAt": ""},
                            {"label": "Weekly (7-day)", "percent": 0.0, "resetsAt": ""},
                        ],
                    },
                    {
                        "id": "main", "label": "Main", "plan": "Pro 5x",
                        "active": True, "primary": True, "stale": False,
                        "usageStatusText": "",
                        "fetchedAt": (NOW - 30) * 1000,
                        "limits": [
                            {"label": "Session (5-hour)", "percent": 0.0, "resetsAt": ""},
                            {"label": "Weekly (7-day)", "percent": 1.0, "resetsAt": iso(NOW + 7200)},
                            {"label": "Fable Weekly", "percent": 0.56, "resetsAt": iso(NOW + 7200), "title": "Fable Weekly"},
                        ],
                    },
                ],
            },
        }
        got = n.read_limits(files, NOW)
        # Order: active/primary Claude Main first, then Claude Drugi, then Codex, then Gemini (alphabetical)
        self.assertEqual([(l["provider"], l["account"], l["rowLabel"]) for l in got], [
            ("claude", "Main", "5 h"),
            ("claude", "Main", "Tj."),
            ("claude", "Main", "Fable"),
            ("claude", "Drugi", "5 h"),
            ("claude", "Drugi", "Tj."),
            ("codex", "", "5 h"),
            ("agy", "", "5 h"),
        ])
        # Primary keeps legacy key; secondary uses provider:acc_id:label
        self.assertEqual(got[0]["key"], "limit:claude:Session (5-hour)")
        self.assertEqual(got[3]["key"], "limit:claude:claude-drugi:Session (5-hour)")
        # Main 5h is blocked because Main Weekly is 100 %
        self.assertTrue(got[0].get("blocked"))
        self.assertTrue(bool(got[0].get("blockedUntil")))
        self.assertFalse(got[3].get("blocked", False))
        # Secondary account kept past GONE with stale=True, paused=True, statusText="pauzirano"
        self.assertEqual((got[3]["accountFull"], got[3]["plan"], got[3]["stale"], got[3]["paused"], got[3]["statusText"]),
                         ("Claude Drugi", "Pro", True, True, "pauzirano"))
        # Paused secondary account emits no notifications
        self.assertEqual(n.limit_events([dict(got[3], pct=98)], {}), [])

    def test_used_mode_text_and_events_and_prefs(self):
        files = usage(("Weekly (7-day)", 0.83, NOW + 2 * 86400))
        (l_used,) = n.read_limits(files, NOW, mode="used")
        self.assertTrue(l_used["text"].startswith("Potrošeno 83 %"), l_used["text"])
        told = {}
        (ev1,) = n.limit_events([{"key": "k", "name": "Claude tjedni", "pct": 80}], told, mode="used")
        self.assertEqual(ev1["job"]["title"], "Claude tjedni: potrošeno 80 %")
        (ev2,) = n.limit_events([{"key": "k", "name": "Claude tjedni", "pct": 100}], told, mode="used")
        self.assertEqual(ev2["job"]["title"], "Claude tjedni: potrošeno")
        with tempfile.TemporaryDirectory() as d:
            old = n.PREFS
            n.PREFS = os.path.join(d, "nested", "otok", "prefs.json")
            try:
                self.assertEqual(n.load_mode(), "left")
                n.save_mode("used")
                self.assertEqual(n.load_mode(), "used")
                n.save_mode("left")
                self.assertEqual(n.load_mode(), "left")
            finally:
                n.PREFS = old

    def test_transient_stale_on_active_account_is_not_paused_and_emits_events(self):
        def acc_files(age_s, status_text=""):
            return {
                "claude": {
                    "name": "Claude", "ready": True,
                    "accounts": [{
                        "id": "main", "label": "Main", "plan": "Pro 5x",
                        "active": True, "primary": True, "stale": True,
                        "usageStatusText": status_text,
                        "fetchedAt": (NOW - age_s) * 1000,
                        "limits": [{"label": "Weekly (7-day)", "percent": 0.85, "resetsAt": iso(NOW + 7200)}],
                    }],
                }
            }
        # Fresh transient refresh failure (30 s < STALE 600 s): NOT paused, NOT stale, emits event
        (l_fresh,) = n.read_limits(acc_files(30), NOW)
        self.assertEqual((l_fresh["paused"], l_fresh["stale"], l_fresh["statusText"]), (False, False, ""))
        self.assertEqual(len(n.limit_events([l_fresh], {})), 1)
        # Old stale failure (900 s > STALE 600 s) without usageStatusText: stale=True, paused=False, no event
        (l_old,) = n.read_limits(acc_files(900), NOW)
        self.assertEqual((l_old["paused"], l_old["stale"]), (False, True))
        self.assertEqual(n.limit_events([l_old], {}), [])
        # Explicit usageStatusText -> paused=True, stale=True, no event
        (l_paused,) = n.read_limits(acc_files(30, "Limits paused"), NOW)
        self.assertEqual((l_paused["paused"], l_paused["stale"], l_paused["statusText"]), (True, True, "pauzirano"))
        self.assertEqual(n.limit_events([l_paused], {}), [])


class LimitEvents(unittest.TestCase):
    def lim(self, pct):
        return [{"key": "k", "name": "Claude tjedni", "pct": pct}]

    def test_each_level_once(self):
        told = {}
        self.assertEqual(n.limit_events(self.lim(50), told), [])
        self.assertEqual(len(n.limit_events(self.lim(81), told)), 1)
        self.assertEqual(n.limit_events(self.lim(85), told), [])
        (e,) = n.limit_events(self.lim(96), told)
        self.assertTrue(e["job"]["critical"])
        self.assertEqual(n.limit_events(self.lim(99), told), [])

    def test_title_says_what_is_left_and_levels_start_at_20_and_5_percent_left(self):
        # Damir 9.12.2026.: the island says how much is left, not how much is used.
        for pct, told_level, title in ((79, 0, None), (80, 80, "Claude tjedni: ostalo 20 %"), (94, 80, None), (95, 95, "Claude tjedni: ostalo 5 %"), (100, 95, "Claude tjedni: potrošeno")):
            told = {"k": told_level} if title is None else {"k": {"Claude tjedni: ostalo 20 %": 0, "Claude tjedni: ostalo 5 %": 80, "Claude tjedni: potrošeno": 80}[title]}
            events = n.limit_events(self.lim(pct), told)
            if title is None:
                self.assertEqual(events, [], pct)
            else:
                (e,) = events
                self.assertEqual(e["job"]["title"], title)
                self.assertEqual(e["job"]["critical"], pct >= 95)

    def test_limit_text_is_what_is_left(self):
        (l,) = n.read_limits(usage(("Weekly (7-day)", 0.83, NOW + 2 * 86400)), NOW)
        self.assertTrue(l["text"].startswith("Ostalo 17 %"), l["text"])

    def test_small_dip_is_not_a_renewal(self):
        told = {}
        n.limit_events(self.lim(81), told)
        n.limit_events(self.lim(78), told)
        self.assertEqual(n.limit_events(self.lim(81), told), [])

    def test_renewal_tells_again(self):
        told = {}
        n.limit_events(self.lim(96), told)
        n.limit_events(self.lim(2), told)
        self.assertEqual(len(n.limit_events(self.lim(81), told)), 1)


class Checks(unittest.TestCase):
    def pr(self, check, oid="a", updated=NOW):
        return {"url": URL, "number": 7, "text": "Gumb", "oid": oid, "check": check, "updated": updated}

    def test_first_reading_tells_nothing(self):
        c = n.Checks(None)
        rows, ev = c.update([self.pr("fail")], NOW)
        self.assertEqual((rows, ev), ([], []))

    def test_wait_then_fail(self):
        c = n.Checks(None)
        c.update([], NOW)
        rows, ev = c.update([self.pr("wait")], NOW)
        self.assertEqual(([r["kind"] for r in rows], ev), (["prwait"], []))
        rows, ev = c.update([self.pr("fail")], NOW + 30)
        self.assertEqual([e["job"]["kind"] for e in ev], ["prfail"])
        rows, ev = c.update([self.pr("fail")], NOW + 60)
        self.assertEqual(ev, [])  # told once

    def test_pass_needs_a_second_reading(self):
        c = n.Checks(None)
        c.update([], NOW)
        c.update([self.pr("wait")], NOW)
        _, ev = c.update([self.pr("ok")], NOW + 30)
        self.assertEqual(ev, [])
        self.assertTrue(c.unsure())
        _, ev = c.update([self.pr("ok")], NOW + 30 + n.STEADY)
        self.assertEqual([e["job"]["kind"] for e in ev], ["prdone"])

    def test_new_commit_is_news_again(self):
        c = n.Checks(None)
        c.update([], NOW)
        c.update([self.pr("fail")], NOW)
        _, ev = c.update([self.pr("fail", oid="b")], NOW + 30)
        self.assertEqual([e["job"]["kind"] for e in ev], ["prfail"])

    def test_pr_missing_from_one_answer_is_remembered(self):
        c = n.Checks(None)
        c.update([], NOW)
        c.update([self.pr("fail")], NOW)
        c.update([], NOW + 30)
        _, ev = c.update([self.pr("fail")], NOW + 60)
        self.assertEqual(ev, [])

    def test_seen_failure_leaves_the_list(self):
        c = n.Checks(None)
        c.update([], NOW)
        c.update([self.pr("fail")], NOW)
        c.told[URL]["seen"] = True
        rows, _ = c.update([self.pr("fail")], NOW + 30)
        self.assertEqual(rows, [])

    def test_job_title_is_short_pr_number(self):
        c = n.Checks(None)
        for kind in ("prdone", "prfail", "prwait"):
            self.assertEqual(c.job(self.pr("ok"), kind)["title"], "PR #7", kind)

    def test_open_rows_for_the_overview(self):
        rows = n.open_rows([self.pr("fail"), self.pr("none")])
        self.assertEqual([(r["url"], r["kind"], r["repo"]) for r in rows],
                         [(URL, "prfail", "horvind-admin"), (URL, "pr", "horvind-admin")])

    def test_missing_gh_skips_fetch_prs(self):
        with mock.patch.object(n.shutil, "which", return_value=None), \
             mock.patch.object(n.subprocess, "run") as run_mock:
            self.assertIsNone(n.fetch_prs())
            run_mock.assert_not_called()

    @unittest.skipUnless("isDraft" in n.QUERY, "otok bez oznake nacrta")
    def test_draft_comes_from_github(self):
        node = lambda nr, draft: {"number": nr, "title": "x", "url": URL, "updatedAt": iso(NOW), "isDraft": draft,
                                  "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": None}}]}}
        answer = json.dumps({"data": {"search": {"nodes": [node(1, True), node(2, False)]}}})
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=answer, returncode=0)):
            prs = n.fetch_prs()
        self.assertEqual([(p["draft"], p["check"]) for p in prs], [(True, ""), (False, "")])
        self.assertEqual([(r["draft"], r["kind"], r["repo"]) for r in n.open_rows(prs)],
                         [(True, "pr", "horvind-admin"), (False, "pr", "horvind-admin")])


class Day(unittest.TestCase):
    """The Claude 5 h limit through today, a point each STEP (Dan u brojkama, Damir, 14.12.2026.)."""
    L = {"group": "Claude", "short": "5h", "active": True, "stale": False, "paused": False, "pct": 30}

    def test_a_point_each_step_and_a_new_day_starts_empty(self):
        day = {"day": n.day_of(NOW), "points": []}
        day, moved = n.track_day(day, [self.L], NOW)
        self.assertTrue(moved)
        day, moved = n.track_day(day, [dict(self.L, pct=40)], NOW + 60)
        self.assertFalse(moved)  # too soon
        day, moved = n.track_day(day, [dict(self.L, pct=40)], NOW + n.STEP)
        self.assertEqual([v for _, v in day["points"]], [30, 40])
        day, moved = n.track_day(day, [self.L], NOW + 86400)
        self.assertEqual(len(day["points"]), 1)

    def test_only_the_active_claude_5h_counts(self):
        day = {"day": n.day_of(NOW), "points": []}
        others = [dict(self.L, short="tj"), dict(self.L, group="Gemini"), dict(self.L, stale=True), dict(self.L, active=False)]
        self.assertEqual(n.track_day(day, others, NOW), (day, False))

    def test_a_broken_or_old_file_starts_empty(self):
        with tempfile.TemporaryDirectory() as d:
            old, n.DAY = n.DAY, d + "/limit-day.json"
            try:
                for text in ("{", json.dumps({"day": "2020-01-01", "points": [[1, 2]]}), json.dumps({"day": n.day_of(NOW), "points": "x"})):
                    with open(n.DAY, "w") as f:
                        f.write(text)
                    self.assertEqual(n.load_day(NOW)["points"], [])
                with open(n.DAY, "w") as f:
                    f.write(json.dumps({"day": n.day_of(NOW), "points": [[1000, 7]]}))
                self.assertEqual(n.load_day(NOW)["points"], [[1000, 7]])
            finally:
                n.DAY = old

    def test_open_rows_carry_the_branch(self):
        node = {"number": 3, "title": "x", "url": URL, "headRefName": "damir/x", "updatedAt": iso(NOW), "isDraft": False,
                "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": None}}]}}
        answer = json.dumps({"data": {"search": {"nodes": [node]}}})
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=answer, returncode=0)):
            prs = n.fetch_prs()
        self.assertEqual(n.open_rows(prs)[0]["branch"], "damir/x")


if __name__ == "__main__":
    unittest.main()
