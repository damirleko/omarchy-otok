"""news.py: limits from Omarchy's usage files, and the checks of open pull requests."""
import json
import os
import subprocess
import sys
import tempfile
import time
import unittest
import urllib.error
import urllib.request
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
        # Order: active/primary Claude Max first, then Claude Pro, then Codex, then Gemini (alphabetical)
        self.assertEqual([(l["provider"], l["account"], l["rowLabel"]) for l in got], [
            ("claude", "Max", "5 h"),
            ("claude", "Max", "Tj."),
            ("claude", "Max", "Fable"),
            ("claude", "Pro", "5 h"),
            ("claude", "Pro", "Tj."),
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
                         ("Claude Pro", "Pro", True, True, "pauzirano"))
        # Accounts are named from their plan; "Pro 5x" (old subscriptionType) is a Max plan
        self.assertEqual((got[0]["accountFull"], got[0]["plan"], got[0]["name"]), ("Claude Max", "Max 5x", "Claude Max 5 sati"))
        self.assertEqual(got[3]["name"], "Claude Pro 5 sati")
        # Paused secondary account emits no notifications
        self.assertEqual(n.limit_events([dict(got[3], pct=98)], {}), [])

    def test_account_names_come_from_plan_only_when_they_tell_accounts_apart(self):
        def acc(i, plan, **kw):
            return dict({"id": i, "label": i, "plan": plan, "active": i == "a", "primary": i == "a", "fetchedAt": (NOW - 30) * 1000,
                         "limits": [{"label": "Session (5-hour)", "percent": 0.1, "resetsAt": iso(NOW + 3600)}]}, **kw)
        def full(*accs):
            return [l["accountFull"] for l in n.read_limits({"claude": {"name": "Claude", "accounts": list(accs)}}, NOW)]
        self.assertEqual(full(acc("a", "Max 20x"), acc("b", "Pro")), ["Claude Max", "Claude Pro"])
        self.assertEqual(full(acc("a", "Pro 5x")), ["Claude Max"])
        self.assertEqual(full(acc("a", "Pro"), acc("b", "Pro")), ["a", "b"])  # same plan twice: keep the given labels
        self.assertEqual(full(acc("a", ""), acc("b", "Pro")), ["a", "b"])  # unknown plan: keep the given labels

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
                # 1.82.1: ⇄ changes only limitsMode; what the shell saved next to it (Ne ometaj, the views, Linear's list) stays.
                with open(n.PREFS, "w") as f:
                    json.dump({"limitsMode": "left", "quiet": True, "prsView": "rows", "listKind": "linear"}, f)
                n.save_mode("used")
                with open(n.PREFS) as f:
                    self.assertEqual(json.load(f), {"limitsMode": "used", "quiet": True, "prsView": "rows", "listKind": "linear"})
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


class Runout(unittest.TestCase):
    """1.66.0: a warning when a Claude limit will be gone before it is renewed."""
    T0 = NOW

    def setUp(self):
        self.f, self.told = n.Forecast(), {}

    def files(self, now, p5, r5, pw=0.05, rw=None, active=True, accounts=True, fetched=None, stale=False, lag=0, status="", acc_id="main", primary=True):
        fetched = now - lag if fetched is None else fetched
        lims = [{"label": "Session (5-hour)", "percent": p5, "resetsAt": iso(r5)},
                {"label": "Weekly (7-day)", "percent": pw, "resetsAt": iso(rw or self.T0 + 6 * 86400)}]
        if not accounts:
            return {"claude": {"limits": lims, "limitsFetchedAt": fetched * 1000, "limitsStale": stale}}
        acc = {"id": acc_id, "label": "Main", "plan": "Max 5x", "active": active, "primary": primary, "limits": lims,
               "fetchedAt": fetched * 1000, "stale": stale, "usageStatusText": status}
        return {"claude": {"name": "Claude", "accounts": [acc]}}

    def read(self, now, p5, r5, mode="left", **kw):
        limits = n.read_limits(self.files(now, p5, r5, **kw), now, mode)
        events = n.limit_events(limits, self.told, mode) + self.f.update(limits, now, self.told, mode)
        return limits, [e for e in events if e["job"].get("forecast")]

    def series(self, reset_after, ps=(0.30, 0.40, 0.50), step=900, **kw):
        """Readings every `step` s; the reset is `reset_after` s after the first. Returns every forecast event."""
        out = []
        for i, p in enumerate(ps):
            _, ev = self.read(self.T0 + i * step, p, self.T0 + reset_after, **kw)
            out += ev
        return out

    def test_second_reading_in_a_row_tells_once(self):
        evs = []
        for i, p in enumerate((0.30, 0.40, 0.50, 0.60)):
            limits, ev = self.read(self.T0 + i * 900, p, self.T0 + 3 * 3600)
            evs.append(ev)
        self.assertEqual([len(e) for e in evs], [0, 0, 1, 0])  # told once until the renewal
        (e,) = evs[2]
        j = e["job"]
        self.assertEqual(e["k"], "limit")
        self.assertEqual(j["title"], "Claude Max 5 h: ostalo 50 %")
        self.assertFalse(j["critical"])
        # 10 % per 15 min and 50 % left: gone 75 min after the last reading
        out = self.T0 + 1800 + 4500
        self.assertEqual(j["forecast"]["at"], out)
        clock = lambda t: datetime.fromtimestamp(t).strftime("%H:%M")
        self.assertEqual(j["forecast"]["nowText"], clock(self.T0 + 1800))
        self.assertEqual(j["forecast"]["outText"], clock(out))
        self.assertEqual(j["forecast"]["resetText"], clock(self.T0 + 3 * 3600))
        self.assertAlmostEqual(j["forecast"]["frac"], 4500 / (3 * 3600 - 1800), places=3)
        # the row of the overview carries the mark while it holds
        mark = next(l for l in limits if l["short"] == "5h")["forecast"]
        self.assertEqual(mark["text"], clock(out))
        self.assertEqual(mark["tip"], "Nestaje oko %s · obnova %s" % (clock(out), clock(self.T0 + 3 * 3600)))

    def test_loops_without_a_new_reading_do_not_count(self):
        self.read(self.T0, 0.30, self.T0 + 3 * 3600)
        for k in range(5):
            _, ev = self.read(self.T0 + 900 + 2 * k, 0.40, self.T0 + 3 * 3600, fetched=self.T0 + 900)
            self.assertEqual(ev, [])
        _, ev = self.read(self.T0 + 1800, 0.50, self.T0 + 3 * 3600)
        self.assertEqual(len(ev), 1)  # the second reading, not the sixth loop

    def test_one_refresh_written_twice_is_one_reading(self):
        # Omarchy writes the file twice for one refresh, the second time 2 ms younger.
        reset = self.T0 + 3 * 3600
        self.read(self.T0, 0.30, reset)
        self.assertEqual(self.read(self.T0 + 900, 0.40, reset, fetched=self.T0 + 900)[1], [])
        limits, ev = self.read(self.T0 + 902, 0.40, reset, fetched=self.T0 + 900.002)
        self.assertEqual(ev, [])
        self.assertTrue(all("forecast" not in l for l in limits))
        self.assertEqual(len(self.read(self.T0 + 1800, 0.50, reset)[1]), 1)

    def test_a_renewal_right_after_a_reading_is_not_missed(self):
        self.assertEqual(len(self.series(3 * 3600)), 1)
        limits, _ = self.read(self.T0 + 1830, 0.01, self.T0 + 1830 + 5 * 3600)
        self.assertTrue(all("forecast" not in l for l in limits))

    def test_five_hour_threshold_is_ten_minutes_before_the_renewal(self):
        out = 1800 + 4500  # these readings run out 6300 s after the first
        self.assertEqual(self.series(out + 540), [])
        self.setUp()
        self.assertEqual(len(self.series(out + 660)), 1)

    def test_too_short_a_history_tells_nothing(self):
        for i, p in enumerate((0.30, 0.45, 0.60)):  # 5 min apart: the history spans 10 min only at the last one
            limits, ev = self.read(self.T0 + i * 300, p, self.T0 + 3 * 3600)
            self.assertEqual(ev, [], i)
            self.assertTrue(all("forecast" not in l for l in limits))

    def test_only_the_last_hour_counts(self):
        # An hour of nothing, then a burst: the old calm does not hide it.
        evs = []
        for t, p in ((0, 0.0), (3600, 0.0), (4500, 0.20), (5400, 0.40)):
            evs += self.read(self.T0 + t, p, self.T0 + 12000)[1]
        self.assertEqual(len(evs), 1)

    def test_no_use_or_a_drop_gives_nothing(self):
        for i in range(4):
            limits, ev = self.read(self.T0 + i * 900, 0.4, self.T0 + 3 * 3600)
            self.assertEqual(ev, [])
            self.assertTrue(all("forecast" not in l for l in limits))
        self.setUp()
        self.assertEqual(self.series(3 * 3600, ps=(0.6, 0.5, 0.4, 0.3)), [])

    def test_full_stale_paused_and_blocked_have_no_forecast(self):
        for kw in ({}, {"stale": True, "lag": 700}, {"status": "Limits paused"}, {"pw": 1.0}):
            self.setUp()
            ps = (0.90, 1.0, 1.0, 1.0) if not kw else (0.30, 0.40, 0.50, 0.60)
            self.assertEqual(self.series(3 * 3600, ps=ps, **kw), [], kw)

    def test_renewal_clears_history_and_tells_again(self):
        self.assertEqual(len(self.series(3 * 3600)), 1)
        base = self.T0 + 3 * 3600 + 60
        # renewed: the limit is near 0 and the reset is 5 h away
        for i, p in enumerate((0.02, 0.12, 0.22, 0.32)):
            _, ev = self.read(base + i * 900, p, base + 5 * 3600)
            self.assertEqual(len(ev), 1 if i == 2 else 0, i)

    def test_a_little_wobble_of_the_reset_is_not_a_renewal(self):
        evs = []
        for i, p in enumerate((0.30, 0.40, 0.50)):
            _, ev = self.read(self.T0 + i * 900, p, self.T0 + 3 * 3600 + (60 if i == 1 else -40))
            evs += ev
        self.assertEqual(len(evs), 1)

    def test_weekly_needs_a_day_and_twelve_hours_before_the_renewal(self):
        reset = self.T0 + 5 * 86400
        start = reset - 7 * 86400

        def run(elapsed, p, bump=60):
            self.setUp()
            evs = []
            for i in range(3):
                now = start + elapsed + i * bump
                limits = n.read_limits(self.files(now, 0.01, now + 3600, pw=p, rw=reset), now)
                evs += [e for e in n.limit_events(limits, self.told) + self.f.update(limits, now, self.told, "left") if e["job"].get("forecast")]
            return evs
        self.assertEqual(run(0.5 * 86400, 0.5), [])  # a half day of the week is not enough to know
        (e,) = run(2 * 86400, 0.5)
        j = e["job"]
        self.assertEqual(j["title"].split(":")[0], "Claude Max tjedni")
        self.assertEqual(j["forecast"]["text"], j["forecast"]["outText"])
        self.assertEqual(j["forecast"]["outText"], DAYS_OF(j["forecast"]["at"]))
        self.assertEqual(j["forecast"]["resetText"], DAYS_OF(reset) + " " + datetime.fromtimestamp(reset).strftime("%H:%M"))
        # run out 11 h before the renewal: not yet; 13 h before: yes
        self.assertEqual(run(2 * 86400, 2 / (7 - 11 / 24)), [])
        self.assertEqual(len(run(2 * 86400, 2 / (7 - 13 / 24))), 1)

    def test_only_the_active_account(self):
        for i, p in enumerate((0.30, 0.40, 0.50, 0.60)):
            limits, ev = self.read(self.T0 + i * 900, p, self.T0 + 3 * 3600, active=False)
            self.assertEqual(ev, [])
            self.assertTrue(all("forecast" not in l for l in limits))

    def test_another_account_active_starts_over(self):
        self.read(self.T0, 0.30, self.T0 + 3 * 3600)
        self.read(self.T0 + 900, 0.40, self.T0 + 3 * 3600)
        self.read(self.T0 + 1800, 0.50, self.T0 + 3 * 3600, active=False)  # someone else is in use
        _, ev = self.read(self.T0 + 2700, 0.20, self.T0 + 3 * 3600)
        self.assertEqual(ev, [])  # one reading of history only
        _, ev = self.read(self.T0 + 3600, 0.30, self.T0 + 3 * 3600)
        self.assertEqual(ev, [])  # first to qualify
        _, ev = self.read(self.T0 + 4500, 0.40, self.T0 + 3 * 3600)
        self.assertEqual(len(ev), 1)

    def test_a_blip_of_another_account_does_not_tell_twice(self):
        counts = []
        for i, (p, active) in enumerate(((0.10, True), (0.18, True), (0.26, True), (0.26, False), (0.34, True), (0.42, True), (0.50, True))):
            counts.append(len(self.read(self.T0 + i * 900, p, self.T0 + 4 * 3600, active=active)[1]))
        self.assertEqual(counts, [0, 0, 1, 0, 0, 0, 0])  # kept as told: it needs a new reset time to be told again

    def test_a_small_dip_of_the_percent_is_not_a_renewal(self):
        evs = 0
        for i, p in enumerate((0.30, 0.35, 0.40, 0.39, 0.44, 0.49, 0.54, 0.59)):
            evs += len(self.read(self.T0 + i * 900, p, self.T0 + 4 * 3600)[1])
        self.assertEqual(evs, 1)

    def test_back_to_the_first_account_remembers_what_it_was_told(self):
        # Neither account is "primary": the key without an id goes to whoever is in use.
        evs = []
        for i, (p, acc) in enumerate(((0.30, "a"), (0.40, "a"), (0.50, "a"), (0.20, "b"), (0.60, "a"), (0.70, "a"), (0.75, "a"))):
            evs.append(len(self.read(self.T0 + i * 900, p, self.T0 + 3 * 3600, acc_id=acc, primary=False)[1]))
        self.assertEqual(evs, [0, 0, 1, 0, 0, 0, 0])

    def test_a_ruined_saved_number_does_not_stop_the_news(self):
        e = {"acc": "a", "reset": float("inf"), "fetched": 1, "samples": [], "streak": 0, "told": False, "out": 0}
        self.assertEqual(n.Forecast({"k": e}).state(), {})

    def test_after_the_twenty_percent_warning_there_is_no_card(self):
        self.told["limit:claude:Session (5-hour)"] = n.WARN
        self.assertEqual(self.series(3 * 3600, ps=(0.60, 0.70, 0.80)), [])

    def test_the_words_follow_the_mode(self):
        (e,) = self.series(3 * 3600, mode="used")
        self.assertEqual(e["job"]["title"], "Claude Max 5 h: potrošeno 50 %")

    def test_restart_keeps_the_history_and_does_not_tell_twice(self):
        self.read(self.T0, 0.30, self.T0 + 3 * 3600)
        self.read(self.T0 + 900, 0.40, self.T0 + 3 * 3600)
        self.f = n.Forecast(json.loads(json.dumps(self.f.state())))  # the shell restarted
        _, ev = self.read(self.T0 + 900 + 2, 0.40, self.T0 + 3 * 3600, fetched=self.T0 + 900)
        self.assertEqual(ev, [])
        _, ev = self.read(self.T0 + 1800, 0.50, self.T0 + 3 * 3600)
        self.assertEqual(len(ev), 1)
        self.f = n.Forecast(json.loads(json.dumps(self.f.state())))
        limits, ev = self.read(self.T0 + 1802, 0.50, self.T0 + 3 * 3600, fetched=self.T0 + 1800)
        self.assertEqual(ev, [])
        _, ev = self.read(self.T0 + 2700, 0.60, self.T0 + 3 * 3600)
        self.assertEqual(ev, [])

    def test_old_or_broken_saved_state_loads(self):
        for bad in (None, [], "x", {"k": 5}, {"k": {"samples": "no", "fetched": "x"}}, {"k": {"samples": [[1]]}}):
            f = n.Forecast(bad)
            limits = n.read_limits(self.files(self.T0, 0.3, self.T0 + 3 * 3600), self.T0)
            self.assertEqual(f.update(limits, self.T0, {}, "left"), [])
        with tempfile.TemporaryDirectory() as d:
            path = d + "/news.json"
            with mock.patch.object(n, "STATE", path):
                self.assertEqual(n.load_forecast(), {})
                with open(path, "w") as h:
                    json.dump({"limits": {"a": 80}, "prs": {}}, h)  # 1.65.0
                self.assertEqual(n.load_forecast(), {})
                self.assertEqual(n.load(), ({"a": 80}, {}))
                n.save({"a": 80}, {}, {"k": {"x": 1}})
                self.assertEqual(n.load_forecast(), {"k": {"x": 1}})
                self.assertEqual(n.load(), ({"a": 80}, {}))
                with open(path, "w") as h:
                    h.write("{")
                self.assertEqual(n.load_forecast(), {})

    def test_other_limits_get_no_forecast(self):
        files = {"claude": {"limits": [{"label": "Fable Weekly", "percent": 0.5, "resetsAt": iso(self.T0 + 86400 * 3)}], "limitsFetchedAt": self.T0 * 1000},
                 "agy": {"name": "Gemini", "limitsFetchedAt": self.T0 * 1000, "limits": [{"label": "Session (5-hour)", "percent": 0.5, "resetsAt": iso(self.T0 + 3 * 3600)}]}}
        for i, p in enumerate((0.3, 0.4, 0.5, 0.6)):
            for k in ("claude", "agy"):
                files[k]["limitsFetchedAt"] = (self.T0 + i * 900) * 1000
                files[k]["limits"][0]["percent"] = p
            limits = n.read_limits(files, self.T0 + i * 900)
            self.assertEqual(self.f.update(limits, self.T0 + i * 900, {}, "left"), [])
            self.assertTrue(all("forecast" not in l for l in limits))

    def test_nothing_without_a_reset_time(self):
        for i, p in enumerate((0.30, 0.40, 0.50, 0.60)):
            now = self.T0 + i * 900
            files = {"claude": {"limitsFetchedAt": now * 1000, "limits": [{"label": "Session (5-hour)", "percent": p, "resetsAt": ""}]}}
            self.assertEqual(self.f.update(n.read_limits(files, now), now, {}, "left"), [])


def DAYS_OF(ts):
    return n.DAYS[datetime.fromtimestamp(ts).weekday()]


class ChecksProgress(unittest.TestCase):
    """1.126.0: the pill draws how far the checks of a pull request are, and how many failed."""

    def rollup(self, runs=(), contexts=()):
        row = lambda pairs: [{"state": s, "count": c} for s, c in pairs]
        return {"state": "PENDING", "contexts": {"checkRunCountsByState": row(runs), "statusContextCountsByState": row(contexts)}}

    def test_failed_checks_are_counted_from_both_kinds(self):
        got = n.pr_checks({}, {"statusCheckRollup": self.rollup([("SUCCESS", 2), ("FAILURE", 1), ("TIMED_OUT", 1), ("ACTION_REQUIRED", 1), ("STARTUP_FAILURE", 1),
                                                                ("SKIPPED", 3), ("NEUTRAL", 1), ("CANCELLED", 1), ("IN_PROGRESS", 2)], [("ERROR", 1), ("FAILURE", 1), ("PENDING", 1)])})
        self.assertEqual((got["done"], got["total"], got["failed"]), (13, 16, 6))

    def test_no_counts_are_no_failures(self):
        got = n.pr_checks({}, {})
        self.assertEqual((got["done"], got["total"], got["failed"]), (0, 0, 0))

    def test_the_row_of_the_list_says_how_far_they_are(self):
        c = n.Checks(None)
        c.update([], NOW)
        p = {"url": URL, "number": 7, "text": "Gumb", "oid": "a", "check": "wait", "updated": NOW, "done": 2, "total": 5, "failed": 0}
        (row,), _ = c.update([p], NOW)
        self.assertEqual((row["done"], row["total"], row["failed"]), (2, 5, 0))
        (row,), _ = c.update([dict(p, check="fail", done=3, failed=1)], NOW + 30)
        self.assertEqual((row["kind"], row["done"], row["total"], row["failed"]), ("prfail", 3, 5, 1))


class ChecksPassed(unittest.TestCase):
    """1.126.0: the pill turns green only when the pass is believed (a second reading, STEADY later); until then the row stays, running."""

    def pr(self, check, done=0, total=0, failed=0, oid="a"):
        return {"url": URL, "number": 7, "text": "Gumb", "oid": oid, "check": check, "updated": NOW, "done": done, "total": total, "failed": failed}

    def start(self, check="wait", done=0, total=2, failed=0):
        self.c = n.Checks(None)
        self.c.update([], NOW)
        self.at = NOW
        return self.read(self.pr(check, done, total, failed), 0)

    def read(self, p, after):
        self.at += after
        rows, self.events = self.c.update([p] if p else [], self.at)
        return [(r["kind"], r["done"], r["total"], r["failed"]) for r in rows]

    def test_a_quick_check_is_no_pass_and_the_row_stays(self):
        self.assertEqual(self.start(), [("prwait", 0, 2, 0)])
        self.assertEqual(self.read(self.pr("ok", 1, 1), 30), [("prwait", 0, 2, 0)])
        self.assertEqual((self.c.passed, self.events), ([], []))
        self.assertTrue(self.c.unsure())
        self.assertEqual(self.read(self.pr("wait", 1, 6), 10), [("prwait", 1, 6, 0)])
        self.assertEqual(self.c.passed, [])

    def test_the_second_reading_says_it_passed_once(self):
        self.start()
        self.read(self.pr("ok", 2, 2), 30)
        self.assertEqual(self.read(self.pr("ok", 2, 2), 5), [("prwait", 0, 2, 0)])
        self.assertEqual(self.c.passed, [])
        self.assertEqual(self.read(self.pr("ok", 2, 2), n.STEADY), [])
        self.assertEqual((self.c.passed, [e["job"]["kind"] for e in self.events]), ([URL], ["prdone"]))
        self.read(self.pr("ok", 2, 2), 30)
        self.assertEqual(self.c.passed, [])

    def test_a_run_again_on_the_same_commit_waits_for_the_second_reading_too(self):
        self.start()
        self.read(self.pr("ok", 2, 2), 30)
        self.read(self.pr("ok", 2, 2), n.STEADY)
        self.assertEqual(self.read(self.pr("wait", 0, 2), 30), [("prwait", 0, 2, 0)])
        self.assertEqual(self.read(self.pr("ok", 1, 1), 30), [("prwait", 0, 2, 0)])
        self.assertEqual(self.c.passed, [])
        self.assertTrue(self.c.unsure())
        self.assertEqual(self.read(self.pr("ok", 2, 2), n.STEADY), [])
        self.assertEqual((self.c.passed, self.events), ([URL], []))  # no second news about it

    def test_one_that_goes_away_meanwhile_is_no_pass(self):
        self.start()
        self.read(self.pr("ok", 2, 2), 30)
        self.assertEqual(self.read(None, 5), [])
        self.assertEqual(self.c.passed, [])
        self.assertEqual(self.read(self.pr("ok", 2, 2), n.STEADY), [])
        self.assertEqual(self.c.passed, [])

    def test_a_failed_one_that_passes_when_run_again_is_held_unless_it_was_seen(self):
        self.assertEqual(self.start("fail", 2, 2, 1), [("prfail", 2, 2, 1)])
        self.assertEqual(self.read(self.pr("ok", 2, 2), 30), [("prwait", 2, 2, 0)])
        self.start("fail", 2, 2, 1)
        self.c.told[URL]["seen"] = True
        self.assertEqual(self.read(self.pr("ok", 2, 2), 30), [])

    def test_one_that_passed_before_it_was_ever_shown_gets_no_row(self):
        self.c = n.Checks(None)
        self.c.update([], NOW)
        self.at = NOW
        self.assertEqual(self.read(self.pr("ok", 2, 2), 0), [])
        self.assertEqual(self.read(self.pr("ok", 2, 2), n.STEADY), [])
        self.assertEqual(self.c.passed, [])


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

    def test_missing_gh_skips_the_reading(self):
        with mock.patch.object(n.shutil, "which", return_value=None), \
             mock.patch.object(n.subprocess, "run") as run_mock:
            self.assertIsNone(n.fetch_news_heads()[0])
            run_mock.assert_not_called()

    @unittest.skipUnless("isDraft" in n.QUERY, "otok bez oznake nacrta")
    def test_draft_comes_from_github(self):
        node = lambda nr, draft: {"number": nr, "title": "x", "url": URL, "updatedAt": iso(NOW), "isDraft": draft,
                                  "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": None}}]}}
        answer = json.dumps({"data": {"search": {"nodes": [node(1, True), node(2, False)]}}})
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=answer, returncode=0)):
            prs = n.fetch_news_heads()[0]
        self.assertEqual([(p["draft"], p["check"]) for p in prs], [(True, ""), (False, "")])
        self.assertEqual([(r["draft"], r["kind"], r["repo"]) for r in n.open_rows(prs)],
                         [(True, "pr", "horvind-admin"), (False, "pr", "horvind-admin")])

    def test_others_are_listed_but_tell_nothing(self):
        node = lambda nr, at: {"number": nr, "title": "x", "url": URL[:-1] + str(nr), "updatedAt": iso(at), "isDraft": False,
                               "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": {"state": "FAILURE"}}}]}}
        theirs = dict(node(8, NOW), author={"login": "karlocicko"})
        answer = json.dumps({"data": {"search": {"nodes": [node(7, NOW - 60), node(6, NOW - 3600)]}, "others": {"nodes": [theirs]}}})
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=answer, returncode=0)):
            prs = n.fetch_news_heads()[0]
        self.assertEqual([(r["url"][-1], r["author"]) for r in n.open_rows(prs)],
                         [("8", "karlocicko"), ("7", ""), ("6", "")])  # the last changed first, whoever's it is
        c = n.Checks(None)
        c.update([], NOW)
        rows, ev = c.update(prs, NOW)
        self.assertEqual(sorted(r["url"][-1] for r in rows), ["6", "7"])
        self.assertEqual(sorted(e["job"]["url"][-1] for e in ev), ["6", "7"])
        self.assertNotIn(URL[:-1] + "8", c.told)


