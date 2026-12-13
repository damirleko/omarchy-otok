"""news.py: limits from Omarchy's usage files, and the checks of open pull requests."""
import json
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
        self.assertEqual([(r["url"], r["kind"]) for r in rows], [(URL, "prfail"), (URL, "pr")])

    @unittest.skipUnless("isDraft" in n.QUERY, "otok bez oznake nacrta")
    def test_draft_comes_from_github(self):
        node = lambda nr, draft: {"number": nr, "title": "x", "url": URL, "updatedAt": iso(NOW), "isDraft": draft,
                                  "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": None}}]}}
        answer = json.dumps({"data": {"search": {"nodes": [node(1, True), node(2, False)]}}})
        with mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=answer, returncode=0)):
            prs = n.fetch_prs()
        self.assertEqual([(p["draft"], p["check"]) for p in prs], [(True, ""), (False, "")])
        self.assertEqual([(r["draft"], r["kind"]) for r in n.open_rows(prs)], [(True, "pr"), (False, "pr")])


if __name__ == "__main__":
    unittest.main()
