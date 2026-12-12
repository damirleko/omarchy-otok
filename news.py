#!/usr/bin/env python3
"""AI limits and the checks of Damir's open pull requests; one JSON line when something changed.

Limits come from the files Omarchy's agents panel keeps up to date, so nothing more is asked
of the providers. Pull requests are read with gh: every 2 minutes, every 30 s while checks run.
Lines on stdin: "seen <pull request URL>" for a failed one Damir looked at. Ends when stdin closes.
"""
import json, os, re, select, subprocess, time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

HOME = os.path.expanduser("~")
USAGE = HOME + "/.local/state/omarchy/agents/usage/"
STATE = HOME + "/.cache/otok/news.json"
# What is left, not what is used (Damir, 9.12.2026.): warning from 20 % left, urgent from 5 % left. The level told
# is kept as the percent used it was before (80, 95), so what news.json already holds still means the same.
WARN_LEFT, CRITICAL_LEFT = 20, 5
WARN, CRITICAL = 100 - WARN_LEFT, 100 - CRITICAL_LEFT
# (file, label there) -> key, name, short name of its column, short name of the limit
LIMITS = (("claude", "Session (5-hour)", "Claude 5 sati", "Claude", "5h"),
          ("claude", "Weekly (7-day)", "Claude tjedni", "Claude", "tj"),
          ("claude", "Fable Weekly", "Claude Fable tjedni", "Claude Fable", "tj"),
          ("agy", "Session (5-hour)", "Gemini 5 sati", "Gemini", "5h"),
          ("agy", "Weekly (7-day)", "Gemini tjedni", "Gemini", "tj"),
          ("agy", "Claude/GPT Weekly", "Claude Google tjedni", "Claude Google", "tj"))
DAYS = ("pon", "uto", "sri", "čet", "pet", "sub", "ned")
SLOW, FAST, OFFLINE, STEADY, OLD = 120, 30, 300, 25, 14 * 86400
STALE = 600  # s; a refresh that failed once is not worth a mark
GONE = 86400  # s; a limit not refreshed for a day is not shown (an ended subscription, Damir 8.12.2026.)
URL = r"https://github\.com/[A-Za-z0-9-]+/(?!\.\.?/)[A-Za-z0-9._-]+/pull/[0-9]+"
QUERY = """query{search(query:"is:pr is:open author:@me sort:updated-desc",type:ISSUE,first:20){nodes{... on PullRequest{
number title url updatedAt isDraft commits(last:1){nodes{commit{oid statusCheckRollup{state}}}}}}}}"""
KINDS = {"SUCCESS": "ok", "FAILURE": "fail", "ERROR": "fail", "PENDING": "wait", "EXPECTED": "wait"}


def clip(v, n=90):
    v = re.sub(r"\s+", " ", re.sub(r"[\x00-\x1f]", " ", str(v or ""))).strip()
    return v if len(v) <= n else v[: n - 1] + "…"


def epoch(v):
    try:
        return datetime.fromisoformat(str(v).replace("Z", "+00:00")).timestamp()
    except ValueError:
        return 0


def read_limits(files, now):
    out = []
    for f, label, name, group, short in LIMITS:
        found = next((x for x in (files.get(f) or {}).get("limits") or [] if isinstance(x, dict) and x.get("label") == label), None)
        if not found or not isinstance(found.get("percent"), (int, float)):
            continue
        reset = epoch(found.get("resetsAt"))
        fetched = files[f].get("limitsFetchedAt")
        if isinstance(fetched, (int, float)) and fetched > 0 and now - fetched / 1000 > GONE:
            continue
        stale = files[f].get("limitsStale") is True and now - (fetched if isinstance(fetched, (int, float)) else 0) / 1000 > STALE
        # Past its reset the file still holds the old number until the next refresh.
        pct = 0 if 0 < reset <= now else max(0, min(100, int(found["percent"] * 100 + 0.5)))
        at = datetime.fromtimestamp(reset) if reset > now else None
        today = at and at.date() == datetime.fromtimestamp(now).date()
        out.append({"key": "limit:%s:%s" % (f, label), "name": name, "group": group, "short": short, "pct": pct, "stale": stale,
                    "resetsAt": int(reset) if at else 0,
                    "resets": "" if not at else at.strftime("%H:%M") if today or short == "5h" else DAYS[at.weekday()],
                    "text": "Ostalo %d %%" % (100 - pct) + ("" if not at else ", obnova %su %s" % ("" if today else DAYS[at.weekday()] + " ", at.strftime("%H:%M")))})
    return out


def level(pct):
    return CRITICAL if pct >= CRITICAL else WARN if pct >= WARN else 0


def limit_events(limits, told):
    """Each level is told once, and again only after the limit was renewed. An old number tells nothing."""
    events = []
    for l in limits:
        if l.get("stale"):
            continue
        now, before = level(l["pct"]), told.get(l["key"], 0)
        if now > before:
            left = 100 - l["pct"]
            events.append({"k": "limit", "job": dict(l, kind="limit", app="news", critical=now == CRITICAL, title="%s: %s" % (
                l["name"], "ostalo %d %%" % left if left else "potrošeno"),
                text=l.get("text", "").partition(", ")[2].capitalize() or l.get("text", ""))})
        # A few percent down is rounding or another account, not a renewal.
        told[l["key"]] = before if now < before <= l["pct"] + 5 else now
    return events