class NewPr(unittest.TestCase):
    """Otok 1.71.0: a pull request that Damir opened just now is told once, at once; Karlo's and old ones never."""

    def pr(self, check="", oid="a", created=NOW - 60, url=URL, **kw):
        return dict({"url": url, "number": int(url.rsplit("/", 1)[1]), "text": "Gumb", "oid": oid, "check": check, "updated": created, "created": created, "author": ""}, **kw)

    def kinds(self, ev):
        return [e["job"]["kind"] for e in ev]

    def test_a_new_pr_is_told_once(self):
        c = n.Checks(None)
        c.update([], NOW)
        rows, ev = c.update([self.pr()], NOW)
        self.assertEqual(self.kinds(ev), ["prnew"])
        self.assertEqual(rows, [])
        job = ev[0]["job"]
        self.assertEqual((ev[0]["k"], job["title"], job["text"], job["url"], job["app"]), ("pr", "PR #7 otvoren", "Gumb", URL, "news"))
        self.assertEqual(c.update([self.pr()], NOW + 30)[1], [])
        self.assertEqual(c.update([self.pr()], NOW + 600)[1], [], "ni kasnije")

    def test_the_news_says_when_the_pull_request_was_made_so_a_late_card_can_drop_it(self):
        c = n.Checks(None)
        c.update([], NOW)
        job = c.update([self.pr(created=NOW - 120)], NOW)[1][0]["job"]
        self.assertEqual(job["made"], (NOW - 120) * 1000)

    def test_the_first_reading_ever_tells_nothing(self):
        c = n.Checks(None)
        self.assertEqual(c.update([self.pr()], NOW), ([], []))
        self.assertEqual(c.update([self.pr()], NOW + 30)[1], [], "ni u idućem čitanju")

    def test_one_older_than_an_hour_is_not_news(self):
        c = n.Checks(None)
        c.update([], NOW)
        self.assertEqual(c.update([self.pr(created=NOW - 3601)], NOW)[1], [])
        c = n.Checks(None)
        c.update([], NOW)
        self.assertEqual(self.kinds(c.update([self.pr(created=NOW - 3599)], NOW)[1]), ["prnew"])
        c = n.Checks(None)
        c.update([], NOW)
        self.assertEqual(c.update([{k: v for k, v in self.pr().items() if k != "created"}], NOW)[1], [], "bez vremena nastanka ne javlja")

    def test_a_pr_that_is_already_known_is_not_new(self):
        c = n.Checks({URL: {"oid": "a", "check": "", "seen": True}})
        self.assertEqual(c.update([self.pr()], NOW)[1], [])

    def test_karlos_is_never_told(self):
        c = n.Checks(None)
        c.update([], NOW)
        self.assertEqual(c.update([self.pr(author="karlocicko")], NOW)[1], [])

    def test_a_draft_is_told(self):
        c = n.Checks(None)
        c.update([], NOW)
        self.assertEqual(self.kinds(c.update([self.pr(draft=True)], NOW)[1]), ["prnew"])

    def test_the_result_in_the_same_reading_is_not_lost_nor_doubled(self):
        c = n.Checks(None)
        c.update([], NOW)
        _, ev = c.update([self.pr("fail")], NOW)
        self.assertEqual(self.kinds(ev), ["prnew", "prfail"])
        keys = [e["job"]["key"] for e in ev]
        self.assertEqual(len(set(keys)), 2, "različiti ključevi: red čekanja čuva samo najnoviji po ključu")
        self.assertEqual(keys[1], "pr:" + URL, "ključ rezultata je kao prije")
        self.assertEqual(c.update([self.pr("fail")], NOW + 30)[1], [])

    def test_two_new_ones_are_two_events(self):
        c = n.Checks(None)
        c.update([], NOW)
        other = URL[:-1] + "9"
        _, ev = c.update([self.pr(), self.pr(url=other)], NOW)
        self.assertEqual(sorted(e["job"]["url"] for e in ev), sorted([URL, other]))

    def test_github_tells_when_it_was_made(self):
        self.assertIn("createdAt", n.QUERY)
        node = {"number": 3, "title": "x", "url": URL, "updatedAt": iso(NOW), "createdAt": iso(NOW - 120), "isDraft": False,
                "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": None}}]}}
        answer = json.dumps({"data": {"search": {"nodes": [node]}}})
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=answer, returncode=0)):
            prs = n.fetch_news_heads()[0]
        self.assertEqual(int(prs[0]["created"]), int(NOW - 120))

    def test_the_new_pr_is_not_in_the_list_of_checks(self):
        c = n.Checks(None)
        c.update([], NOW)
        rows, _ = c.update([self.pr("")], NOW)
        self.assertEqual(rows, [])
        self.assertEqual([r["kind"] for r in n.open_rows([self.pr("")])], ["pr"])


class Conflict(unittest.TestCase):
    """Otok 1.76.0: a conflict on Damir's pull request is told once, when it ARISES; what is already there is only remembered."""

    def pr(self, conflict, url=URL, oid="a", **kw):
        return dict({"url": url, "number": int(url.rsplit("/", 1)[1]), "text": "Gumb", "oid": oid, "check": "", "updated": NOW - 9999,
                     "created": NOW - 99999, "author": "", "conflict": conflict}, **kw)

    def kinds(self, ev):
        return [e["job"]["kind"] for e in ev]

    def ready(self, conflict=False):
        c = n.Checks(None)
        c.update([], NOW)
        c.update([self.pr(conflict)], NOW)
        return c

    def test_a_conflict_that_arises_is_one_card(self):
        c = self.ready(False)
        _, ev = c.update([self.pr(True)], NOW + 30)
        self.assertEqual(self.kinds(ev), ["prconf"])
        job = ev[0]["job"]
        self.assertEqual((ev[0]["k"], job["title"], job["text"], job["url"], job["key"]), ("pr", "PR #7 ima sukob", "Gumb", URL, "prconf:" + URL))
        self.assertEqual(c.update([self.pr(True)], NOW + 60)[1], [], "isti sukob dvaput: bez druge kartice")
        self.assertEqual(c.update([self.pr(True, oid="b")], NOW + 90)[1], [], "ni nakon novog commita, dok traje")

    def test_solved_and_back_is_a_new_card(self):
        c = self.ready(False)
        c.update([self.pr(True)], NOW + 30)
        self.assertEqual(c.update([self.pr(False)], NOW + 60)[1], [])
        self.assertEqual(self.kinds(c.update([self.pr(True)], NOW + 90)[1]), ["prconf"])

    def test_unknown_keeps_the_last_known_state(self):
        c = self.ready(False)
        self.assertEqual(c.update([self.pr(None)], NOW + 30)[1], [])
        self.assertEqual(self.kinds(c.update([self.pr(True)], NOW + 60)[1]), ["prconf"], "sukob nakon nepoznatog se javlja")
        c = self.ready(True)
        self.assertEqual(c.update([self.pr(None)], NOW + 30)[1], [])
        self.assertEqual(c.update([self.pr(False)], NOW + 60)[1], [])
        self.assertEqual(self.kinds(c.update([self.pr(True)], NOW + 90)[1]), ["prconf"])
        rows = n.open_rows([dict(self.pr(False), conflict=False)])
        self.assertFalse(rows[0]["conflict"], "nepoznato od početka nije sukob")

    def test_unknown_keeps_a_conflict_in_the_list(self):
        c = self.ready(True)
        prs = [self.pr(None)]
        c.update(prs, NOW + 30)
        self.assertTrue(n.open_rows(prs)[0]["conflict"], "zadnje poznato stanje ostaje")

    def test_a_remembered_conflict_survives_a_restart_while_github_says_unknown(self):
        c = n.Checks({URL: {"oid": "a", "check": "ok", "seen": True, "conf": True}})
        prs = [self.pr(None)]
        c.update(prs, NOW)
        self.assertTrue(n.open_rows(prs)[0]["conflict"], "sukob iz news.json vrijedi dok GitHub ne zna")

    def test_unknown_from_the_start_is_no_conflict_and_no_card(self):
        c = n.Checks(None)
        c.update([], NOW)
        prs = [self.pr(None)]
        self.assertEqual(c.update(prs, NOW)[1], [])
        self.assertFalse(n.open_rows(prs)[0]["conflict"])
        self.assertEqual(c.update([self.pr(True)], NOW + 30)[1], [], "bez prethodnog čistog stanja nema kartice")

    def test_the_first_reading_ever_is_silent(self):
        c = n.Checks(None)
        self.assertEqual(c.update([self.pr(True)], NOW), ([], []))
        self.assertEqual(c.update([self.pr(True)], NOW + 30)[1], [])
        self.assertTrue(c.told[URL]["conf"])

    def test_news_json_of_1_75_0_without_the_mark_does_not_tell_what_is_there(self):
        c = n.Checks({URL: {"oid": "a", "check": "ok", "seen": True}})
        self.assertEqual(c.update([self.pr(True)], NOW)[1], [], "postojeći sukob pri prvom pokretanju")
        self.assertEqual(c.update([self.pr(True)], NOW + 30)[1], [])
        c = n.Checks({URL: {"oid": "a", "check": "ok", "seen": True}})
        c.update([self.pr(False)], NOW)
        self.assertEqual(self.kinds(c.update([self.pr(True)], NOW + 30)[1]), ["prconf"])

    def test_karlos_gets_no_card_but_the_row_knows(self):
        c = self.ready(False)
        theirs = self.pr(True, author="karlocicko")
        self.assertEqual(c.update([theirs], NOW + 30)[1], [])
        self.assertTrue(n.open_rows([theirs])[0]["conflict"])

    def test_a_new_pr_that_comes_with_a_conflict_is_only_new(self):
        c = n.Checks(None)
        c.update([], NOW)
        _, ev = c.update([self.pr(True, created=NOW - 60)], NOW)
        self.assertEqual(self.kinds(ev), ["prnew"])

    def test_github_says_what_the_row_needs(self):
        for word in ("mergeable", "reviewThreads", "checkRunCountsByState", "statusContextCountsByState"):
            self.assertIn(word, n.QUERY)
        node = lambda c: {"number": 3, "title": "x", "url": URL, "updatedAt": iso(NOW), "createdAt": iso(NOW - 120), "isDraft": False, "mergeable": c,
                          "reviewThreads": {"nodes": [{"isResolved": False}, {"isResolved": True}, {"isResolved": False}]},
                          "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": {"state": "PENDING", "contexts": {
                              "totalCount": 7, "checkRunCountsByState": [{"state": "SUCCESS", "count": 3}, {"state": "IN_PROGRESS", "count": 1}, {"state": "SKIPPED", "count": 1}],
                              "statusContextCountsByState": [{"state": "SUCCESS", "count": 1}, {"state": "PENDING", "count": 1}]}}}}]}}
        answer = json.dumps({"data": {"search": {"nodes": [node("CONFLICTING"), node("MERGEABLE"), node("UNKNOWN")]}}})
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=answer, returncode=0)):
            prs = n.fetch_news_heads()[0]
        self.assertEqual([p["conflict"] for p in prs], [True, False, None])
        self.assertEqual((prs[0]["comments"], prs[0]["done"], prs[0]["total"]), (2, 5, 7), "dvije nerije\u0161ene teme; 5 od 7 gotovo, obje vrste")
        row = n.open_rows(prs)[0]
        self.assertEqual((row["conflict"], row["comments"], row["done"], row["total"]), (True, 2, 5, 7))

    def test_an_answer_without_the_new_fields_is_fine(self):
        node = {"number": 3, "title": "x", "url": URL, "updatedAt": iso(NOW), "isDraft": False,
                "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": {"state": "SUCCESS"}}}]}}
        answer = json.dumps({"data": {"search": {"nodes": [node]}}})
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=answer, returncode=0)):
            row = n.open_rows(n.fetch_news_heads()[0])[0]
        self.assertEqual((row["conflict"], row["comments"], row["done"], row["total"]), (False, 0, 0, 0))


