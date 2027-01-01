#!/usr/bin/env python3
"""AI limits and the checks of open pull requests; one JSON line when something changed.

Limits come from the files Omarchy's agents panel keeps up to date, so nothing more is asked
of the providers. From them a Claude limit that will run out before it is renewed is told once (Forecast).
Pull requests are read with gh (when installed): every 2 minutes, every 30 s
while checks run, and when the overview opens.
Lines on stdin: "seen <pull request URL>" for a failed one looked at; "mode left" / "mode used"
for the limits display mode; "poke" when the overview opened; "sleep" / "wake" when the screen locks and opens
(while it sleeps systemd is not asked). Ends when stdin closes.
Otok 1.79.0: what Karlo (karlocicko) does in karlocicko/horvind-admin is news (KarloWatch), and the news not looked at stays as a trail
(Trail, the file trail.json). Lines on stdin for the trail: "trail add <job as JSON>", "trail seen <id> [<kind> <made>]", "trail all", "trail read";
every line of output carries "trail": [rows], newest first.
Otok 1.80.0: Damir's Linear tasks (Linear; written to only by 1.82.0, see below); every line of output carries "linear": {"issues": [...], "at": ms, "why": ""}. "poke" (the overview opened) asks them sooner.
Otok 1.81.0: Linear is read straight from its API (api.linear.app/graphql, the key from the keyring), no longer through Orca. "why" says why the last reading failed
("" when it did not): "nokey" (no key in the keyring), "refused" (Linear does not take the key), "limited" (Linear says to wait), "network" (no answer, or not a whole one).
A new task of somebody else's and a comment of somebody else's on his open task are events {"k": "linear", "job": ...} (LinearWatch) and rows of the trail ("linear:<identifier>");
"trail seen linear:H-1 <kind> <made>" takes one row (the one the island showed); "trail all" leaves them alone.
Otok 1.82.0: the one thing written to Linear is the state or the priority of one of Damir's tasks (linear_write: one stable issueUpdate). Line on stdin:
`linear set {"op": "<mark>", "id": "H-101", "field": "state"|"priority", "to": <state id | 0..4>, "seen": <what the island saw>}`; the same mark is never done twice,
nothing is written when Linear no longer holds `seen` or the task is no more his, and nothing is ever written twice. Every line of output carries in "linear"
also "states" ({team id: [{id, name, type, color}]}, backlog to completed; no Canceled, Duplicate, Triage), "ops" ([{op, id, field, to, seen, result, at}]; result is "busy",
"ok", "changed" (not what was seen: the task carries what is really there), "readonly" (the key may not write), "refused", "limited", "network", "failed" or "nokey";
kept 30 s) and, in each task, "stateId" and "teamId".
Otok 1.83.0: `linear detail H-101` (Damir opened the task in the overview) asks its description, how many comments it has and the pictures of the description
(fetched into ~/.cache/otok/linear/, only from uploads.linear.app); "linear" carries them in "details" ({identifier: {desc, comments, more, pics, picsAll, updated, why, busy}}).
"""
import fcntl, hashlib, json, os, re, select, shutil, subprocess, sys, tempfile, threading, time, unicodedata
import urllib.error, urllib.request
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

