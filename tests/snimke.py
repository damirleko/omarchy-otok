#!/usr/bin/env python3
"""Shows every state of the island with made-up data and saves a picture of each.

    python3 tests/snimke.py            # all states
    python3 tests/snimke.py alert list # some
    python3 tests/snimke.py pilula     # only the small island

Pictures go to tests/snimke/<time>/, with the bar and island of the focused
monitor. Checks for each state what `omarchy-shell otok state` says, and at the end that the
shell logged no error of damir.otok. It never types: the keyboard of the text field is tried
by hand (see README.md). Ends with `otok demo ''`, which hands the island back to Orca.
"""
import json, os, subprocess, sys, time

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "snimke", time.strftime("%Y%m%d-%H%M%S"))
NOW = int(time.time() * 1000)
U1 = "11111111-2222-3333-4444-555555555555"


def job(key, name, text, **kw):
    base = {"app": "orca", "avatar": name if name in ("Doktor", "Dizajner", "Pomocnik", "Pregled") else "", "bot": "",
            "selector": "", "chat": "", "text": text, "said": "", "to": "", "options": [], "about": "", "key": key,
            "name": name, "since": NOW - 5 * 60000}
    base.update(kw)
    return base


DOKTOR = job("bot:Doktor:" + U1, "Doktor", "Pregled koda otoka", chat=U1, since=NOW - 42 * 60000,
             said="Pregledao sam Service.qml i Island.qml. Našao sam dvije sitnice i popravljam ih.")
WORKER = job("work:1", "Radnik", "Popravak gumba za spremanje", avatar="Doktor", worker=True)
CARD = job("item:9:z", "Dizajner", "Boja gumba na početnoj", kind="need", to=U1, about="stavku #300: Kakav gumb?",
           ask="Kakav gumb Spremi želiš na početnoj stranici, da ga radnici odmah vide?", said="Gumb Spremi je sada siv i radnici ga ne vide, pa znaju otići bez spremanja. Cilj je da ga se odmah primijeti. Promjena je samo u boji, raspored ostaje isti i može se vratiti jednim klikom.",
           options=["Narančast, u boji teme", "Siv dok nema promjene", "Ostavi kako je"])
ASK = job("ask:1", "Pomoćnik", "Upis u dnevnik", kind="need", avatar="Pomocnik")
FAIL = job("work:2", "Radnik", "Testovi skladišta", kind="error", avatar="Doktor", worker=True)
AMP = dict(app="amp", chat="T-01a26112-c1b5-77c2-b557-fc45ee5228df", where="Provjera popravka H-97", since=NOW - 9 * 60000)
AMP_TEXT = job("amp:T-1:M-1", "Amp", "Dopuniti test i potvrditi poruku predaje?", kind="need", ask="Dopuniti test i potvrditi poruku predaje?",
               said="➡️ Napiši ostaje li poruka kod predaje i tko dopunjuje test.", **AMP)
AMP_ERROR = job("amp:T-1:M-2", "Amp", "Nit je stala na grešci", kind="error", ask="Nit je stala na grešci", **AMP)
AMP_APPROVAL = job("amp:T-1:TU-9", "Amp", "Čeka odobrenje: shell_command", kind="need", ask="rm -rf /tmp/probni-direktorij", **AMP)
CC = job("cc:1", "Claude Desktop", "Ideje za nadogradnju Pilule", app="claude")
LIMITS = [
    {"key": "limit:claude:s", "name": "Claude 5 sati", "group": "Claude", "short": "5h", "pct": 12, "resets": "01:40", "text": ""},
    {"key": "limit:claude:w", "name": "Claude tjedni", "group": "Claude", "short": "tj", "pct": 83, "resets": "pon", "text": ""},
    {"key": "limit:agy:s", "name": "Gemini 5 sati", "group": "Gemini", "short": "5h", "pct": 9, "resets": "02:10", "text": ""},
    {"key": "limit:agy:w", "name": "Gemini tjedni", "group": "Gemini", "short": "tj", "pct": 41, "resets": "sub", "text": ""},
    {"key": "limit:agy:c", "name": "Claude Google tjedni", "group": "Claude Google", "short": "tj", "pct": 97, "resets": "ned", "text": ""},
]
# Limits near their end, as the overview and the card draw them from 9.12.2026. (what is left: yellow from 20 %, red from 5 %, locked at 0)
EDGE = [dict(l, pct=p) for l, p in zip(LIMITS, (19, 81, 96, 100, 41))]
PRS = [{"key": "pr:https://github.com/x/y/pull/7", "app": "news", "kind": "prwait", "url": "https://github.com/x/y/pull/7",
        "title": "PR #7: provjere traju", "text": "Gumb Spremi", "critical": False, "since": NOW - 90000}]