class GoneTests(unittest.TestCase):
    """Otok 1.76.0: a pull request that left the list is asked about once; a merged one stays a moment saying so."""

    class Fut:
        def __init__(self, v): self.v = v
        def done(self): return True
        def result(self): return self.v

    def setUp(self):
        self.asked = []
        self.answer = {}
        def ask(u):
            self.asked.append(u)
            return self.Fut(self.answer.get(u))
        self.g = n.Gone(ask)

    def row(self, k, kind="prdone"):
        return {"key": "pr:u%d" % k, "url": "u%d" % k, "kind": kind}

    def urls(self, rows):
        return [(r["url"], r["kind"]) for r in rows]

    def test_merged_stays_a_moment_in_its_place_then_goes(self):
        self.answer["u2"] = "MERGED"
        self.g.update([self.row(1), self.row(2), self.row(3)], 0)
        out = self.g.update([self.row(1), self.row(3)], 1)
        self.assertEqual(self.urls(out), [("u1", "prdone"), ("u2", "prmerged"), ("u3", "prdone")])
        self.assertEqual(self.urls(self.g.update([self.row(1), self.row(3)], 1 + n.MERGE_HOLD / 2)), self.urls(out))
        self.assertEqual(self.urls(self.g.update([self.row(1), self.row(3)], 1 + n.MERGE_HOLD + 0.1)), [("u1", "prdone"), ("u3", "prdone")])
        self.assertFalse(self.g.holding())
        self.g.update([self.row(1), self.row(3)], 20)
        self.assertEqual(self.asked, ["u2"], "provjereno samo jednom")

    def test_closed_or_unanswered_only_goes(self):
        for verdict in ("CLOSED", "OPEN", None):
            self.setUp()
            self.answer["u2"] = verdict
            self.g.update([self.row(1), self.row(2)], 0)
            self.assertEqual(self.urls(self.g.update([self.row(1)], 1)), [("u1", "prdone")], verdict)

    def test_one_that_was_only_missing_from_an_answer_is_not_merged(self):
        self.answer["u2"] = "MERGED"
        self.g.update([self.row(1), self.row(2)], 0)
        self.g.update([self.row(1)], 1)
        self.assertEqual(self.urls(self.g.update([self.row(1), self.row(2)], 1.1)), [("u1", "prdone"), ("u2", "prdone")])

    def test_one_that_went_and_came_back_is_asked_again_when_it_really_merges(self):
        self.g.update([self.row(1), self.row(2)], 0)
        self.g.update([self.row(1)], 1)  # missing from one answer, GitHub says nothing
        self.g.update([self.row(1), self.row(2)], 2)
        self.answer["u2"] = "MERGED"
        out = self.g.update([self.row(1)], 3)
        self.assertEqual(self.urls(out), [("u1", "prdone"), ("u2", "prmerged")])

    def test_a_late_answer_of_a_first_absence_is_not_merged_later(self):
        class Slow(self.Fut):
            def done(self): return False
        futures = []
        def ask(u):
            futures.append(Slow("MERGED"))
            return futures[-1]
        g = n.Gone(ask)
        g.update([self.row(1), self.row(2)], 0)
        g.update([self.row(1)], 1)  # asked, pending
        g.update([self.row(1), self.row(2)], 2)  # back while the question lasts
        futures[0].done = lambda: True  # the old answer arrives late
        out = g.update([self.row(1), self.row(2)], 3)
        self.assertEqual(self.urls(out), [("u1", "prdone"), ("u2", "prdone")])
        self.assertFalse(g.holding())

    def test_a_pending_answer_holds_the_row_as_it_was(self):
        class Slow(self.Fut):
            def done(self): return False
        g = n.Gone(lambda u: Slow(None))
        g.update([self.row(1), self.row(2)], 0)
        self.assertEqual(self.urls(g.update([self.row(1)], 1)), [("u1", "prdone"), ("u2", "prdone")])
        self.assertTrue(g.holding())

    def test_the_first_list_asks_nothing(self):
        self.g.update([self.row(1)], 0)
        self.assertEqual(self.asked, [])

    def test_the_question_is_gh_pr_view(self):
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout="MERGED\n", returncode=0)) as run:
            self.assertEqual(n.fetch_state(URL), "MERGED")
        self.assertIn("view", run.call_args[0][0])
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout="", returncode=1)):
            self.assertIsNone(n.fetch_state(URL))


