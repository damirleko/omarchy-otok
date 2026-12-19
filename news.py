#!/usr/bin/env python3
"""AI limits and the checks of open pull requests; one JSON line when something changed.

Limits come from the files Omarchy's agents panel keeps up to date, so nothing more is asked
of the providers. From them a Claude limit that will run out before it is renewed is told once (Forecast).
Pull requests are read with gh (when installed): every 2 minutes, every 30 s
while checks run, and when the overview opens.
Lines on stdin: "seen <pull request URL>" for a failed one looked at; "mode left" / "mode used"
for the limits display mode; "poke" when the overview opened; "sleep" / "wake" when the screen locks and opens
(while it sleeps systemd is not asked). Ends when stdin closes.
"""
import json, os, re, select, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

HOME = os.path.expanduser("~")
USAGE = HOME + "/.local/state/omarchy/agents/usage/"
STATE = HOME + "/.cache/otok/news.json"
PREFS = HOME + "/.cache/otok/prefs.json"
# Warning from 20 % left (80 % used), urgent from 5 % left (95 % used). The level told
# is kept as percent used (80, 95), so what news.json already holds still means the same.
WARN_LEFT, CRITICAL_LEFT = 20, 5
WARN, CRITICAL = 100 - WARN_LEFT, 100 - CRITICAL_LEFT
# Known provider/label metadata for friendly names and groups.
KNOWN = {
    ("claude", "Session (5-hour)"): ("Claude 5 sati", "Claude", "5h", "5 h"),
    ("claude", "Weekly (7-day)"): ("Claude tjedni", "Claude", "tj", "Tj."),
    ("claude", "Fable Weekly"): ("Claude Fable tjedni", "Claude Fable", "tj", "Fable"),
    ("agy", "Session (5-hour)"): ("Gemini 5 sati", "Gemini", "5h", "5 h"),
    ("agy", "Weekly (7-day)"): ("Gemini tjedni", "Gemini", "tj", "Tj."),
    ("agy", "Claude/GPT Weekly"): ("Claude Google tjedni", "Claude Google", "tj", "Claude/GPT"),
}
DAYS = ("pon", "uto", "sri", "čet", "pet", "sub", "ned")
SLOW, FAST, OFFLINE, STEADY, OLD = 120, 30, 300, 25, 14 * 86400
FRESH = 15  # s; what GitHub said this recently is not asked again when the overview opens
CHASE = (10, 30)  # s; GitHub's search may not show a pull request at once: asked again after these, then as usual (1.71.0)
NEW_PR = 3600  # s; a pull request of Damir's that was made this recently, and is not known, is news (1.71.0)
STALE = 600  # s; a refresh that failed once is not worth a mark
GONE = 86400  # s; a plain provider limit not refreshed for a day is not shown
# Otok 1.67.0: when the island counts a source as blind (it tells the time the source began to fail; the island waits this many seconds).
GH_BLIND, LIMITS_BLIND, RENEW_BLIND = 600, 1800, 120
RENEW = "claude-osvjezi-racune.service"  # renews the tokens of Claude's other accounts, every 2 hours
RENEW_EVERY = 30  # s between two questions to systemd
RENEW_SINCE = [0]  # s: when a failure without a time of its own was first seen; forgotten when the renewal works
URL = r"https://github\.com/[A-Za-z0-9-]+/(?!\.\.?/)[A-Za-z0-9._-]+/pull/[0-9]+"
# Damir's own everywhere, and Karlo's in the repository they share (Damir, 17.12.2026.): those are only listed.
OTHERS = "is:pr is:open author:karlocicko repo:karlocicko/horvind-admin"
QUERY = """query{search(query:"is:pr is:open author:@me sort:updated-desc",type:ISSUE,first:20){...prs}
others:search(query:"%s sort:updated-desc",type:ISSUE,first:20){...prs}}
fragment prs on SearchResultItemConnection{nodes{... on PullRequest{
number title url createdAt updatedAt isDraft mergeable author{login} reviewThreads(first:50){nodes{isResolved}}
commits(last:1){nodes{commit{oid statusCheckRollup{state contexts(first:1){totalCount checkRunCountsByState{state count} statusContextCountsByState{state count}}}}}}}}}""" % OTHERS
# Checks that are not finished (Otok 1.76.0); every other state of a check run or a status is a finished one.
RUNNING = ("QUEUED", "IN_PROGRESS", "PENDING", "WAITING", "EXPECTED")
MERGE_HOLD = 1.5  # s; a pull request that was merged stays in the list this long, saying so (Otok 1.76.0)
KINDS = {"SUCCESS": "ok", "FAILURE": "fail", "ERROR": "fail", "PENDING": "wait", "EXPECTED": "wait"}
# Otok 1.78.0: the checks on main after Damir's pull request is merged. Asked every MAIN_EVERY s while one is followed; no check seen
# in NO_CHECKS s means there are none (the repository has no CI); after MAIN_LIMIT s it is quietly given up.
MAIN_EVERY, NO_CHECKS, MAIN_LIMIT = 30, 120, 900
FAILED = ("FAILURE", "TIMED_OUT", "ACTION_REQUIRED", "STARTUP_FAILURE")  # a check run that ended like this; skipped, neutral and cancelled are no failure
CUT = ("CANCELLED", "STALE")  # ended without a result: no failure, but no pass either
MERGE = """query($o:String!,$r:String!,$p:Int!){repository(owner:$o,name:$r){defaultBranchRef{name} pullRequest(number:$p){state baseRefName mergedAt mergeCommit{oid
statusCheckRollup{contexts(first:100){totalCount nodes{__typename ... on CheckRun{name status conclusion detailsUrl} ... on StatusContext{context state targetUrl}}}}}}}}"""


def clip(v, n=90):
    v = re.sub(r"\s+", " ", re.sub(r"[\x00-\x1f]", " ", str(v or ""))).strip()
    return v if len(v) <= n else v[: n - 1] + "…"


def epoch(v):
    try:
        return datetime.fromisoformat(str(v).replace("Z", "+00:00")).timestamp()
    except ValueError:
        return 0


def short_account(provider, label):
    s = clip(label, 30)
    if provider == "claude" and s.lower().startswith("claude ") and len(s) > 7:
        return s[7:].strip()
    return s