BOTS = [{"bot": b, "name": b.replace("Pomocnik", "Pomoćnik"), "avatar": b} for b in ("Doktor", "Dizajner", "Pomocnik", "Pregled")]
DONE = [dict(job("done:%d" % i, n, t), at=int(time.time() * 1000) - i * 1000, ms=m * 60000) for i, (n, t, m) in enumerate((
    ("Doktor", "Limiti izvan pilule", 18), ("Doktor", "Čišćenje koda otoka", 41), ("Doktor", "Glađa kapljica", 26), ("Dizajner", "Skica kapljice", 34),
    ("Pregled", "Pregled otoka 1.11.2 (samo čitanje, mala izmjena)", 12), ("Radnik", "Live kartica", 52), ("Doktor", "Sedmi se ne vidi", 1)))]
OPEN = [{"key": "pr:%d" % n, "url": "https://github.com/primjer/repo/pull/%d" % n, "text": t, "kind": k} for n, t, k in (
    (412, "Boje tablice", "prfail"), (415, "Filtar skladišta po regalu i kolicima", "prwait"), (409, "Ispis naloga", "prdone"))]


def snap(active=(), wait=(), events=(), limits=LIMITS, prs=(), done=(), opened=()):
    return {"active": list(active), "wait": list(wait), "events": list(events), "limits": list(limits), "prs": list(prs),
            "bots": BOTS, "done": list(done), "open": list(opened)}