class MainWatchTests(unittest.TestCase):
    """Otok 1.78.0: after Damir's pull request is merged, its checks on main are followed; only the result is news."""

    class Fut:
        def __init__(self, v): self.v = v
        def done(self): return True
        def result(self): return self.v

    def setUp(self):
        self.asked, self.answer, self.open = [], {}, {}
        self.w = self.make()

    def make(self, saved=None):
        def ask(u):
            self.asked.append(u)
            a = self.answer.get(u)
            return self.Fut(a(u) if callable(a) else a)
        return n.MainWatch(ask, saved)

    def pr(self, k, author="", repo="damir/otok"):
        return {"url": "https://github.com/%s/pull/%d" % (repo, k), "number": k, "text": "Naslov %d" % k, "author": author}

    def url(self, k, repo="damir/otok"):
        return "https://github.com/%s/pull/%d" % (repo, k)

    def merged(self, checks, oid="m1", at=100, state="MERGED", passed=None, base="main", default="main", truncated=False):
        return {"state": state, "oid": oid, "merged": at, "checks": [dict(zip(("name", "state", "url"), c)) for c in checks],
                "passed": sum(1 for c in checks if c[1] == "ok") if passed is None else passed, "base": base, "default": default, "truncated": truncated}

    def run_to(self, t0, t1, prs=(), step=10):
        events, t = [], t0
        while t <= t1:
            events += self.w.update(list(prs), t)
            t += step
        return events

    def test_green_is_told_once_after_two_calm_readings_and_then_asking_stops(self):
        self.answer[self.url(5)] = self.merged([("build", "ok", "u1"), ("lint", "ok", "u2")])
        self.w.update([self.pr(5)], 0)
        ev = self.w.update([], 0)
        self.assertEqual(ev, [])
        (row,) = self.w.rows()
        self.assertEqual((row["key"], row["number"], row["repo"], row["title"], row["url"], row["done"], row["total"]),
                         ("main:damir/otok", 5, "otok", "Naslov 5", self.url(5), 2, 2))
        self.assertEqual(self.run_to(10, 29), [], "ne prije drugog mirnog čitanja")
        ev = self.w.update([], 30)
        self.assertEqual([(e["k"], e["job"]["kind"], e["job"]["text"], e["job"]["number"]) for e in ev], [("pr", "mainok", "sve prolazi", 5)])
        self.assertEqual(self.w.rows(), [])
        asks = len(self.asked)
        self.assertEqual(self.run_to(40, 600), [])
        self.assertEqual(len(self.asked), asks, "ništa se više ne pita")
        self.assertFalse(self.w.holding())

    def test_red_names_the_first_failed_check_and_links_it(self):
        self.answer[self.url(5)] = self.merged([("build", "ok", "u1"), ("tests", "fail", "https://github.com/damir/otok/actions/runs/1/job/2"), ("deploy", "fail", "u3")])
        self.w.update([self.pr(5)], 0)
        ev = self.run_to(0, 30)
        (e,) = ev
        self.assertEqual((e["job"]["kind"], e["job"]["text"], e["job"]["url"], e["job"]["critical"]), ("mainfail", "pala: tests", "https://github.com/damir/otok/actions/runs/1/job/2", True))

    def test_red_opens_the_check_only_on_github_com_else_the_pull_request(self):
        for bad in ("https://x/tests", "http://github.com/a/b", "https://github.com.evil.com/a", "https://github.com@evil.com/a",
                    "https://evil.com/github.com/a", "https://github.com:8443/a", "https://gist.github.com/a", "javascript:alert(1)", "https://github.com/a b"):
            with self.subTest(bad=bad):
                self.setUp()
                self.answer[self.url(5)] = self.merged([("tests", "fail", bad)])
                self.w.update([self.pr(5)], 0)
                (e,) = self.run_to(0, 30)
                self.assertEqual(e["job"]["url"], self.url(5))

    def test_red_without_a_link_of_its_own_opens_the_pull_request(self):
        self.answer[self.url(5)] = self.merged([("tests", "fail", "")])
        self.w.update([self.pr(5)], 0)
        (e,) = self.run_to(0, 30)
        self.assertEqual(e["job"]["url"], self.url(5))

    def test_red_is_not_told_while_other_checks_still_run(self):
        self.answer[self.url(5)] = self.merged([("tests", "fail", "u"), ("deploy", "wait", "")])
        self.w.update([self.pr(5)], 0)
        self.assertEqual(self.run_to(0, 300), [])
        (row,) = self.w.rows()
        self.assertEqual((row["done"], row["total"]), (1, 2))

    def test_checks_that_appear_gradually_do_not_end_it_early(self):
        seq = [self.merged([("a", "ok", "")]), self.merged([("a", "ok", ""), ("b", "wait", ""), ("c", "wait", "")]),
               self.merged([("a", "ok", ""), ("b", "ok", ""), ("c", "ok", "")]), self.merged([("a", "ok", ""), ("b", "ok", ""), ("c", "ok", "")])]
        self.answer[self.url(5)] = lambda u: seq.pop(0) if len(seq) > 1 else seq[0]
        self.w.update([self.pr(5)], 0)
        self.assertEqual(self.run_to(0, 59), [], "jedna provjera prošla, druge se još pojavljuju")
        self.assertEqual([(r["done"], r["total"]) for r in self.w.rows()], [(1, 3)])
        self.assertEqual(self.run_to(60, 89), [])
        (e,) = self.run_to(90, 100)
        self.assertEqual(e["job"]["kind"], "mainok")

    def test_skipped_and_neutral_are_not_a_failure(self):
        self.assertEqual(n.parse_merge({"state": "MERGED", "mergedAt": "2026-12-19T10:00:00Z", "mergeCommit": {"oid": "m", "statusCheckRollup": {"contexts": {"totalCount": 4, "nodes": [
            {"__typename": "CheckRun", "name": "a", "status": "COMPLETED", "conclusion": "SKIPPED", "detailsUrl": "x"},
            {"__typename": "CheckRun", "name": "b", "status": "COMPLETED", "conclusion": "NEUTRAL", "detailsUrl": "x"},
            {"__typename": "CheckRun", "name": "c", "status": "COMPLETED", "conclusion": "FAILURE", "detailsUrl": "https://c"},
            {"__typename": "StatusContext", "context": "d", "state": "PENDING", "targetUrl": None}]}}}})["checks"],
            [{"name": "a", "state": "ok", "url": "x"}, {"name": "b", "state": "ok", "url": "x"},
             {"name": "c", "state": "fail", "url": "https://c"}, {"name": "d", "state": "wait", "url": ""}])

    def test_cancelled_and_stale_are_neither_a_pass_nor_a_failure(self):
        r = n.parse_merge({"state": "MERGED", "mergedAt": "2026-12-19T10:00:00Z", "mergeCommit": {"oid": "m", "statusCheckRollup": {"contexts": {"totalCount": 4, "nodes": [
            {"__typename": "CheckRun", "name": "a", "status": "COMPLETED", "conclusion": "CANCELLED", "detailsUrl": "x"},
            {"__typename": "CheckRun", "name": "b", "status": "COMPLETED", "conclusion": "STALE", "detailsUrl": "x"},
            {"__typename": "CheckRun", "name": "c", "status": "COMPLETED", "conclusion": "SUCCESS", "detailsUrl": "x"},
            {"__typename": "CheckRun", "name": "d", "status": "COMPLETED", "conclusion": "SKIPPED", "detailsUrl": "x"}]}}}})
        self.assertEqual([c["state"] for c in r["checks"]], ["cut", "cut", "ok", "ok"])
        self.assertEqual(r["passed"], 1, "samo SUCCESS je prolaz")

    def test_a_cancelled_check_without_a_failure_tells_nothing(self):
        self.answer[self.url(5)] = self.merged([("build", "ok", "u1"), ("deploy", "cut", "u2")])
        self.w.update([self.pr(5)], 0)
        self.assertEqual(self.run_to(0, 300), [])
        self.assertFalse(self.w.holding(), "tiho odustaje")
        self.assertEqual(self.run_to(310, 600), [], "ni kasnije")

    def test_all_skipped_tells_nothing(self):
        self.answer[self.url(5)] = self.merged([("a", "ok", ""), ("b", "ok", "")], passed=0)
        self.w.update([self.pr(5)], 0)
        self.assertEqual(self.run_to(0, 300), [])
        self.assertFalse(self.w.holding())

    def test_a_failure_is_told_even_when_another_check_was_cancelled(self):
        self.answer[self.url(5)] = self.merged([("a", "cut", ""), ("tests", "fail", "https://x/t")])
        self.w.update([self.pr(5)], 0)
        (e,) = self.run_to(0, 30)
        self.assertEqual((e["job"]["kind"], e["job"]["text"]), ("mainfail", "pala: tests"))

    def test_a_cancelled_check_counts_as_finished_in_the_row(self):
        self.answer[self.url(5)] = self.merged([("a", "ok", ""), ("b", "cut", ""), ("c", "wait", "")])
        self.w.update([self.pr(5)], 0)
        self.w.update([], 0)
        (row,) = self.w.rows()
        self.assertEqual((row["done"], row["total"]), (2, 3))

    def test_check_runs_that_have_not_finished_wait(self):
        r = n.parse_merge({"state": "MERGED", "mergedAt": "2026-12-19T10:00:00Z", "mergeCommit": {"oid": "m", "statusCheckRollup": {"contexts": {"totalCount": 2, "nodes": [
            {"__typename": "CheckRun", "name": "a", "status": "IN_PROGRESS", "conclusion": None, "detailsUrl": None},
            {"__typename": "CheckRun", "name": "b", "status": "QUEUED", "conclusion": None, "detailsUrl": None}]}}}})
        self.assertEqual([c["state"] for c in r["checks"]], ["wait", "wait"])

    # ---- review: only a merge into the default branch is main; a list of checks that GitHub cut is not "all green"

    def test_a_pull_request_merged_into_another_branch_than_the_default_is_not_followed_or_told(self):
        for base, default in (("release", "main"), ("main", "master")):
            self.setUp()
            self.answer[self.url(5)] = self.merged([("a", "fail", "")], base=base, default=default)
            self.w.update([self.pr(5)], 0)
            self.assertEqual(self.run_to(0, 200), [], base)
            self.assertEqual(self.w.rows(), [])
            self.assertFalse(self.w.holding())
        self.setUp()
        self.answer[self.url(5)] = self.merged([("a", "ok", "")], base="main", default="")
        self.w.update([self.pr(5)], 0)
        self.assertEqual([e["job"]["kind"] for e in self.run_to(0, 200)], ["mainok"], "ne zna li se zadana grana, prati se kao prije")

    def test_the_branches_are_read_from_what_github_says(self):
        r = n.parse_merge({"state": "MERGED", "baseRefName": "release", "mergedAt": "2026-12-19T10:00:00Z", "mergeCommit": {"oid": "m"}}, "main")
        self.assertEqual((r["base"], r["default"]), ("release", "main"))
        self.assertIn("baseRefName", n.MERGE)
        self.assertIn("defaultBranchRef", n.MERGE)

    def test_checks_that_github_cut_short_are_never_told_as_all_green_but_a_failure_is(self):
        nodes = [{"__typename": "CheckRun", "name": "c%d" % i, "status": "COMPLETED", "conclusion": "SUCCESS", "detailsUrl": None} for i in range(100)]
        r = n.parse_merge({"state": "MERGED", "mergedAt": "2026-12-19T10:00:00Z", "mergeCommit": {"oid": "m", "statusCheckRollup": {"contexts": {"totalCount": 130, "nodes": nodes}}}})
        self.assertTrue(r["truncated"])
        whole = n.parse_merge({"state": "MERGED", "mergedAt": "2026-12-19T10:00:00Z", "mergeCommit": {"oid": "m", "statusCheckRollup": {"contexts": {"totalCount": 100, "nodes": nodes}}}})
        self.assertFalse(whole["truncated"])
        self.answer[self.url(5)] = self.merged([("a", "ok", "")], truncated=True)
        self.w.update([self.pr(5)], 0)
        self.assertEqual(self.run_to(0, 200), [], "zeleno bez zadnjih provjera se ne javlja")
        self.assertFalse(self.w.holding())
        self.setUp()
        self.answer[self.url(5)] = self.merged([("a", "ok", ""), ("b", "fail", "")], truncated=True)
        self.w.update([self.pr(5)], 0)
        self.assertEqual([e["job"]["kind"] for e in self.run_to(0, 200)], ["mainfail"])

    def test_no_checks_at_all_means_nothing_to_tell(self):
        self.answer[self.url(5)] = self.merged([])
        self.w.update([self.pr(5)], 0)
        self.assertEqual(self.run_to(0, n.NO_CHECKS - 1), [])
        self.assertEqual(self.w.rows(), [], "bez provjera nema kartice")
        self.assertTrue(self.w.holding())
        self.assertEqual(self.run_to(n.NO_CHECKS, 1000), [])
        self.assertFalse(self.w.holding(), "tiho odustaje")
        asks = len(self.asked)
        self.run_to(1010, 1100)
        self.assertEqual(len(self.asked), asks)

    def test_checks_that_show_up_after_a_minute_are_followed(self):
        self.answer[self.url(5)] = lambda u: self.merged([("a", "ok", "")] if len(self.asked) > 2 else [])
        self.w.update([self.pr(5)], 0)
        ev = self.run_to(0, 200)
        self.assertEqual([e["job"]["kind"] for e in ev], ["mainok"])

    def test_it_gives_up_after_fifteen_minutes_without_telling(self):
        self.answer[self.url(5)] = self.merged([("a", "wait", "")])
        self.w.update([self.pr(5)], 0)
        self.assertEqual(self.run_to(0, n.MAIN_LIMIT - 1, step=15), [])
        self.assertTrue(self.w.holding())
        self.assertEqual(self.run_to(n.MAIN_LIMIT, n.MAIN_LIMIT + 100, step=15), [])
        self.assertFalse(self.w.holding())
        self.assertEqual(self.w.rows(), [])
        self.assertLess(len(self.asked), 35)

    def test_github_not_answering_is_neither_green_nor_red_and_it_tries_again(self):
        answers = [None, None, self.merged([("a", "ok", "")]), self.merged([("a", "ok", "")]), self.merged([("a", "ok", "")])]
        self.answer[self.url(5)] = lambda u: answers.pop(0)
        self.w.update([self.pr(5)], 0)
        self.assertEqual(self.run_to(0, 59), [])
        self.assertEqual(self.w.rows(), [])
        self.assertEqual([e["job"]["kind"] for e in self.run_to(60, 200)], ["mainok"])

    def test_the_answer_failing_after_a_result_does_not_forget_it(self):
        answers = [self.merged([("a", "ok", "")]), None, None, self.merged([("a", "ok", "")])]
        self.answer[self.url(5)] = lambda u: answers.pop(0) if len(answers) > 1 else answers[0]
        self.w.update([self.pr(5)], 0)
        (e,) = self.run_to(0, 200)
        self.assertEqual(e["job"]["kind"], "mainok")

    def test_someone_elses_pull_request_is_not_followed(self):
        self.answer[self.url(5)] = self.merged([("a", "fail", "")])
        self.w.update([self.pr(5, author="karlocicko")], 0)
        self.assertEqual(self.run_to(0, 200), [])
        self.assertEqual(self.asked, [])
        self.assertFalse(self.w.holding())

    def test_several_merged_at_once_into_one_repository_follow_only_the_last(self):
        self.answer[self.url(5)] = self.merged([("a", "fail", "")], oid="m5", at=100)
        self.answer[self.url(6)] = self.merged([("a", "ok", "")], oid="m6", at=200)
        self.answer[self.url(7)] = self.merged([("a", "ok", "")], oid="m7", at=150)
        self.w.update([self.pr(5), self.pr(6), self.pr(7)], 0)
        self.assertEqual(self.w.update([], 1), [])
        rows = self.w.rows()
        self.assertEqual([(r["key"], r["number"]) for r in rows], [("main:damir/otok", 6)])
        ev = self.run_to(30, 100)
        self.assertEqual([(e["job"]["kind"], e["job"]["number"]) for e in ev], [("mainok", 6)])

    def test_other_repositories_are_followed_each_on_its_own(self):
        self.answer[self.url(5)] = self.merged([("a", "ok", "")], oid="m5")
        self.answer[self.url(6, "damir/drugi")] = self.merged([("a", "ok", "")], oid="m6")
        self.w.update([self.pr(5), self.pr(6, repo="damir/drugi")], 0)
        self.w.update([], 1)
        self.assertEqual(sorted(r["key"] for r in self.w.rows()), ["main:damir/drugi", "main:damir/otok"])

    def test_closed_without_merging_and_still_open_are_not_followed(self):
        for state in ("CLOSED", "OPEN"):
            self.setUp()
            self.answer[self.url(5)] = self.merged([("a", "fail", "")], state=state)
            self.w.update([self.pr(5)], 0)
            self.assertEqual(self.run_to(0, 200), [], state)
            self.assertEqual(self.w.rows(), [])
            self.assertFalse(self.w.holding())
            self.assertEqual(self.asked, [self.url(5)], "pita se samo jednom")

    def test_one_missing_from_a_single_answer_is_not_a_merge(self):
        self.answer[self.url(5)] = self.merged([("a", "fail", "")])
        self.w.update([self.pr(5)], 0)
        self.w.update([], 1)
        self.w.update([self.pr(5)], 2)  # back in the list
        self.assertEqual(self.w.rows(), [])
        self.assertEqual(self.run_to(3, 200, prs=[self.pr(5)]), [])

    def test_a_pull_request_that_was_never_asked_about_is_not_asked_again_and_again(self):
        self.answer[self.url(5)] = self.merged([], state="CLOSED")
        self.w.update([self.pr(5)], 0)
        self.run_to(0, 500)
        self.assertEqual(len(self.asked), 1)

    def test_nothing_is_asked_while_nothing_is_followed(self):
        self.assertEqual(self.run_to(0, 1000, prs=[self.pr(5)]), [])
        self.assertEqual(self.asked, [])
        self.assertEqual(self.w.rows(), [])

    def test_questions_come_every_thirty_seconds(self):
        self.answer[self.url(5)] = self.merged([("a", "wait", "")])
        self.w.update([self.pr(5)], 0)
        self.run_to(0, 299, step=1)
        self.assertEqual(len(self.asked), 10)  # at 0, 30, ... 270

    def test_once_per_commit_also_after_a_restart(self):
        self.answer[self.url(5)] = self.merged([("a", "ok", "")], oid="m1")
        self.w.update([self.pr(5)], 0)
        self.w.update([], 1)
        state = json.loads(json.dumps(self.w.state()))  # as the cache file keeps it
        w2 = self.make(state)
        self.assertTrue(w2.holding(), "praćenje se nastavlja")
        (e,) = w2.update([], 40) + w2.update([], 80)
        self.assertEqual(e["job"]["kind"], "mainok")
        state = json.loads(json.dumps(w2.state()))
        w3 = self.make(state)
        self.assertFalse(w3.holding())
        # the same merge commit shows up again (the pull request listed once more, then gone): already told
        w3.update([self.pr(5)], 100)
        w3.update([], 101)
        self.assertEqual(w3.update([], 140) + w3.update([], 200), [])
        self.assertEqual(w3.rows(), [])

    def test_a_later_merge_commit_is_told_again(self):
        self.answer[self.url(5)] = self.merged([("a", "ok", "")], oid="m1")
        self.answer[self.url(6)] = self.merged([("a", "fail", "")], oid="m2", at=500)
        self.w.update([self.pr(5)], 0)
        ev = self.run_to(0, 60)
        self.w.update([self.pr(6)], 100)
        ev += self.run_to(100, 160)
        self.assertEqual([e["job"]["kind"] for e in ev], ["mainok", "mainfail"])

    def test_the_saved_state_is_plain_data_without_secrets(self):
        self.answer[self.url(5)] = self.merged([("a", "wait", "")])
        self.w.update([self.pr(5)], 0)
        self.w.update([], 1)
        s = json.loads(json.dumps(self.w.state()))
        self.assertIn(self.url(5), json.dumps(s))

    def test_the_question_to_github_is_one_graphql_call_of_the_pull_request(self):
        out = {"data": {"repository": {"pullRequest": {"state": "MERGED", "mergedAt": "2026-12-19T10:00:00Z", "mergeCommit": {"oid": "abc", "statusCheckRollup": {"contexts": {"totalCount": 1, "nodes": [
            {"__typename": "CheckRun", "name": "build", "status": "COMPLETED", "conclusion": "SUCCESS", "detailsUrl": "https://x"}]}}}}}}}
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), mock.patch.object(n.subprocess, "run") as run:
            run.return_value = mock.Mock(returncode=0, stdout=json.dumps(out))
            r = n.fetch_merge(self.url(610, "karlocicko/horvind-admin"))
        cmd = run.call_args[0][0]
        self.assertEqual(cmd[:4], ["timeout", "10", "gh", "api"])
        self.assertIn("o=karlocicko", cmd)
        self.assertIn("r=horvind-admin", cmd)
        self.assertIn("p=610", cmd)
        self.assertEqual((r["state"], r["oid"], r["checks"]), ("MERGED", "abc", [{"name": "build", "state": "ok", "url": "https://x"}]))

    def test_the_question_failing_gives_none(self):
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), mock.patch.object(n.subprocess, "run") as run:
            run.return_value = mock.Mock(returncode=1, stdout="")
            self.assertIsNone(n.fetch_merge(self.url(5)))
            run.return_value = mock.Mock(returncode=0, stdout='{"errors":[{}]}')
            self.assertIsNone(n.fetch_merge(self.url(5)))
            run.return_value = mock.Mock(returncode=0, stdout='{"data":{"repository":null}}')
            self.assertIsNone(n.fetch_merge(self.url(5)))

    def test_the_island_gets_the_list_of_followed_merges_in_every_picture(self):
        with tempfile.TemporaryDirectory() as d:
            gh = os.path.join(d, "gh")
            with open(gh, "w") as f:
                f.write('#!/bin/sh\necho \'{"data":{"search":{"nodes":[]}}}\'\n')
            os.chmod(gh, 0o755)
            p = subprocess.Popen([sys.executable, "-B", n.__file__], stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                 env=dict(os.environ, HOME=d, PATH=d + ":" + os.environ["PATH"]))
            try:
                self.assertEqual(json.loads(p.stdout.readline())["main"], [])
                with open(os.path.join(d, ".cache/otok/news.json")) as f:
                    self.assertEqual(json.load(f)["main"], {"told": [], "items": []})
            finally:
                p.stdin.close()
                p.stdout.close()
                p.wait(5)


class Poke(unittest.TestCase):
    """The overview opened: GitHub is asked now, not up to two minutes later."""

    def test_asked_at_once_but_not_again_right_after(self):
        self.assertEqual(n.sooner(1120, 1000, 1060), 1060)
        self.assertEqual(n.sooner(1120, 1000, 1001), 1000 + n.FRESH)
        self.assertEqual(n.sooner(1005, 1000, 1001), 1005)  # what is due sooner stays

    def test_poke_asks_github_again(self):
        with tempfile.TemporaryDirectory() as d:
            gh, log = os.path.join(d, "gh"), os.path.join(d, "calls")
            with open(gh, "w") as f:
                f.write('#!/bin/sh\necho x >> "%s"\necho \'{"data":{"search":{"nodes":[]}}}\'\n' % log)
            os.chmod(gh, 0o755)
            calls = lambda: os.path.getsize(log) // 2 if os.path.exists(log) else 0

            def until(count):
                end = time.monotonic() + 8
                while calls() < count and time.monotonic() < end:
                    time.sleep(0.05)
                return calls()
            code = "import runpy,sys; m=runpy.run_path(sys.argv[1]); m['main'].__globals__['FRESH']=0; m['main']()"
            p = subprocess.Popen([sys.executable, "-B", "-c", code, n.__file__], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                                 env=dict(os.environ, HOME=d, PATH=d + ":" + os.environ["PATH"]))
            try:
                self.assertEqual(until(1), 1)
                time.sleep(2.5)  # the answer is taken
                self.assertEqual(calls(), 1)
                p.stdin.write(b"poke\n")
                p.stdin.flush()
                self.assertEqual(until(2), 2)
            finally:
                p.stdin.close()
                p.wait(5)


class PokeNew(unittest.TestCase):
    """A Claude opened a pull request (watch.py says so): GitHub is asked at once, also while a question is on its way."""

    def start(self, d, sleep):
        gh, log = os.path.join(d, "gh"), os.path.join(d, "calls")
        with open(gh, "w") as f:
            f.write('#!/bin/sh\necho x >> "%s"\nsleep %s\necho \'{"data":{"search":{"nodes":[]}}}\'\n' % (log, sleep))
        os.chmod(gh, 0o755)
        p = subprocess.Popen([sys.executable, "-B", n.__file__], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                             env=dict(os.environ, HOME=d, PATH=d + ":" + os.environ["PATH"]))
        calls = lambda: os.path.getsize(log) // 2 if os.path.exists(log) else 0

        def until(count, wait=8):
            end = time.monotonic() + wait
            while calls() < count and time.monotonic() < end:
                time.sleep(0.05)
            return calls()
        return p, calls, until

    def test_it_asks_at_once_not_after_the_fifteen_seconds(self):
        with tempfile.TemporaryDirectory() as d:
            p, calls, until = self.start(d, 0)
            try:
                self.assertEqual(until(1), 1)
                time.sleep(2.5)
                p.stdin.write(b"poke new\n")
                p.stdin.flush()
                self.assertEqual(until(2, 6), 2, "FRESH (15 s) ne odgađa pitanje")
            finally:
                p.stdin.close()
                p.wait(5)

    def test_a_question_on_its_way_is_asked_again_when_it_comes_back(self):
        with tempfile.TemporaryDirectory() as d:
            p, calls, until = self.start(d, 3)
            try:
                self.assertEqual(until(1), 1)
                time.sleep(0.5)
                p.stdin.write(b"poke new\n")  # the answer on its way was asked before the pull request was made
                p.stdin.flush()
                self.assertEqual(until(2, 9), 2, "pita se ponovno čim stigne odgovor, ne za 2 minute")
            finally:
                p.stdin.close()
                p.wait(5)

    def test_when_github_does_not_show_the_new_pull_request_yet_it_is_asked_again_soon(self):
        with tempfile.TemporaryDirectory() as d:
            p, calls, until = self.start(d, 0)
            try:
                self.assertEqual(until(1), 1)
                time.sleep(1)
                p.stdin.write(b"poke new\n")
                p.stdin.flush()
                self.assertEqual(until(2, 6), 2)
                self.assertEqual(until(3, 14), 3, "prvi odgovor nema novog PR-a: pita se opet za oko 10 s, ne za 120")
            finally:
                p.stdin.close()
                p.wait(5)

    def test_the_chase_is_two_questions_whatever_the_first_found(self):
        # the loop of main(): found only says there was news, the chase is for the pull request that GitHub may not show yet
        left, asked = n.CHASE, 0
        for found in (True, False, True, True):  # whatever the answers said
            wait, left = n.chase_step(left)
            asked += wait is not None
        self.assertEqual(asked, 2)

    def test_the_chase_ends(self):
        left = n.CHASE
        steps = []
        while left:
            wait, left = n.chase_step(left)
            steps.append(wait)
        self.assertEqual(steps, [10, 30], "kroz oko 10 s pa kroz 30 s, zatim uobičajeno")
        self.assertEqual(n.chase_step(()), (None, ()), "bez beskonačnog ponavljanja")