def plan_names(plan):
    """(plan, kind) with kind "Max" or "Pro", or "" when the plan says neither. Pro has no 5x or 20x,
    so "Pro 5x" is a Max plan that Omarchy still reads from an old subscriptionType."""
    m = re.match(r"(pro|max)\b\s*(.*)", str(plan or "").strip(), re.I)
    if not m:
        return clip(plan, 30), ""
    rest = m.group(2).strip()
    kind = "Max" if m.group(1).lower() == "max" or re.fullmatch(r"(5|20)x", rest, re.I) else "Pro"
    return clip((kind + " " + rest).strip(), 30), kind


def label_meta(provider, data, found):
    label = str(found.get("label") or "")
    if (provider, label) in KNOWN:
        return KNOWN[(provider, label)]
    pname = clip(data.get("name") or provider.capitalize(), 24)
    if label == "Session (5-hour)":
        return ("%s 5 sati" % pname, pname, "5h", "5 h")
    if label == "Weekly (7-day)":
        return ("%s tjedni" % pname, pname, "tj", "Tj.")
    if label == "Fable Weekly":
        return ("%s Fable tjedni" % pname, "%s Fable" % pname, "tj", "Fable")
    rl = clip(found.get("title") or label, 16)
    low = label.lower()
    short = "5h" if ("5-hour" in low or "session" in low) else "tj"
    return ("%s %s" % (pname, rl), pname, short, rl)


def format_limit_text(pct, at, today, mode):
    lead = "Potrošeno %d %%" % pct if mode == "used" else "Ostalo %d %%" % (100 - pct)
    if not at:
        return lead
    return lead + ", obnova %su %s" % ("" if today else DAYS[at.weekday()] + " ", at.strftime("%H:%M"))


def emit_entry(provider, data, raw_limits, now, mode, acc=None, is_primary_key=True, named=False):
    rows = []
    if acc is not None:
        acc_id = str(acc.get("id") or "")
        acc_full = clip(acc.get("label") or acc_id, 40)
        acc_short = short_account(provider, acc_full)
        plan = clip(acc.get("plan") or "", 30)
        active = bool(acc.get("active"))
        primary = bool(acc.get("primary"))
        usage_status = clip(acc.get("usageStatusText") or "", 40)
        fetched = acc.get("fetchedAt")
        if not isinstance(fetched, (int, float)):
            fetched = data.get("limitsFetchedAt")
        raw_stale = acc.get("stale") is True
        keep_past_gone = not active  # configured secondary account stays visible as paused
    else:
        acc_id, acc_full, acc_short = "", "", ""
        plan = clip(data.get("tierLabel") or "", 30)
        active, primary, usage_status = True, True, ""
        fetched = data.get("limitsFetchedAt")
        raw_stale = data.get("limitsStale") is True
        keep_past_gone = False

    too_old = isinstance(fetched, (int, float)) and fetched > 0 and now - fetched / 1000 > GONE
    if too_old and not keep_past_gone:
        return []

    stale_age = now - (fetched if isinstance(fetched, (int, float)) else 0) / 1000 > STALE
    paused = (acc is not None) and (bool(usage_status) or (keep_past_gone and (raw_stale or too_old)))
    status_text = "pauzirano" if paused else ""
    stale = True if paused else (raw_stale and stale_age)

    weekly_full = None
    for found in raw_limits:
        if not isinstance(found, dict) or not isinstance(found.get("percent"), (int, float)):
            continue
        label = str(found.get("label") or "")
        if not label:
            continue
        name, group, short, row_label = label_meta(provider, data, found)
        if acc_full and (named or not is_primary_key):
            name = "%s %s" % (acc_full, "5 sati" if short == "5h" else "tjedni" if label == "Weekly (7-day)" else row_label)
        reset = epoch(found.get("resetsAt"))
        # Past its reset the file still holds the old number until the next refresh.
        pct = 0 if 0 < reset <= now else max(0, min(100, int(found["percent"] * 100 + 0.5)))
        at = datetime.fromtimestamp(reset) if reset > now else None
        today = at and at.date() == datetime.fromtimestamp(now).date()
        resets = "" if not at else at.strftime("%H:%M") if today or short == "5h" else DAYS[at.weekday()]
        key = "limit:%s:%s" % (provider, label) if is_primary_key else "limit:%s:%s:%s" % (provider, acc_id, label)
        item = {
            "key": key,
            "provider": provider,
            "accountId": acc_id,
            "account": acc_short,
            "accountFull": acc_full,
            "plan": plan,
            "active": active,
            "primary": primary,
            "paused": paused,
            "statusText": status_text,
            "name": name,
            "group": group,
            "short": short,
            "rowLabel": row_label,
            "pct": pct,
            "stale": stale,
            "resetsAt": int(reset) if at else 0,
            "resets": resets,
            "text": format_limit_text(pct, at, today, mode),
            "exact": float(found["percent"]),  # what the file says, for the forecast; pct is rounded
            "fetched": int(fetched) if isinstance(fetched, (int, float)) else 0,
        }
        if label == "Weekly (7-day)" and pct >= 100 and not stale:
            weekly_full = item
        rows.append(item)

    if weekly_full is not None:
        for item in rows:
            if item["short"] == "5h":
                item["blocked"] = True
                item["blockedUntil"] = weekly_full["resets"] or (str(weekly_full["resetsAt"]) if weekly_full["resetsAt"] else "")
    return rows