HOME = os.path.expanduser("~")
USAGE = HOME + "/.local/state/omarchy/agents/usage/"
STATE = HOME + "/.cache/otok/news.json"
PREFS = HOME + "/.cache/otok/prefs.json"
TRAIL = HOME + "/.cache/otok/trail.json"
CACHE = HOME + "/.cache/otok"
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
merged:search(query:"is:pr is:merged author:@me repo:karlocicko/horvind-admin repo:karlocicko/multiforge sort:updated-desc",type:ISSUE,first:50){nodes{... on PullRequest{number url headRefName}}}
others:search(query:"%s sort:updated-desc",type:ISSUE,first:20){...prs}}
fragment prs on SearchResultItemConnection{nodes{... on PullRequest{
number title url headRefName createdAt updatedAt isDraft mergeable author{login} reviewThreads(first:50){nodes{isResolved}}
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

# Otok 1.79.0: Karlo's doings in the repository the two share. Only what karlocicko himself does; asked in the same question as the list
# of the pull requests (COMBINED), but its failure never holds the list back.
KARLO, KARLO_REPO = "karlocicko", "karlocicko/horvind-admin"
KARLO_ALIASES = ("karlo", "mine", "user", "merged")  # the fields of KARLO_FIELDS (and the merged ones, which only mark a Linear task): an error there is that part only
KARLO_KEEP = 500  # event ids remembered
KARLO_FIELDS = """karlo:search(query:"is:pr author:%(who)s repo:%(repo)s sort:updated-desc",type:ISSUE,first:15){...kprs}
mine:search(query:"is:pr author:@me repo:%(repo)s sort:updated-desc",type:ISSUE,first:15){...kprs}
user(login:"%(who)s"){avatarUrl(size:96)}""" % {"who": KARLO, "repo": KARLO_REPO}
KARLO_FRAGMENT = """fragment kprs on SearchResultItemConnection{nodes{... on PullRequest{
number title url state isDraft createdAt updatedAt mergedAt additions deletions changedFiles mergeable author{login} mergedBy{login}
latestOpinionatedReviews(first:5){nodes{id state submittedAt author{login}}}
timelineItems(last:3,itemTypes:[CLOSED_EVENT]){nodes{... on ClosedEvent{id createdAt actor{login}}}}
ready:timelineItems(last:1,itemTypes:[READY_FOR_REVIEW_EVENT]){nodes{... on ReadyForReviewEvent{createdAt}}}
commits(last:1){nodes{commit{oid statusCheckRollup{state contexts(first:1){totalCount checkRunCountsByState{state count} statusContextCountsByState{state count}}}}}}}}}"""
# The list of the pull requests and what Karlo did in ONE question (one request of the GitHub limit), so that the number of questions does not change.
COMBINED = QUERY.replace("{...prs}}\nfragment prs", "{...prs}\n" + KARLO_FIELDS + "}\nfragment prs", 1) + "\n" + KARLO_FRAGMENT
assert COMBINED != QUERY + "\n" + KARLO_FRAGMENT
# What Karlo does -> the kind of the card and the words of its title.
KARLO_KINDS = {"open": ("karloopen", "otvoren"), "merged": ("karlomerged", "spojen"), "approved": ("karloapproved", "odobren"),
               "changes": ("karlochanges", "traži izmjene"), "closed": ("karloclosed", "zatvoren")}
AVATAR_HOST, AVATAR_MAX, AVATAR_TTL, AVATAR_RETRY = "avatars.githubusercontent.com", 1 << 20, 7 * 86400, 600  # only this host; bytes; s before it is fetched anew; s before it is tried again
SETTLE_RETRY = 300  # s before a pull request whose state GitHub did not tell is asked about again
SETTLE_OPEN = 3600  # s before a pull request that GitHub said is still open (and is on no list) is asked about again: it may be merged by now
TRAIL_MAX = 20  # rows of the trail: the last twenty pull requests
TRAIL_KINDS = tuple(k for k, _ in KARLO_KINDS.values()) + ("prconf", "mainok", "mainfail", "linearnew", "linearcomment")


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


def repo_slug(url):
    parts = str(url or "").split("/")
    return "%s/%s" % (parts[3], parts[4]) if len(parts) > 4 else ""


def repo_of(url):
    return repo_slug(url).partition("/")[2]


def check_counts(rollup):
    """(finished, all, failed) checks of a commit, from both kinds (check runs and statuses); (0, 0, 0) when GitHub does not say."""
    c = (rollup or {}).get("contexts") or {}
    by = [x for k in ("checkRunCountsByState", "statusContextCountsByState") for x in (c.get(k) or []) if isinstance(x, dict)]
    count = lambda x: x.get("count") if isinstance(x.get("count"), int) else 0
    total = sum(count(x) for x in by) or (c.get("totalCount") if isinstance(c.get("totalCount"), int) else 0)
    failed = sum(count(x) for x in by if x.get("state") in FAILED or x.get("state") == "ERROR")  # "ERROR": a status, not a check run
    return max(0, total - sum(count(x) for x in by if x.get("state") in RUNNING)) if by else 0, total, failed


def pr_checks(node, commit):
    """What both readings say of a pull request's checks and conflict. check is "" right after a push; conflict None: GitHub does not know yet."""
    rollup = commit.get("statusCheckRollup") or {}
    done, total, failed = check_counts(rollup)
    return {"check": KINDS.get(rollup.get("state"), ""), "done": done, "total": total, "failed": failed, "conflict": {"CONFLICTING": True, "MERGEABLE": False}.get(node.get("mergeable"))}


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


def graphql(query, own=()):
    """GitHub's answer to one question as it came (a dict), or None when it did not answer or gh is not installed. An answer with errors is
    believed only when every error points (its "path") at one of the fields in `own`: those the caller has to cope with itself. gh ends with
    a code that is not 0 whenever there are errors, and the answer is still on stdout."""
    if shutil.which("gh") is None:
        return None
    try:
        p = subprocess.run(["timeout", "20", "gh", "api", "graphql", "-f", "query=" + query], capture_output=True, text=True, timeout=25, cwd="/tmp",
                           stdin=subprocess.DEVNULL)  # stdin is the island's
        d = json.loads(p.stdout)
        if not isinstance(d, dict):
            return None
        errors = d.get("errors")
        if errors:
            only = lambda e: isinstance(e, dict) and isinstance(e.get("path"), list) and e["path"] and e["path"][0] in own
            return d if own and isinstance(errors, list) and all(only(e) for e in errors) and isinstance(d.get("data"), dict) else None
        return None if p.returncode else d
    except Exception:
        return None


def parse_prs(d):
    """[pull requests], the last changed first, or None when the answer is not there or not whole.
    "author" is empty for Damir's own."""
    try:
        mine, others = d["data"]["search"]["nodes"], (d["data"].get("others") or {}).get("nodes") or []
        out = []
        for n, own in [(n, True) for n in mine] + [(n, False) for n in others]:
            commit = n["commits"]["nodes"][0]["commit"] if n.get("commits", {}).get("nodes") else {}
            threads = [t for t in ((n.get("reviewThreads") or {}).get("nodes") or []) if isinstance(t, dict)]
            if re.fullmatch(URL, str(n.get("url"))):
                out.append({"url": n["url"], "number": int(n["number"]), "text": clip(n.get("title")), "oid": str(commit.get("oid")),
                            "branch": clip(n.get("headRefName"), HEAD_MAX), **pr_checks(n, commit), "draft": n.get("isDraft") is True,
                            "comments": sum(1 for t in threads if t.get("isResolved") is False), "updated": epoch(n.get("updatedAt")), "created": epoch(n.get("createdAt")),
                            "author": "" if own else clip((n.get("author") or {}).get("login") or "?", 40)})
        return sorted(out, key=lambda p: -p["updated"])
    except Exception:
        return None


def fetch_news_heads():
    """(the open pull requests, what Karlo did, the branches of Damir's pull requests) from ONE question to GitHub: (None, None, None) when it did not
    answer; the second is None when that part of the answer is not whole. The list of the pull requests is never held back by Karlo's part."""
    d = graphql(COMBINED, KARLO_ALIASES)
    return parse_prs(d), parse_karlo(d), parse_heads(d)


# Otok 1.80.0: Damir's Linear tasks (read only until 1.82.0: then the state and the priority can be written, never anything else). Asked every LINEAR_EVERY s and when the overview opens, but never
# twice within LINEAR_MIN s. Otok 1.81.0: straight from Linear's API. A reading that fails (no key, key refused, limit, no network, answer not whole) is no
# empty list: the last list stays, with the time it was read, and the reason is told ("why").
LINEAR_EVERY, LINEAR_MIN, LINEAR_WAIT, LINEAR_MAX = 120, 60, 15, 100
LINEAR_SLOW = 600  # s between two questions while there is no key or Linear refuses it (the overview opening asks anyway)
LINEAR_API = "https://api.linear.app/graphql"
LINEAR_BYTES, LINEAR_PAGE, LINEAR_PAGES, SECRET_WAIT = 8 << 20, 50, 6, 10  # bytes of an answer; comments and history entries per page; pages at most; s for the keyring
LINEAR_WHY = ("nokey", "refused", "limited", "network")
LINEAR_ID = r"[A-Z][A-Z0-9]{0,9}-[0-9]{1,6}"
LINEAR_DONE = ("completed", "canceled", "cancelled", "duplicate")  # a finished task is nothing to start
HEAD_MAX = 200
LINEAR_KINDS = ("linearnew", "linearcomment")  # what a Linear card says: a new task, a comment of somebody else
LINEAR_DETAILS, LINEAR_DETAIL_WAIT, LINEAR_RETRY, LINEAR_KEEP, LINEAR_FLOOD = 4, 20, 60, 500, 50  # tasks asked about at once; s to wait for one; s before a task that failed is asked again; event ids remembered; events told at once
TRAIL_LINEAR_MAX = 10  # rows of the trail that are Linear's: they never push a pull request out of the twenty of TRAIL_MAX, nor the other way round
LINEAR_LIST = """query($n:Int!){issues(first:$n,orderBy:updatedAt,filter:{assignee:{isMe:{eq:true}},state:{type:{nin:["completed","canceled","duplicate"]}}}){
nodes{identifier title url branchName priority updatedAt state{id name type} team{id key} assignee{id}}}}"""
# Otok 1.82.0: the states of the teams, a task as it is now (before and after a write), and the only thing ever written: the state or the priority of a task.
LINEAR_STATES = """query{teams(first:50){nodes{id states(first:100){nodes{id name type color position} pageInfo{hasNextPage}}} pageInfo{hasNextPage}}}"""
LINEAR_NOW = """query($id:String!){viewer{id} issue(id:$id){id identifier priority state{id name type} team{id} assignee{id}}}"""
LINEAR_WRITE = """mutation($id:String!,$input:IssueUpdateInput!){issueUpdate(id:$id,input:$input){success issue{id identifier priority state{id name type} team{id} assignee{id}}}}"""
LINEAR_TYPES = ("triage", "backlog", "unstarted", "started", "completed", "canceled", "cancelled", "duplicate")  # the order of the states of a team
LINEAR_OFFERED = ("backlog", "unstarted", "started", "completed")  # what the island offers: no Triage (only back into it), no Canceled or Duplicate (only in Linear)
LINEAR_NOT_TO = ("canceled", "cancelled", "duplicate")  # a task is never written into these
LINEAR_OP, LINEAR_CMD_MAX, LINEAR_OPS_KEEP, LINEAR_OPS_MAX = r"[A-Za-z0-9_.:-]{1,64}", 1000, 30, 500  # a mark; bytes of a command; s a result stays in the output; marks remembered
LINEAR_DONE_HOLD, LINEAR_OWN, LINEAR_STATES_EVERY = 10, 120, 300  # s a task moved to Done stays on the list (6 s of "Vrati" and a reserve); s a task is "his own doing" for the watch; s between two readings of the states
# The details of one task. Comments and history come newest first, a page at a time (LINEAR_PAGE); the two switches ask for one of them alone on a later page.
LINEAR_ISSUE = """query($id:String!,$c:Boolean!,$h:Boolean!,$ca:String,$ha:String,$n:Int!){issue(id:$id){
identifier title url priority createdAt updatedAt state{name type} team{key} creator{id name displayName} assignee{id name displayName}
comments(first:$n,after:$ca,orderBy:createdAt) @include(if:$c){nodes{id body createdAt user{id name displayName}} pageInfo{hasNextPage endCursor}}
history(first:$n,after:$ha,orderBy:createdAt) @include(if:$h){nodes{id createdAt actor{id name displayName} fromAssignee{id displayName} toAssignee{id displayName}} pageInfo{hasNextPage endCursor}}}}"""

# Otok 1.83.0: the details of one task the island shows (its description, how many comments, the pictures of the description), asked only when Damir opens it.
LINEAR_DETAIL = """query($id:String!){issue(id:$id){identifier updatedAt description comments(first:50){nodes{id} pageInfo{hasNextPage}}}}"""
LINEAR_UPLOADS = "https://uploads.linear.app/"  # the only place a picture is fetched from (with the key, which Linear asks for there too)
LINEAR_DESC, LINEAR_PICS, LINEAR_PIC_BYTES, LINEAR_PIC_WAIT, LINEAR_DETAIL_KEEP = 4000, 8, 2 << 20, 15, 20  # characters of a description; pictures; bytes of one; s for one; tasks kept
LINEAR_PIC_TYPES = {"image/png": "png", "image/jpeg": "jpg", "image/gif": "gif", "image/webp": "webp"}


class LinearError(Exception):
    """A reading of Linear that did not work: why (one of LINEAR_WHY) and how many seconds Linear wants to be left alone. It carries nothing else, never the key."""

    def __init__(self, why, wait=0):
        super().__init__(why)
        self.why, self.wait = why, wait


class LinearGate:
    """What the readings of Linear share: the key (in memory only, asked of the keyring when there is none) and the time before which Linear is not asked again."""

    def __init__(self):
        self.lock, self.key, self.until = threading.Lock(), None, 0.0


GATE = LinearGate()


class NoRedirect(urllib.request.HTTPRedirectHandler):
    """Linear never sends the key anywhere else: a redirect is no answer."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def linear_opener():
    return urllib.request.build_opener(NoRedirect)


def linear_key():
    """The key of Linear from the keyring (`secret-tool lookup service otok account linear`), kept in memory only. LinearError("nokey") when there is none
    or the keyring does not give it (locked, no answer in SECRET_WAIT s, no secret-tool): it is asked again the next time, never remembered as "none"."""
    with GATE.lock:
        if GATE.key:
            return GATE.key
    try:
        p = subprocess.run(["secret-tool", "lookup", "service", "otok", "account", "linear"], capture_output=True, text=True, timeout=SECRET_WAIT, cwd="/tmp",
                           stdin=subprocess.DEVNULL)
        key = p.stdout.strip() if p.returncode == 0 else ""
    except Exception:
        key = ""
    if not re.fullmatch(r"[\x21-\x7e]{8,512}", key):  # a header value that cannot break the header
        raise LinearError("nokey")
    with GATE.lock:
        GATE.key = key
    return key


def linear_errors(errors, write=False):
    """"refused", "limited" or "" for the errors of an answer, by what Linear says in `extensions`. For a write also "readonly": the key is good but may not do this
    (forbidden, or the words of the message; what Linear says for a key without the right to write is not in its documentation, so this is a guess)."""
    out = ""
    for e in errors if isinstance(errors, list) else []:
        ext = e.get("extensions") if isinstance(e, dict) and isinstance(e.get("extensions"), dict) else {}
        what = ("%s %s" % (ext.get("code"), ext.get("type"))).lower()
        if "ratelimit" in what.replace("_", "").replace(" ", ""):
            return "limited"
        if "auth" in what:
            out = "refused"
        elif "forbidden" in what or (write and re.search(r"permission|scope|not allowed|insufficient", str(e.get("message") if isinstance(e, dict) else "").lower())):
            out = out or ("readonly" if write else "refused")
    return out


def linear_wait(headers):
    """Seconds Linear wants to be left alone, from Retry-After (seconds) or when the limit renews; at least 1, at most an hour, LINEAR_EVERY when it does not say."""
    try:
        v = headers.get("Retry-After")
        if v is not None and re.fullmatch(r"[0-9]{1,6}", str(v).strip()):
            return min(max(int(v), 1), 3600)
        for k in ("X-RateLimit-Requests-Reset", "X-RateLimit-Complexity-Reset"):
            r = headers.get(k)
            if r is not None and re.fullmatch(r"[0-9]{10,16}", str(r).strip()):
                return min(max(int(r) / 1000 - time.time(), 1), 3600)
    except Exception:
        pass
    return LINEAR_EVERY


def linear_call(query, variables, wait=None):
    """The `data` of Linear's answer to a query. A reading: whatever is not a `query` is refused here, so that a reading can never send a mutation (linear_write is the
    only way to write)."""
    if not re.match(r"\s*query\b", str(query)):
        raise LinearError("failed")
    return linear_post(query, variables, wait)


def linear_post(query, variables, wait=None, write=False):
    """The `data` of Linear's answer (the transport of the readings and of the one write). The key goes into the header Authorization and nowhere else, to LINEAR_API
    only. LinearError otherwise; an answer with `errors` is a failure, whatever else is in it. A write is also told apart: "readonly" (the key may not write: it stays),
    "failed" (Linear answered and did not do it), and "network" is then an outcome that is not known (the answer did not come or is not whole)."""
    left = GATE.until - time.monotonic()
    if left > 0:
        raise LinearError("limited", left)
    key = linear_key()
    req = urllib.request.Request(LINEAR_API, data=json.dumps({"query": query, "variables": variables}).encode(), method="POST",
                                 headers={"Authorization": key, "Content-Type": "application/json", "Accept": "application/json", "User-Agent": "otok"})
    del key
    try:
        with linear_opener().open(req, timeout=wait or LINEAR_WAIT) as r:
            status, raw, headers = r.status, r.read(LINEAR_BYTES + 1), r.headers
    except urllib.error.HTTPError as e:  # also a redirect, which NoRedirect leaves as it is
        try:
            status, raw, headers = e.code, e.read(LINEAR_BYTES + 1), e.headers
        except Exception:
            status, raw, headers = e.code, b"", e.headers
        finally:
            e.close()
    except Exception:
        raise LinearError("network") from None
    del req
    try:
        d = json.loads(raw) if 0 < len(raw) <= LINEAR_BYTES else None
    except ValueError:
        d = None
    errors = d.get("errors") if isinstance(d, dict) else None
    why = linear_errors(errors, write)
    if status == 401 or why == "refused" or (status == 403 and not write):
        with GATE.lock:
            GATE.key = None  # the next try asks the keyring again: the key may have been changed
        raise LinearError("refused")
    if write and (status == 403 or why == "readonly"):
        raise LinearError("readonly")  # the key is good, it only may not write: it stays, and so does the reading
    if status == 429 or why == "limited":
        w = linear_wait(headers)
        GATE.until = time.monotonic() + w
        raise LinearError("limited", w)
    if write and errors and status in (200, 400) and isinstance(d, dict) and not (d.get("data") or {}).get("issueUpdate"):
        raise LinearError("failed")
    if status != 200 or not isinstance(d, dict) or errors or not isinstance(d.get("data"), dict):
        raise LinearError("network")
    return d["data"]


def linear_ref(v):
    """An id of Linear (a user), only when it looks like one: letters, digits and dashes."""
    return str(v) if isinstance(v, str) and re.fullmatch(r"[A-Za-z0-9_-]{1,64}", v) else ""


def linear_url(u, ident):
    """The address of a task, only when it is https://linear.app/<workspace>/issue/<identifier>[/<slug>] and says the identifier it is for."""
    m = re.fullmatch(r"https://linear\.app/([A-Za-z0-9_-]{1,64})/issue/(" + LINEAR_ID + r")(?:/[A-Za-z0-9._~%-]{0,200})?", str(u or ""))
    return str(u) if m and m.group(2).lower() == ident.lower() else ""


def linear_branch(v):
    """A git branch name of a task, or "" when missing or unsafe (spaces, control chars, leading dash, '..' or git ref metachars)."""
    if not isinstance(v, str):
        return ""
    b = v.strip()
    if not b or len(b) > HEAD_MAX or b.startswith("-") or ".." in b or re.search(r"[\x00-\x20\x7f~^:?*\[\\]", b):
        return ""
    return b


def title_text(v, n=160):
    """A title of Linear (also the name of a state and a team): control, invisible and direction-turning characters gone, runs of blanks one, cut to n.
    Markdown stays as it is. A zero width joiner stays between two emoji, so that a compound one (a person at a computer) is not broken."""
    t = str(v or "")

    def emoji(c):
        return unicodedata.category(c) in ("So", "Sk") or c == "\ufe0f"

    out = []
    for i, c in enumerate(t):
        join = c == "\u200d" and 0 < i < len(t) - 1 and emoji(t[i - 1]) and emoji(t[i + 1])
        out.append(" " if not join and unicodedata.category(c) in ("Cf", "Zl", "Zp") else c)
    return clip("".join(out), n)


def linear_space(url):
    """The workspace a task is in (the first part of its address, lower case), "" when the address is none: the id of Damir is the id of one workspace."""
    m = re.match(r"https://linear\.app/([A-Za-z0-9_-]{1,64})/issue/", str(url or ""))
    return m.group(1).lower() if m else ""


def task_order(t):
    """Most urgent first (none last), then the newer number."""
    return (t["priority"] == 0, t["priority"], -t["number"])


def parse_linear(d):
    """The answer to the list of tasks, in the shape of Orca's `linear list` (fetch_linear puts Linear's own into it) -> [{"id", "number", "title", "url", "team", "state" (type), "stateName", "priority" (0 to 4), "updated" (s), "assignee" (id, "" when not told)}], most urgent
    first, then the newer number; None when the answer is not whole (not ok, no list). The title is somebody else's text: it is only cleaned here
    (control characters and runs of blanks), and every later use takes it as plain text. A task that is not valid is left out, not the list."""
    try:
        if not isinstance(d, dict) or d.get("ok") is False:
            return None
        res = d.get("result")
        box = res if "result" in d else d  # the list and its words stand together, in "result" or at the top
        raw = box.get("issues") if isinstance(box, dict) else None
        if not isinstance(raw, list):
            return None
        # Cut short (truncated, partial, an error of a workspace): the last list stays. "hasMore" alone only says that the page was full: what is there is real,
        # and a list that waits for a "whole" answer that never comes would freeze for good.
        for m in (box, d.get("meta"), box.get("meta")):
            if isinstance(m, dict) and (m.get("truncated") is True or m.get("partial") is True or m.get("workspaceErrors")):
                return None
        out, seen = [], set()
        for i in raw:
            if not isinstance(i, dict):
                continue
            ident = str(i.get("identifier") or "")
            if not re.fullmatch(LINEAR_ID, ident) or ident in seen:
                continue
            state, team = i.get("state") if isinstance(i.get("state"), dict) else {}, i.get("team") if isinstance(i.get("team"), dict) else {}
            if str(state.get("type") or "").lower() in LINEAR_DONE:
                continue
            pr = i.get("priority")
            seen.add(ident)
            out.append({"id": ident, "number": int(ident.rsplit("-", 1)[1]), "title": title_text(i.get("title")), "url": linear_url(i.get("url"), ident),
                        "branchName": linear_branch(i.get("branchName")),
                        "team": title_text(team.get("key") or ident.rsplit("-", 1)[0], 10), "teamId": linear_ref(team.get("id")), "state": clip(state.get("type"), 20).lower(),
                        "stateId": linear_ref(state.get("id")), "stateName": title_text(state.get("name"), 40), "priority": pr if isinstance(pr, int) and not isinstance(pr, bool) and 0 <= pr <= 4 else 0,
                        "updated": epoch(i.get("updatedAt")), "assignee": linear_ref((i.get("assignee") or {}).get("id") if isinstance(i.get("assignee"), dict) else None)})
        out.sort(key=task_order)
        return out[:LINEAR_MAX]
    except Exception:
        return None


def fetch_linear():
    """parse_linear of Linear's answer: the open tasks assigned to the owner of the key. LinearError when there is no key, it is refused, Linear says wait,
    there is no answer or it is not whole. `issues` is asked for LINEAR_MAX; a longer list is cut as it always was."""
    nodes = (linear_call(LINEAR_LIST, {"n": LINEAR_MAX}).get("issues") or {}).get("nodes")
    got = parse_linear({"ok": True, "result": {"issues": nodes}}) if isinstance(nodes, list) else None
    if got is None:
        raise LinearError("network")
    return got


def parse_states(d):
    """The answer about the teams -> {team id: [{"id", "name", "type", "color", "position"}]}, each team in the order backlog to completed (then Canceled and the like)
    and by position; None when the answer is not whole (a page that is cut, a shape that is not the one)."""
    try:
        teams = d["teams"]
        if teams["pageInfo"]["hasNextPage"]:
            return None
        out = {}
        for t in teams["nodes"]:
            tid, st = linear_ref(t["id"]), t["states"]
            if not tid or st["pageInfo"]["hasNextPage"]:
                return None
            rows = []
            for s in st["nodes"]:
                sid, typ, pos, col = linear_ref(s.get("id")), clip(s.get("type"), 20).lower(), s.get("position"), str(s.get("color") or "")
                if sid and typ:
                    rows.append({"id": sid, "name": title_text(s.get("name"), 40), "type": typ, "color": col if re.fullmatch(r"#[0-9a-fA-F]{6}", col) else "",
                                 "position": float(pos) if isinstance(pos, (int, float)) and not isinstance(pos, bool) else 0.0})
            out[tid] = sorted(rows, key=lambda r: (LINEAR_TYPES.index(r["type"]) if r["type"] in LINEAR_TYPES else len(LINEAR_TYPES), r["position"]))
        return out
    except Exception:
        return None


def offered(states):
    """What the island offers per team: the states from backlog to completed, without their position."""
    return {t: [{k: s[k] for k in ("id", "name", "type", "color")} for s in rows if s["type"] in LINEAR_OFFERED] for t, rows in states.items()}


def fetch_linear_states():
    """parse_states of Linear's answer; LinearError when there is none or it is not whole."""
    got = parse_states(linear_call(LINEAR_STATES, {}))
    if got is None:
        raise LinearError("network")
    return got


def parse_now(d, ident=None):
    """A task as Linear holds it ({"issue", "viewer"} of LINEAR_NOW, or only the issue of a write) -> {"cur": {"stateId", "state" (type), "stateName", "priority"},
    "id" (the id that issueUpdate takes), "team", "mine"}; None when it is not whole or is another task."""
    try:
        i = d["issue"]
        state, who, pr = i["state"], i.get("assignee"), i["priority"]
        if (ident is not None and i.get("identifier") != ident) or not isinstance(pr, int) or isinstance(pr, bool) or not 0 <= pr <= 4:
            return None
        cur = {"stateId": linear_ref(state["id"]), "state": clip(state.get("type"), 20).lower(), "stateName": title_text(state.get("name"), 40), "priority": pr}
        uid, team, me = linear_ref(i["id"]), linear_ref(i["team"]["id"]), linear_ref((d.get("viewer") or {}).get("id"))
        if not (cur["stateId"] and uid and team):
            return None
        return {"cur": cur, "id": uid, "team": team, "mine": bool(me) and isinstance(who, dict) and linear_ref(who.get("id")) == me}
    except Exception:
        return None


def linear_write(uid, field, to):
    """The one write of the whole file: issueUpdate (LINEAR_WRITE) with exactly one of stateId or priority (an integer 0 to 4; a bool is no number), always as variables,
    the ids only when they look like ids, never a word of a task. Nothing is sent for anything else (LinearError("failed")). -> parse_now of the task as Linear answers.
    LinearError: "readonly", "refused", "limited", "failed" (Linear did not do it), "network" (the answer did not come or is not whole: not known whether it was done)."""
    if not linear_ref(uid):
        raise LinearError("failed")
    if field == "state" and linear_ref(to):
        inp = {"stateId": to}
    elif field == "priority" and isinstance(to, int) and not isinstance(to, bool) and 0 <= to <= 4:
        inp = {"priority": to}
    else:
        raise LinearError("failed")
    u = linear_post(LINEAR_WRITE, {"id": uid, "input": inp}, LINEAR_WAIT, write=True).get("issueUpdate")
    if not isinstance(u, dict) or u.get("success") is not True:
        raise LinearError("failed")
    got = parse_now({"issue": u.get("issue")})
    if got is None:
        raise LinearError("network")
    return got


def linear_set(c, states):
    """Does one command of the island (linear_cmd) -> (result, cur): result one of busy's ends: "ok", "changed" (the task is not his any more or the field is not what
    was seen: nothing is written), "failed" (a state that is not of the team of the task, or is Canceled or Duplicate: nothing is written), "readonly", "refused",
    "limited", "nokey", "network"; cur: the state and the priority as Linear really holds them when that is known, else None. It reads first, writes once and never
    again: when the answer to the write does not come, it reads the task and says what is there ("ok" when it was done, "network" when not, "changed" when it is
    something else), and when that fails too, "network" and no claim."""
    ident, field, to, seen = c["id"], c["field"], c["to"], c["seen"]
    key = "stateId" if field == "state" else "priority"
    try:
        now = parse_now(linear_call(LINEAR_NOW, {"id": ident}, LINEAR_WAIT), ident)
    except LinearError as e:
        return (e.why if e.why in LINEAR_WHY else "network"), None
    if now is None:
        return "network", None
    cur = now["cur"]
    if not now["mine"] or cur[key] != seen:
        return "changed", cur
    if field == "state":
        s = next((x for x in states.get(now["team"], ()) if x["id"] == to), None)
        if s is None or s["type"] in LINEAR_NOT_TO:
            return "failed", cur
    if to == seen:
        return "ok", cur
    try:
        got = linear_write(now["id"], field, to)
    except LinearError as e:
        if e.why != "network":
            return e.why, cur
        got = None
    except Exception:
        got = None
    if got is not None:
        return ("ok" if got["cur"][key] == to else "failed"), got["cur"]
    try:
        back = parse_now(linear_call(LINEAR_NOW, {"id": ident}, LINEAR_WAIT), ident)
    except Exception:
        back = None
    if back is None:
        return "network", None
    now = back["cur"]
    return ("ok" if now[key] == to else "network" if now[key] == seen else "changed"), now


def linear_cmd(c):
    """The command of the island as it was sent ({"op", "id", "field", "to", "seen"}) or None when it is not exactly that: a mark of the allowed characters, the identifier
    of a task, `state` with two ids or `priority` with two integers 0 to 4."""
    if not isinstance(c, dict):
        return None
    op, ident, field, to, seen = (c.get(k) for k in ("op", "id", "field", "to", "seen"))
    if not (isinstance(op, str) and re.fullmatch(LINEAR_OP, op) and isinstance(ident, str) and re.fullmatch(LINEAR_ID, ident)):
        return None
    if field == "state":
        ok = bool(linear_ref(to)) and bool(linear_ref(seen))
    elif field == "priority":
        ok = all(isinstance(v, int) and not isinstance(v, bool) and 0 <= v <= 4 for v in (to, seen))
    else:
        ok = False
    return {"op": op, "id": ident, "field": field, "to": to, "seen": seen} if ok else None


def parse_heads(d):
    """The branches of Damir's pull requests from the answer of GitHub -> {"open": [(branch, url)], "merged": [(branch, url)]}, or None when it is not there.
    They only mark a Linear task; the merged ones are on no list and tell nobody anything."""
    try:
        data = d["data"]
        got = lambda nodes: [(clip(n.get("headRefName"), HEAD_MAX), n["url"]) for n in (nodes or []) if isinstance(n, dict) and n.get("headRefName") and re.fullmatch(URL, str(n.get("url")))]
        # "merged": None when that query failed (not known, which is not none): take_heads keeps the last ones then.
        return {"open": got((data.get("search") or {}).get("nodes")), "merged": got(data["merged"].get("nodes")) if isinstance(data.get("merged"), dict) else None}
    except Exception:
        return None


def head_has(head, ident):
    """Whether a branch name carries a task identifier as a whole: damir/h-102-x is H-102, but not H-10."""
    return re.search(r"(?<![a-z0-9])" + re.escape(ident.lower()) + r"(?![0-9])", str(head).lower()) is not None


def task_pr(ident, heads):
    """{"url", "kind": "open"|"merged"} of the pull request that a task has, or None. An open one wins over a merged one."""
    for kind in ("open", "merged"):
        for head, url in (heads or {}).get(kind) or ():
            if head_has(head, ident):
                return {"url": url, "kind": kind}
    return None


class Linear:
    """The Linear tasks: asked in a thread of their own (`ask` starts the question and gives its future), never behind anything else.
    A future that ends with LinearError (or anything else, or None) is a failed reading: the list and its time stay, `why` says why (LINEAR_WHY; "" after a good one)."""

    def __init__(self, ask, saved=None, ask_states=None):
        saved = saved if isinstance(saved, dict) else {}
        self.ask, self.future, self.asked_at, self.next_at = ask, None, 0.0, 0.0
        # 1.82.0: the states of the teams (read apart: the list never waits for them), what a write found out (pending: ident -> {at, task, fields, until}) and the wish to read again
        self.ask_states, self.states, self.states_future, self.states_next = ask_states, {}, None, 0.0
        self.pending, self.again, self.blocked = {}, False, 0.0
        self.writing = set()  # the tasks a write is queued or going for (LinearWrites tells): a held Done is not let go of meanwhile
        self.issues = [t for t in (saved.get("issues") or []) if isinstance(t, dict) and re.fullmatch(LINEAR_ID, str(t.get("id")))][:LINEAR_MAX]
        self.at = float(saved["at"]) if isinstance(saved.get("at"), (int, float)) and not isinstance(saved.get("at"), bool) else 0.0  # s since 1970 of the last good reading
        self.heads = None
        self.why = ""
        self.reads = 0  # how many good readings this process has had: LinearWatch looks at a reading once

    def poke(self, mono):
        """The overview opened: asked now, unless it was asked a moment ago."""
        if self.future is None:
            self.next_at = min(self.next_at, max(mono, self.asked_at + LINEAR_MIN))

    def update(self, mono, now):
        """Takes the answer that came, asks when it is time. True when what is held changed."""
        changed = False
        if self.future is not None and self.future.done():
            wait = 0
            try:
                got = self.future.result()
                why = "" if got is not None else "network"
            except LinearError as e:
                got, why, wait = None, e.why if e.why in LINEAR_WHY else "network", e.wait
            except Exception:
                got, why = None, "network"
            self.future = None
            changed = why != self.why
            self.why = why
            if got is not None:
                got = self.merge(got, self.asked_at, mono)
                changed = changed or got != self.issues
                self.issues, self.at = got, now
                self.reads += 1
                self.blocked = 0.0
            elif why in ("nokey", "refused"):
                self.next_at = mono + LINEAR_SLOW  # no use asking every two minutes; the overview opening asks anyway (poke)
            elif why == "limited":
                self.next_at = self.blocked = mono + max(wait, LINEAR_EVERY)
            if self.again:
                self.again = False
                if why in ("", "network"):
                    self.next_at = 0.0  # a write was done while this was asked: read again at once
        changed = self.expire(mono) or changed
        if self.states_future is not None and self.states_future.done():
            try:
                got_states = self.states_future.result()
            except Exception:
                got_states = None
            self.states_future = None
            if isinstance(got_states, dict):
                changed = changed or got_states != self.states
                self.states, self.states_next = got_states, mono + LINEAR_STATES_EVERY
            else:
                self.states_next = mono + LINEAR_RETRY  # the list works without them
        if self.ask_states and self.states_future is None and self.reads and not self.why and mono >= self.states_next:
            self.states_future = self.ask_states()
        if self.future is None and mono >= self.next_at:
            self.future, self.asked_at, self.next_at = self.ask(), mono, mono + LINEAR_EVERY
        return changed

    def note(self, ident, cur, mono, read=True):
        """What a write found out about a task: its state and priority as Linear holds them now (`cur`, as linear_set gives it). Shown at once and kept against a reading that
        began earlier. Done is kept on the list for LINEAR_DONE_HOLD s (the time of "Vrati"), whatever the readings say; Canceled and the like are not kept. Then (`read`) read again at once."""
        task = next((t for t in self.issues if t["id"] == ident), None)
        if task is None:
            return
        if cur["state"] in LINEAR_DONE and cur["state"] != "completed":
            self.issues = [t for t in self.issues if t["id"] != ident]
            self.pending.pop(ident, None)
        else:
            new = dict(task, **cur)
            self.pending[ident] = {"at": mono, "task": new, "fields": dict(cur), "until": mono + LINEAR_DONE_HOLD if cur["state"] == "completed" else None}
            self.issues = sorted([new if t["id"] == ident else t for t in self.issues], key=task_order)
        if read:
            self.refresh(mono)

    def refresh(self, mono):
        """Read at once, whatever LINEAR_MIN says, but not while Linear says wait."""
        if mono < self.blocked or time.monotonic() < GATE.until:
            return
        if self.future is None:
            self.next_at = 0.0
        else:
            self.again = True

    def merge(self, got, started, mono):
        """A reading (begun at `started`) with what the writes know: a task written to after it began has the value that was written, not the one it saw, also when it is not
        in it; a task moved to Done stays while it is held."""
        if not self.pending:
            return got
        out = {t["id"]: t for t in got}
        for ident, p in list(self.pending.items()):
            held = p["until"] is not None and mono < p["until"]
            if not held and not started < p["at"]:
                del self.pending[ident]
            elif held or ident not in out:
                out[ident] = p["task"]
            else:
                out[ident] = dict(out[ident], **p["fields"])
        return sorted(out.values(), key=task_order)[:LINEAR_MAX]

    def expire(self, mono):
        """Lets go of what was held for too long; True when a task left the list."""
        gone, left = [i for i, p in self.pending.items() if i not in self.writing and ((p["until"] is not None and mono >= p["until"]) or (p["until"] is None and mono - p["at"] > LINEAR_OWN))], False
        for i in gone:
            if self.pending.pop(i)["until"] is not None:
                self.issues, left = [t for t in self.issues if t["id"] != i], True
        return left

    def take_heads(self, heads):
        if heads is not None:
            self.heads = dict(heads, merged=heads["merged"] if heads.get("merged") is not None else (self.heads or {}).get("merged") or [])

    def state(self):
        return {"issues": self.issues, "at": self.at}

    def view(self):
        """What the overview gets: the tasks with the pull request each has, when they were read (ms; 0: never), why the last reading failed ("" when it did not), and
        the states each team offers."""
        return {"issues": [dict(t, pr=task_pr(t["id"], self.heads)) for t in self.issues], "at": int(self.at * 1000), "why": self.why, "states": offered(self.states)}


class LinearWrites:
    """The writes the island asks for (`linear set ...`): each in a thread of its own (`run(command, states)` gives its future of (result, cur), see linear_set), the writes
    for one task one after the other in the order they came, those for different tasks not waiting for each other. A mark is done once, ever (remembered, not saved);
    a line that is not right is nothing. What is done is told in `view()` for LINEAR_OPS_KEEP s: busy while it goes on, then the result."""

    def __init__(self, run, linear, own=None):
        self.run, self.linear, self.own = run, linear, own
        self.ops, self.queue, self.running, self.ended, self.told = [], [], {}, {}, {}  # told: the marks seen (a dict, for the order)

    def command(self, arg, mono, now):
        """One line `set {json}`."""
        if len(arg) > LINEAR_CMD_MAX:
            return
        try:
            c = linear_cmd(json.loads(arg))
        except Exception:
            return
        if c is None or c["op"] in self.told:
            return
        self.told[c["op"]] = None
        while len(self.told) > LINEAR_OPS_MAX:
            del self.told[next(iter(self.told))]
        op = dict(c, result="busy", at=int(now * 1000))
        self.ops.append(op)
        if any(t["id"] == c["id"] for t in self.linear.issues):
            self.queue.append(op)
            self.linear.writing.add(c["id"])
            if self.own:
                self.own(c["id"], mono)  # the watch: this is his own doing
        else:
            op["result"], self.ended[c["op"]] = "failed", mono

    def update(self, mono, now):
        """Takes what is done, starts what is next, lets go of old results. True when what `view` says changed."""
        changed = False
        for ident, (op, fut) in list(self.running.items()):
            if not fut.done():
                continue
            del self.running[ident]
            try:
                result, cur = fut.result()
            except Exception:
                result, cur = "failed", None
            op["result"], op["at"], self.ended[op["op"]], changed = result, int(now * 1000), mono, True
            if cur:
                self.linear.note(ident, cur, mono, result in ("ok", "changed"))
        for op in list(self.queue):
            if op["id"] not in self.running:
                self.queue.remove(op)
                self.running[op["id"]] = (op, self.run(dict(op), self.linear.states))
        for op in list(self.ops):
            if mono - self.ended.get(op["op"], mono) > LINEAR_OPS_KEEP:
                self.ops.remove(op)
                del self.ended[op["op"]]
                changed = True
        self.linear.writing = {o["id"] for o in self.queue} | set(self.running)
        return changed

    def busy(self):
        return bool(self.ops)

    def view(self):
        return [dict(o) for o in self.ops]


def desc_text(v, n=LINEAR_DESC):
    """The description of a task as plain text for the island (1.83.0): like plain_text, but the lines stay (a list item begins with "• ", at most one empty line
    between paragraphs) and the pictures are left out (they are shown apart). < and > stay as they are: the island shows it as plain text, never as markup."""
    s = str(v or "")[: n * 4]
    s = re.sub(r"!\[[^\]]*\]\([^)]*\)", "", s)
    s = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", s)
    s = re.sub(r"(?m)^[ \t]*```.*$", "", s)
    s = re.sub(r"(?m)^[ \t]{0,3}#{1,6}[ \t]+", "", s)
    s = re.sub(r"(?m)^[ \t]*>+[ \t]?", "", s)
    s = re.sub(r"(?m)^[ \t]*[-*+][ \t]+\[[ xX]\][ \t]+", "• ", s)
    s = re.sub(r"(?m)^[ \t]*[-*+][ \t]+", "• ", s)
    s = re.sub(r"\*\*|~~|`", "", s)
    s = re.sub(r"(?<!\w)[*_]+(?=\S)|(?<=\S)[*_]+(?!\w)", "", s)
    s = "".join(c if c == "\n" else " " if unicodedata.category(c) in ("Cc", "Cf", "Zl", "Zp") else c for c in s.replace("\r\n", "\n"))
    s = re.sub(r"\n{3,}", "\n\n", "\n".join(re.sub(r"\s+", " ", line).strip() for line in s.split("\n"))).strip()
    return s if len(s) <= n else s[: n - 1].rstrip() + "…"


def desc_pictures(v):
    """The addresses of the pictures in a description, in order and each once, only those on LINEAR_UPLOADS (anything else is never fetched)."""
    out = []
    for u in re.findall(r"!\[[^\]]*\]\((" + re.escape(LINEAR_UPLOADS) + r"[A-Za-z0-9/._-]{1,300})(?:\s+\"[^\"]*\")?\)", str(v or "")):
        if ".." not in u and u not in out:
            out.append(u)
    return out


def sniff(b):
    """The ending that the first bytes of a picture say, or ""."""
    if b.startswith(b"\x89PNG\r\n\x1a\n"):
        return "png"
    if b.startswith(b"\xff\xd8\xff"):
        return "jpg"
    if b.startswith(b"GIF8"):
        return "gif"
    return "webp" if b[:4] == b"RIFF" and b[8:12] == b"WEBP" else ""


def write_picture(path, body, prefix="tmp"):
    """A picture of the cache, written whole or not at all."""
    folder = os.path.dirname(path)
    os.makedirs(folder, mode=0o700, exist_ok=True)
    fd, tmp = tempfile.mkstemp(prefix=prefix, dir=folder)
    try:
        with os.fdopen(fd, "wb") as f:
            f.write(body)
        os.replace(tmp, path)
    except Exception:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def picture_kind(raw, ctype):
    """The ending of a picture when what came is one that the island shows (the type Linear says and the first bytes agree), else ""."""
    ext = LINEAR_PIC_TYPES.get(str(ctype or "").split(";")[0].strip().lower(), "")
    return ext if sniff(raw) == ext else ""


def fetch_linear_picture(url):
    """One picture of a description into ~/.cache/otok/linear/ (named by the address, so it is fetched once) -> its path, or None. Only from LINEAR_UPLOADS,
    with the key in the header and nowhere else, no redirect, at most LINEAR_PIC_BYTES, only PNG, JPEG, GIF or WebP."""
    if not str(url).startswith(LINEAR_UPLOADS) or ".." in url:
        return None
    folder = os.path.join(CACHE, "linear")
    name = hashlib.sha256(url.encode()).hexdigest()[:32]
    for ext in LINEAR_PIC_TYPES.values():
        if os.path.exists(os.path.join(folder, name + "." + ext)):
            return os.path.join(folder, name + "." + ext)
    req = urllib.request.Request(url, headers={"Authorization": linear_key(), "Accept": "image/*", "User-Agent": "otok"})
    try:
        with linear_opener().open(req, timeout=LINEAR_PIC_WAIT) as r:
            raw, ctype = (r.read(LINEAR_PIC_BYTES + 1), r.headers.get("Content-Type")) if r.status == 200 else (b"", "")
    except Exception:
        return None
    finally:
        del req
    ext = picture_kind(raw, ctype) if 0 < len(raw) <= LINEAR_PIC_BYTES else ""
    if not ext:
        return None
    path = os.path.join(folder, name + "." + ext)
    write_picture(path, raw)
    return path


def fetch_linear_detail(ident):
    """The details of one task for the island -> {"desc", "comments", "more" (more than fit one page), "pics": [paths], "picsAll", "updated"}; LinearError when Linear
    did not give them. A picture that cannot be fetched is left out; the others stay."""
    if not re.fullmatch(LINEAR_ID, str(ident)):
        raise LinearError("failed")
    iss = linear_call(LINEAR_DETAIL, {"id": ident}, LINEAR_DETAIL_WAIT).get("issue")
    if not isinstance(iss, dict) or str(iss.get("identifier")) != ident:
        raise LinearError("network")
    raw = iss.get("description") if isinstance(iss.get("description"), str) else ""
    com = iss.get("comments") if isinstance(iss.get("comments"), dict) else {}
    nodes = com.get("nodes") if isinstance(com.get("nodes"), list) else []
    urls, pics = desc_pictures(raw), []
    for u in urls[:LINEAR_PICS]:
        try:
            p = fetch_linear_picture(u)
        except Exception:
            p = None
        if p:
            pics.append(p)
    return {"desc": desc_text(raw), "comments": len(nodes), "more": (com.get("pageInfo") or {}).get("hasNextPage") is True, "pics": pics, "picsAll": len(urls),
            "updated": epoch(iss.get("updatedAt"))}


class LinearDetails:
    """Otok 1.83.0: the details of the tasks Damir opened in the overview (`linear detail <identifier>`), each asked in a thread of its own (`ask(ident)` gives its future).
    Asked again only when the list says the task changed since; kept for the last LINEAR_DETAIL_KEEP tasks opened. `view()`: {identifier: {"desc", "comments", "more",
    "pics", "picsAll", "updated", "why" ("" or LINEAR_WHY: why the last asking failed; what was there before stays), "busy"}}."""

    def __init__(self, ask):
        self.ask, self.got, self.asking = ask, {}, {}

    def command(self, ident, issues):
        t = next((t for t in issues if t["id"] == ident), None) if re.fullmatch(LINEAR_ID, ident) else None
        if t is None or ident in self.asking:
            return
        have = self.got.pop(ident, None)
        if have is not None:
            self.got[ident] = have  # the newest opened last
            if not have["why"] and max(have["updated"], have["seen"]) >= t["updated"]:
                return
        self.asking[ident] = self.ask(ident)
        self.got[ident] = dict(have or {"desc": "", "comments": 0, "more": False, "pics": [], "picsAll": 0, "updated": 0, "why": ""}, busy=True, seen=t["updated"])

    def update(self, issues):
        """Takes the answers that came; asks again for an opened task the list says changed. True when `view` changed."""
        changed = False
        for ident, fut in list(self.asking.items()):
            if not fut.done():
                continue
            del self.asking[ident]
            try:
                got = dict(fut.result(), why="", seen=self.got[ident]["seen"])
            except LinearError as e:
                got = dict(self.got.get(ident) or {}, why=e.why if e.why in LINEAR_WHY else "network")
            except Exception:
                got = dict(self.got.get(ident) or {}, why="network")
            self.got[ident], changed = dict(got, busy=False), True
        for t in issues:
            have = self.got.get(t["id"])
            if have is not None and not have["busy"] and not have["why"] and t["updated"] > max(have["updated"], have["seen"]):
                self.command(t["id"], issues)
                changed = True
        while len(self.got) > LINEAR_DETAIL_KEEP:
            old = next((k for k in self.got if k not in self.asking), None)
            if old is None:
                break  # all are still asked: none is dropped now
            del self.got[old]
        return changed

    def view(self):
        return {k: {f: x for f, x in v.items() if f != "seen"} for k, v in self.got.items()}


def plain_text(v, n=140):
    """Somebody else's text as plain text for a card: markdown reduced to its words (no pictures, links keep their words), control and invisible
    characters (also those that turn the direction of the text) gone, runs of blanks one, cut to n. It is only ever shown, never run."""
    s = str(v or "")[: max(n * 12, 2000)]  # cut first: the patterns below are quadratic on a long run of one character
    s = re.sub(r"!\[[^\]]*\]\([^)]*\)", " ", s)
    s = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", s)
    s = re.sub(r"```[A-Za-z0-9_+-]*", " ", s)
    s = re.sub(r"(?m)^\s{0,3}#{1,6}\s+", "", s)
    s = re.sub(r"(?m)^\s*>+\s?", "", s)
    s = re.sub(r"(?m)^\s*(?:[-*+]|[0-9]+\.)\s+", "", s)
    s = re.sub(r"\*\*|~~|`", "", s)
    s = re.sub(r"(?<!\w)[*_]+(?=\S)|(?<=\S)[*_]+(?!\w)", "", s)
    s = "".join(" " if unicodedata.category(c) in ("Cf", "Zl", "Zp") else c for c in s)
    return clip(s, n)


def initials(name):
    """Two letters for a person without a picture: "antonijo.belina" -> "AB", "karlo" -> "KA"; "" when the name has no letters."""
    parts = re.findall(r"[^\W\d_]+", str(name or ""))
    return ((parts[0][0] + parts[1][0]) if len(parts) > 1 else parts[0][:2] if parts else "").upper()


def linear_person(p):
    """{"id", "name", "kind"} of a user or actor of Linear's answer, or None when it is not one."""
    if not isinstance(p, dict):
        return None
    return {"id": linear_ref(p.get("id")), "name": plain_text(p.get("displayName") or p.get("name"), 40), "kind": str(p.get("kind") or "user").lower()}


def assignment(ch):
    """(whether the change of the activity is an assignment, to whom: the lower case words that name the new assignee, id or name).
    The change: {"field": "assignee", "from": {"id", "name"}, "to": {"id", "name"}} (Linear's history, as Orca told it too); other spellings are read too."""
    is_assign, to = False, set()
    if not isinstance(ch, dict):
        return False, to
    word = lambda v: str(v.get("id") or v.get("displayName") or v.get("name") or "") if isinstance(v, dict) else str(v or "") if isinstance(v, str) else ""
    for k, v in ch.items():
        if str(k).lower() in ("field", "name", "type", "attribute", "property") and "assignee" in str(v).lower():
            is_assign = True
    for k, v in ch.items():
        lk = str(k).lower()
        if ("assignee" in lk and not lk.startswith("from")) or (is_assign and lk in ("to", "tovalue", "toid", "new", "newvalue")):
            is_assign = True
            for x in ([v] if not isinstance(v, dict) else [v.get("id"), v.get("name"), v.get("displayName")]):
                w = word(x).strip().lower()
                if w and w not in ("none", "null"):
                    to.add(w)
    return is_assign, to


def parse_linear_issue(d, ident):
    """The answer about one task, in the shape of Orca's `linear issue --comments --activity` (fetch_linear_issue puts Linear's own into it) -> {"title", "url", "state", "stateName", "priority", "team", "created", "updated" (s),
    "creator", "assignee" (person|None), "comments": [{"id", "by": person|None, "at", "body"}], "assigns": [{"id", "by": person|None, "at", "to": {words}}]},
    or None when the answer is not whole: not ok, another task, no list of comments, or meta says partial or has errors (a partial answer is never taken as whole).
    Everything that is somebody's text is only cleaned here. Comment and activity ids are the same in Orca's answer and in Linear's, and so are the ids of the people
    (checked live on 20.12.2026., also a real assignment: {"field": "assignee", "from": {...}, "to": {...}})."""
    try:
        if not isinstance(d, dict) or d.get("ok") is False:
            return None
        res = d.get("result") if "result" in d else d
        iss = res.get("issue") if isinstance(res, dict) else None
        if not isinstance(iss, dict) or str(iss.get("identifier")) != ident or not isinstance(res.get("comments"), list):
            return None
        meta = res.get("meta") if isinstance(res.get("meta"), dict) else {}
        if meta.get("partial") is True or meta.get("includeErrors"):
            return None
        state, team = iss.get("state") if isinstance(iss.get("state"), dict) else {}, iss.get("team") if isinstance(iss.get("team"), dict) else {}
        pr = iss.get("priority")
        comments, assigns = [], []
        for c in res["comments"]:
            if isinstance(c, dict) and c.get("id") is not None:
                comments.append({"id": clip(c["id"], 80), "by": linear_person(c.get("user")), "at": epoch(c.get("createdAt")), "body": c.get("body")})
        for a in res.get("activity") if isinstance(res.get("activity"), list) else []:
            if not isinstance(a, dict):
                continue
            ch = a.get("changes")
            for x in (ch if isinstance(ch, list) else [ch] if isinstance(ch, dict) else []):
                is_assign, to = assignment(x)
                if is_assign:
                    assigns.append({"id": clip(a.get("id"), 80), "by": linear_person(a.get("actor")), "at": epoch(a.get("createdAt")), "to": to})
        return {"title": title_text(iss.get("title")), "url": linear_url(iss.get("url"), ident), "state": clip(state.get("type"), 20).lower(), "stateName": title_text(state.get("name"), 40),
                "priority": pr if isinstance(pr, int) and not isinstance(pr, bool) and 0 <= pr <= 4 else 0, "team": title_text(team.get("key") or ident.rsplit("-", 1)[0], 10),
                "created": epoch(iss.get("createdAt")), "updated": epoch(iss.get("updatedAt")), "creator": linear_person(iss.get("creator")),
                "assignee": linear_person(iss.get("assignee")), "comments": comments, "assigns": assigns}
    except Exception:
        return None


def fetch_linear_issue(ident, since=None):
    """parse_linear_issue of Linear's answer for one task, or None: not a whole answer, for whatever reason (never starts anything, writes nothing).
    Comments and history are asked newest first, a page of LINEAR_PAGE at a time, as far back as `since` (s since 1970; nothing is judged that is older)
    or to the end, at most LINEAR_PAGES pages: a task that would need more is no whole answer, so that a new comment is never missed behind a full page."""
    if not re.fullmatch(LINEAR_ID, str(ident)):
        return None
    try:
        got, want, after, head = {"comments": [], "history": []}, {"comments": True, "history": True}, {"comments": None, "history": None}, None
        for _ in range(LINEAR_PAGES):
            if not any(want.values()):
                break
            iss = linear_call(LINEAR_ISSUE, {"id": ident, "c": want["comments"], "h": want["history"], "ca": after["comments"], "ha": after["history"], "n": LINEAR_PAGE},
                              wait=LINEAR_DETAIL_WAIT).get("issue")
            if not isinstance(iss, dict):
                return None
            head = head or iss
            for k in ("comments", "history"):
                if not want[k]:
                    continue
                conn = iss.get(k)
                nodes, info = (conn or {}).get("nodes"), (conn or {}).get("pageInfo")
                if not isinstance(nodes, list) or not isinstance(info, dict):
                    return None
                got[k] += nodes
                times = [epoch(x.get("createdAt")) for x in nodes if isinstance(x, dict)]
                # stops when there is no more, or when the page is newest first and its oldest is not newer than `since`: older ones are nothing new
                done = since is not None and len(times) > 1 and times[0] >= times[-1] and times[-1] <= since
                want[k] = bool(info.get("hasNextPage")) and not done
                after[k] = info.get("endCursor")
                if want[k] and not isinstance(after[k], str):
                    return None
        if any(want.values()):
            return None  # more than LINEAR_PAGES pages and still not as far back as it needs to be
        hist = []
        for h in got["history"]:
            if isinstance(h, dict) and (h.get("fromAssignee") or h.get("toAssignee")):  # the shape of Orca's activity, so that one reading serves both
                hist.append({"id": h.get("id"), "createdAt": h.get("createdAt"), "actor": h.get("actor"),
                             "changes": [{"field": "assignee", "from": h.get("fromAssignee"), "to": h.get("toAssignee")}]})
        return parse_linear_issue({"issue": head, "comments": [c for c in got["comments"] if isinstance(c, dict)], "activity": hist}, ident)
    except Exception:
        return None


class LinearWatch:
    """Otok 1.80.0: what happens to Damir's Linear tasks, told as news: a new task (somebody else made it on him or gave it to him) and a comment of
    somebody else on a task of his that is open. Never what Damir did himself, never at the first reading (that only remembers: since), never twice (told, by the
    id of the thing itself, kept over a restart), and whatever happened after the first reading is told however long ago the last one was.
    Who Damir is: the assignee of the tasks of his own list (the list is the tasks assigned to him): by id, not by name; learned from the list, and from the
    task itself when the list does not tell. Nobody is told while that is not known.
    The details of a task (its comments and activity) are asked only when it is new on the list or its updatedAt is not the one that was last judged, a few at
    a time in threads of their own; one that fails is asked again after LINEAR_RETRY s and meanwhile tells nothing, so nothing is lost and nothing is told wrongly.
    A task that leaves the list (finished, cancelled, no longer his) is forgotten, so when it comes back it is new again; the rows it left in the trail stay."""

    def __init__(self, ask, saved=None):
        saved = saved if isinstance(saved, dict) else {}
        since, seen, told = saved.get("since"), saved.get("seen"), saved.get("told")
        self.ask = ask
        self.since = float(since) if isinstance(since, (int, float)) and not isinstance(since, bool) and since > 0 else None
        # who Damir is, by workspace (his id differs from one to the other). The first form held one id for all: it is not taken, the next list tells again.
        self.me = {k: linear_ref(v) for k, v in saved["me"].items() if re.fullmatch(r"[a-z0-9_-]{0,64}", str(k)) and linear_ref(v)} if isinstance(saved.get("me"), dict) else {}
        self.me_name = {k: plain_text(v, 40) for k, v in saved["me_name"].items() if k in self.me and plain_text(v, 40)} if isinstance(saved.get("me_name"), dict) else {}
        self.seen = {k: float(v) for k, v in seen.items() if re.fullmatch(LINEAR_ID, str(k)) and isinstance(v, (int, float)) and not isinstance(v, bool)} if isinstance(seen, dict) and self.since else {}
        self.told = [t for t in told if isinstance(t, str)][-LINEAR_KEEP:] if isinstance(told, list) else []
        self.issues, self.asking, self.retry = {}, {}, {}  # the list in force; ident -> (future, updated asked for); ident -> monotonic time of the next try
        self.mine = {}  # ident -> monotonic time until which a change of the task is Damir's own doing (1.82.0)

    def state(self):
        return {"since": self.since, "me": self.me, "me_name": self.me_name, "seen": self.seen, "told": self.told[-LINEAR_KEEP:]}

    def reading(self, issues, now):
        """A good reading of the list. The first one only remembers."""
        ids = {t["id"] for t in issues}
        for space in {linear_space(t["url"]) for t in issues}:
            mine = [t["assignee"] for t in issues if t.get("assignee") and linear_space(t["url"]) == space]
            if mine:
                self.me[space] = max(set(mine), key=mine.count)
        self.issues = {t["id"]: t for t in issues}
        if self.since is None:
            self.since, self.seen = now, {t["id"]: t["updated"] for t in issues}
            return
        self.seen = {k: v for k, v in self.seen.items() if k in ids}
        for k in [k for k in self.asking if k not in ids]:
            del self.asking[k]
        self.retry = {k: v for k, v in self.retry.items() if k in ids}

    def me_of(self, space):
        return self.me.get(space, "")

    def own(self, ident, mono):
        """Damir changes the task from the island: while it is Done by his own hand nothing about it is judged (what somebody else did meanwhile is judged once it is back,
        or when it comes back to the list), so that nothing is lost and nothing is taken as told."""
        self.mine = {k: v for k, v in self.mine.items() if v > mono}
        self.mine[ident] = mono + LINEAR_OWN

    def poll(self, mono):
        """Takes the answers that came, asks what is to be asked. Returns the events that were found: [{"k": "linear", "job": ...}], the oldest first."""
        out = []
        for ident, (fut, updated) in list(self.asking.items()):
            if not fut.done():
                continue
            del self.asking[ident]
            try:
                d = fut.result()
            except Exception:
                d = None
            t = self.issues.get(ident)
            if t is None:
                continue
            got = self.judge(t, d, ident in self.seen, mono) if d is not None else None
            if got is None:
                self.retry[ident] = mono + LINEAR_RETRY
                continue
            self.seen[ident] = updated
            out += got
        if self.since is not None:
            want = sorted((t for t in self.issues.values() if t["id"] not in self.asking and self.seen.get(t["id"]) != t["updated"] and mono >= self.retry.get(t["id"], 0)),
                          key=lambda t: -t["updated"])
            for t in want[: max(0, LINEAR_DETAILS - len(self.asking))]:
                self.asking[t["id"]] = (self.ask(t["id"]), t["updated"])
        out.sort(key=lambda e: e["job"]["made"])
        return out[-LINEAR_FLOOD:]

    def judge(self, t, d, known, mono=0.0):
        """The events of one task from its details, or None when they cannot be judged yet (asked again later)."""
        space = linear_space(t["url"] or d["url"])
        if not self.me_of(space) and d["assignee"] and d["assignee"]["id"]:
            self.me[space] = d["assignee"]["id"]  # a task of his own list is his
        if d["assignee"] and d["assignee"]["id"] == self.me_of(space) and d["assignee"]["name"]:
            self.me_name[space] = d["assignee"]["name"]
        if not self.me_of(space):
            return None
        ident, me, since, my_name = t["id"], self.me_of(space), self.since, self.me_name.get(space, "")
        is_me = lambda p: bool(p) and (p["id"] == me if p["id"] else my_name != "" and p["name"].lower() == my_name.lower())  # by id; the name only where there is no id
        comments = sorted(d["comments"], key=lambda c: c["at"])
        if d["state"] in LINEAR_DONE and self.mine.get(ident, 0) > mono:
            return None  # Done by his own hand a moment ago ("Vrati" may bring it back): judged when it is clear what it is
        # Finished, cancelled or no longer his: nothing is told, and what is there stays quiet if the task comes back.
        if d["state"] in LINEAR_DONE or (d["assignee"] and d["assignee"]["id"] and d["assignee"]["id"] != me):
            self.told = (self.told + [self.cid(ident, c) for c in comments if c["at"] > since and self.cid(ident, c) not in self.told])[-LINEAR_KEEP:]
            return []
        found = []
        if not known:
            words = {me.lower()} | ({my_name.lower()} if my_name else set())
            late = [a for a in d["assigns"] if a["to"] & words and a["at"] > since]
            a = max(late, key=lambda a: a["at"]) if late else None
            who, eid, made = None, "", 0
            if a and not is_me(a["by"]):
                who, eid, made = a["by"], "new:%s:%s" % (ident, a["id"] or int(a["at"])), a["at"]
            elif not a and d["creator"] and d["creator"]["id"] and not is_me(d["creator"]) and d["created"] > since:
                who, eid, made = d["creator"], "new:%s:created" % ident, d["created"]
            if eid and eid not in self.told:
                found.append((made, eid, "linearnew", who, ""))
        for c in comments:
            eid = self.cid(ident, c)
            if c["at"] <= since or eid in self.told or not c["by"] or not c["by"]["id"] or is_me(c["by"]):
                continue
            found.append((c["at"], eid, "linearcomment", c["by"], c["body"]))
        self.told = (self.told + [e[1] for e in found])[-LINEAR_KEEP:]
        return [{"k": "linear", "job": self.job(t, d, kind, who, body, made, eid)} for made, eid, kind, who, body in found]

    @staticmethod
    def cid(ident, c):
        return "comment:%s:%s" % (ident, c["id"])

    @staticmethod
    def job(t, d, kind, who, body, made, eid):
        name = (who or {}).get("name") or ""
        return {"key": "linear:" + eid, "app": "news", "kind": kind, "ident": t["id"], "number": t["number"], "title": d["title"] or t["title"], "url": t["url"] or d["url"],
                "priority": d["priority"], "state": d["state"] or t["state"], "stateName": d["stateName"] or t["stateName"], "team": d["team"] or t["team"],
                "author": name, "initials": initials(name), "avatar": cached_avatar() if name.lower() in ("karlo", "karlocicko") else "",
                "text": plain_text(body, 140) if kind == "linearcomment" else "", "made": int(made * 1000), "critical": False, "since": 0}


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


def parse_karlo(d):
    """GitHub's answer about the pull requests of Karlo and of Damir in their repository -> {"prs": [...], "avatar_url"}, or None when the answer is
    not whole. A pull request: {"url", "number", "text", "mine" (Damir's), "state", "draft", "created", "updated", "merged" (s), "merged_by", "adds", "dels",
    "files", "check", "done", "total", "conflict" (None: not known), "ready" (s: the last time a draft became ready, 0 if never), "reviews": [{"id", "state", "by", "at"}], "closed": [{"id", "by", "at"}]}."""
    try:
        # An error in the merged query only (it marks Linear tasks, it is no part of Karlo's) is not Karlo's: any other error is.
        if not isinstance(d, dict):
            return None
        errors = d.get("errors")
        if errors and not (isinstance(errors, list) and all(isinstance(e, dict) and isinstance(e.get("path"), list) and e["path"][:1] == ["merged"] for e in errors)):
            return None
        data, lists = d["data"], []
        for key, mine in (("karlo", False), ("mine", True)):
            nodes = data[key]["nodes"]
            if not isinstance(nodes, list):
                return None
            lists += [(x, mine) for x in nodes]
        avatar = (data.get("user") or {}).get("avatarUrl")
    except (KeyError, TypeError, AttributeError):
        return None
    login = lambda x: str(((x or {}).get("login")) or "") if isinstance(x, dict) else ""
    count = lambda x: x if isinstance(x, int) and not isinstance(x, bool) and x >= 0 else 0
    out = []
    for n, mine in lists:
        try:
            if not isinstance(n, dict) or not re.fullmatch(URL, str(n.get("url"))) or repo_slug(n["url"]) != KARLO_REPO:
                continue
            commit = ((n.get("commits") or {}).get("nodes") or [{}])[0].get("commit") or {}
            reviews = [{"id": str(r.get("id")), "state": str(r.get("state")), "by": login(r.get("author")), "at": epoch(r.get("submittedAt"))}
                       for r in ((n.get("latestOpinionatedReviews") or {}).get("nodes") or []) if isinstance(r, dict) and r.get("id")]
            closed = [{"id": str(c.get("id")), "by": login(c.get("actor")), "at": epoch(c.get("createdAt"))}
                      for c in ((n.get("timelineItems") or {}).get("nodes") or []) if isinstance(c, dict) and c.get("id")]
            ready = max((epoch(r.get("createdAt")) for r in ((n.get("ready") or {}).get("nodes") or []) if isinstance(r, dict)), default=0)
            out.append({"url": n["url"], "number": int(n["number"]), "text": clip(n.get("title")), "mine": mine, "state": str(n.get("state")), "draft": n.get("isDraft") is True,
                        "created": epoch(n.get("createdAt")), "updated": epoch(n.get("updatedAt")), "merged": epoch(n.get("mergedAt")), "merged_by": login(n.get("mergedBy")),
                        "adds": count(n.get("additions")), "dels": count(n.get("deletions")), "files": count(n.get("changedFiles")),
                        **pr_checks(n, commit), "ready": ready, "reviews": reviews, "closed": closed})
        except (KeyError, TypeError, ValueError, IndexError):
            continue
    return {"prs": out, "avatar_url": avatar if isinstance(avatar, str) else ""}


def avatar_url_ok(u):
    """Only https, only from the host of GitHub's pictures: no other host, port, user or scheme."""
    return isinstance(u, str) and len(u) <= 500 and re.fullmatch(r"https://" + re.escape(AVATAR_HOST) + r"/[A-Za-z0-9._~%/-]+(\?[A-Za-z0-9._~%&=-]*)?", u) is not None


class AvatarRedirect(urllib.request.HTTPRedirectHandler):
    """A redirect leads only to the same kind of address."""

    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not avatar_url_ok(newurl):
            raise urllib.error.URLError("preusmjeravanje na tuđu adresu")
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def avatar_opener():
    return urllib.request.build_opener(AvatarRedirect)


def avatar_path():
    return os.path.join(CACHE, "avatar-%s.png" % KARLO)


def cached_avatar():
    """Karlo's picture as it lies in the cache, however old, or ""."""
    return avatar_path() if os.path.isfile(avatar_path()) else ""


def avatar_stale():
    try:
        return time.time() - os.stat(avatar_path()).st_mtime >= AVATAR_TTL
    except OSError:
        return True


def fetch_avatar(url):
    """The path of Karlo's picture in the cache ("" when there is none). Fetched again after a week; a failure keeps the old one.
    Only from AVATAR_HOST, at most AVATAR_MAX bytes, a picture and nothing else, written whole or not at all."""
    path = avatar_path()
    try:
        age = time.time() - os.stat(path).st_mtime
    except OSError:
        age = None
    if age is not None and age < AVATAR_TTL:
        return path
    try:
        if not avatar_url_ok(url):
            raise ValueError("adresa slike")
        with avatar_opener().open(url, timeout=10) as r:
            if not avatar_url_ok(getattr(r, "url", "")):
                raise ValueError("odredište slike")
            body = r.read(AVATAR_MAX + 1)
        if not 0 < len(body) <= AVATAR_MAX or not sniff(body):
            raise ValueError("slika")
        write_picture(path, body, ".avatar-")
        return path
    except Exception:
        return path if age is not None else ""


class KarloWatch:
    """Otok 1.79.0: what karlocicko does in karlocicko/horvind-admin, and nothing else. Five things:
    opened (his own pull request that is ready, not a draft; the time is when it was made, or when the draft became ready), merged (by him: his own,
    or Damir's), approved and changes requested (his review on Damir's pull request; each review is told once by its id, a new one is told again),
    closed (Damir's pull request that he closed without merging).
    The first reading only remembers, and it keeps its time (since): whatever happened after it is told, however long ago the last reading was
    (the island may have been off from Friday to Monday); whatever happened before it is only remembered, also when its pull request enters the
    list later. A reading that did not come changes nothing; the next one makes up. What was told is kept (state) by the id of the thing itself,
    so nothing is told twice, even after a restart. A state that has what was told but no since is a first reading again."""

    def __init__(self, saved=None):
        saved = saved if isinstance(saved, dict) else {}
        told, since = saved.get("told"), saved.get("since")
        self.told = [t for t in told if isinstance(t, str)][-KARLO_KEEP:] if isinstance(told, list) else []
        self.since = float(since) if isinstance(since, (int, float)) and not isinstance(since, bool) and since > 0 else None

    def state(self):
        return {"told": self.told[-KARLO_KEEP:], "since": self.since}

    @staticmethod
    def doings(p):
        """[(id, what, when it happened)] of one pull request."""
        out, url = [], p["url"]
        if not p["mine"] and p["state"] == "OPEN" and not p["draft"]:
            out.append(("open:" + url, "open", p.get("ready") or p["created"]))
        if p["state"] == "MERGED" and p["merged_by"] == KARLO:
            out.append(("merged:" + url, "merged", p["merged"]))
        if p["mine"]:
            for r in p["reviews"]:
                if r["by"] == KARLO and r["state"] in ("APPROVED", "CHANGES_REQUESTED"):
                    what = "approved" if r["state"] == "APPROVED" else "changes"
                    out.append(("%s:%s" % (what, r["id"]), what, r["at"]))
            last = max(p["closed"], key=lambda c: c["at"], default=None)
            if p["state"] == "CLOSED" and last and last["by"] == KARLO:
                out.append(("closed:" + last["id"], "closed", last["at"]))
        return out

    def update(self, reading, now):
        if not isinstance(reading, dict) or not isinstance(reading.get("prs"), list):
            return []
        first = self.since is None
        if first:
            self.since = now
        found, events = [], []
        for p in reading["prs"]:
            for ident, what, made in self.doings(p):
                found.append(ident)
                if not first and ident not in self.told and made > self.since:
                    events.append((made, ident, p, what))
        self.told = ([t for t in self.told if t not in set(found)] + found)[-KARLO_KEEP:]
        return [{"k": "pr", "job": self.job(p, what, made, reading.get("avatar"))} for made, _, p, what in sorted(events, key=lambda e: e[0])]

    @staticmethod
    def job(p, what, made, avatar):
        kind, word = KARLO_KINDS[what]
        return {"key": "karlo:%s:%s" % (kind, p["url"]), "app": "news", "kind": kind, "url": p["url"], "title": "Karlo: %s #%d" % (word, p["number"]), "text": p["text"],
                "critical": False, "number": p["number"], "repo": repo_of(p["url"]), "adds": p["adds"], "dels": p["dels"], "files": p["files"], "author": KARLO,
                "avatar": avatar if isinstance(avatar, str) else "", "made": int(made * 1000), "since": 0, "check": p["check"], "done": p["done"], "total": p["total"],
                "conflict": p["conflict"] if p["state"] == "OPEN" else None}


def trail_trim(rows):
    """The rows of pull requests (TRAIL_MAX) and those of Linear (TRAIL_LINEAR_MAX) are counted apart, so that neither pushes out the other."""
    out, n = [], {True: 0, False: 0}
    for r in rows:
        lin = r["kind"] in LINEAR_KINDS
        n[lin] += 1
        if n[lin] <= (TRAIL_LINEAR_MAX if lin else TRAIL_MAX):
            out.append(r)
    return out


def trail_avatar(v):
    """The picture of a trail row: only one of Karlo's from the cache, else ""."""
    v = str(v or "")
    return v if v.startswith(CACHE + "/avatar-") and re.fullmatch(r"[A-Za-z0-9._/-]+", v) and ".." not in v else ""


class Trail:
    """Otok 1.79.0: the news that the card showed and nobody looked at. One row per pull request, its last state, newest first, the last TRAIL_MAX;
    never cleared by time. Kept in its own file, one change at a time under a lock (a command and a reading, or two islands for a moment, may write at once)."""

    def __init__(self, path=None):
        self.path = path or TRAIL

    def read(self):
        try:
            with open(self.path) as f:
                rows = json.load(f)["rows"]
            return trail_trim([r for r in rows if isinstance(r, dict) and isinstance(r.get("id"), str) and r.get("kind") in TRAIL_KINDS])
        except (OSError, ValueError, KeyError, TypeError):
            return []

    def change(self, fn):
        """fn(rows) -> the new rows, or None for no change; under the lock."""
        try:
            os.makedirs(os.path.dirname(self.path), mode=0o700, exist_ok=True)
            with open(self.path + ".lock", "a") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                rows = self.read()
                new = fn(list(rows))
                new = trail_trim(new) if new is not None else None
                if new is not None and new != rows:
                    write_json(self.path, {"rows": new})
                return new is not None and new != rows
        except OSError as e:
            print("otok: trag se ne da spremiti: %s" % e, flush=True, file=sys.stderr)
            return False

    @staticmethod
    def row(job):
        """The row for a job that the island sends, or None when it is no news for the trail."""
        if not isinstance(job, dict) or job.get("kind") not in TRAIL_KINDS:
            return None
        if job["kind"] in LINEAR_KINDS:
            return Trail.linear_row(job)
        number, repo, url = job.get("number"), str(job.get("repo") or ""), str(job.get("url") or "")
        owner = job_slug(job).split("/")[0]
        m = re.fullmatch(URL, url)
        if m and not (isinstance(number, int) and not isinstance(number, bool) and number > 0):
            number = int(url.rsplit("/", 1)[1])
        if m and not repo:
            repo = repo_of(url)
        if not (isinstance(number, int) and not isinstance(number, bool) and number > 0) or not re.fullmatch(r"[A-Za-z0-9._-]{1,60}", repo):
            return None
        if not owner:
            return None
        count = lambda x: x if isinstance(x, int) and not isinstance(x, bool) and x >= 0 else 0
        made = job.get("made")
        return {"id": "%s/%s#%d" % (owner, repo, number), "kind": job["kind"], "number": number, "repo": repo, "url": m.group(0) if m else github_url(url),
                "title": clip(job.get("title"), 120), "text": clip(job.get("text")), "adds": count(job.get("adds")), "dels": count(job.get("dels")),
                "files": count(job.get("files")), "author": clip(job.get("author"), 40), "avatar": trail_avatar(job.get("avatar")),
                "made": int(made) if isinstance(made, (int, float)) and not isinstance(made, bool) and made > 0 else 0,
                "check": job.get("check") if job.get("check") in ("ok", "fail", "wait") else "", "done": count(job.get("done")), "total": count(job.get("total")),
                "conflict": job.get("conflict") if isinstance(job.get("conflict"), bool) else None, "critical": job.get("critical") is True,
                "at": int(time.time() * 1000)}

    @staticmethod
    def linear_row(job):
        """The row of a Linear task (one row for a task, the newest thing that happened to it), or None. Its id is "linear:<identifier>"; the address is only
        the task's own page on linear.app, the picture only Karlo's from the cache, everything else is somebody's text, cleaned."""
        ident = str(job.get("ident") or "")
        if not re.fullmatch(LINEAR_ID, ident):
            return None
        made, prio = job.get("made"), job.get("priority")
        return {"id": "linear:" + ident, "kind": job["kind"], "ident": ident, "number": int(ident.rsplit("-", 1)[1]), "team": clip(job.get("team") or ident.rsplit("-", 1)[0], 10),
                "url": linear_url(job.get("url"), ident), "title": plain_text(job.get("title"), 160), "text": plain_text(job.get("text"), 140),
                "priority": prio if isinstance(prio, int) and not isinstance(prio, bool) and 0 <= prio <= 4 else 0, "state": clip(job.get("state"), 20).lower(),
                "stateName": plain_text(job.get("stateName"), 40), "author": plain_text(job.get("author"), 40), "initials": initials(job.get("initials")) if job.get("initials") else "",
                "avatar": trail_avatar(job.get("avatar")), "made": int(made) if isinstance(made, (int, float)) and not isinstance(made, bool) and made > 0 else 0, "at": int(time.time() * 1000)}

    @staticmethod
    def when(row):
        """When it happened, for the order of two rows: "made" (the time of the event), but no time is as good as now, and so is a conflict, whose
        "made" is when the pull request was made, not when the conflict arose."""
        return row["at"] if row["kind"] == "prconf" or not row.get("made") else row["made"]

    @staticmethod
    def slug(row):
        """"owner/repo" of a row: its id without the number."""
        return row["id"].rsplit("#", 1)[0]

    def add(self, job):
        """Cards wait in a queue, so what is added need not be the newest: an older event never replaces a newer row of the same pull request; a main
        that is green removes the older red one of its repository (owner and name), and a red one older than a green one is not added.
        A conflict row keeps one row before it ("prev"), the last Karlo event of that pull request that it replaced or that came late: it is what comes
        back when the conflict mends itself (resolve), so that a conflict does not swallow an event nobody looked at."""
        row = self.row(job)
        if row is None:
            return False
        when, slug = self.when(row), self.slug(row)

        def put(rows):
            same = next((r for r in rows if r["id"] == row["id"]), None)
            if same and self.when(same) > when:
                late = same.get("prev")
                if same["kind"] == "prconf" and row["kind"].startswith("karlo") and (not late or self.when(row) > self.when(late)):
                    return [dict(same, prev=row) if r is same else r for r in rows]
                return None
            if row["kind"] == "mainfail" and any(r["kind"] == "mainok" and self.slug(r) == slug and self.when(r) > when for r in rows):
                return None
            if row["kind"] == "prconf" and same:
                before = same.get("prev") if same["kind"] == "prconf" else same if same["kind"].startswith("karlo") else None
                if before:
                    row["prev"] = {k: v for k, v in before.items() if k != "prev"}
            rows = [r for r in rows if r["id"] != row["id"] and not (row["kind"] == "mainok" and r["kind"] == "mainfail" and self.slug(r) == slug and self.when(r) < when)]
            return [row] + rows
        self.change(put)
        return True

    def seen(self, ident, kind=None, made=None):
        """The row of a pull request goes. With the event (kind, made) only if the row is that event: a newer row of the same pull request, added
        while the older event was on a card, is not what he looked at. The event that waits behind a conflict goes too, if it is that one."""
        def go(rows):
            out = []
            for r in rows:
                if r["id"] == ident and kind is None:
                    continue
                if r["id"] == ident:
                    if (r["kind"], r.get("made") or 0) == (kind, made):
                        continue
                    prev = r.get("prev")
                    if prev and (prev.get("kind"), prev.get("made") or 0) == (kind, made):
                        r = {k: v for k, v in r.items() if k != "prev"}
                out.append(r)
            return out
        self.change(go)

    def seen_all(self):
        """Every row of a pull request goes; Linear's stay (the island takes them one by one, each with its kind and time)."""
        self.change(lambda rows: [r for r in rows if r["kind"] in LINEAR_KINDS])

    def resolve(self, events, prs, ended=()):
        """What mends itself: a conflict that GitHub now says is gone (the row of what came before it is back, if there is one), or whose pull request
        is known to be merged or closed (ended: their addresses; that it is not on the list is no proof; then only a "prev" that says so, karlomerged or
        karloclosed, comes back: a late list may have put the conflict after the merge itself); a red main once
        main is green again in the same repository (owner and name)."""
        clean = {p.get("url") for p in prs or [] if p.get("conflict") is False}
        ended = set(ended)
        green = {self.slug(r) for r in (self.row((e or {}).get("job")) for e in events or []) if r and r["kind"] == "mainok"}
        gone = lambda r: (r["kind"] == "prconf" and (r.get("url") in clean or r.get("url") in ended)) or (r["kind"] == "mainfail" and self.slug(r) in green)

        def mend(rows):
            return [(r.get("prev") if r["kind"] == "prconf" and r.get("prev") and (r.get("url") not in ended or r["prev"]["kind"] in ("karlomerged", "karloclosed")) else None) if gone(r) else r for r in rows]
        if any(gone(r) for r in self.read()):
            self.change(lambda rows: [r for r in mend(rows) if r])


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

    def rows(self):
        """The followed ones whose checks are known, for the overview: at most one per repository."""
        return [{"key": "main:" + repo_slug(e["url"]), "number": e["number"], "repo": repo_of(e["url"]), "title": e["title"], "url": e["url"],
                 "done": sum(1 for c in e["checks"] if c["state"] != "wait"), "total": len(e["checks"]), "since": int(e["since"] * 1000)}
                for e in sorted(self.items.values(), key=lambda e: e["since"]) if e["ok"] and e["checks"]]

    def holding(self):
        return bool(self.items)

    def state(self):
        return {"told": self.told[-50:], "items": [{k: e[k] for k in ("url", "number", "title", "since", "merged", "oid", "ok", "seen")} for e in self.items.values()]}


def job_slug(job):
    """"owner/repo" of the job's address (a pull request or a page of checks on github.com), or ""."""
    m = re.match(r"https://github\.com/([A-Za-z0-9-]+)/((?!\.\.?(?:/|$))[A-Za-z0-9._-]{1,60})(?:/|$)", github_url((job or {}).get("url")))
    return "%s/%s" % m.groups() if m else ""


def not_listed(ended, prs):
    """ended: addresses that GitHub (Karlo's part of a reading) said are merged or closed, as of an earlier reading; prs: the open list just read, or
    None. What is on that list is open now (closed and opened again), whatever was said before."""
    return set(ended) if prs is None else set(ended) - {p.get("url") for p in prs}


class Checks:
    """Turns readings of pull requests into rows for the list and events."""

    def __init__(self, told):
        self.told = told  # url -> {oid, check: what was told last, seen}; None before the first reading ever
        self.since, self.good = {}, {}  # url -> when its checks were first seen running; (oid, since when) passed
        # url -> its row of the last reading; those held as running because their pass is not believed yet; those believed to have
        # passed in the last reading (the pill turns green for them, 1.126.0)
        self.shown, self.held, self.passed = {}, set(), []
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
        self.held, self.passed = set(), []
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
            elif check == "ok" and url in self.shown and (self.shown[url]["kind"] == "prwait" or not t.get("seen")):
                # The same rule as for the news above, also for checks run again on a commit that has passed before.
                if now - self.good[url][1] < STEADY:
                    self.held.add(url)
                    rows.append(dict(self.shown[url], kind="prwait", failed=0, critical=False, text=p["text"]))
                else:
                    self.passed.append(url)
        self.told = dict(list(told.items())[-100:])
        self.since = {u: v for u, v in self.since.items() if u in listed}
        self.good = {u: v for u, v in self.good.items() if u in listed}
        self.shown = {r["url"]: r for r in rows}
        return sorted(rows, key=lambda r: r["kind"] != "prfail"), events

    def unsure(self):
        return bool(self.held) or (any(self.told.get(u, {}).get("check") != "ok" for u in self.good) if self.told else False)

    def job(self, p, kind):
        title = "PR #%d" % p["number"] + (" otvoren" if kind == "prnew" else " ima sukob" if kind == "prconf" else "")
        # Its own key: in the queue of the island the newest of a key is kept, and the result must not swallow the news of the pull request (nor the news the result).
        return {"key": ({"prnew": "prnew:", "prconf": "prconf:"}.get(kind) or "pr:") + p["url"], "app": "news", "kind": kind, "url": p["url"], "title": title, "text": p["text"],
                "branch": p.get("branch", ""), "done": p.get("done", 0), "total": p.get("total", 0), "failed": p.get("failed", 0), "critical": kind == "prfail", "since": int(self.since.get(p["url"], 0) * 1000), "made": int(p.get("created", 0) * 1000)}


def open_rows(prs):
    """Every open pull request, the last changed first, for the overview"""
    kinds = {"ok": "prdone", "fail": "prfail", "wait": "prwait"}
    return [{"key": "pr:" + p["url"], "url": p["url"], "repo": repo_of(p["url"]), "text": p["text"],
             "branch": p.get("branch", ""), "kind": kinds.get(p["check"], "pr"), "draft": p.get("draft", False),
             "author": p.get("author", ""), "conflict": p.get("conflict") is True, "comments": int(p.get("comments") or 0),
             "done": int(p.get("done") or 0), "total": int(p.get("total") or 0)} for p in prs]


class Gone:
    """A pull request that left the list is asked about once; a merged one stays in the list a moment, saying so (Otok 1.76.0).
    Closed without merging, or GitHub not answering: it only goes."""

    def __init__(self, ask):
        self.ask = ask  # ask(url) -> a future of "MERGED", "CLOSED", "OPEN" or None
        self.prev, self.out = [], []  # the rows of the last list as GitHub gave them; as they were shown, held ones too
        self.asking, self.until, self.asked = {}, {}, set()  # url -> (future, row); url -> (when it goes, row); asked once already
        self.ended = {}  # url -> "MERGED" or "CLOSED": what GitHub said of a pull request that left the list (kept, the last 100)

    def update(self, rows, now):
        """The rows to show: the new ones, each held one in the place where it was."""
        live = {r["url"] for r in rows}
        self.asked &= {r["url"] for r in self.prev} | set(self.asking) | set(self.until)
        self.asked -= live  # back on the list: if it leaves again it is asked again
        self.ended = {u: v for u, v in self.ended.items() if u not in live}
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
                    verdict = f.result()
                except Exception:
                    verdict = None
                merged = verdict == "MERGED"
                if verdict in ("MERGED", "CLOSED"):
                    self.ended = dict(list(self.ended.items())[-99:], **{u: verdict})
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


class Settle:
    """The state of the pull request of a conflict row of the trail that is not on a list that was read (it was merged or closed while the bar was
    not running, or it is in a repository that nothing else follows). Asked until it is MERGED or CLOSED (fetch_state): again after SETTLE_RETRY when
    GitHub did not answer, and after SETTLE_OPEN when it said "OPEN" (it may be merged since)."""

    def __init__(self, ask):
        self.ask = ask  # ask(url) -> a future of "MERGED", "CLOSED", "OPEN" or None
        self.asking, self.next, self.answered, self.ended = {}, {}, set(), {}  # url -> future; url -> when it may be asked again; urls; url -> "MERGED" or "CLOSED"

    def update(self, rows, listed, now, skip=()):
        """rows: the rows of the trail; listed: the addresses on the list that was just read, or None when no list was read now; skip: addresses
        whose state is known or asked already. Returns url -> "MERGED" or "CLOSED" for the rows that are still there."""
        urls = {r["url"] for r in rows if r.get("kind") == "prconf" and re.fullmatch(URL, str(r.get("url")))}
        for u, f in list(self.asking.items()):
            if f.done():
                del self.asking[u]
                try:
                    verdict = f.result()
                except Exception:
                    verdict = None
                if verdict in ("MERGED", "CLOSED"):
                    self.ended[u] = verdict
                    self.answered.add(u)
                elif verdict == "OPEN":
                    self.next[u] = now + SETTLE_OPEN
                else:
                    self.next[u] = now + SETTLE_RETRY
        if listed is not None:
            self.answered -= set(listed)  # back on the list: if it leaves again it is asked again
            for u in listed:
                self.next.pop(u, None)
            for u in sorted(urls - set(listed) - set(skip)):
                if u not in self.asking and u not in self.answered and now >= self.next.get(u, 0):
                    self.asking[u] = self.ask(u)
        keep = lambda d: {u: v for u, v in d.items() if u in urls}
        self.ended, self.next, self.asking = keep(self.ended), keep(self.next), keep(self.asking)
        self.answered &= urls
        return dict(self.ended)


def chase_step(left):
    """After a pull request was made: (seconds until the next question, what is left of the chase). Whatever was found, both
    questions are asked: a second pull request made meanwhile would wait for the usual 120 s."""
    if not left:
        return None, ()
    return left[0], tuple(left[1:])


def sooner(next_at, last, now):
    """When to ask GitHub after the overview opened: now, unless it was asked a moment ago"""
    return min(next_at, max(now, last + FRESH))


def read_json(path):
    """The object in a JSON file; {} when the file is missing or broken, or holds something else."""
    try:
        with open(path) as f:
            d = json.load(f)
        return d if isinstance(d, dict) else {}
    except Exception:
        return {}


def load_state(part):
    """One part of the saved state, or None when it is not there."""
    v = read_json(STATE).get(part)
    return v if isinstance(v, dict) else None


def load():
    try:
        d = read_json(STATE)
        return dict(d["limits"]), d["prs"] if isinstance(d["prs"], dict) else None
    except Exception:
        return {}, None


def load_forecast():
    return load_state("forecast") or {}


def load_mode():
    m = read_json(PREFS).get("limitsMode")
    return m if m in ("left", "used") else "left"


def write_json(path, data):
    try:
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        with open(path + ".tmp", "w") as f:
            json.dump(data, f)
        os.replace(path + ".tmp", path)
    except OSError as e:
        print("otok: %s se ne da spremiti: %s" % (os.path.basename(path), e), flush=True, file=sys.stderr)


def save_mode(mode):
    # 1.82.1: the shell keeps more in prefs.json (Ne ometaj, the views, Linear's list); only limitsMode is ours to change.
    d = read_json(PREFS)
    d["limitsMode"] = mode
    write_json(PREFS, d)


def save(limits, prs, forecast=None, main=None, karlo=None, linear=None, linwatch=None):
    write_json(STATE, {"limits": limits, "prs": prs, "forecast": forecast or {}, "main": main or {}, "karlo": karlo or {}, "linear": linear or {}, "linwatch": linwatch or {}})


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
    pool, asked, asked_at, next_at, offline = ThreadPoolExecutor(max_workers=1), None, 0, 0, 0  # asked: the future of fetch_news_heads
    chase, fresh = (), None  # fresh: the reading of the pull requests that the checks on main have not seen yet
    pool_state = ThreadPoolExecutor(max_workers=2)  # the question about a pull request that left the list; not behind the list
    gone, listed_rows = Gone(lambda u: pool_state.submit(fetch_state, u)), []
    settle = Settle(lambda u: pool_state.submit(fetch_state, u))  # a conflict row whose pull request is on no list that was read
    pool_main = ThreadPoolExecutor(max_workers=2)  # the checks on main after a merge (1.78.0): its own, never behind the list
    watch = MainWatch(lambda u: pool_main.submit(fetch_merge, u), load_state("main"))
    pool_lin = ThreadPoolExecutor(max_workers=1)  # Linear's tasks (1.80.0, straight from Linear since 1.81.0): its own thread, behind nothing
    linear = Linear(lambda: pool_lin.submit(fetch_linear), load_state("linear"), lambda: pool_lin.submit(fetch_linear_states))
    pool_det = ThreadPoolExecutor(max_workers=LINEAR_DETAILS)  # the details of the tasks (comments, activity): a thread of their own, never behind the list
    linwatch, lin_reads = LinearWatch(lambda i: pool_det.submit(fetch_linear_issue, i, linwatch.since), load_state("linwatch")), 0
    pool_wr = ThreadPoolExecutor(max_workers=4)  # the writes to Linear (1.82.0): a thread of their own, never behind a reading
    writes = LinearWrites(lambda c, st: pool_wr.submit(linear_set, c, st), linear, lambda i, m: linwatch.own(i, m))
    pool_dv = ThreadPoolExecutor(max_workers=2)  # the details Damir opened (1.83.0): their own, never behind the list or the watch
    details = LinearDetails(lambda i: pool_dv.submit(fetch_linear_detail, i))
    pool_pic = ThreadPoolExecutor(max_workers=1)  # Karlo's picture (1.79.0): not behind the list either
    karlo, trail, trail_rows, open_now, open_now_read, karlo_ended = KarloWatch(load_state("karlo")), Trail(), [], [], False, set()  # karlo_ended: Damir's pull requests there that GitHub says are merged or closed
    pic_ask, pic_at, pic_url = None, 0, ""  # the picture being fetched, when it was last asked (monotonic), the address of the picture
    asleep, again = False, False  # the screen is locked: systemd is not asked; a pull request was made while GitHub was asked
    gh_since, renew, renew_at = 0, None, 0  # when GitHub began not to answer (s); what the renewal said, and when it was asked (monotonic)
    while True:
        if select.select([0], [], [], 0.2 if gone.holding() or writes.busy() or details.asking else 2)[0]:
            chunk = os.read(0, 4096)
            if not chunk:
                os._exit(0)  # not waiting for GitHub
            *lines, buf = (buf + chunk).split(b"\n")
            for line in lines:
                cmd, _, arg = line.decode("utf-8", "replace").strip().partition(" ")
                if cmd == "poke" and arg != "new":
                    linear.poke(time.monotonic())  # the overview opened
                if cmd == "seen" and checks.told and arg in checks.told:
                    checks.told[arg]["seen"] = True
                    rows = [r for r in rows if r["url"] != arg or r["kind"] != "prfail"]
                elif cmd == "trail":
                    what, _, rest = arg.partition(" ")
                    if what == "add":
                        try:
                            trail.add(json.loads(rest))
                        except ValueError:
                            pass
                    elif what == "seen" and len(rest.split()) in (1, 3):
                        ident, *event = rest.split()
                        if not event:
                            trail.seen(ident)
                        elif re.fullmatch(r"[0-9]{1,16}", event[1]):
                            trail.seen(ident, event[0], int(event[1]))
                    elif what == "all":
                        trail.seen_all()
                    elif what == "read":
                        shown = None  # said again whether or not it changed
                elif cmd == "linear" and arg.startswith("set "):
                    writes.command(arg[4:], time.monotonic(), time.time())
                elif cmd == "linear" and arg.startswith("detail "):
                    details.command(arg[7:].strip(), linear.issues)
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
        now, events, passed = time.time(), [], []
        scan_usage(files, stamps)
        limits = read_limits(files, now, mode)
        events += limit_events(limits, told, mode)
        events += forecast.update(limits, now, told, mode)
        if has_gh and asked is None and time.monotonic() >= next_at:
            asked, asked_at = pool.submit(fetch_news_heads), time.monotonic()
        if asked is not None and asked.done():
            (prs, karlo_got, heads), asked = asked.result(), None
            linear.take_heads(heads)
            gh_since = 0 if prs is not None else gh_since or now
            fresh = prs
            if karlo_got is not None:
                pic_url = karlo_got["avatar_url"]
                karlo_got["avatar"] = cached_avatar()
                karlo_ended = {p["url"] for p in karlo_got["prs"] if p["mine"] and p["state"] in ("MERGED", "CLOSED")}
                events += karlo.update(karlo_got, now)  # Karlo's part has its own failure: it never holds back the list
            if prs is not None:
                karlo_ended = not_listed(karlo_ended, prs)  # what is on the list just read is open, whatever the last reading of Karlo's part said
                open_now, open_now_read = prs, True
                rows, new = checks.update(prs, now)
                passed = checks.passed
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
        if pic_ask is not None and pic_ask.done():
            pic_ask = None
        if pic_url and pic_ask is None and avatar_stale() and time.monotonic() - pic_at >= AVATAR_RETRY:
            pic_ask, pic_at = pool_pic.submit(fetch_avatar, pic_url), time.monotonic()
        linear.update(time.monotonic(), now)
        writes.update(time.monotonic(), now)
        details.update(linear.issues)
        if linear.reads != lin_reads:
            lin_reads = linear.reads
            linwatch.reading(linear.issues, now)
        for e in linwatch.poll(time.monotonic()):
            trail.add(e["job"])  # written to the trail here, as it is found: whatever the island does with the card, it is not lost
            events.append(e)
        known = karlo_ended | set(gone.ended)
        listed = {p["url"] for p in open_now} if open_now_read else None
        trail.resolve(events, open_now, known | set(settle.update(trail.read(), listed, time.monotonic(), known | set(gone.asking) | set(gone.until))))
        open_now, open_now_read = [], False
        trail_rows = trail.read()
        state = json.dumps([told, checks.told, forecast.state(), watch.state(), karlo.state(), linear.state(), linwatch.state()])
        if state != saved:
            save(told, checks.told, forecast.state(), watch.state(), karlo.state(), linear.state(), linwatch.state())
            saved = state
        if not asleep and time.monotonic() - renew_at >= RENEW_EVERY:
            renew, renew_at = renew_blind(now), time.monotonic()
        health = {k: v for k, v in (("prs", {"since": int(gh_since * 1000), "after": GH_BLIND} if gh_since else None),
                                    ("limits", limits_blind(files, now)), ("renew", renew)) if v}
        main_rows = watch.rows()
        linear_view = dict(linear.view(), ops=writes.view(), details=details.view())
        view = json.dumps([limits, rows, opened, health, main_rows, trail_rows, linear_view])
        if events or passed or view != shown:
            print(json.dumps({"limits": limits, "prs": rows, "passed": passed, "open": opened, "events": events, "health": health, "main": main_rows, "trail": trail_rows,
                              "linear": linear_view}), flush=True)
            shown = view


if __name__ == "__main__":
    main()