class Blind(unittest.TestCase):
    """Otok 1.67.0: what news.py cannot see (GitHub, old limits, a failed renewal) goes out as `health`."""

    def claude(self, *accounts):
        return {"claude": {"accounts": [dict(a, limits=[{"label": "Weekly (7-day)", "percent": 0.5, "resetsAt": iso(NOW + 86400)}]) for a in accounts]}}

    def test_the_active_account_not_refreshed_for_half_an_hour_is_blind(self):
        files = self.claude({"active": True, "fetchedAt": (NOW - 31 * 60) * 1000})
        self.assertEqual(n.limits_blind(files, NOW), {"since": (NOW - 31 * 60) * 1000, "after": 30 * 60, "why": ""})

    def test_the_reason_is_the_status_text_of_the_active_account(self):
        old = (NOW - 31 * 60) * 1000
        files = self.claude({"active": False, "fetchedAt": old, "usageStatusText": "Sign-in expired"},
                            {"active": True, "fetchedAt": old, "usageStatusText": "Limits paused"})
        self.assertEqual(n.limits_blind(files, NOW)["why"], "Limits paused")
        files = self.claude({"active": True, "fetchedAt": old, "usageStatusText": "Sign-in expired"})
        self.assertEqual(n.limits_blind(files, NOW)["why"], "Sign-in expired")

    def test_a_fresh_account_with_a_status_text_is_not_blind(self):
        files = self.claude({"active": True, "fetchedAt": (NOW - 60) * 1000, "usageStatusText": "Limits paused"})
        self.assertIsNone(n.limits_blind(files, NOW))

    def test_one_account_file_without_a_list_takes_the_top_status_text(self):
        files = {"claude": {"limitsFetchedAt": (NOW - 3600) * 1000, "usageStatusText": "Sign-in expired"}}
        self.assertEqual(n.limits_blind(files, NOW)["why"], "Sign-in expired")

    def test_a_fresh_one_is_not(self):
        self.assertIsNone(n.limits_blind(self.claude({"active": True, "fetchedAt": (NOW - 29 * 60) * 1000}), NOW))

    def test_half_an_hour_exactly_is_blind(self):
        self.assertIsNotNone(n.limits_blind(self.claude({"active": True, "fetchedAt": (NOW - 30 * 60) * 1000}), NOW))

    def test_only_the_active_account_counts(self):
        old = (NOW - 5 * 3600) * 1000
        files = self.claude({"active": True, "fetchedAt": (NOW - 60) * 1000}, {"active": False, "fetchedAt": old})
        self.assertIsNone(n.limits_blind(files, NOW))
        files = self.claude({"active": False, "fetchedAt": (NOW - 60) * 1000}, {"active": True, "fetchedAt": old})
        self.assertEqual(n.limits_blind(files, NOW)["since"], old)

    def test_no_reading_to_judge_is_not_blind(self):
        for files in ({}, {"claude": {}}, {"agy": {"limitsFetchedAt": 1}}, self.claude({"active": True}), {"claude": "x"}):
            self.assertIsNone(n.limits_blind(files, NOW), files)

    def test_one_account_file_without_a_list_uses_the_time_of_the_file(self):
        files = {"claude": {"limits": [{"label": "Weekly (7-day)", "percent": 0.5}], "limitsFetchedAt": (NOW - 3600) * 1000}}
        self.assertEqual(n.limits_blind(files, NOW)["since"], (NOW - 3600) * 1000)
        self.assertEqual(n.limits_blind(files, NOW)["why"], "")

    def setUp(self):
        patch = mock.patch.object(n, "RENEW_SINCE", [0], create=True)
        patch.start()
        self.addCleanup(patch.stop)

    def systemctl(self, out, code=0, journal=""):
        # systemctl says `out`; journalctl says `journal` (the log of the renewal)
        run = lambda cmd, **kw: mock.Mock(stdout=journal if cmd[0] == "journalctl" else out, returncode=0 if cmd[0] == "journalctl" else code)
        return mock.patch.object(n.subprocess, "run", side_effect=run)

    def test_a_renewal_that_failed_is_blind_since_it_ended(self):
        with self.systemctl("Result=exit-code\nExecMainExitTimestamp=@1797533000\n") as run:
            self.assertEqual(n.renew_blind(NOW), {"since": 1797533000000, "after": 120})
        self.assertIn("claude-osvjezi-racune.service", run.call_args[0][0])

    def test_a_renewal_that_worked_is_not(self):
        with self.systemctl("Result=success\nExecMainExitTimestamp=@1797533000\n"):
            self.assertIsNone(n.renew_blind(NOW))

    def test_a_renewal_that_failed_for_the_spent_limit_is_not_blind(self):
        old = "Starting Osvježi...\nclaude-drugi: obnova nije uspjela (izlaz 1): result=x api_error_status=500\nclaude-osvjezi-racune.service: Failed with result 'exit-code'.\n"
        now = "Starting Osvježi...\nclaude-drugi: obnova nije uspjela (izlaz 1): result=You've hit your weekly limit api_error_status=429\nclaude-osvjezi-racune.service: Failed with result 'exit-code'.\n"
        with self.systemctl("Result=exit-code\nExecMainExitTimestamp=@1797533000\n", journal=old + now):
            self.assertIsNone(n.renew_blind(NOW))
        with self.systemctl("Result=exit-code\nExecMainExitTimestamp=@1797533000\n", journal=now + old):
            self.assertEqual(n.renew_blind(NOW)["since"], 1797533000000)  # the last run counts, and it was another error
        ok = "Starting Osvježi...\n"
        hit = "a: obnova nije uspjela (izlaz 1): result=You've hit your weekly limit api_error_status=429\n"
        for other in ("b: obnova nije uspjela (izlaz 1): api_error_status=500\n", "b: prijava je istekla, treba `claude auth login`\n",
                      "b: nema prijave\n", "Traceback (most recent call last):\n  File \"x\", line 1\nKeyError: 'a'\n"):
            for journal in (ok + hit + other, ok + other + hit):
                with self.systemctl("Result=exit-code\nExecMainExitTimestamp=@1797533000\n", journal=journal):
                    self.assertEqual(n.renew_blind(NOW), {"since": 1797533000000, "after": 120}, journal)  # one account hit the limit, another failed otherwise
        fine = ok + hit + "b: token vrijedi još 4.0 h, preskačem\nc: token obnovljen, vrijedi 2.0 h\nclaude-osvjezi-racune.service: Failed with result 'exit-code'.\n"
        with self.systemctl("Result=exit-code\nExecMainExitTimestamp=@1797533000\n", journal=fine):
            self.assertIsNone(n.renew_blind(NOW))  # the good accounts do not make it a fault

    def test_a_failure_without_a_time_counts_from_the_first_time_it_was_seen(self):
        with self.systemctl("Result=timeout\nExecMainExitTimestamp=\n"):
            first = n.renew_blind(NOW)
            self.assertEqual(first["since"], int(NOW * 1000))
            # asked again every 30 s: still the same start, or it would never be 120 s old
            self.assertEqual(n.renew_blind(NOW + 150)["since"], first["since"])
        with self.systemctl("Result=success\nExecMainExitTimestamp=@1797533000\n"):
            self.assertIsNone(n.renew_blind(NOW + 200))
        with self.systemctl("Result=timeout\nExecMainExitTimestamp=\n"):
            self.assertEqual(n.renew_blind(NOW + 400)["since"], int((NOW + 400) * 1000))  # a new failure begins anew

    def test_systemctl_that_does_not_work_says_nothing(self):
        with self.systemctl("", 1):
            self.assertIsNone(n.renew_blind(NOW))
        with mock.patch.object(n.subprocess, "run", side_effect=FileNotFoundError):
            self.assertIsNone(n.renew_blind(NOW))
        with mock.patch.object(n.subprocess, "run", side_effect=subprocess.TimeoutExpired("systemctl", 5)):
            self.assertIsNone(n.renew_blind(NOW))

    def run_news(self, gh_script, seconds=5):
        """news.py for a few seconds with a gh (and a systemctl that is fine) of its own; its lines."""
        with tempfile.TemporaryDirectory() as d:
            for name, body in (("gh", gh_script), ("systemctl", "echo Result=success\n")):
                with open(os.path.join(d, name), "w") as f:
                    f.write("#!/bin/sh\n" + body)
                os.chmod(os.path.join(d, name), 0o755)
            p = subprocess.Popen([sys.executable, "-I", n.__file__], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True,
                                 env={"HOME": d, "PATH": d + ":/usr/bin:/bin"})
            time.sleep(seconds)
            p.stdin.close()
            out = p.stdout.read()
            p.wait(5)
        return [json.loads(l) for l in out.splitlines() if l.strip()]

    def test_a_locked_screen_asks_systemd_nothing_until_it_wakes(self):
        with tempfile.TemporaryDirectory() as d:
            log = os.path.join(d, "systemctl-calls")
            for name, body in (("gh", "exit 1\n"), ("systemctl", 'echo x >> "%s"\necho Result=success\n' % log)):
                with open(os.path.join(d, name), "w") as f:
                    f.write("#!/bin/sh\n" + body)
                os.chmod(os.path.join(d, name), 0o755)
            calls = lambda: os.path.getsize(log) // 2 if os.path.exists(log) else 0
            # RENEW_EVERY is 30 s; here 0.2 s, so that "no call while it sleeps" is seen in seconds, not minutes (the loop ticks every 2 s)
            code = "import runpy,sys; m=runpy.run_path(sys.argv[1]); m['main'].__globals__['RENEW_EVERY']=0.2; m['main']()"
            p = subprocess.Popen([sys.executable, "-B", "-c", code, n.__file__], stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                                 env=dict(os.environ, HOME=d, PATH=d + ":" + os.environ["PATH"]))
            try:
                time.sleep(5)
                self.assertGreaterEqual(calls(), 2)  # awake, it asks again and again
                p.stdin.write(b"sleep\n")
                p.stdin.flush()
                time.sleep(0.5)
                asked = calls()
                time.sleep(5)
                self.assertEqual(calls(), asked)
                p.stdin.write(b"wake\n")
                p.stdin.flush()
                time.sleep(1)
                self.assertGreater(calls(), asked)  # and at once when the screen is open
            finally:
                p.stdin.close()
                p.wait(5)

    def test_github_that_does_not_answer_is_told_with_the_time_it_began(self):
        before = time.time() * 1000
        lines = self.run_news("exit 1\n")
        self.assertTrue(lines)
        h = lines[-1]["health"]["prs"]
        self.assertEqual(h["after"], 600)
        self.assertTrue(before - 1000 <= h["since"] <= time.time() * 1000)
        self.assertNotIn("limits", lines[-1]["health"])

    def test_github_that_answers_is_not_blind(self):
        lines = self.run_news('echo \'{"data":{"search":{"nodes":[]}}}\'\n')
        self.assertTrue(lines)
        self.assertEqual(lines[-1]["health"], {})


KURL = "https://github.com/karlocicko/horvind-admin/pull/%d"
LATER = NOW + 600


def knode(number, state="OPEN", draft=False, merged_by=None, reviews=(), closed=(), created=NOW - 3600, updated=NOW - 60, merged=None,
          adds=10, dels=4, files=2, mergeable="MERGEABLE", rollup="SUCCESS", counts=((("SUCCESS", 4),)), title="Naslov", ready=()):
    """One pull request as GitHub's answer holds it (the reviews as (id, state, login, time), the close events as (id, login, time), the times the draft became ready)."""
    by = [{"state": s, "count": c} for s, c in counts]
    return {"number": number, "title": title, "url": KURL % number, "state": state, "isDraft": draft, "createdAt": iso(created), "updatedAt": iso(updated),
            "mergedAt": iso(merged) if merged else None, "additions": adds, "deletions": dels, "changedFiles": files, "mergeable": mergeable,
            "author": {"login": "karlocicko"}, "mergedBy": {"login": merged_by} if merged_by else None,
            "latestOpinionatedReviews": {"nodes": [{"id": i, "state": s, "author": {"login": a}, "submittedAt": iso(t)} for i, s, a, t in reviews]},
            "timelineItems": {"nodes": [{"id": i, "actor": {"login": a}, "createdAt": iso(t)} for i, a, t in closed]},
            "ready": {"nodes": [{"createdAt": iso(t)} for t in ready]},
            "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": {"state": rollup, "contexts": {"totalCount": sum(c for _, c in counts),
                                                                                                                 "checkRunCountsByState": by, "statusContextCountsByState": []}}}}]}}


def kanswer(karlo=(), mine=(), avatar="https://avatars.githubusercontent.com/u/1?s=96&v=4"):
    return {"data": {"karlo": {"nodes": list(karlo)}, "mine": {"nodes": list(mine)}, "user": {"avatarUrl": avatar}}}


def kreading(karlo=(), mine=()):
    """What fetch_karlo hands over: the parsed pull requests, and the picture of the author."""
    got = n.parse_karlo(kanswer(karlo, mine))
    got["avatar"] = "/home/x/.cache/otok/avatar-karlocicko.png"
    return got


class LinearQuery(unittest.TestCase):
    """Otok 1.80.0: the question to GitHub also gives the branch of each pull request, and the merged ones, only to mark a task of Linear."""
    def test_the_question_has_branches_and_merged_ones(self):
        self.assertIn("headRefName", n.QUERY)
        self.assertIn("merged:search", n.QUERY)
        self.assertIn("is:pr is:merged author:@me", n.QUERY)
        self.assertIn("merged:search", n.COMBINED, "the combined question has them too")

    def test_the_merged_ones_are_only_of_the_two_teams_repos(self):
        # of the last 50 merged, 49 were of omarchy-otok, so a task of horvind-admin had no pull request
        line = [l for l in n.QUERY.splitlines() if l.startswith("merged:search")][0]
        self.assertIn("repo:karlocicko/horvind-admin", line)
        self.assertIn("repo:karlocicko/multiforge", line)
        self.assertIn("merged", n.KARLO_ALIASES, "an error there is that part only")

    def test_the_news_gives_the_heads_and_the_list_is_the_same(self):
        node = {"number": 1, "title": "t", "url": URL, "headRefName": "damir/h-1-x", "createdAt": "2026-12-06T10:00:00Z", "updatedAt": "2026-12-06T10:00:00Z",
                "isDraft": False, "mergeable": "MERGEABLE", "author": {"login": "damir"}, "reviewThreads": {"nodes": []}, "commits": {"nodes": []}}
        d = {"data": {"search": {"nodes": [node]}, "merged": {"nodes": [dict(node, url=URL.replace("/7", "/8"), headRefName="damir/h-2-y")]}, "others": {"nodes": []}}}
        with mock.patch.object(n, "graphql", return_value=d):
            prs, karlo, heads = n.fetch_news_heads()
            self.assertEqual([p["url"] for p in prs], [URL], "a merged one is no row")
            self.assertEqual(heads, {"open": [("damir/h-1-x", URL)], "merged": [("damir/h-2-y", URL.replace("/7", "/8"))]})


class KarloParse(unittest.TestCase):
    def test_both_lists_and_who_made_them(self):
        got = n.parse_karlo(kanswer([knode(5)], [knode(6)]))
        self.assertEqual([(p["number"], p["mine"], p["url"], p["state"]) for p in got["prs"]], [(5, False, KURL % 5, "OPEN"), (6, True, KURL % 6, "OPEN")])
        self.assertEqual(got["avatar_url"], "https://avatars.githubusercontent.com/u/1?s=96&v=4")

    def test_counts_and_unknowns_stay_unknown(self):
        p = n.parse_karlo(kanswer([knode(5, adds=81710, dels=83049, files=1485, mergeable="UNKNOWN", counts=(("SUCCESS", 4), ("IN_PROGRESS", 2)), rollup="PENDING")]))["prs"][0]
        self.assertEqual((p["adds"], p["dels"], p["files"], p["conflict"], p["check"], p["done"], p["total"]), (81710, 83049, 1485, None, "wait", 4, 6))
        q = n.parse_karlo(kanswer([knode(6, mergeable="CONFLICTING", rollup="FAILURE")]))["prs"][0]
        self.assertEqual((q["conflict"], q["check"]), (True, "fail"))
        r = knode(7, mergeable="MERGEABLE")
        r["commits"] = {"nodes": []}
        r = n.parse_karlo(kanswer([r]))["prs"][0]
        self.assertEqual((r["conflict"], r["check"], r["done"], r["total"]), (False, "", 0, 0))

    def test_a_wrong_answer_is_no_answer(self):
        self.assertIsNone(n.parse_karlo({}))
        self.assertIsNone(n.parse_karlo({"data": {"karlo": {"nodes": []}}}), "one list missing: not a reading")
        self.assertIsNone(n.parse_karlo({"data": {"karlo": {"nodes": None}, "mine": {"nodes": []}}}))
        self.assertIsNone(n.parse_karlo(dict(kanswer(), errors=[{"message": "x"}])), "errors: nothing is believed")

    def test_other_things_are_skipped(self):
        other = knode(9)
        other["url"] = "https://github.com/evil/repo/pull/9"
        got = n.parse_karlo(kanswer([{}, None, other, knode(5)]))["prs"]
        self.assertEqual([p["number"] for p in got], [5])

    def test_the_query_asks_what_the_plan_says(self):
        for word in ("latestOpinionatedReviews", "ClosedEvent", "mergedBy", "changedFiles", "additions", "deletions", "author:@me", "author:karlocicko",
                     "repo:karlocicko/horvind-admin", "avatarUrl"):
            self.assertIn(word, (n.KARLO_FIELDS + n.KARLO_FRAGMENT))

    def test_one_question_gives_both_and_a_missing_part_holds_nothing_back(self):
        self.assertIn("karlo:search", n.COMBINED)
        self.assertIn("others:search", n.COMBINED)
        self.assertEqual(n.COMBINED.count("fragment "), 2)
        node = {"number": 3, "title": "x", "url": URL, "updatedAt": iso(NOW), "isDraft": False,
                "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": None}}]}}
        both = kanswer([knode(5)], [knode(6)])
        both["data"]["search"] = {"nodes": [node]}
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=json.dumps(both), returncode=0)) as run:
            prs, karlo = n.fetch_news_heads()[:2]
        run.assert_called_once()
        self.assertEqual(([p["number"] for p in prs], [p["number"] for p in karlo["prs"]]), ([3], [5, 6]))
        only = json.dumps({"data": {"search": {"nodes": [node]}}})  # as the old answers look: no Karlo part
        with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), \
             mock.patch.object(n.subprocess, "run", return_value=mock.Mock(stdout=only, returncode=0)):
            prs, karlo = n.fetch_news_heads()[:2]
        self.assertEqual(([p["number"] for p in prs], karlo), ([3], None))

    def test_an_error_only_in_karlos_part_leaves_the_list_of_damir_alone(self):
        node = {"number": 3, "title": "x", "url": URL, "updatedAt": iso(NOW), "isDraft": False,
                "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": None}}]}}
        ok = {"search": {"nodes": [node]}, "others": {"nodes": []}, "karlo": {"nodes": []}, "mine": {"nodes": []}, "user": None}

        def asked(errors, code=1):  # gh api graphql ends with a code that is not 0 whenever there are errors, and the answer is on stdout
            run = mock.Mock(stdout=json.dumps({"data": ok, "errors": errors}), returncode=code)
            with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), mock.patch.object(n.subprocess, "run", return_value=run):
                return n.fetch_news_heads()[:2]
        prs, karlo = asked([{"type": "NOT_FOUND", "path": ["user"], "message": "Could not resolve to a User"}])
        self.assertEqual(([p["number"] for p in prs], karlo), ([3], None))
        prs, karlo = asked([{"path": ["karlo", "nodes", 0, "commits"]}, {"path": ["mine"]}])
        self.assertEqual(([p["number"] for p in prs], karlo), ([3], None))
        for bad in ([{"path": ["search"]}], [{"path": ["user"]}, {"path": ["others", "nodes"]}], [{"message": "no path"}], [{"path": []}], [{"path": "user"}], ["user"]):
            self.assertEqual(asked(bad), (None, None), repr(bad))
        self.assertEqual(asked([{"path": ["user"]}], code=0)[1], None, "the code does not matter when the errors are only Karlo's")

    def test_nothing_when_github_does_not_answer(self):
        for run in (mock.Mock(stdout="", returncode=1), mock.Mock(stdout="{", returncode=0), mock.Mock(stdout="[]", returncode=0),
                    mock.Mock(stdout=json.dumps({"errors": [{"message": "x"}], "data": {}}), returncode=0)):
            with mock.patch.object(n.shutil, "which", return_value="/usr/bin/gh"), mock.patch.object(n.subprocess, "run", return_value=run):
                self.assertEqual(n.fetch_news_heads()[:2], (None, None))
        with mock.patch.object(n.shutil, "which", return_value=None), mock.patch.object(n.subprocess, "run") as run_mock:
            self.assertEqual(n.fetch_news_heads()[:2], (None, None))
            run_mock.assert_not_called()