def fetch_prs():
    """[pull requests], or None when GitHub did not answer"""
    try:
        p = subprocess.run(["timeout", "20", "gh", "api", "graphql", "-f", "query=" + QUERY], capture_output=True, text=True, timeout=25, cwd="/tmp",
                           stdin=subprocess.DEVNULL)  # stdin is the island's
        d = json.loads(p.stdout)
        if p.returncode or d.get("errors"):
            return None
        nodes = d["data"]["search"]["nodes"]
        out = []
        for n in nodes:
            commit = n["commits"]["nodes"][0]["commit"] if n.get("commits", {}).get("nodes") else {}
            kind = KINDS.get((commit.get("statusCheckRollup") or {}).get("state"), "")  # "" right after a push
            if re.fullmatch(URL, str(n.get("url"))):
                out.append({"url": n["url"], "number": int(n["number"]), "text": clip(n.get("title")), "oid": str(commit.get("oid")),
                            "check": kind, "draft": n.get("isDraft") is True, "updated": epoch(n.get("updatedAt"))})
        return out
    except Exception:
        return None


class Checks:
    """Turns readings of pull requests into rows for the list and events."""

    def __init__(self, told):
        self.told = told  # url -> {oid, check: what was told last, seen}; None before the first reading ever
        self.since, self.good = {}, {}  # url -> when its checks were first seen running; (oid, since when) passed

    def update(self, prs, now):
        first, old, listed = self.told is None, self.told or {}, {p["url"] for p in prs}
        # One missing from this answer keeps what is known of it.
        told, rows, events = {u: t for u, t in old.items() if u not in listed}, [], []
        for p in prs:
            url, check = p["url"], p["check"]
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
        title = {"prdone": "PR #%d je prošao", "prfail": "PR #%d je pao", "prwait": "PR #%d: provjere traju"}[kind] % p["number"]
        return {"key": "pr:" + p["url"], "app": "news", "kind": kind, "url": p["url"], "title": title, "text": p["text"],
                "critical": kind == "prfail", "since": int(self.since.get(p["url"], 0) * 1000)}


def open_rows(prs):
    """Every open pull request, the last changed first, for the overview"""
    kinds = {"ok": "prdone", "fail": "prfail", "wait": "prwait"}
    return [{"key": "pr:" + p["url"], "url": p["url"], "text": p["text"], "kind": kinds.get(p["check"], "pr"), "draft": p.get("draft", False)} for p in prs]


def load():
    try:
        with open(STATE) as f:
            d = json.load(f)
        return dict(d["limits"]), d["prs"] if isinstance(d["prs"], dict) else None
    except Exception:
        return {}, None


def save(limits, prs):
    try:
        os.makedirs(os.path.dirname(STATE), mode=0o700, exist_ok=True)
        with open(STATE + ".tmp", "w") as f:
            json.dump({"limits": limits, "prs": prs}, f)
        os.replace(STATE + ".tmp", STATE)
    except OSError as e:
        print("otok: news.json se ne da spremiti: %s" % e, flush=True, file=__import__("sys").stderr)


def main():
    os.umask(0o077)
    os.makedirs(os.path.dirname(STATE), mode=0o700, exist_ok=True)
    told, prs_told = load()
    checks, files, stamps = Checks(prs_told), {}, {}
    rows, opened, shown, saved, buf = [], [], None, None, b""
    pool, asked, next_at, offline = ThreadPoolExecutor(max_workers=1), None, 0, 0
    while True:
        if select.select([0], [], [], 2)[0]:
            chunk = os.read(0, 4096)
            if not chunk:
                os._exit(0)  # not waiting for GitHub
            *lines, buf = (buf + chunk).split(b"\n")
            for line in lines:
                cmd, _, url = line.decode("utf-8", "replace").partition(" ")
                if cmd == "seen" and checks.told and url in checks.told:
                    checks.told[url]["seen"] = True
                    rows = [r for r in rows if r["url"] != url or r["kind"] != "prfail"]
        now, events = time.time(), []
        for f in {l[0] for l in LIMITS}:
            try:
                m = os.stat(USAGE + f + ".json").st_mtime_ns
                if m != stamps.get(f):
                    with open(USAGE + f + ".json") as h:
                        files[f] = json.load(h)
                    stamps[f] = m
            except FileNotFoundError:
                files.pop(f, None)  # the account is gone, and so are its limits
                stamps.pop(f, None)
            except (OSError, ValueError):
                pass  # being written; next time
        limits = read_limits(files, now)
        events += limit_events(limits, told)
        if asked is None and time.monotonic() >= next_at:
            asked = pool.submit(fetch_prs)
        if asked is not None and asked.done():
            prs, asked = asked.result(), None
            if prs is not None:
                rows, new = checks.update(prs, now)
                opened = open_rows(prs)
                events += new
                offline = 0
            else:
                # GitHub does not answer: try again soon; after two misses whether checks still run is
                # not known, so the time they run does not count on.
                offline += 1
                if offline >= 2:
                    rows = [r for r in rows if r["kind"] != "prwait"]
                    opened = [dict(r, kind="pr") if r["kind"] == "prwait" else r for r in opened]
            next_at = time.monotonic() + (FAST if prs is None and offline < 2 else OFFLINE if prs is None else FAST if checks.since or checks.unsure() else SLOW)
        state = json.dumps([told, checks.told])
        if state != saved:
            save(told, checks.told)
            saved = state
        picture = json.dumps([limits, rows, opened])
        if events or picture != shown:
            print(json.dumps({"limits": limits, "prs": rows, "open": opened, "events": events}), flush=True)
            shown = picture


if __name__ == "__main__":
    main()