def read_limits(files, now, mode="left"):
    if mode not in ("left", "used"):
        mode = "left"
    claude_out = []
    other_groups = []
    for f, data in (files or {}).items():
        if not isinstance(data, dict):
            continue
        provider = str(f or "").lower()
        accounts = [a for a in (data.get("accounts") or []) if isinstance(a, dict) and isinstance(a.get("limits"), list) and a["limits"]]
        top_limits = [x for x in (data.get("limits") or []) if isinstance(x, dict)]
        if not accounts and not top_limits:
            continue

        if accounts:
            # Primary/single account keeps the legacy key format; active/primary accounts come first.
            primary_idx = next((i for i, a in enumerate(accounts) if a.get("primary")), None)
            if primary_idx is None:
                primary_idx = next((i for i, a in enumerate(accounts) if a.get("active")), 0)
            ordered = sorted(
                enumerate(accounts),
                key=lambda pair: (not bool(pair[1].get("active")), not bool(pair[1].get("primary")), pair[0]),
            )
            # Claude accounts are named after their plan ("Claude Max", "Claude Pro") when that tells them apart.
            kinds = [plan_names(a.get("plan"))[1] for a in accounts]
            named = provider == "claude" and all(kinds) and len(set(kinds)) == len(kinds)
            rows = []
            for idx, acc in ordered:
                if named:
                    plan, kind = plan_names(acc.get("plan"))
                    acc = dict(acc, plan=plan, label="Claude " + kind)
                rows.extend(emit_entry(provider, data, acc["limits"], now, mode, acc=acc, is_primary_key=(idx == primary_idx), named=named))
        else:
            rows = emit_entry(provider, data, top_limits, now, mode, acc=None, is_primary_key=True)

        if not rows:
            continue
        if provider == "claude":
            claude_out.extend(rows)
        else:
            sort_name = str(data.get("name") or rows[0]["group"] or provider).lower()
            other_groups.append((sort_name, provider, rows))

    other_groups.sort(key=lambda x: (x[0], x[1]))
    out = list(claude_out)
    for _, _, rows in other_groups:
        out.extend(rows)
    return out


def limits_blind(files, now):
    """The limits of the active Claude account not refreshed for LIMITS_BLIND seconds: {"since": ms, "after": s, "why": usageStatusText of that account or ""}, else None"""
    data = (files or {}).get("claude")
    if not isinstance(data, dict):
        return None
    accounts = [a for a in (data.get("accounts") or []) if isinstance(a, dict)]
    acc = next((a for a in accounts if a.get("active")), None) or next((a for a in accounts if a.get("primary")), None) or (accounts[0] if accounts else None)
    fetched = acc.get("fetchedAt") if acc else None
    if not isinstance(fetched, (int, float)) or isinstance(fetched, bool):
        fetched = data.get("limitsFetchedAt")
    if not isinstance(fetched, (int, float)) or isinstance(fetched, bool) or fetched <= 0 or now - fetched / 1000 < LIMITS_BLIND:
        return None
    why = (acc or data).get("usageStatusText")
    return {"since": int(fetched), "after": LIMITS_BLIND, "why": why if isinstance(why, str) else ""}


def spent_limit():
    """The last run of the renewal failed only because the weekly limit of Claude Pro is spent (api_error_status=429): a limit, not a fault (Damir, 17.12.2026.)"""
    try:
        p = subprocess.run(["journalctl", "--user", "-u", RENEW, "-n", "40", "--no-pager", "-o", "cat"],
                           capture_output=True, text=True, timeout=5, cwd="/tmp", stdin=subprocess.DEVNULL)
    except (OSError, ValueError, subprocess.SubprocessError):
        return False
    lines = p.stdout.splitlines() if not p.returncode else []
    last = max([i for i, l in enumerate(lines) if l.startswith("Starting ")] or [0])
    # What the script itself printed in that run (not systemd's lines); all but its two good outcomes are failures, whatever the words
    mine = [l for l in lines[last:] if l.strip() and not l.startswith(("Starting ", "Finished ", "Failed to start ", RENEW + ":"))]
    failed = [l for l in mine if "preskačem" not in l and "token obnovljen" not in l]
    return bool(failed) and all("api_error_status=429" in l for l in failed)


def renew_blind(now):
    """The last run of the renewal of Claude's tokens ended badly: {"since": ms, "after": s}, else None (also when systemd does not say)"""
    try:
        p = subprocess.run(["systemctl", "--user", "show", "-p", "Result", "-p", "ExecMainExitTimestamp", "--timestamp=unix", RENEW],
                           capture_output=True, text=True, timeout=5, cwd="/tmp", stdin=subprocess.DEVNULL)
        if p.returncode:
            return None
        got = dict(l.split("=", 1) for l in p.stdout.splitlines() if "=" in l)
    except (OSError, ValueError, subprocess.SubprocessError):
        return None
    if got.get("Result", "success") == "success" or spent_limit():
        RENEW_SINCE[0] = 0
        return None
    at = re.fullmatch(r"@(\d+)", got.get("ExecMainExitTimestamp", ""))
    if at:
        return {"since": int(at.group(1)) * 1000, "after": RENEW_BLIND}
    RENEW_SINCE[0] = RENEW_SINCE[0] or now  # asked every RENEW_EVERY: the start must stay, or the failure would never be old enough
    return {"since": int(RENEW_SINCE[0] * 1000), "after": RENEW_BLIND}


def level(pct):
    return CRITICAL if pct >= CRITICAL else WARN if pct >= WARN else 0


def limit_events(limits, told, mode="left"):
    """Each level is told once, and again only after the limit was renewed. An old number tells nothing."""
    if mode not in ("left", "used"):
        mode = "left"
    events = []
    for l in limits:
        if l.get("stale") or l.get("paused"):
            continue
        now, before = level(l["pct"]), told.get(l["key"], 0)
        if now > before:
            left = 100 - l["pct"]
            if not left:
                state_text = "potrošeno"
            elif mode == "used":
                state_text = "potrošeno %d %%" % l["pct"]
            else:
                state_text = "ostalo %d %%" % left
            events.append({"k": "limit", "job": dict(l, kind="limit", app="news", critical=now == CRITICAL, title="%s: %s" % (
                l["name"], state_text),
                text=l.get("text", "").partition(", ")[2].capitalize() or l.get("text", ""))})
        # A few percent down is rounding or another account, not a renewal.
        told[l["key"]] = before if now < before <= l["pct"] + 5 else now
    return events


WEEK, DAY, HOUR = 7 * 86400, 86400, 3600
SPAN, RECENT, SOON_5H, SOON_WEEK, NEEDED = 600, HOUR, 600, 12 * HOUR, 2  # s; readings in a row that must agree
RENEWED = 600  # s; the renewal time moves by hours, a wobble is smaller
KEEP = 40  # readings kept per limit
SAME = 60000  # ms; Omarchy writes one refresh twice, milliseconds apart: that is one reading