class KarloEvents(unittest.TestCase):
    """Otok 1.79.0: only what karlocicko does; the first reading only remembers."""

    def setUp(self):
        self.w = n.KarloWatch(None)
        self.w.update(kreading(), NOW - 7200)  # the first reading: nothing there, so what comes is news

    def kinds(self, karlo=(), mine=(), at=NOW):
        return [(e["job"]["kind"], e["job"]["number"]) for e in self.w.update(kreading(karlo, mine), at)]

    def test_the_first_reading_only_remembers_and_nothing_comes_twice(self):
        w = n.KarloWatch(None)
        full = kreading([knode(5), knode(6, state="MERGED", merged_by="karlocicko", merged=NOW - 60)],
                        [knode(7, reviews=[("R1", "APPROVED", "karlocicko", NOW - 30)])])
        self.assertEqual(w.update(full, NOW), [])
        self.assertEqual(w.update(full, NOW + 30), [])
        self.assertEqual([e["job"]["number"] for e in n.KarloWatch(json.loads(json.dumps(w.state()))).update(full, NOW + 60)], [], "ni nakon restarta")

    def test_a_reading_that_did_not_come_changes_nothing(self):
        w = n.KarloWatch(None)
        self.assertEqual(w.update(None, NOW), [])
        # still the first one: what is there now is only remembered, not told
        self.assertEqual(w.update(kreading([knode(5)]), NOW + 30), [])
        self.assertEqual(w.update(kreading([knode(5)]), NOW + 60), [])

    def test_opened_comes_when_it_is_ready_not_as_a_draft(self):
        self.assertEqual(self.kinds([knode(5, draft=True)]), [])
        self.assertEqual(self.kinds([knode(5, draft=True)]), [])
        self.assertEqual(self.kinds([knode(5)]), [("karloopen", 5)], "tek kad je spreman")
        self.assertEqual(self.kinds([knode(5)]), [])

    def test_the_data_for_the_card(self):
        (e,) = self.w.update(kreading([knode(612, title="Povijest   potrošnje", adds=68, dels=13, files=2, created=NOW - 100)]), NOW)
        j = e["job"]
        self.assertEqual(e["k"], "pr")
        self.assertEqual((j["kind"], j["number"], j["title"], j["text"], j["url"], j["repo"]),
                         ("karloopen", 612, "Karlo: otvoren #612", "Povijest potrošnje", KURL % 612, "horvind-admin"))
        self.assertEqual((j["adds"], j["dels"], j["files"], j["author"], j["app"], j["critical"]), (68, 13, 2, "karlocicko", "news", False))
        self.assertEqual((j["avatar"], j["key"], j["made"]), ("/home/x/.cache/otok/avatar-karlocicko.png", "karlo:karloopen:" + KURL % 612, int((NOW - 100) * 1000)))

    def test_merged_is_his_own_or_damirs_pull_request_merged_by_him(self):
        merged = lambda nr, by: knode(nr, state="MERGED", merged_by=by, merged=NOW - 10)
        self.assertEqual(self.kinds([merged(5, "karlocicko"), merged(6, "damirleko")], [merged(7, "karlocicko"), merged(8, "damirleko")]),
                         [("karlomerged", 5), ("karlomerged", 7)], "Damir spoji Karlov: nema kartice; Damir spoji svoj: nema")
        self.assertEqual(self.kinds([merged(5, "karlocicko")]), [])

    def test_approved_and_changes_on_damirs_pull_request_by_the_review(self):
        rv = lambda i, s, a="karlocicko", t=NOW - 30: [(i, s, a, t)]
        self.assertEqual(self.kinds(mine=[knode(7, reviews=rv("R1", "APPROVED"))]), [("karloapproved", 7)])
        self.assertEqual(self.kinds(mine=[knode(7, reviews=rv("R1", "APPROVED"))]), [], "ista recenzija nikad dvaput")
        self.assertEqual(self.kinds(mine=[knode(7, reviews=rv("R2", "CHANGES_REQUESTED", t=NOW))]), [("karlochanges", 7)])
        self.assertEqual(self.kinds(mine=[knode(7, reviews=rv("R3", "APPROVED", t=NOW + 5))]), [("karloapproved", 7)], "ponovni opet javlja")
        self.assertEqual(self.kinds(mine=[knode(7, reviews=rv("R3", "APPROVED", t=NOW + 5))]), [])

    def test_what_is_not_his_or_not_a_verdict_tells_nothing(self):
        rv = lambda i, s, a: [(i, s, a, NOW - 30)]
        self.assertEqual(self.kinds(mine=[knode(7, reviews=rv("R1", "COMMENTED", "karlocicko") + rv("R2", "APPROVED", "damirleko")
                                                + rv("R3", "CHANGES_REQUESTED", "coderabbitai") + rv("R4", "DISMISSED", "karlocicko"))]), [])
        self.assertEqual(self.kinds([knode(8, state="MERGED", merged_by="damirleko", merged=NOW - 5, reviews=rv("R5", "APPROVED", "karlocicko"))]), [], "na vlastitom PR-u njegova recenzija nije vijest")

    def test_approved_says_what_checks_and_conflict_are_and_leaves_unknown_alone(self):
        rv = [("R1", "APPROVED", "karlocicko", NOW - 30)]
        (e,) = self.w.update(kreading(mine=[knode(7, reviews=rv, counts=(("SUCCESS", 4), ("IN_PROGRESS", 2)), rollup="PENDING", mergeable="UNKNOWN")]), NOW)
        j = e["job"]
        self.assertEqual((j["check"], j["done"], j["total"], j["conflict"], j["title"]), ("wait", 4, 6, None, "Karlo: odobren #7"))
        (e,) = self.w.update(kreading(mine=[knode(8, reviews=[("R2", "APPROVED", "karlocicko", NOW)], rollup="FAILURE", mergeable="CONFLICTING", counts=(("FAILURE", 1), ("SUCCESS", 5)))]), NOW)
        self.assertEqual((e["job"]["check"], e["job"]["conflict"], e["job"]["done"], e["job"]["total"]), ("fail", True, 6, 6))

    def test_closed_is_damirs_pull_request_closed_by_him_without_merging(self):
        closed = lambda by: [("C1", by, NOW - 20)]
        self.assertEqual(self.kinds(mine=[knode(7, state="CLOSED", closed=closed("damirleko"))]), [])
        self.assertEqual(self.kinds([knode(8, state="CLOSED", closed=closed("karlocicko"))]), [], "svoj zatvoren: nije vijest")
        self.assertEqual(self.kinds(mine=[knode(9, state="MERGED", merged_by="damirleko", merged=NOW - 20, closed=closed("karlocicko"))]), [], "spojen nije zatvoren")
        self.assertEqual(self.kinds(mine=[knode(10, state="OPEN", closed=closed("karlocicko"))]), [], "ponovno otvoren")
        self.assertEqual(self.kinds(mine=[knode(11, state="CLOSED", closed=closed("karlocicko"))]), [("karloclosed", 11)])
        self.assertEqual(self.kinds(mine=[knode(11, state="CLOSED", closed=closed("karlocicko"))]), [])
        again = [("C1", "karlocicko", NOW - 20), ("C2", "karlocicko", NOW + 5)]
        self.assertEqual(self.kinds(mine=[knode(11, state="CLOSED", closed=again)]), [("karloclosed", 11)], "zatvoren opet nakon ponovnog otvaranja")

    def test_two_things_on_one_pull_request_between_two_readings_both_come_in_order(self):
        both = knode(7, state="MERGED", merged_by="karlocicko", merged=NOW, reviews=[("R1", "APPROVED", "karlocicko", NOW - 60)])
        self.assertEqual(self.kinds(mine=[both]), [("karloapproved", 7), ("karlomerged", 7)])
        self.assertEqual(self.kinds(mine=[both]), [])

    def test_opened_and_merged_between_readings_is_only_merged(self):
        self.assertEqual(self.kinds([knode(5, state="MERGED", merged_by="karlocicko", merged=NOW)]), [("karlomerged", 5)])

    def test_github_not_answering_gives_no_card_and_the_next_reading_makes_up(self):
        before = json.dumps(self.w.state())
        self.assertEqual(self.w.update(None, NOW), [])
        self.assertEqual(json.dumps(self.w.state()), before)
        self.assertEqual(self.kinds([knode(5)]), [("karloopen", 5)])

    def test_never_twice_not_even_after_the_island_starts_again(self):
        got = kreading([knode(5)], [knode(7, reviews=[("R1", "APPROVED", "karlocicko", NOW - 30)])])
        self.assertEqual(len(self.w.update(got, NOW)), 2)
        w2 = n.KarloWatch(json.loads(json.dumps(self.w.state())))
        self.assertEqual(w2.update(got, NOW + 30), [])
        self.assertEqual(w2.update(kreading(), NOW + 60), [])
        self.assertEqual(w2.update(got, NOW + 90), [], "ni kad se vrati na popis")

    def test_what_happened_before_the_first_reading_is_only_remembered_even_when_it_enters_the_list_later(self):
        old = NOW - 7200 - 60  # the first reading (setUp) was at NOW - 7200
        pr5, rv = knode(5, updated=NOW, created=old), [knode(7, reviews=[("R1", "APPROVED", "karlocicko", old)]), knode(8, state="MERGED", merged_by="karlocicko", merged=old)]
        self.assertEqual(self.kinds([pr5], rv), [])
        self.assertEqual(self.kinds([knode(6, updated=NOW, created=old - 86400 * 30)]), [], "star otvoren PR koji se tek javio na popisu nije vijest")
        self.assertEqual(self.kinds([pr5], rv), [])

    def test_what_happened_after_the_first_reading_is_told_however_old_the_reading_is(self):
        w = n.KarloWatch(None)
        w.update(kreading(), NOW - 5 * 86400)  # the island was on, then off from Friday to Monday
        saturday = NOW - 4 * 86400
        got = w.update(kreading([knode(5, created=saturday, updated=saturday)], [knode(7, reviews=[("R1", "APPROVED", "karlocicko", saturday)])]), NOW)
        self.assertEqual(sorted((e["job"]["kind"], e["job"]["number"]) for e in got), [("karloapproved", 7), ("karloopen", 5)])
        self.assertEqual(w.update(kreading([knode(5, created=saturday)]), NOW + 30), [])

    def test_the_time_of_the_first_reading_is_kept_over_a_restart(self):
        w = n.KarloWatch(None)
        w.update(kreading(), NOW - 5 * 86400)
        w2 = n.KarloWatch(json.loads(json.dumps(w.state())))
        self.assertEqual([e["job"]["number"] for e in w2.update(kreading([knode(5, created=NOW - 4 * 86400)]), NOW)], [5])
        self.assertEqual(n.KarloWatch(json.loads(json.dumps(w.state()))).state()["since"], NOW - 5 * 86400)

    def test_a_state_that_has_told_but_no_since_does_not_tell_the_old_ones(self):
        w = n.KarloWatch({"told": ["open:" + KURL % 1]})
        self.assertEqual(w.update(kreading([knode(5, created=NOW - 3600, updated=NOW - 60)], [knode(7, reviews=[("R1", "APPROVED", "karlocicko", NOW - 30)])]), NOW), [])
        self.assertEqual(w.state()["since"], NOW)
        self.assertEqual(self.kinds_of(w, [knode(6, created=NOW + 10)], NOW + 20), [("karloopen", 6)], "što se dogodi poslije se javlja")

    def kinds_of(self, w, karlo, at):
        return [(e["job"]["kind"], e["job"]["number"]) for e in w.update(kreading(karlo), at)]

    def test_an_old_open_pull_request_that_enters_the_list_by_a_comment_is_not_new(self):
        self.assertEqual(self.kinds([knode(5, created=NOW - 20 * 86400, updated=NOW - 5)]), [])

    def test_a_draft_made_ready_is_told_at_the_time_it_became_ready(self):
        made = NOW - 3 * 86400  # long before the first reading
        self.assertEqual(self.kinds([knode(5, draft=True, created=made, updated=NOW - 100)]), [])
        (e,) = self.w.update(kreading([knode(5, created=made, updated=NOW - 20, ready=[NOW - 20])]), NOW)
        self.assertEqual((e["job"]["kind"], e["job"]["made"]), ("karloopen", int((NOW - 20) * 1000)), "made je kad je postao spreman, ne kad je napravljen")

    def test_a_draft_ready_draft_ready_again_is_told_once(self):
        self.assertEqual(self.kinds([knode(5, ready=[NOW - 100])]), [("karloopen", 5)])
        self.assertEqual(self.kinds([knode(5, draft=True, ready=[NOW - 100])]), [])
        self.assertEqual(self.kinds([knode(5, ready=[NOW - 100, NOW - 10])]), [])

    def test_the_last_ready_event_is_what_the_query_asks_and_the_parser_reads(self):
        self.assertIn("READY_FOR_REVIEW_EVENT", (n.KARLO_FIELDS + n.KARLO_FRAGMENT))
        self.assertIn("CLOSED_EVENT", (n.KARLO_FIELDS + n.KARLO_FRAGMENT))
        self.assertEqual((n.KARLO_FIELDS + n.KARLO_FRAGMENT).count("timelineItems"), 2)
        self.assertEqual(n.parse_karlo(kanswer([knode(5, ready=[NOW - 7])]))["prs"][0]["ready"], int(NOW - 7))
        self.assertEqual(n.parse_karlo(kanswer([knode(5)]))["prs"][0]["ready"], 0)
        no = knode(6)
        del no["ready"]
        self.assertEqual(n.parse_karlo(kanswer([no]))["prs"][0]["ready"], 0)

    def test_a_restart_that_finds_no_state_is_a_first_reading(self):
        for saved in (None, {}, [], "x", {"told": "x"}):
            w = n.KarloWatch(saved)
            self.assertEqual(w.update(kreading([knode(5)]), NOW), [], repr(saved))

    def test_a_long_list_of_what_is_told_stays_short(self):
        w = n.KarloWatch({"told": ["open:u%d" % i for i in range(n.KARLO_KEEP + 50)]})
        self.assertEqual(len(w.state()["told"]), n.KARLO_KEEP)

    def test_the_old_events_of_damir_are_not_changed_by_it(self):
        # news.py asks Karlo's list on its own: the checks, new, conflict and main of Damir's pull requests are the same as before.
        c = n.Checks(None)
        c.update([], NOW)
        p = {"url": URL, "number": 7, "text": "Gumb", "oid": "a", "check": "fail", "updated": NOW, "created": NOW - 7200, "conflict": False}
        _, ev = c.update([p], NOW)
        self.assertEqual([e["job"]["kind"] for e in ev], ["prfail"])
        _, ev = c.update([dict(p, conflict=True)], NOW + 30)
        self.assertEqual([e["job"]["kind"] for e in ev], ["prconf"])