# name -> (snapshot, IPC calls after it, what state() must say)
STATES = {
    # Start and done are no cards (12.12.2026.): a drop with the agent's logo comes out of the capsule (AgentDrop.qml).
    # The check is made while the drop hangs free (it takes 0.4 s to gather, then 2 s in all), and nothing is open.
    "start": (snap([DOKTOR], events=[{"k": "start", "job": DOKTOR}]), [], {"shown": "", "agent": "start", "wide": False}),
    "start-claude": (snap([CC], events=[{"k": "start", "job": CC}]), [], {"shown": "", "agent": "start", "wide": False}),
    "done": (snap([], events=[{"k": "done", "job": dict(DOKTOR, ms=42 * 60000)}]), [], {"shown": "", "agent": "done", "wide": False}),
    "alert": (snap([DOKTOR], [CARD], [{"k": "alert", "job": CARD}]), [], {"shown": "alert"}),
    "reply": (snap([DOKTOR], [CARD], [{"k": "alert", "job": CARD}]), [["reply", CARD["key"]]], {"shown": "alert"}),
    "error": (snap([], [FAIL], [{"k": "alert", "job": FAIL}]), [], {"shown": "alert"}),
    "amp-text": (snap([], [AMP_TEXT], [{"k": "alert", "job": AMP_TEXT}]), [], {"shown": "alert"}),
    "amp-error": (snap([], [AMP_ERROR], [{"k": "alert", "job": AMP_ERROR}]), [], {"shown": "alert"}),
    "amp-approval": (snap([], [AMP_APPROVAL], [{"k": "alert", "job": AMP_APPROVAL}]), [], {"shown": "alert"}),
    # Less text (12.12.2026.): the limits say what is left with a ring, a bar and a color; the buttons are signs with a tip.
    "limits-edge": (snap([DOKTOR], [CARD], limits=EDGE), [["all"]], {"shown": "all", "limits": 5}),
    "limits-edge-card": (snap([DOKTOR], limits=EDGE), [["list"]], {"shown": "list", "limits": 5}),
    # The ring of a limit card is what is left (Damir 9.12.2026.): 80 % used is a ring of 20 %, 100 % an empty one.
    "limit-80": (snap([DOKTOR], events=[{"k": "limit", "job": dict(LIMITS[1], kind="limit", app="news", title="Claude tjedni: ostalo 20 %", text="", critical=False)}]), [], {"shown": "limit"}),
    "limit-100": (snap([DOKTOR], events=[{"k": "limit", "job": dict(LIMITS[1], pct=100, kind="limit", app="news", title="Claude tjedni: potrošeno", text="", critical=True)}]), [], {"shown": "limit"}),
    "list": (snap([DOKTOR, WORKER, CC], [CARD, ASK], prs=PRS), [["list"]], {"shown": "list", "wait": 2}),
    "stale": (snap([DOKTOR], limits=[dict(l, stale=l["group"] != "Gemini") for l in LIMITS]), [["list"]], {"shown": "list"}),
    "pin": (snap([DOKTOR, WORKER]), [["pin", DOKTOR["key"]]], {"shown": ""}),
    "all": (snap([DOKTOR, WORKER, CC], [CARD, ASK], done=DONE, opened=OPEN), [["all"]], {"shown": "all"}),
    "all-work": (snap([DOKTOR, WORKER], done=DONE, opened=OPEN), [["all"]], {"shown": "all"}),
    "all-idle": (snap(), [["all"]], {"shown": "all"}),
    "quiet": (snap([DOKTOR], [CARD]), [["quiet"], ["all"]], {"shown": "all", "quiet": True}),
    "quiet-off": (snap([], [CARD], [{"k": "alert", "job": CARD}] + [{"k": "done", "job": dict(j, ms=9 * 60000)} for j in (DOKTOR, WORKER, CC)]), [["quiet"]],
                  {"shown": "sum", "quiet": False}),
    "keys": (snap([DOKTOR], [CARD], done=DONE, opened=OPEN), [["keys"]], {"shown": "all", "keys": True, "reply": CARD["key"]}),
    "keys-new": (snap([DOKTOR], done=DONE, opened=OPEN), [["keys"]], {"shown": "all", "keys": True, "typing": "new"}),
    "snooze": (snap([DOKTOR], [CARD, ASK]), [["snooze", CARD["key"]]], {"wait": 1}),
    "allread": (snap([DOKTOR], [CARD, ASK]), [["list"], ["allRead"]], {"wait": 0}),
    "answer": (snap([DOKTOR], [CARD], [{"k": "alert", "job": CARD}]), [["answer", CARD["key"], "Siv dok nema promjene"], ["state"]],
               {"wait": 0}),
}

# The small island beside the clock (1.6.0): name -> (snapshot, IPC calls, "name|text|time|more")
OK = [dict(l, pct=min(l["pct"], 60)) for l in LIMITS]
PRF = [dict(PRS[0], kind="prfail", title="PR #7 je pao", critical=True)]
DIZ = job("bot:Dizajner:" + U1, "Dizajner", "Crta pilulu", since=NOW - 47 * 60000)
PILLS = {
    "idle": (snap(limits=OK), [], "|||0"),
    "one": (snap([dict(DOKTOR, since=NOW - 12 * 60000)], limits=OK), [], None),
    "three": (snap([DOKTOR, WORKER, CC], limits=OK), [], "Doktor|Pregled koda otoka||1"),  # one more in the second circle, +1
    "wait": (snap([], [CARD], limits=OK), [], "Dizajner|%s||0" % CARD["ask"]),
    "error": (snap([], [FAIL], limits=OK), [], "Radnik|greška: Testovi skladišta||0"),
    "limit": (snap(), [], "|||0"),
    "limit-radi": (snap([DOKTOR, WORKER, CC]), [], "Doktor|Pregled koda otoka||1"),
    "pr": (snap(limits=OK, prs=PRS), [], None),
    "prfail": (snap(limits=OK, prs=PRF), [], "PR #7|||0"),
    "pin": (snap([DOKTOR, DIZ], limits=OK), [["pin", DIZ["key"]]], None),
    "all": (snap([DOKTOR, WORKER, CC], [CARD], prs=PRS), [], "Dizajner|%s||2" % CARD["ask"]),
    # Done is a drop with a logo, not a mark in the small island (12.12.2026.): the pill stays as it is.
    "done": (snap(limits=OK, events=[{"k": "done", "job": dict(DOKTOR, ms=42 * 60000)}]), [], "|||0"),
    "done-radi": (snap([WORKER], limits=OK, events=[{"k": "done", "job": dict(DOKTOR, ms=42 * 60000)}]), [], None),
}