def forecastable(l):
    """The 5 h and the weekly limit of the Claude account in use, with a number that is fresh."""
    return (l.get("provider") == "claude" and l.get("group") == "Claude" and l.get("short") in ("5h", "tj")
            and l.get("active") is True and not l.get("paused") and not l.get("stale") and not l.get("blocked")
            and l.get("pct", 100) < 100 and l.get("resetsAt", 0) > 0 and l.get("fetched", 0) > 0
            and isinstance(l.get("exact"), float))


def clock(ts):
    return datetime.fromtimestamp(ts).strftime("%H:%M")


class Forecast:
    """Says when a Claude limit runs out before it is renewed (1.66.0). The 5 h limit by the use of the last hour,
    the weekly one by the average of the week. A reading is a new fetch of Omarchy, not a turn of the loop; the
    forecast counts only when NEEDED readings in a row agree, and is told once until the limit is renewed."""

    def __init__(self, saved=None):
        self.h = {}
        for key, e in (saved.items() if isinstance(saved, dict) else ()):
            try:
                self.h[str(key)] = {"acc": str(e["acc"]), "reset": int(e["reset"]), "fetched": int(e["fetched"]),
                                    "samples": [[float(t), float(p)] for t, p in e["samples"]][-KEEP:],
                                    "streak": int(e["streak"]), "told": e["told"] is True, "out": int(e["out"])}
            except (TypeError, ValueError, KeyError, OverflowError):
                pass

    def state(self):
        return self.h

    @staticmethod
    def runout(l, e, t, p):
        """When the limit is gone by the use so far, or 0 when it does not run out before it is renewed."""
        reset = l["resetsAt"]
        if l["short"] == "5h":
            old = [(s, q) for s, q in e["samples"] if s >= t - RECENT]
            (t0, p0), soon = old[0], SOON_5H
        else:
            (t0, p0), soon = (reset - WEEK, 0.0), SOON_WEEK
            if t - t0 < DAY:
                return 0
        if t - t0 < SPAN or p <= p0:
            return 0
        out = t + (1 - p) * (t - t0) / (p - p0)
        return int(out) if out <= reset - soon else 0

    def update(self, limits, now, told, mode="left"):
        events = []
        for l in limits:
            if not forecastable(l):
                # Another account in use: its use so far says nothing, but what was told stays told until the renewal.
                e = self.h.get(self.slot(l))
                if e and l.get("provider") == "claude" and l.get("active") is not True:
                    e.update(samples=[], streak=0, out=0)
                continue
            key, t, p = l["key"], l["fetched"] / 1000, l["exact"]
            e = self.h.get(self.slot(l))
            if e is None:
                e = self.h[self.slot(l)] = {"acc": l["accountId"], "reset": l["resetsAt"], "fetched": 0, "samples": [], "streak": 0, "told": False, "out": 0}
            renewed = abs(l["resetsAt"] - e["reset"]) > RENEWED
            if l["fetched"] - e["fetched"] >= SAME or (renewed and l["fetched"] > e["fetched"]):
                last = e["samples"][-1][1] if e["samples"] else 0
                if renewed:
                    e.update(samples=[], streak=0, told=False, out=0)
                elif p < last - 0.005:
                    e.update(samples=[], streak=0, out=0)  # a different use; the renewal is only the time moving
                e.update(reset=l["resetsAt"], fetched=l["fetched"])
                e["samples"] = [s for s in e["samples"] if s[0] >= t - RECENT][-KEEP:] + [[t, p]]
                e["out"] = self.runout(l, e, t, p)
                e["streak"] = e["streak"] + 1 if e["out"] else 0
                if e["streak"] >= NEEDED and not e["told"] and told.get(key, 0) < WARN:
                    e["told"] = True
                    events.append({"k": "limit", "job": self.job(l, e["out"], now, mode)})
            if e["streak"] >= NEEDED and e["out"]:
                l["forecast"] = self.say(l, max(e["out"], int(now)))
        self.h = {k: v for k, v in self.h.items() if v["reset"] > now - HOUR}  # renewed long ago
        return events

    @staticmethod
    def slot(l):
        """One account's history of one limit; the key without an id goes to whoever is in use."""
        return "%s|%s" % (l["key"], l.get("accountId", ""))

    @staticmethod
    def say(l, out):
        """How the row of the overview and the card name it."""
        five, reset = l["short"] == "5h", l["resetsAt"]
        at = clock(out) if five else DAYS[datetime.fromtimestamp(out).weekday()]
        again = clock(reset) if five else DAYS[datetime.fromtimestamp(reset).weekday()] + " " + clock(reset)
        return {"at": out, "text": at, "outText": at, "resetText": again, "tip": "Nestaje oko %s \u00b7 obnova %s" % (at, again)}

    def job(self, l, out, now, mode):
        five = l["short"] == "5h"
        f = self.say(l, max(out, now))
        f["nowText"] = clock(now) if five else DAYS[datetime.fromtimestamp(now).weekday()]
        f["frac"] = round(max(0.0, min(1.0, (f["at"] - now) / max(1, l["resetsAt"] - now))), 4)
        f["reset"] = l["resetsAt"]
        left = 100 - l["pct"]
        state_text = "potrošeno %d %%" % l["pct"] if mode == "used" else "ostalo %d %%" % left
        return dict(l, kind="limit", app="news", critical=False, forecast=f, text="",
                    title="%s: %s" % (l["name"].replace(" 5 sati", " 5 h"), state_text))


def repo_of(url):
    parts = str(url or "").split("/")
    return parts[4] if len(parts) > 4 else ""


def check_counts(rollup):
    """(finished, all) checks of a commit, from both kinds (check runs and statuses); (0, 0) when GitHub does not say."""
    c = (rollup or {}).get("contexts") or {}
    by = [x for k in ("checkRunCountsByState", "statusContextCountsByState") for x in (c.get(k) or []) if isinstance(x, dict)]
    count = lambda x: x.get("count") if isinstance(x.get("count"), int) else 0
    total = sum(count(x) for x in by) or (c.get("totalCount") if isinstance(c.get("totalCount"), int) else 0)
    return max(0, total - sum(count(x) for x in by if x.get("state") in RUNNING)) if by else 0, total