class Avatar(unittest.TestCase):
    def test_only_https_from_the_avatar_host(self):
        ok = "https://avatars.githubusercontent.com/u/1?s=96&v=4"
        self.assertTrue(n.avatar_url_ok(ok))
        for bad in ("http://avatars.githubusercontent.com/u/1", "https://avatars.githubusercontent.com.evil.com/u/1", "https://evil.com/avatars.githubusercontent.com",
                    "https://user@avatars.githubusercontent.com/u/1", "https://avatars.githubusercontent.com:8443/u/1", "file:///etc/passwd", "", None,
                    "https://githubusercontent.com/u/1", "https://avatars.githubusercontent.com/u/1\n", "ftp://avatars.githubusercontent.com/a"):
            self.assertFalse(n.avatar_url_ok(bad), repr(bad))

    def test_a_redirect_elsewhere_is_refused(self):
        h = n.AvatarRedirect()
        req = urllib.request.Request("https://avatars.githubusercontent.com/u/1")
        fp = mock.Mock()
        good = h.redirect_request(req, fp, 302, "Found", {}, "https://avatars.githubusercontent.com/u/2")
        self.assertEqual(good.full_url, "https://avatars.githubusercontent.com/u/2")
        for bad in ("https://evil.com/x.png", "http://avatars.githubusercontent.com/u/2", "file:///etc/passwd"):
            with self.assertRaises(urllib.error.URLError):
                h.redirect_request(req, fp, 302, "Found", {}, bad)

    def fetch(self, d, body, url="https://avatars.githubusercontent.com/u/1?s=96&v=4", **kw):
        class Resp:
            def __init__(s, data): s.data, s.url = data, kw.get("final", url)
            def read(s, k=-1): return s.data[:k] if k >= 0 else s.data
            def __enter__(s): return s
            def __exit__(s, *a): return False
        opener = mock.Mock()
        opener.open.return_value = Resp(body)
        with mock.patch.object(n, "CACHE", d), mock.patch.object(n, "avatar_opener", return_value=opener):
            return n.fetch_avatar(url), opener

    PNG = b"\x89PNG\r\n\x1a\n" + b"0" * 200

    def test_the_picture_is_kept_in_the_cache_and_is_not_fetched_again(self):
        with tempfile.TemporaryDirectory() as d:
            path, opener = self.fetch(d, self.PNG)
            self.assertEqual(path, os.path.join(d, "avatar-karlocicko.png"))
            with open(path, "rb") as f:
                self.assertEqual(f.read(), self.PNG)
            self.assertEqual(os.listdir(d), ["avatar-karlocicko.png"], "nema ostataka pisanja")
            again, opener2 = self.fetch(d, b"x")
            self.assertEqual(again, path)
            opener2.open.assert_not_called()
            old = time.time() - n.AVATAR_TTL - 10
            os.utime(path, (old, old))
            again, opener3 = self.fetch(d, self.PNG[:-1] + b"1")
            opener3.open.assert_called_once()

    def test_bad_things_give_no_picture_and_no_file(self):
        with tempfile.TemporaryDirectory() as d:
            self.assertEqual(self.fetch(d, self.PNG, url="https://evil.com/a.png")[0], "")
            self.assertEqual(self.fetch(d, self.PNG, final="https://evil.com/a.png")[0], "", "i nakon preusmjeravanja")
            self.assertEqual(self.fetch(d, b"<html>not a picture</html>" + b"0" * 100)[0], "")
            self.assertEqual(self.fetch(d, self.PNG + b"0" * n.AVATAR_MAX)[0], "", "preko granice veličine")
            self.assertEqual(self.fetch(d, b"")[0], "")
            self.assertEqual(os.listdir(d), [])

    def test_a_failure_keeps_the_old_picture(self):
        with tempfile.TemporaryDirectory() as d:
            path = os.path.join(d, "avatar-karlocicko.png")
            with open(path, "wb") as f:
                f.write(self.PNG)
            old = time.time() - n.AVATAR_TTL - 10
            os.utime(path, (old, old))
            opener = mock.Mock()
            opener.open.side_effect = urllib.error.URLError("down")
            with mock.patch.object(n, "CACHE", d), mock.patch.object(n, "avatar_opener", return_value=opener):
                self.assertEqual(n.fetch_avatar("https://avatars.githubusercontent.com/u/1"), path)
            self.assertTrue(os.path.exists(path))

    def test_without_a_picture_the_event_still_comes(self):
        w = n.KarloWatch(None)
        w.update(kreading(), NOW - 7200)
        got = kreading([knode(5)])
        got["avatar"] = ""
        (e,) = w.update(got, NOW)
        self.assertEqual(e["job"]["avatar"], "")


class TrailTests(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.TemporaryDirectory()
        self.path = os.path.join(self.d.name, "otok", "trail.json")
        self.t = n.Trail(self.path)
        self.cache = mock.patch.object(n, "CACHE", self.d.name)
        self.cache.start()

    def tearDown(self):
        self.cache.stop()
        self.d.cleanup()

    def job(self, number=612, kind="karloopen", **kw):
        j = {"key": "karlo:%s:x" % kind, "app": "news", "kind": kind, "url": KURL % number, "title": "Karlo: otvoren #%d" % number, "text": "Naslov",
             "number": number, "repo": "horvind-admin", "adds": 68, "dels": 13, "files": 2, "author": "karlocicko", "avatar": "", "made": 1000 * NOW, "critical": False}
        if "repo" in kw and "url" not in kw:
            j["url"] = "https://github.com/damir/%s/pull/%d" % (kw["repo"], number)  # a repository named: the address is in it
        j.update(kw)
        return j

    def test_add_and_read_with_what_the_card_needs(self):
        self.assertEqual(self.t.read(), [])
        self.assertTrue(self.t.add(self.job(612, avatar=os.path.join(self.d.name, "avatar-karlocicko.png"))))
        (r,) = self.t.read()
        self.assertEqual((r["id"], r["kind"], r["number"], r["repo"], r["url"], r["text"], r["adds"], r["dels"], r["files"], r["author"]),
                         ("karlocicko/horvind-admin#612", "karloopen", 612, "horvind-admin", KURL % 612, "Naslov", 68, 13, 2, "karlocicko"))
        self.assertEqual((r["made"], r["avatar"]), (int(1000 * NOW), os.path.join(self.d.name, "avatar-karlocicko.png")))
        self.assertGreater(r["at"], 0)

    def test_one_row_per_pull_request_with_the_last_state_newest_first(self):
        self.t.add(self.job(612, "karloopen"))
        self.t.add(self.job(5, "karlomerged"))
        self.t.add(self.job(612, "karloapproved", check="ok", done=4, total=6, conflict=False))
        rows = self.t.read()
        self.assertEqual([(r["number"], r["kind"]) for r in rows], [(612, "karloapproved"), (5, "karlomerged")])
        self.assertEqual((rows[0]["check"], rows[0]["done"], rows[0]["total"], rows[0]["conflict"]), ("ok", 4, 6, False))

    def test_the_last_twenty_and_not_cleared_by_time(self):
        for i in range(1, 26):
            self.t.add(self.job(i))
        rows = self.t.read()
        self.assertEqual([r["number"] for r in rows], list(range(25, 5, -1)))
        with mock.patch.object(n.time, "time", return_value=time.time() + 90 * 86400):
            self.assertEqual(len(self.t.read()), 20)
            self.t.add(self.job(99))
            self.assertEqual(len(n.Trail(self.path).read()), 20)

    def test_seen_one_and_all_and_they_survive_a_restart(self):
        self.t.add(self.job(1))
        self.t.add(self.job(2, "karlomerged"))
        self.t.add(self.job(3, "prconf", url=URL, repo="horvind-admin", title="PR #3 ima sukob"))
        again = n.Trail(self.path)
        self.assertEqual([r["number"] for r in again.read()], [3, 2, 1])
        again.seen("karlocicko/horvind-admin#2")
        self.assertEqual([r["number"] for r in n.Trail(self.path).read()], [3, 1])
        again.seen("nema-toga#9")
        again.seen_all()
        self.assertEqual(n.Trail(self.path).read(), [])
        self.assertEqual(n.Trail(self.path).read(), [])

    def test_seen_with_the_event_takes_only_that_event_and_not_a_newer_row_of_the_same_pull_request(self):
        self.t.add(self.job(7, "karloapproved", made=1000 * NOW))
        self.t.add(self.job(8, "karlomerged", made=1000 * NOW))
        self.t.add(self.job(7, "karlomerged", made=2000 * NOW))  # newer, added while the older one was on a card
        self.t.seen("karlocicko/horvind-admin#7", "karloapproved", int(1000 * NOW))
        self.assertEqual([(r["number"], r["kind"]) for r in self.t.read()], [(7, "karlomerged"), (8, "karlomerged")], "the older event is no row any more")
        self.t.seen("karlocicko/horvind-admin#7", "karlomerged", int(1000 * NOW))
        self.assertEqual(len(self.t.read()), 2, "same kind, another time: another event")
        self.t.seen("karlocicko/horvind-admin#7", "karlomerged", int(2000 * NOW))
        self.assertEqual([r["number"] for r in self.t.read()], [8])
        self.t.seen("karlocicko/horvind-admin#8")
        self.assertEqual(self.t.read(), [], "without the event: the row of the pull request, as before")

    def test_prconf_mainok_mainfail_go_in_too_and_other_things_do_not(self):
        main = dict(url="https://github.com/damir/otok/pull/4", repo="otok")
        self.assertTrue(self.t.add(self.job(7, "prconf", url=URL, repo="horvind-admin")))
        self.assertTrue(self.t.add(self.job(4, "mainok", **main)))
        self.assertTrue(self.t.add(self.job(5, "mainfail", url="https://github.com/damir/otok/actions/runs/1", repo="otok")))
        for kind in ("prfail", "prnew", "prdone", "limit", "done", "", None, 5):
            self.assertFalse(self.t.add(self.job(8, kind)), repr(kind))
        self.assertEqual([r["kind"] for r in self.t.read()], ["mainfail", "mainok", "prconf"])

    def test_a_job_from_outside_is_cleaned(self):
        self.assertFalse(self.t.add("x"))
        self.assertFalse(self.t.add({"kind": "karloopen"}), "bez broja i repozitorija nema retka")
        self.t.add(self.job(1, text="a\nb" + "x" * 500, avatar="/etc/passwd", adds="many", files=-3, author="a" * 90))
        (r,) = self.t.read()
        self.assertLessEqual(len(r["text"]), 90)
        self.assertNotIn("\n", r["text"])
        self.assertEqual((r["avatar"], r["adds"], r["files"]), ("", 0, 0))
        self.assertLessEqual(len(r["author"]), 40)

    def test_a_broken_file_is_an_empty_trail(self):
        os.makedirs(os.path.dirname(self.path))
        for junk in ("", "{", "[]", '{"rows": 5}', '{"rows": [1, "x", {"id": 3}]}'):
            with open(self.path, "w") as f:
                f.write(junk)
            self.assertEqual(self.t.read(), [], junk)
        self.assertTrue(self.t.add(self.job(1)))
        self.assertEqual(len(n.Trail(self.path).read()), 1)

    def test_a_resolved_conflict_and_a_main_green_after_red_go_by_themselves(self):
        self.t.add(self.job(7, "prconf", url=URL, repo="horvind-admin"))
        self.t.add(self.job(8, "prconf", url=URL[:-1] + "8", repo="horvind-admin"))
        self.t.add(self.job(5, "mainfail", url="https://github.com/damir/otok/actions/runs/1", repo="otok"))
        self.t.add(self.job(6, "mainfail", url="https://github.com/damir/horvind-admin/actions/runs/1", repo="horvind-admin"))
        self.t.resolve([], [{"url": URL, "conflict": False}, {"url": URL[:-1] + "8", "conflict": None}])
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["damir/horvind-admin#6", "damir/horvind-admin#8", "damir/otok#5"], "nepoznat sukob ne miče")
        self.t.resolve([{"k": "pr", "job": {"kind": "mainok", "repo": "otok", "number": 9, "url": "https://github.com/damir/otok/pull/9"}}], [])
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["damir/horvind-admin#6", "damir/horvind-admin#8"])
        self.t.resolve([{"k": "pr", "job": {"kind": "mainfail", "repo": "horvind-admin", "number": 9}}], [{"url": URL, "conflict": False}])
        self.assertEqual(len(self.t.read()), 2, "crveni main ne miče crveni")
        self.t.add(self.job(6, "prconf", url=URL[:-1] + "6", repo="horvind-admin"))
        self.t.resolve([], [{"url": URL[:-1] + "6", "conflict": False}])
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["damir/horvind-admin#8"])

    def test_a_row_that_is_merged_with_conflict_is_replaced_by_main_not_dropped_early(self):
        self.t.add(self.job(7, "prconf", url=URL, repo="horvind-admin"))
        self.t.add(self.job(7, "mainok", url=URL, repo="horvind-admin", made=int(time.time() * 1000) + 5000))  # the merge is after the conflict
        self.assertEqual([(r["id"], r["kind"]) for r in self.t.read()], [("damir/horvind-admin#7", "mainok")])
        self.t.resolve([], [{"url": URL, "conflict": False}])
        self.assertEqual(len(self.t.read()), 1, "riješen sukob miče samo redak sukoba")

    def test_a_conflict_row_goes_when_the_pull_request_is_known_to_be_merged_or_closed(self):
        self.t.add(self.job(7, "prconf", url=URL, repo="horvind-admin"))
        self.t.add(self.job(8, "prconf", url=URL[:-1] + "8", repo="horvind-admin"))
        self.t.add(self.job(9, "prconf", url=URL[:-1] + "9", repo="horvind-admin"))
        self.t.resolve([], [{"url": URL[:-1] + "9", "conflict": None}])  # not on the list, nothing known: no proof
        self.assertEqual(len(self.t.read()), 3)
        self.t.resolve([], [], {URL, URL[:-1] + "8"})
        self.assertEqual([r["id"] for r in self.t.read()], ["damir/horvind-admin#9"])

    def test_gone_knows_merged_and_closed_but_not_open_or_unanswered(self):
        class Fut:
            def __init__(self, v): self.v = v
            def done(self): return True
            def result(self): return self.v
        answers = {"u1": "MERGED", "u2": "CLOSED", "u3": "OPEN", "u4": None}
        g = n.Gone(lambda u: Fut(answers[u]))
        rows = [{"key": "pr:" + u, "url": u, "kind": "prdone"} for u in answers]
        g.update(rows, 0)
        g.update([], 1)
        self.assertEqual(set(g.ended), {"u1", "u2"})
        g.update([rows[0]], 2)  # back on the list: open again
        self.assertEqual(set(g.ended), {"u2"})

    def test_a_conflict_row_whose_pull_request_is_not_on_the_list_is_asked_about_once_until_it_is_answered(self):
        class Fut:
            def __init__(self, v): self.v = v
            def done(self): return self.v != "wait"
            def result(self): return self.v
        asked, answer = [], {}
        s = n.Settle(lambda u: (asked.append(u), Fut(answer.get(u)))[1])
        row = lambda i, kind="prconf": {"id": "damir/otok#%d" % i, "kind": kind, "url": "https://github.com/damir/otok/pull/%d" % i}
        u = lambda i: "https://github.com/damir/otok/pull/%d" % i
        rows = [row(1), row(2), row(3), row(4), row(5, "karlomerged")]
        answer.update({u(1): "MERGED", u(2): "wait", u(3): None, u(4): "OPEN"})
        self.assertEqual(s.update(rows, None, 0), {}, "no reading: nothing is asked")
        self.assertEqual(asked, [])
        self.assertEqual(s.update(rows, {u(4)}, 1), {}, "a reading: asked those that are not on it, and only conflicts")
        self.assertEqual(sorted(asked), [u(1), u(2), u(3)])
        self.assertEqual(s.update(rows, set(), 2), {u(1): "MERGED"}, "answered: the verdict, MERGED or CLOSED")
        self.assertEqual(sorted(asked), [u(1), u(2), u(3), u(4)], "the one on the list before is asked now that it is not")
        self.assertEqual(s.update(rows, set(), 3), {u(1): "MERGED"}, "kept while the row is there")
        n_asked = len(asked)
        s.update(rows, set(), 4)
        self.assertEqual(len(asked), n_asked, "not again: waiting for the answer, no answer yet, open")
        answer[u(3)] = "CLOSED"
        s.update(rows, set(), 2 + n.SETTLE_RETRY - 1)
        self.assertEqual(len(asked), n_asked, "no answer: not before a while has passed")
        s.update(rows, set(), 2 + n.SETTLE_RETRY + 1)
        self.assertEqual(asked[n_asked:], [u(3)], "then again, and only that one")
        self.assertEqual(s.update(rows, set(), 2 + n.SETTLE_RETRY + 2).get(u(3)), "CLOSED")
        self.assertEqual(s.update([row(2)], set(), 9999), {}, "what has no row is forgotten")
        self.assertEqual(s.update(rows, set(), 10000, skip={u(1)}).get(u(1)), None, "what the others know is not asked")

    def test_an_open_answer_is_asked_again_after_a_long_while_not_forever(self):
        class Fut:
            def __init__(self, v): self.v = v
            def done(self): return True
            def result(self): return self.v
        answer, asked = {}, []
        s = n.Settle(lambda u: (asked.append(u), Fut(answer[u]))[1])
        u = "https://github.com/damir/otok/pull/4"
        rows = [{"id": "damir/otok#4", "kind": "prconf", "url": u}]
        answer[u] = "OPEN"
        s.update(rows, set(), 0)
        s.update(rows, set(), 1)
        s.update(rows, set(), n.SETTLE_RETRY + 1)
        self.assertEqual(asked, [u], "five minutes later: still not again")
        answer[u] = "MERGED"
        s.update(rows, set(), n.SETTLE_OPEN - 1)
        self.assertEqual(asked, [u])
        s.update(rows, set(), n.SETTLE_OPEN + 2)
        self.assertEqual(asked, [u, u], "after the hour it is asked again")
        self.assertEqual(s.update(rows, set(), n.SETTLE_OPEN + 3), {u: "MERGED"}, "and merged since: the verdict")

    def test_what_is_on_the_list_just_read_is_not_ended_by_an_old_word_of_karlo(self):
        ended = {"https://github.com/damir/otok/pull/1", "https://github.com/damir/otok/pull/2"}
        self.assertEqual(n.not_listed(ended, [{"url": "https://github.com/damir/otok/pull/2"}, {"url": "x"}]), {"https://github.com/damir/otok/pull/1"})
        self.assertEqual(n.not_listed(ended, None), ended, "no reading: as it was")

    def test_a_conflict_row_of_a_pull_request_merged_while_the_bar_was_off_goes_through_the_whole_loop(self):
        with tempfile.TemporaryDirectory() as d:
            t = n.Trail(os.path.join(d, ".cache", "otok", "trail.json"))
            for i in (8, 9):
                t.add({"kind": "prconf", "url": "https://github.com/damir/otok/pull/%d" % i, "title": "PR #%d" % i, "text": "Sukob"})
            gh = 'case "$*" in "pr view"*8*) echo MERGED;; "pr view"*) echo OPEN;; *) echo \'{"data":{"search":{"nodes":[]}}}\';; esac\n'
            with open(os.path.join(d, "gh"), "w") as f:
                f.write("#!/bin/sh\n" + gh)
            os.chmod(os.path.join(d, "gh"), 0o755)
            p = subprocess.Popen([sys.executable, "-B", n.__file__], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                 env=dict(os.environ, HOME=d, PATH=d + ":" + os.environ["PATH"]))
            try:
                end, got = time.monotonic() + 15, None
                while time.monotonic() < end:
                    import select
                    if select.select([p.stdout], [], [], 1)[0]:
                        got = json.loads(p.stdout.readline())
                        if [r["id"] for r in got["trail"]] == ["damir/otok#9"]:
                            break
                self.assertEqual([r["id"] for r in (got or {}).get("trail", [])], ["damir/otok#9"], "merged: gone; the open one stays")
            finally:
                p.stdin.close()
                p.wait(5)
                p.stdout.close()

    def test_an_older_event_does_not_replace_a_newer_row_of_the_same_pull_request(self):
        self.t.add(self.job(7, "karlomerged", made=2000 * NOW))
        self.t.add(self.job(7, "karloapproved", made=1000 * NOW))  # waited in the queue
        self.assertEqual([(r["kind"], r["made"]) for r in self.t.read()], [("karlomerged", int(2000 * NOW))])
        self.t.add(self.job(7, "karlochanges", made=3000 * NOW))
        self.assertEqual([r["kind"] for r in self.t.read()], ["karlochanges"])

    def test_without_a_time_an_event_counts_as_now(self):
        self.t.add(self.job(7, "karlomerged", made=int(time.time() * 1000) - 60000))
        job = self.job(7, "karloapproved")
        job.pop("made")
        self.t.add(job)
        self.assertEqual([r["kind"] for r in self.t.read()], ["karloapproved"])
        self.t.add(self.job(7, "karlochanges", made=0))
        self.assertEqual([r["kind"] for r in self.t.read()], ["karlochanges"])

    def test_a_conflict_counts_from_the_moment_it_is_added_not_from_when_the_pull_request_was_made(self):
        self.t.add(self.job(7, "karloapproved", made=1000 * NOW))
        self.t.add(self.job(7, "prconf", url=KURL % 7, made=1000 * (NOW - 86400)))  # prconf has the time the pull request was made
        self.assertEqual([r["kind"] for r in self.t.read()], ["prconf"])

    def test_a_main_ok_removes_an_older_main_fail_of_the_same_repository_only(self):
        self.t.add(self.job(1, "mainfail", repo="otok", made=1000 * NOW))
        self.t.add(self.job(2, "mainfail", repo="horvind-admin", made=1000 * NOW))
        self.t.add(self.job(3, "mainfail", repo="otok", made=3000 * NOW))
        self.t.add(self.job(4, "mainok", repo="otok", made=2000 * NOW))
        self.assertEqual(sorted((r["id"], r["kind"]) for r in self.t.read()), [("damir/horvind-admin#2", "mainfail"), ("damir/otok#3", "mainfail"), ("damir/otok#4", "mainok")])

    def test_a_main_fail_older_than_a_main_ok_of_the_same_repository_is_not_added(self):
        self.t.add(self.job(4, "mainok", repo="otok", made=2000 * NOW))
        self.t.add(self.job(1, "mainfail", repo="otok", made=1000 * NOW))
        self.assertEqual([r["id"] for r in self.t.read()], ["damir/otok#4"])
        self.t.add(self.job(2, "mainfail", repo="horvind-admin", made=1000 * NOW))
        self.t.add(self.job(5, "mainfail", repo="otok", made=3000 * NOW))
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["damir/horvind-admin#2", "damir/otok#4", "damir/otok#5"])

    def test_the_owner_is_part_of_the_id(self):
        gh = lambda owner, i: "https://github.com/%s/horvind-admin/pull/%d" % (owner, i)
        self.t.add(self.job(12, "prconf", url=gh("damirleko", 12)))
        self.t.add(self.job(12, "karloapproved", url=gh("karlocicko", 12)))
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["damirleko/horvind-admin#12", "karlocicko/horvind-admin#12"], "two rows, not one")
        self.t.add(self.job(5, "mainfail", url="https://github.com/damir/otok/actions/runs/1/job/2", repo="otok"))
        self.assertIn("damir/otok#5", [r["id"] for r in self.t.read()], "the owner of a main row comes from its address")
        self.assertFalse(self.t.add(self.job(8, "karloopen", url="https://evil.com/x")), "no owner: no row")

    def test_a_main_of_another_owner_is_not_the_same_repository(self):
        main = lambda i, kind, owner, made: self.job(i, kind, repo="otok", url="https://github.com/%s/otok/pull/%d" % (owner, i), made=made * NOW)
        self.t.add(main(1, "mainfail", "damir", 1000))
        self.t.add(main(2, "mainfail", "other", 1000))
        self.t.add(main(3, "mainok", "other", 2000))
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["damir/otok#1", "other/otok#3"], "green on other/otok leaves damir/otok red")
        self.t.add(main(4, "mainfail", "damir", 500))
        self.t.add(main(5, "mainok", "damir", 3000))
        self.t.add(main(6, "mainfail", "third", 100))
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["damir/otok#5", "other/otok#3", "third/otok#6"])
        self.t.resolve([{"k": "pr", "job": {"kind": "mainok", "repo": "otok", "number": 9, "url": "https://github.com/damir/otok/pull/9"}}], [])
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["damir/otok#5", "other/otok#3", "third/otok#6"], "resolve: only the red one of that owner")
        self.t.add(main(7, "mainfail", "third", 5000))
        self.t.resolve([{"k": "pr", "job": {"kind": "mainok", "repo": "otok", "number": 9, "url": "https://github.com/third/otok/pull/9"}}], [])
        self.assertEqual(sorted(r["id"] for r in self.t.read()), ["damir/otok#5", "other/otok#3"])

    def test_a_conflict_that_mends_itself_brings_back_the_unseen_event_of_the_same_pull_request(self):
        self.t.add(self.job(7, "karloapproved", made=1000 * NOW, check="ok", done=6, total=6))
        self.t.add(self.job(7, "prconf", url=KURL % 7, made=1000 * NOW))
        self.assertEqual([r["kind"] for r in self.t.read()], ["prconf"], "one row per pull request")
        self.t.resolve([], [{"url": KURL % 7, "conflict": False}])
        (r,) = self.t.read()
        self.assertEqual((r["kind"], r["made"], r["check"], r["done"]), ("karloapproved", int(1000 * NOW), "ok", 6), "the approval is back")
        self.assertNotIn("prev", r, "the brought back row is a plain row")
        self.t.resolve([], [{"url": KURL % 7, "conflict": False}])
        self.assertEqual([r["kind"] for r in self.t.read()], ["karloapproved"], "nothing more to bring back")

    def test_an_event_that_came_after_the_conflict_but_happened_before_it_is_kept_for_then(self):
        self.t.add(self.job(7, "prconf", url=KURL % 7))
        self.t.add(self.job(7, "karloapproved", made=int(time.time() * 1000) - 60000))  # waited in the queue
        self.assertEqual([r["kind"] for r in self.t.read()], ["prconf"], "the conflict is still the last state")
        self.t.resolve([], [], {KURL % 7})
        self.assertEqual([r["kind"] for r in self.t.read()], [], "merged or closed: nothing comes back to a pull request that is over")
        self.t.add(self.job(8, "prconf", url=KURL % 8))
        self.t.add(self.job(8, "karlochanges", made=int(time.time() * 1000) - 60000))
        self.t.resolve([], [{"url": KURL % 8, "conflict": False}])
        self.assertEqual([r["kind"] for r in self.t.read()], ["karlochanges"])

    def test_a_merged_or_closed_pull_request_keeps_the_trace_of_that_in_the_trail(self):
        late = int(time.time() * 1000) - 60000
        for kind in ("karlomerged", "karloclosed"):
            self.t.seen_all()
            self.t.add(self.job(7, "prconf", url=KURL % 7))  # the list was late: the conflict is added after the merge
            self.t.add(self.job(7, kind, made=late))  # the merge itself comes in the next reading
            self.t.resolve([], [], {KURL % 7})
            self.assertEqual([(r["kind"], r["made"]) for r in self.t.read()], [(kind, late)], kind)
        for kind in ("karloopen", "karloapproved", "karlochanges"):
            self.t.seen_all()
            self.t.add(self.job(7, "prconf", url=KURL % 7))
            self.t.add(self.job(7, kind, made=late))
            self.t.resolve([], [], {KURL % 7})
            self.assertEqual(self.t.read(), [], kind)

    def test_nothing_comes_back_that_he_removed(self):
        self.t.add(self.job(7, "karloapproved", made=1000 * NOW))
        self.t.add(self.job(7, "prconf", url=KURL % 7))
        self.t.seen("karlocicko/horvind-admin#7")  # the x on the row
        self.t.resolve([], [{"url": KURL % 7, "conflict": False}])
        self.assertEqual(self.t.read(), [])
        self.t.add(self.job(8, "karloapproved", made=1000 * NOW))
        self.t.add(self.job(8, "prconf", url=KURL % 8))
        self.t.seen("karlocicko/horvind-admin#8", "karloapproved", int(1000 * NOW))  # he looked at the approval itself
        self.t.resolve([], [{"url": KURL % 8, "conflict": False}])
        self.assertEqual(self.t.read(), [])

    def test_only_the_last_event_before_the_conflict_is_kept(self):
        self.t.add(self.job(7, "karloopen", made=1000 * NOW))
        self.t.add(self.job(7, "karloapproved", made=1000 * NOW + 1000))
        self.t.add(self.job(7, "prconf", url=KURL % 7))
        self.t.add(self.job(7, "prconf", url=KURL % 7))  # the same conflict said again
        self.t.resolve([], [{"url": KURL % 7, "conflict": False}])
        self.assertEqual([r["kind"] for r in self.t.read()], ["karloapproved"])

    def test_two_writers_at_once_lose_nothing(self):
        import threading
        errors = []

        def write(first):
            try:
                t = n.Trail(self.path)
                for i in range(first, first + 3):
                    t.add(self.job(i))
                    t.add(self.job(100 + i, "karlomerged"))
                    t.seen("karlocicko/horvind-admin#%d" % (100 + i))
            except Exception as e:  # noqa
                errors.append(e)
        threads = [threading.Thread(target=write, args=(1 + 3 * k,)) for k in range(5)]
        [t.start() for t in threads]
        [t.join() for t in threads]
        self.assertEqual(errors, [])
        self.assertEqual(sorted(r["number"] for r in n.Trail(self.path).read()), list(range(1, 16)))

    def test_the_file_is_private_and_atomic(self):
        self.t.add(self.job(1))
        self.assertEqual(sorted(os.listdir(os.path.dirname(self.path))), ["trail.json", "trail.json.lock"])
        with open(self.path) as f:
            self.assertEqual(list(json.load(f)), ["rows"])

    def test_the_tests_do_not_touch_the_real_cache(self):
        self.assertFalse(self.path.startswith(os.path.expanduser("~/.cache")))


