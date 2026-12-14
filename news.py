#!/usr/bin/env python3
"""AI limits and the checks of open pull requests; one JSON line when something changed.

Limits come from the files Omarchy's agents panel keeps up to date, so nothing more is asked
of the providers. Pull requests are read with gh (when installed): every 2 minutes, every 30 s
while checks run.
Lines on stdin: "seen <pull request URL>" for a failed one looked at; "mode left" / "mode used"
for the limits display mode. Ends when stdin closes.
"""
import json, os, re, select, shutil, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

HOME = os.path.expanduser("~")
USAGE = HOME + "/.local/state/omarchy/agents/usage/"
STATE = HOME + "/.cache/otok/news.json"
PREFS = HOME + "/.cache/otok/prefs.json"
DAY = HOME + "/.cache/otok/limit-day.json"  # the Claude 5 h limit through today
STEP = 900  # s between two points of it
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
STALE = 600  # s; a refresh that failed once is not worth a mark
GONE = 86400  # s; a plain provider limit not refreshed for a day is not shown
URL = r"https://github\.com/[A-Za-z0-9-]+/(?!\.\.?/)[A-Za-z0-9._-]+/pull/[0-9]+"
QUERY = """query{search(query:"is:pr is:open author:@me sort:updated-desc",type:ISSUE,first:20){nodes{... on PullRequest{
number title url headRefName updatedAt isDraft commits(last:1){nodes{commit{oid statusCheckRollup{state}}}}}}}}"""
KINDS = {"SUCCESS": "ok", "FAILURE": "fail", "ERROR": "fail", "PENDING": "wait", "EXPECTED": "wait"}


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


def emit_entry(provider, data, raw_limits, now, mode, acc=None, is_primary_key=True):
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
        if not is_primary_key and acc_full:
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
            rows = []
            for idx, acc in ordered:
                rows.extend(emit_entry(provider, data, acc["limits"], now, mode, acc=acc, is_primary_key=(idx == primary_idx)))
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


def repo_of(url):
    parts = str(url or "").split("/")
    return parts[4] if len(parts) > 4 else ""


def fetch_prs():
    """[pull requests], or None when GitHub did not answer or gh is not installed"""
    if shutil.which("gh") is None:
        return None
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
                            "check": kind, "draft": n.get("isDraft") is True, "branch": clip(n.get("headRefName"), 200), "updated": epoch(n.get("updatedAt"))})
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
        title = "PR #%d" % p["number"]
        return {"key": "pr:" + p["url"], "app": "news", "kind": kind, "url": p["url"], "title": title, "text": p["text"],
                "critical": kind == "prfail", "since": int(self.since.get(p["url"], 0) * 1000)}


def open_rows(prs):
    """Every open pull request, the last changed first, for the overview"""
    kinds = {"ok": "prdone", "fail": "prfail", "wait": "prwait"}
    return [{"key": "pr:" + p["url"], "url": p["url"], "repo": repo_of(p["url"]), "text": p["text"],
             "kind": kinds.get(p["check"], "pr"), "draft": p.get("draft", False), "branch": p.get("branch", "")} for p in prs]


def load():
    try:
        with open(STATE) as f:
            d = json.load(f)
        return dict(d["limits"]), d["prs"] if isinstance(d["prs"], dict) else None
    except Exception:
        return {}, None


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


def save(limits, prs):
    write_json(STATE, {"limits": limits, "prs": prs})


def day_of(now):
    return time.strftime("%Y-%m-%d", time.localtime(now))


def load_day(now):
    try:
        with open(DAY) as f:
            d = json.load(f)
        if d.get("day") == day_of(now):
            return {"day": d["day"], "points": [[int(t), int(v)] for t, v in d["points"]][-200:]}
    except Exception:
        pass
    return {"day": day_of(now), "points": []}


def track_day(day, limits, now):
    """The used percent of the active Claude 5 h limit, a point each STEP, only for today (Dan u brojkama)."""
    if day["day"] != day_of(now):
        day = {"day": day_of(now), "points": []}
    l = next((l for l in limits if l.get("group") == "Claude" and l.get("short") == "5h" and l.get("active") is not False
              and not l.get("stale") and not l.get("paused")), None)
    if l is None:
        return day, False
    ms, pts = int(now * 1000), day["points"]
    if pts and ms - pts[-1][0] < STEP * 1000:
        return day, False
    day["points"] = (pts + [[ms, int(l["pct"])]])[-200:]
    return day, True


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
    mode = load_mode()
    has_gh = shutil.which("gh") is not None
    checks, files, stamps = Checks(prs_told), {}, {}
    day = load_day(time.time())
    rows, opened, shown, saved, buf = [], [], None, None, b""
    pool, asked, next_at, offline = ThreadPoolExecutor(max_workers=1), None, 0, 0
    while True:
        if select.select([0], [], [], 2)[0]:
            chunk = os.read(0, 4096)
            if not chunk:
                os._exit(0)  # not waiting for GitHub
            *lines, buf = (buf + chunk).split(b"\n")
            for line in lines:
                cmd, _, arg = line.decode("utf-8", "replace").strip().partition(" ")
                if cmd == "seen" and checks.told and arg in checks.told:
                    checks.told[arg]["seen"] = True
                    rows = [r for r in rows if r["url"] != arg or r["kind"] != "prfail"]
                elif cmd == "mode" and arg in ("left", "used"):
                    if arg != mode or not os.path.exists(PREFS):
                        mode = arg
                        save_mode(mode)
        now, events = time.time(), []
        scan_usage(files, stamps)
        limits = read_limits(files, now, mode)
        events += limit_events(limits, told, mode)
        day, moved = track_day(day, limits, now)
        if moved:
            write_json(DAY, day)
        if has_gh and asked is None and time.monotonic() >= next_at:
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
        picture = json.dumps([limits, rows, opened, day])
        if events or picture != shown:
            print(json.dumps({"limits": limits, "prs": rows, "open": opened, "events": events, "day": day["points"]}), flush=True)
            shown = picture


if __name__ == "__main__":
    main()