def fetch_state(url):
    """"MERGED", "CLOSED" or "OPEN" of one pull request, or None when GitHub did not answer."""
    if shutil.which("gh") is None:
        return None
    try:
        p = subprocess.run(["timeout", "10", "gh", "pr", "view", url, "--json", "state", "-q", ".state"], capture_output=True, text=True,
                           timeout=15, cwd="/tmp", stdin=subprocess.DEVNULL)
        v = p.stdout.strip()
        return v if p.returncode == 0 and v in ("MERGED", "CLOSED", "OPEN") else None
    except Exception:
        return None


def fetch_prs():
    """[pull requests], the last changed first, or None when GitHub did not answer or gh is not installed.
    "author" is empty for Damir's own."""
    if shutil.which("gh") is None:
        return None
    try:
        p = subprocess.run(["timeout", "20", "gh", "api", "graphql", "-f", "query=" + QUERY], capture_output=True, text=True, timeout=25, cwd="/tmp",
                           stdin=subprocess.DEVNULL)  # stdin is the island's
        d = json.loads(p.stdout)
        if p.returncode or d.get("errors"):
            return None
        mine, others = d["data"]["search"]["nodes"], (d["data"].get("others") or {}).get("nodes") or []
        out = []
        for n, own in [(n, True) for n in mine] + [(n, False) for n in others]:
            commit = n["commits"]["nodes"][0]["commit"] if n.get("commits", {}).get("nodes") else {}
            rollup = commit.get("statusCheckRollup") or {}
            kind = KINDS.get(rollup.get("state"), "")  # "" right after a push
            done, total = check_counts(rollup)
            threads = [t for t in ((n.get("reviewThreads") or {}).get("nodes") or []) if isinstance(t, dict)]
            if re.fullmatch(URL, str(n.get("url"))):
                out.append({"url": n["url"], "number": int(n["number"]), "text": clip(n.get("title")), "oid": str(commit.get("oid")),
                            "check": kind, "draft": n.get("isDraft") is True, "done": done, "total": total,
                            "conflict": {"CONFLICTING": True, "MERGEABLE": False}.get(n.get("mergeable")),  # None: GitHub does not know yet
                            "comments": sum(1 for t in threads if t.get("isResolved") is False), "updated": epoch(n.get("updatedAt")), "created": epoch(n.get("createdAt")),
                            "author": "" if own else clip((n.get("author") or {}).get("login") or "?", 40)})
        return sorted(out, key=lambda p: -p["updated"])
    except Exception:
        return None


def parse_merge(pr, default=""):
    """What GitHub says of one pull request (and the default branch of its repository) -> {"state", "base", "default", "truncated" (GitHub gave fewer
    checks than there are), "oid", "merged" (s), "passed" (how many checks succeeded; skipped ones are "ok" but
    no success), "checks": [{"name", "state": ok|fail|cut|wait, "url"}]}."""
    commit = pr.get("mergeCommit") or {}
    contexts = (commit.get("statusCheckRollup") or {}).get("contexts") or {}
    nodes = contexts.get("nodes") or []
    truncated = isinstance(contexts.get("totalCount"), int) and contexts["totalCount"] > len(nodes)
    checks, passed = [], 0
    for c in nodes:
        if not isinstance(c, dict):
            continue
        if c.get("__typename") == "StatusContext":
            name, result, url, ended = c.get("context"), c.get("state"), c.get("targetUrl"), c.get("state") not in RUNNING
            bad, cut, good = result in ("FAILURE", "ERROR"), False, result == "SUCCESS"
        else:
            name, result, url, ended = c.get("name"), c.get("conclusion"), c.get("detailsUrl"), c.get("status") == "COMPLETED"
            bad, cut, good = result in FAILED, result in CUT, result == "SUCCESS"
        passed += ended and good
        checks.append({"name": clip(name, 60) or "?", "state": "wait" if not ended else "fail" if bad else "cut" if cut else "ok", "url": str(url or "")})
    return {"state": str(pr.get("state")), "base": str(pr.get("baseRefName") or ""), "default": str(default or ""), "truncated": truncated, "oid": str(commit.get("oid") or ""), "merged": epoch(pr.get("mergedAt")), "passed": passed, "checks": checks}


def fetch_merge(url):
    """parse_merge of one pull request, or None when GitHub did not answer (or the pull request is not there)."""
    parts = str(url).split("/")
    if shutil.which("gh") is None or len(parts) < 7 or not parts[6].isdigit():
        return None
    try:
        p = subprocess.run(["timeout", "10", "gh", "api", "graphql", "-f", "query=" + MERGE, "-f", "o=" + parts[3], "-f", "r=" + parts[4],
                            "-F", "p=" + parts[6]], capture_output=True, text=True, timeout=15, cwd="/tmp", stdin=subprocess.DEVNULL)
        d = json.loads(p.stdout)
        repo = d["data"]["repository"]
        pr = repo["pullRequest"]
        return None if p.returncode or d.get("errors") or not isinstance(pr, dict) else parse_merge(pr, ((repo.get("defaultBranchRef") or {}).get("name")))
    except Exception:
        return None


def github_url(u):
    """The address only when it is https on github.com itself (no other host, port or user, no look-alike), else ""."""
    u = str(u or "")
    return u if len(u) <= 500 and re.fullmatch(r"https://github\.com/[^\s@]*", u) else ""