class TrailCommands(unittest.TestCase):
    """The lines of stdin as news.py gets them, and what its lines of output say."""

    def start(self, d, gh="echo '{\"data\":{\"search\":{\"nodes\":[]}}}'\n"):
        with open(os.path.join(d, "gh"), "w") as f:
            f.write("#!/bin/sh\n" + gh)
        os.chmod(os.path.join(d, "gh"), 0o755)
        return subprocess.Popen([sys.executable, "-B", n.__file__], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                env=dict(os.environ, HOME=d, PATH=d + ":" + os.environ["PATH"]))

    def line(self, p, wait=8):
        import select
        return json.loads(p.stdout.readline()) if select.select([p.stdout], [], [], wait)[0] else None

    def until(self, p, ok, wait=10):
        end = time.monotonic() + wait
        while time.monotonic() < end:
            got = self.line(p, 1)
            if got is not None and ok(got):
                return got
        self.fail("očekivanog retka nema")

    def say(self, p, text):
        p.stdin.write(text.encode() + b"\n")
        p.stdin.flush()

    def stop(self, p):
        p.stdin.close()
        p.wait(5)
        p.stdout.close()

    def test_add_seen_all_read_and_a_restart(self):
        job = lambda i, kind="karlomerged": json.dumps({"kind": kind, "url": KURL % i, "repo": "horvind-admin", "number": i, "title": "T", "text": "x"})
        ids = lambda got: [r["id"] for r in got["trail"]]
        with tempfile.TemporaryDirectory() as d:
            p = self.start(d)
            try:
                self.assertEqual(self.line(p)["trail"], [])
                self.say(p, "trail add " + job(1))
                self.say(p, "trail add " + job(2, "karloapproved"))
                self.say(p, "trail add {nije json")
                self.say(p, "trail kvar")
                got = self.until(p, lambda g: len(g["trail"]) == 2)
                self.assertEqual([(r["id"], r["kind"]) for r in got["trail"]], [("karlocicko/horvind-admin#2", "karloapproved"), ("karlocicko/horvind-admin#1", "karlomerged")])
                self.say(p, "trail seen karlocicko/horvind-admin#2")
                self.assertEqual(ids(self.until(p, lambda g: len(g["trail"]) == 1)), ["karlocicko/horvind-admin#1"])
            finally:
                self.stop(p)
            p = self.start(d)
            try:
                self.assertEqual(ids(self.line(p)), ["karlocicko/horvind-admin#1"], "preživi restart")
                self.say(p, "trail read")
                self.assertEqual(ids(self.until(p, lambda g: True)), ["karlocicko/horvind-admin#1"], "pročitaj javlja i kad se ništa nije promijenilo")
                self.say(p, "trail all")
                self.until(p, lambda g: g["trail"] == [])
            finally:
                self.stop(p)
            with open(os.path.join(d, ".cache", "otok", "trail.json")) as f:
                self.assertEqual(json.load(f)["rows"], [])

    def test_seen_with_kind_and_time_takes_only_that_row_through_the_stdin(self):
        job = lambda i, kind, made: json.dumps({"kind": kind, "url": KURL % i, "repo": "horvind-admin", "number": i, "title": "T", "text": "x", "made": made})
        with tempfile.TemporaryDirectory() as d:
            p = self.start(d)
            try:
                self.line(p)
                self.say(p, "trail add " + job(1, "karlomerged", 5000))
                self.say(p, "trail seen karlocicko/horvind-admin#1 karloapproved 5000")
                self.say(p, "trail seen karlocicko/horvind-admin#1 karlomerged 4000")
                self.say(p, "trail seen karlocicko/horvind-admin#1 karlomerged")
                self.say(p, "trail seen karlocicko/horvind-admin#1 karlomerged x")
                self.say(p, "trail read")
                got = self.until(p, lambda g: g["trail"])
                self.assertEqual([r["id"] for r in got["trail"]], ["karlocicko/horvind-admin#1"], "another event of the row: it stays")
                self.say(p, "trail seen karlocicko/horvind-admin#1 karlomerged 5000")
                self.until(p, lambda g: g["trail"] == [])
            finally:
                self.stop(p)

    def test_a_card_for_karlo_comes_once_through_the_whole_loop_also_after_a_restart(self):
        first = json.dumps(kanswer([knode(5)], avatar=""))
        second = lambda: json.dumps(kanswer([knode(5), knode(6, created=time.time() + 5, updated=time.time() + 5)], avatar=""))  # made after the first reading (the time is cut to seconds)
        karlo_events = lambda g: [e["job"] for e in g["events"] if e["job"]["kind"].startswith("karlo")]
        with tempfile.TemporaryDirectory() as d:
            switch = os.path.join(d, "second")
            gh = ('case "$*" in *latestOpinionated*) if [ -s "%s" ]; then cat "%s"; else cat <<\'EOF\'\n%s\nEOF\nfi;;\n'
                  '*) echo \'{"data":{"search":{"nodes":[]}}}\';; esac\n' % (switch, switch, first))
            p = self.start(d, gh)
            try:
                self.assertEqual(karlo_events(self.line(p)), [], "prvo očitanje samo pamti")
                with open(switch, "w") as f:
                    f.write(second())
                self.say(p, "poke new")
                got = self.until(p, lambda g: karlo_events(g))
                (job,) = karlo_events(got)
                self.assertEqual((job["kind"], job["number"], job["avatar"]), ("karloopen", 6, ""))
                self.say(p, "poke new")
                while True:  # the next readings say the same
                    extra = self.line(p, 3)
                    if extra is None:
                        break
                    self.assertEqual(karlo_events(extra), [], "nikad dvaput")
            finally:
                self.stop(p)
            p = self.start(d, gh)
            try:
                self.assertEqual(karlo_events(self.line(p)), [], "ni nakon restarta")
                self.say(p, "poke new")
                while True:
                    extra = self.line(p, 3)
                    if extra is None:
                        break
                    self.assertEqual(karlo_events(extra), [], "ni nakon restarta")
            finally:
                self.stop(p)

class PrBranch(unittest.TestCase):
    """The branch of a pull request goes with its rows (1.124.0), so the island can link it to a job."""

    def test_the_rows_carry_the_branch(self):
        node = {"url": URL, "number": 7, "title": "Gumb", "headRefName": "damir/h-102", "commits": {"nodes": [{"commit": {"oid": "a", "statusCheckRollup": {"state": "PENDING"}}}]}}
        (p,) = n.parse_prs({"data": {"search": {"nodes": [node]}}})
        self.assertEqual(p["branch"], "damir/h-102")
        self.assertEqual(n.open_rows([p])[0]["branch"], "damir/h-102")
        rows, _ = n.Checks(None).update([p], NOW)
        self.assertEqual(rows[0]["branch"], "damir/h-102")


if __name__ == "__main__":
    unittest.main()