def pills():
    """Every state of the small island on each monitor, as one picture: pilula.png"""
    mons = json.loads(subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True).stdout)
    files, bad = [], []
    for name, (s, calls, want) in PILLS.items():
        ipc("demo", "")
        time.sleep(0.4)
        ipc("demo", json.dumps(s))
        for c in calls:
            ipc(*c)
        ipc("stretch")
        time.sleep(1.4)
        got = state().get("pill")
        print("pilula %-7s %s" % (name, "NE: %r, treba %r" % (got, want) if want and got != want else "ok " + str(got)))
        bad += [name] if want and got != want else []
        for m in mons:
            files.append(os.path.join(OUT, "pilula-%s-%s.png" % (name, m["name"])))
            subprocess.run(["grim", "-g", "%d,%d 520x26" % (m["x"] + m["width"] // 2 - 260, m["y"]), files[-1]])
    ipc("demo", "")
    subprocess.run(["montage", *files, "-tile", "%dx" % len(mons), "-geometry", "+4+3", os.path.join(OUT, "pilula.png")])
    return bad


def ipc(*args):
    return subprocess.run(["omarchy-shell", "otok", *args], capture_output=True, text=True, timeout=10).stdout.strip()


def state():
    try:
        return json.loads(ipc("state"))
    except ValueError:
        return {}


def shot(name):
    mons = json.loads(subprocess.run(["hyprctl", "monitors", "-j"], capture_output=True, text=True).stdout)
    m = next(x for x in mons if x["focused"])
    g = "%d,%d 900x%d" % (m["x"] + m["width"] // 2 - 450, m["y"], 640)  # the overview grows up to 820
    subprocess.run(["grim", "-g", g, os.path.join(OUT, name + ".png")])


def main(names):
    os.makedirs(OUT, exist_ok=True)
    since = time.strftime("%Y-%m-%d %H:%M:%S")
    # First: the state "snooze" hides the test card for 10 min.
    bad = pills() if not names or names == list(STATES) else []
    for name in names:
        s, calls, want = STATES[name]
        ipc("demo", "")
        time.sleep(0.6)
        ipc("demo", json.dumps(s))
        time.sleep(2.4)  # events are gathered for 0.4 s, then the drop becomes the card
        for c in calls:
            ipc(*c)
            time.sleep(1.6)  # the drop needs its time to become a card, or the shot catches it empty
        got = state()
        miss = {k: (v, got.get(k)) for k, v in want.items() if got.get(k) != v}
        shot(name)
        print("%-8s %s" % (name, "ok" if not miss else "NE: " + ", ".join("%s je %r, treba %r" % (k, g, v) for k, (v, g) in miss.items())))
        if miss:
            bad.append(name)
    ipc("demo", "")
    log = subprocess.run(["journalctl", "--user", "--since", since, "--no-pager"], capture_output=True, text=True).stdout
    errors = [l for l in log.splitlines() if "damir.otok" in l and ("Error" in l or "error" in l)]
    for l in errors[:10]:
        print("journal:", l[l.find("damir.otok"):][:200])
    print("snimke:", OUT)
    return 1 if bad or errors else 0


if __name__ == "__main__":
    names = [] if sys.argv[1:] == ["pilula"] else sys.argv[1:] or list(STATES)
    unknown = [n for n in names if n not in STATES]
    if unknown:
        sys.exit("nepoznato stanje: %s (ima: %s)" % (", ".join(unknown), ", ".join(STATES)))
    sys.exit(main(names))