class MainWatch:
    """Otok 1.78.0: a pull request of Damir's that left the list and was merged: its checks on main are followed (asked every 30 s) until
    they are all finished and calm, and only the result is news: "mainok", or "mainfail" naming the first check that failed. One per
    repository (the last merged), once per merge commit, also after a restart. Nothing is asked while nothing is followed."""

    def __init__(self, ask, saved=None):
        self.ask = ask  # ask(url) -> a future of parse_merge's answer, or of None
        saved = saved if isinstance(saved, dict) else {}
        self.told = [o for o in (saved.get("told") or []) if isinstance(o, str)][-50:]  # merge commits already told, or given up
        self.items, self.prev = {}, {}  # url -> what is followed; url -> the open pull requests of Damir in the last reading
        for e in saved.get("items") or []:
            try:
                if re.fullmatch(URL, e["url"]):
                    self.items[e["url"]] = {"url": e["url"], "number": int(e["number"]), "title": clip(e.get("title")), "since": float(e["since"]),
                                            "merged": float(e.get("merged") or 0), "oid": str(e.get("oid") or ""), "ok": e.get("ok") is True,
                                            "seen": e.get("seen") is True, "next": 0, "fut": None, "checks": [], "passed": 0, "calm": None, "ready": False}
            except (KeyError, TypeError, ValueError):
                pass

    def update(self, prs, now):
        """prs: Damir's pull requests as the last reading gave them, or None when there is no new reading; the events of this moment."""
        if prs is not None:
            own = {p["url"]: p for p in prs if not p.get("author")}
            for u, p in self.prev.items():
                if u not in own and u not in self.items:
                    self.items[u] = {"url": u, "number": p["number"], "title": p.get("text", ""), "since": now, "merged": 0, "oid": "", "ok": False,
                                     "seen": False, "next": now, "fut": None, "checks": [], "passed": 0, "calm": None, "ready": False}
            for u in own:
                self.items.pop(u, None)  # only missing from one answer
            self.prev = own
        for u, e in list(self.items.items()):
            age = now - e["since"]
            if age >= MAIN_LIMIT or (e["ok"] and not e["seen"] and age >= NO_CHECKS):
                self.give_up(u)
                continue
            if e["fut"] is None and now >= e["next"]:
                e["fut"], e["next"] = self.ask(u), now + MAIN_EVERY
            if e["fut"] is not None and e["fut"].done():
                try:
                    r = e["fut"].result()
                except Exception:
                    r = None
                e["fut"] = None
                self.read(u, e, r, now)
        for u, e in list(self.items.items()):  # only the last merged of a repository is followed
            if any(o["ok"] and e["ok"] and repo_slug(o["url"]) == repo_slug(u) and o["merged"] > e["merged"] for o in self.items.values()):
                self.give_up(u)
        events = []
        for u, e in list(self.items.items()):
            if e["ready"]:
                bad = next((c for c in e["checks"] if c["state"] == "fail"), None)
                clean = e["passed"] > 0 and not e.get("truncated") and all(c["state"] == "ok" for c in e["checks"])  # a cancelled check, or only skipped ones: no word
                if bad or clean:
                    events.append({"k": "pr", "job": self.job(e, bad)})
                self.give_up(u)
        return events

    def read(self, u, e, r, now):
        if r is None:
            return  # GitHub did not answer: neither green nor red; asked again
        if r["state"] != "MERGED" or r["oid"] in self.told or (r.get("default") and r.get("base") and r["base"] != r["default"]):
            self.items.pop(u, None)  # not merged, told already, or merged into another branch than main
            return
        e.update(ok=True, oid=r["oid"], merged=r["merged"], checks=r["checks"], passed=r.get("passed", 0), truncated=r.get("truncated") is True)
        total = len(r["checks"])
        e["seen"] = e["seen"] or total > 0
        if total == 0 or any(c["state"] == "wait" for c in r["checks"]):
            e["calm"] = None  # checks may still show up: it is not over until the list is still
        elif e["calm"] and e["calm"][0] == total:
            e["ready"] = now - e["calm"][1] >= STEADY
        else:
            e["calm"] = (total, now)

    def give_up(self, u):
        e = self.items.pop(u, None)
        if e and e["oid"] and e["oid"] not in self.told:
            self.told = (self.told + [e["oid"]])[-50:]

    def job(self, e, bad):
        slug = repo_slug(e["url"])
        return {"key": "main%s:%s" % ("fail" if bad else "ok", slug), "app": "news", "kind": "mainfail" if bad else "mainok", "url": github_url((bad or {}).get("url")) or e["url"],
                "title": "#%d u mainu" % e["number"], "text": "pala: " + bad["name"] if bad else "sve prolazi", "critical": bool(bad), "number": e["number"],
                "repo": repo_of(e["url"]), "since": int(e["since"] * 1000), "made": int(e["merged"] * 1000)}

    def rows(self, now):
        """The followed ones whose checks are known, for the overview: at most one per repository."""
        return [{"key": "main:" + repo_slug(e["url"]), "number": e["number"], "repo": repo_of(e["url"]), "title": e["title"], "url": e["url"],
                 "done": sum(1 for c in e["checks"] if c["state"] != "wait"), "total": len(e["checks"]), "since": int(e["since"] * 1000)}
                for e in sorted(self.items.values(), key=lambda e: e["since"]) if e["ok"] and e["checks"]]

    def holding(self):
        return bool(self.items)

    def state(self):
        return {"told": self.told[-50:], "items": [{k: e[k] for k in ("url", "number", "title", "since", "merged", "oid", "ok", "seen")} for e in self.items.values()]}


def repo_slug(url):
    parts = str(url or "").split("/")
    return "%s/%s" % (parts[3], parts[4]) if len(parts) > 4 else ""


class Checks:
    """Turns readings of pull requests into rows for the list and events."""

    def __init__(self, told):
        self.told = told  # url -> {oid, check: what was told last, seen}; None before the first reading ever
        self.since, self.good = {}, {}  # url -> when its checks were first seen running; (oid, since when) passed
        # url -> whether it had a conflict when GitHub last said (it says "unknown" for a while after a push); what was saved counts too
        self.conflict = {u: t["conf"] for u, t in (told or {}).items() if t.get("conf") is not None}

    def update(self, prs, now):
        for p in prs:  # what GitHub does not know keeps what was known; a pull request that never was known is no conflict
            if p.get("conflict") is None:
                p["conflict"] = self.conflict.get(p["url"])
            else:
                self.conflict[p["url"]] = p["conflict"]
        self.conflict = {u: v for u, v in self.conflict.items() if u in {p["url"] for p in prs} or u in (self.told or {})}  # one missing from an answer is remembered
        prs = [p for p in prs if not p.get("author")]  # how someone else's checks end is not Damir's news
        first, old, listed = self.told is None, self.told or {}, {p["url"] for p in prs}
        # One missing from this answer keeps what is known of it.
        told, rows, events = {u: t for u, t in old.items() if u not in listed}, [], []
        for p in prs:
            url, check = p["url"], p["check"]
            # Made just now by Damir (or by a Claude for him), and not seen before: told once, and before its checks, if they too are in this reading.
            if not first and url not in old and now - p.get("created", 0) < NEW_PR:
                events.append({"k": "pr", "job": self.job(p, "prnew")})
            t = dict(old.get(url) or {})
            if t.get("oid") != p["oid"]:
                t = {"oid": p["oid"], "check": ""}
            if check != "ok":
                self.good.pop(url, None)
            if check != "wait":
                self.since.pop(url, None)
            if first:
                t.update(check=check if check in ("ok", "fail") else "", seen=True)
            elif check == "wait":
                if t["check"] == "fail":
                    t = {"oid": p["oid"], "check": ""}  # run again: its result is news
            elif check == "ok":
                # A quick check can pass before the slow ones are even listed: believe the second reading.
                oid, at = self.good.get(url, ("", 0))
                if oid != p["oid"]:
                    self.good[url] = (p["oid"], now)
                elif now - at >= STEADY and t["check"] != "ok":
                    t = {"oid": p["oid"], "check": "ok"}
                    events.append({"k": "pr", "job": self.job(p, "prdone")})
            elif check == "fail" and t["check"] != "fail":
                t = {"oid": p["oid"], "check": "fail"}
                events.append({"k": "pr", "job": self.job(p, "prfail")})
            # A conflict is news only when it ARISES: it was clean when last known (1.76.0). What 1.75.0 saved has no such mark, so
            # a conflict that is already there is only remembered.
            was, now_conflict = (old.get(url) or {}).get("conf"), p.get("conflict")
            if now_conflict is None:
                t["conf"] = was
            else:
                t["conf"] = now_conflict
                if now_conflict and was is False:
                    events.append({"k": "pr", "job": self.job(p, "prconf")})
            told[url] = t
            if check == "wait":
                self.since.setdefault(url, now)
                rows.append(self.job(p, "prwait"))
            elif check == "fail" and not t.get("seen") and now - p["updated"] < OLD:
                rows.append(self.job(p, "prfail"))
        self.told = dict(list(told.items())[-100:])
        self.since = {u: v for u, v in self.since.items() if u in listed}
        self.good = {u: v for u, v in self.good.items() if u in listed}
        return sorted(rows, key=lambda r: r["kind"] != "prfail"), events

    def unsure(self):
        return any(self.told.get(u, {}).get("check") != "ok" for u in self.good) if self.told else False

    def job(self, p, kind):
        title = "PR #%d" % p["number"] + (" otvoren" if kind == "prnew" else " ima sukob" if kind == "prconf" else "")
        # Its own key: in the queue of the island the newest of a key is kept, and the result must not swallow the news of the pull request (nor the news the result).
        return {"key": ({"prnew": "prnew:", "prconf": "prconf:"}.get(kind) or "pr:") + p["url"], "app": "news", "kind": kind, "url": p["url"], "title": title, "text": p["text"],
                "critical": kind == "prfail", "since": int(self.since.get(p["url"], 0) * 1000), "made": int(p.get("created", 0) * 1000)}


def open_rows(prs):
    """Every open pull request, the last changed first, for the overview"""
    kinds = {"ok": "prdone", "fail": "prfail", "wait": "prwait"}
    return [{"key": "pr:" + p["url"], "url": p["url"], "repo": repo_of(p["url"]), "text": p["text"],
             "kind": kinds.get(p["check"], "pr"), "draft": p.get("draft", False),
             "author": p.get("author", ""), "conflict": p.get("conflict") is True, "comments": int(p.get("comments") or 0),
             "done": int(p.get("done") or 0), "total": int(p.get("total") or 0)} for p in prs]


class Gone:
    """A pull request that left the list is asked about once; a merged one stays in the list a moment, saying so (Otok 1.76.0).
    Closed without merging, or GitHub not answering: it only goes."""

    def __init__(self, ask):
        self.ask = ask  # ask(url) -> a future of "MERGED", "CLOSED", "OPEN" or None
        self.prev, self.out = [], []  # the rows of the last list as GitHub gave them; as they were shown, held ones too
        self.asking, self.until, self.asked = {}, {}, set()  # url -> (future, row); url -> (when it goes, row); asked once already

    def update(self, rows, now):
        """The rows to show: the new ones, each held one in the place where it was."""
        live = {r["url"] for r in rows}
        self.asked &= {r["url"] for r in self.prev} | set(self.asking) | set(self.until)
        self.asked -= live  # back on the list: if it leaves again it is asked again
        for r in self.prev:
            if r["url"] not in live and r["url"] not in self.asked:
                self.asked.add(r["url"])
                self.asking[r["url"]] = (self.ask(r["url"]), r)
        for u, (f, row) in list(self.asking.items()):
            if u in live:
                del self.asking[u]  # it was only missing from one answer
            elif f.done():
                del self.asking[u]
                try:
                    merged = f.result() == "MERGED"
                except Exception:
                    merged = False
                if merged:
                    self.until[u] = (now + MERGE_HOLD, dict(row, kind="prmerged"))
        for u in [u for u, (t, _) in self.until.items() if t <= now or u in live]:
            del self.until[u]
        held = [(u, row) for u, (f, row) in self.asking.items()] + [(u, row) for u, (t, row) in self.until.items()]
        out = list(rows)
        for u, row in held:
            out.insert(min(next((i for i, r in enumerate(self.out) if r["url"] == u), 0), len(out)), row)
        self.prev, self.out = list(rows), out
        return out

    def holding(self):
        return bool(self.until or self.asking)


def chase_step(left):
    """After a pull request was made: (seconds until the next question, what is left of the chase). Whatever was found, both
    questions are asked: a second pull request made meanwhile would wait for the usual 120 s."""
    if not left:
        return None, ()
    return left[0], tuple(left[1:])


def sooner(next_at, last, now):
    """When to ask GitHub after the overview opened: now, unless it was asked a moment ago"""
    return min(next_at, max(now, last + FRESH))


def load():
    try:
        with open(STATE) as f:
            d = json.load(f)
        return dict(d["limits"]), d["prs"] if isinstance(d["prs"], dict) else None
    except Exception:
        return {}, None


def load_main():
    try:
        with open(STATE) as f:
            d = json.load(f)["main"]
        return d if isinstance(d, dict) else {}
    except Exception:
        return {}


def load_forecast():
    try:
        with open(STATE) as f:
            d = json.load(f)["forecast"]
        return d if isinstance(d, dict) else {}
    except Exception:
        return {}


def load_mode():
    try:
        with open(PREFS) as f:
            m = json.load(f).get("limitsMode")
        return m if m in ("left", "used") else "left"
    except Exception:
        return "left"


def write_json(path, data):
    try:
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        with open(path + ".tmp", "w") as f:
            json.dump(data, f)
        os.replace(path + ".tmp", path)
    except OSError as e:
        print("otok: %s se ne da spremiti: %s" % (os.path.basename(path), e), flush=True, file=sys.stderr)


def save_mode(mode):
    write_json(PREFS, {"limitsMode": mode})


def save(limits, prs, forecast=None, main=None):
    write_json(STATE, {"limits": limits, "prs": prs, "forecast": forecast or {}, "main": main or {}})


def scan_usage(files, stamps):
    present = set()
    try:
        for e in os.scandir(USAGE):
            if not e.name.endswith(".json") or not e.is_file():
                continue
            f = e.name[:-5]
            present.add(f)
            try:
                m = e.stat().st_mtime_ns
                if m != stamps.get(f):
                    with open(e.path) as h:
                        files[f] = json.load(h)
                    stamps[f] = m
            except (OSError, ValueError):
                pass  # being written; next time
    except OSError:
        pass
    for gone in set(files) - present:
        files.pop(gone, None)
        stamps.pop(gone, None)


def main():
    os.umask(0o077)
    os.makedirs(os.path.dirname(STATE), mode=0o700, exist_ok=True)
    told, prs_told = load()
    forecast = Forecast(load_forecast())
    mode = load_mode()
    has_gh = shutil.which("gh") is not None
    checks, files, stamps = Checks(prs_told), {}, {}
    rows, opened, shown, saved, buf = [], [], None, None, b""
    pool, asked, asked_at, next_at, offline = ThreadPoolExecutor(max_workers=1), None, 0, 0, 0
    chase, fresh = (), None  # fresh: the reading of the pull requests that the checks on main have not seen yet
    pool_state = ThreadPoolExecutor(max_workers=2)  # the question about a pull request that left the list; not behind the list
    gone, listed_rows = Gone(lambda u: pool_state.submit(fetch_state, u)), []
    pool_main = ThreadPoolExecutor(max_workers=2)  # the checks on main after a merge (1.78.0): its own, never behind the list
    watch = MainWatch(lambda u: pool_main.submit(fetch_merge, u), load_main())
    asleep, again = False, False  # the screen is locked: systemd is not asked; a pull request was made while GitHub was asked
    gh_since, renew, renew_at = 0, None, 0  # when GitHub began not to answer (s); what the renewal said, and when it was asked (monotonic)
    while True:
        if select.select([0], [], [], 0.2 if gone.holding() else 2)[0]:
            chunk = os.read(0, 4096)
            if not chunk:
                os._exit(0)  # not waiting for GitHub
            *lines, buf = (buf + chunk).split(b"\n")
            for line in lines:
                cmd, _, arg = line.decode("utf-8", "replace").strip().partition(" ")
                if cmd == "seen" and checks.told and arg in checks.told:
                    checks.told[arg]["seen"] = True
                    rows = [r for r in rows if r["url"] != arg or r["kind"] != "prfail"]
                elif cmd == "sleep":
                    asleep = True
                elif cmd == "wake" and asleep:
                    asleep, renew_at = False, 0  # asked at once
                elif cmd == "poke" and arg == "new":
                    chase = CHASE
                    # A Claude made a pull request (1.71.0): ask now, whatever was asked a moment ago; one on its way is asked again when it is back.
                    if asked is None:
                        next_at = 0
                    else:
                        again = True
                elif cmd == "poke" and asked is None:
                    next_at = sooner(next_at, asked_at, time.monotonic())
                elif cmd == "mode" and arg in ("left", "used"):
                    if arg != mode or not os.path.exists(PREFS):
                        mode = arg
                        save_mode(mode)
        now, events = time.time(), []
        scan_usage(files, stamps)
        limits = read_limits(files, now, mode)
        events += limit_events(limits, told, mode)
        events += forecast.update(limits, now, told, mode)
        if has_gh and asked is None and time.monotonic() >= next_at:
            asked, asked_at = pool.submit(fetch_prs), time.monotonic()
        if asked is not None and asked.done():
            prs, asked = asked.result(), None
            gh_since = 0 if prs is not None else gh_since or now
            fresh = prs
            if prs is not None:
                rows, new = checks.update(prs, now)
                listed_rows = open_rows(prs)
                events += new
                offline = 0
            else:
                # GitHub does not answer: try again soon; after two misses whether checks still run is
                # not known, so the time they run does not count on.
                offline += 1
                if offline >= 2:
                    rows = [r for r in rows if r["kind"] != "prwait"]
                    listed_rows = [dict(r, kind="pr") if r["kind"] == "prwait" else r for r in listed_rows]
            next_at = time.monotonic() + (FAST if prs is None and offline < 2 else OFFLINE if prs is None else FAST if checks.since or checks.unsure() else SLOW)
            if again:
                next_at, again = 0, False
            elif prs is not None and chase:
                wait, chase = chase_step(chase)
                if wait is not None:
                    next_at = min(next_at, time.monotonic() + wait)
        opened = gone.update(listed_rows, time.monotonic())
        events += watch.update(fresh, now)
        fresh = None
        state = json.dumps([told, checks.told, forecast.state(), watch.state()])
        if state != saved:
            save(told, checks.told, forecast.state(), watch.state())
            saved = state
        if not asleep and time.monotonic() - renew_at >= RENEW_EVERY:
            renew, renew_at = renew_blind(now), time.monotonic()
        health = {k: v for k, v in (("prs", {"since": int(gh_since * 1000), "after": GH_BLIND} if gh_since else None),
                                    ("limits", limits_blind(files, now)), ("renew", renew)) if v}
        main_rows = watch.rows(now)
        picture = json.dumps([limits, rows, opened, health, main_rows])
        if events or picture != shown:
            print(json.dumps({"limits": limits, "prs": rows, "open": opened, "events": events, "health": health, "main": main_rows}), flush=True)
            shown = picture


if __name__ == "__main__":
    main()
