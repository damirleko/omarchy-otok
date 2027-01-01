#!/usr/bin/env python3
"""Follow Orca's bots and workers, Damir's own Claude sessions and his Amp threads; print one
JSON line whenever something changed.

Orca writes its databases only when something happens, so their modification times
(never their contents) say when to ask the Orca CLI again. An idle Orca costs a few
stat calls a second. Claude Code (terminal and Claude Desktop) keeps a small status file
per session in ~/.claude/sessions; only those .json files are read there. Amp threads live
on Amp's servers: the Amp CLI lists them every few seconds while busy, every minute for two
hours after the last change, and every five minutes while cold; a thread is read whole when it
changed and, for two hours after its last change of state, now and then (its list entry may not).
Lines on stdin: "seen <key>"; "sleep" (the screen is locked: no Amp calls, Orca only when something happens),
"wake" (unlocked: look at everything at once) and "poke" (the overview opens: ask Amp at once).
Ends when stdin closes.
"""
import difflib, hashlib, json, os, re, select, shutil, shlex, subprocess, sys, time, unicodedata, urllib.parse
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime

HOME = os.path.expanduser("~")
ENV = {"HOME": HOME, "PATH": "/usr/bin:/bin"}
# Orca's CLI is Node: without this every call compiles the same code again. The cache grows with every version of Orca and
# nothing cleans it, so it lives where it goes away at logout.
if "NODE_COMPILE_CACHE" in os.environ:
    ENV["NODE_COMPILE_CACHE"] = os.environ["NODE_COMPILE_CACHE"]
elif os.environ.get("XDG_RUNTIME_DIR"):
    ENV["NODE_COMPILE_CACHE"] = os.path.join(os.environ["XDG_RUNTIME_DIR"], "otok-node-cache")
ORCA = HOME + "/.config/orca/"


def orca_shims():
    return (ORCA + "linux-orca-cli-shim/orca-ide", ORCA + "linux-orca-cli-shim/orca")


def find_orca_cli():
    for p in (HOME + "/.local/bin/orca-ide", shutil.which("orca-ide"), shutil.which("orca"), *orca_shims()):
        if p and os.access(p, os.X_OK):
            return p
    return HOME + "/.local/bin/orca-ide"


CLI = find_orca_cli()
SESSIONS = HOME + "/.claude/sessions/"
SEEN = HOME + "/.cache/otok/seen.json"
DONE = HOME + "/.cache/otok/done.json"  # what was done today, for the overview
ASKS = HOME + "/.cache/otok/ask/"  # questions of Claude that ask.py can answer
ASSETS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "assets")
# What to ask again when a file changes.
WATCHED = {"agent-session-domain.db-wal": "turns", "bot-items.sqlite-wal": "items",
           "orchestration.db-wal": "work", "bot-work.sqlite-wal": "work"}
TICK, GAP, SLOW, FULL, DAY = 0.1, 3, 8, 60, 86400000  # GAP: a card with a question; SLOW: the rest
STUCK = 300  # s: failing this long is not slowness
WAIT, BEAT = 8, 30  # s: for an answer of Orca; between two lines at most, or the island takes this for hanging
GIT_WAIT = 1.5  # s: for `git branch --show-current` in a local Amp thread folder
GOES_ON = "Nastavlja posao"  # mail without a subject
DONE_KEPT = 200  # steps in done.json: one long job can have dozens
DONE_SAID = 240  # characters of the last reply kept with a step (200 steps in each reading)
OWING = 60000  # ms: a chat whose last reply may not have been written yet is read again this long
GENERIC_DONE = {"novi chat", "new chat", "untitled"}


def amp_path():
    """The Amp CLI that can be run now, or "": it can be removed or installed while this runs"""
    return next((p for p in (HOME + "/.local/bin/amp", HOME + "/.amp/bin/amp", "/usr/bin/amp") if os.access(p, os.X_OK)), "")


AMP = amp_path()
AMP_EVERY, AMP_IDLE, AMP_COLD, AMP_AGAIN, AMP_READS = 8, 60, 300, 60, 6  # s between lists (busy / recent / cold); s before a working thread is read again; reads a round
AMP_WORKING, AMP_QUIET = 16, 180  # s: a working thread is read at most this often when its list entry changes; a finished one, when it does not
AMP_BUSY = 120000  # ms: a thread whose state changed this recently counts as busy: the list is asked every AMP_EVERY
AMP_WATCH = 2 * 3600000  # ms: a thread whose state changed this recently keeps AMP_IDLE and is read again now and then, even when it looks finished
# Where a thread runs: "orb" (sandbox), "runner" (local-client: Damir's machine), "space" (virtual). Else "".
EXEC = {"sandbox": "orb", "local-client": "runner", "virtual": "space"}
ASLEEP = 1.0  # s: the loop's tick while the screen is locked


RUNNING = set()  # process groups of CLI calls still going, ended with watch.py
HEALTH = {}  # Otok 1.67.0: source -> when (ms) it began not to answer; the island counts it blind after a while


def now_ms():
    return int(time.time() * 1000)


def call(argv):
    """What a CLI prints, or None when it takes longer than WAIT"""
    # A group of its own: what it started can hold the pipe open after it is gone.
    with subprocess.Popen(argv, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True,
                          cwd="/tmp", env=ENV, start_new_session=True) as p:
        RUNNING.add(p.pid)
        try:
            return p.communicate(timeout=WAIT)[0]
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, 9)
            return None
        finally:
            RUNNING.discard(p.pid)


def run(*args):
    """What the Orca CLI answers, or None"""
    try:
        out = call([CLI, *args, "--json"])
        if out is None:
            return None
        d = json.loads(out)
        if d.get("ok"):
            return d.get("result")
        err = d.get("error") or {}
        print("orca %s: %s" % (" ".join(args), clip(err.get("message"), 200)), file=sys.stderr, flush=True)
        # A refusal is an answer (asking again will not help); anything else may pass.
        return {} if err.get("code") == "invalid_argument" else None
    except Exception as e:
        print("orca %s: %s" % (" ".join(args), clip(repr(e), 200)), file=sys.stderr, flush=True)
        return None


def orca_up():
    """Whether Orca runs: its runtime file names a living process. Costs no CLI call."""
    try:
        with open(ORCA + "orca-runtime.json") as f:
            os.kill(int(json.load(f)["pid"]), 0)
        return True
    except PermissionError:
        return True
    except Exception:
        return False


def amp_health(listed):
    """The list of Amp threads came or did not: blind since the first miss, until a call works. A locked screen asks nothing."""
    if SLEEPING[0]:
        return
    if isinstance(listed, list):
        HEALTH.pop("amp", None)
    else:
        HEALTH.setdefault("amp", now_ms())


def clip(v, n=90):
    v = re.sub(r"\s+", " ", re.sub(r"[\x00-\x1f]", " ", str(v or ""))).strip()
    return v if len(v) <= n else v[: n - 1] + "…"


SAID = 300  # how much of a last reply the island shows
ASK, NOTE = 2000, 800  # a question and the line under an answer: the card grows with them
ASK_NEAR = 5000  # ms
PERM_GRACE = 3000  # ms: so long after its file is gone, the card of an answered request is still the same one
SAID_EVERY = 30000  # ms between reads of a chat that keeps working
UUID = r"^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}\Z"


BEST = r"\s*\((recommended|preporu\w*)\)\s*$"  # how an offered answer says it is the advised one


def short(label):
    """An offered answer as its button shows it."""
    return clip(re.sub(BEST, "", str(label), flags=re.I), 300)


def extras(options):
    """What the buttons show besides the answers: the line under each, and which one is advised (-1: none)."""
    pairs = [(o.get("label"), o.get("description")) if isinstance(o, dict) else (o, "") for o in options]
    pairs = [(l, d) for l, d in pairs if l]
    best = next((i for i, (l, _) in enumerate(pairs) if re.search(BEST, str(l), flags=re.I)), -1)
    return {"notes": [plain(d, NOTE) for _, d in pairs], "best": best}


def plain(text, n=SAID):
    """A reply as the island shows it: one line of words, without Markdown marks."""
    t = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", str(text or ""))
    t = re.sub(r"^[ \t]*```.*$", "", t, flags=re.M)  # a code fence with its language
    t = re.sub(r"^[ \t]*(?:>[ \t]*)+", "", t, flags=re.M)  # > and # are marks only where a line begins:
    t = re.sub(r"^[ \t]*#{1,6}[ \t]+", "", t, flags=re.M)  # "PR #42" and "x > 5" stay
    t = re.sub(r"\*{2,}|`+", "", t)
    t = re.sub(r"(?<![\w*])\*(?![\s*])([^*\n]+)(?<!\s)\*(?![\w*])", r"\1", t)  # *slanted*, not *.tmp
    t = re.sub(r"(?<!\w)_+|_+(?!\w)", "", t)  # not the _ inside a word
    t = re.sub(r"^\s*[-•]\s+", "", t, flags=re.M)
    t = clip(t, n)
    return "" if t == "NO_REPLY" else t


def paras(text, n):
    """As plain, but an empty line between paragraphs stays, for what is long enough to need them."""
    parts = (plain(p, n) for p in re.split(r"\n[ \t]*\n", str(text or "")))
    t = "\n\n".join(p for p in parts if p)
    return t if len(t) <= n else t[: n - 1] + "…"


# Permission requests of Claude (ask.py): what the card shows whole and verbatim can be allowed on the island, and so can what is only too long for it (Damir, 17.12.2026.: the card does not grow, it says that this is not all). The rest is only refused there or opened in Claude.
PERM_LINES, PERM_COLS = 8, 36  # most rows of a command on the card; columns in a row at its narrowest (Service.qml checks that none wraps again)
PERM_MORE = "↩"  # ends a row that goes on in the next one
PERM_OPTIONS = ["Dozvoli", "Odbij"]
PERM_REFUSE = PERM_OPTIONS[1:]  # for what cannot be shown as it is
PERM_TOOLS = {"Bash": ("bash", "Želi pokrenuti naredbu", {"command", "description", "timeout", "run_in_background", "dangerouslyDisableSandbox"}),
              "Edit": ("edit", "Želi urediti datoteku", {"file_path", "old_string", "new_string", "replace_all"}),
              "Write": ("write", "Želi zapisati datoteku", {"file_path", "content"})}
PERM_OTHER = "Ovo otvori u Claudeu"
PERM_SHOWN = 2000  # characters kept of what is too long: only a start of it is shown
PERM_BIG, PERM_MIDDLE = 8000, 400  # a change of a file is measured only up to this many characters, and (past what both texts share at the ends) this many lines
PERM_SIGN = 2  # columns of the row of a change that its kind takes (Service.qml draws the sign there)
PERM_KEEP, PERM_SKIP = 1, 3  # unchanged rows kept next to a change; so many or more unchanged rows may be left out, with a mark
INVISIBLE = {0x115F, 0x1160, 0x2800, 0x3164, 0xFFA0}  # look like nothing but are not marks of the kinds below


def perm_hidden(text, newline):
    """Whether the text has what cannot be seen as it is: control, format and unassigned marks, spaces other than a plain one, combining marks, and writing that runs right to left."""
    for c in text:
        k = unicodedata.category(c)
        if (c == "\n" and newline) or c == " ":
            continue
        if k[0] in "CM" or k in ("Zs", "Zl", "Zp") or ord(c) in INVISIBLE or unicodedata.bidirectional(c) in ("R", "AL", "AN"):
            return True
    return False


def count_lines(text):
    return text.count("\n") + (1 if text and not text.endswith("\n") else 0)


def perm_rows(text, cols=PERM_COLS):
    """The rows the card draws, so that what is seen is exactly the text: real lines are cut at `cols` columns, only
    between two characters that are not spaces, and a cut row ends in PERM_MORE. None when that cannot be done:
    a space or other blank at the end of a line or of the text, the mark itself in the text, a stretch with no place to cut.
    Joined with \n, and with each PERM_MORE and the \n after it taken out, the rows give the text back."""
    if PERM_MORE in text or text != text.rstrip() or any(l != l.rstrip() for l in text.split("\n")):
        return None
    wide = lambda c: 2 if unicodedata.east_asian_width(c) in "WF" else 1
    cap, rows = cols - wide(PERM_MORE), []
    for line in text.split("\n"):
        i, n = 0, len(line)
        while True:
            w = p = j = 0  # columns up to j; p: the longest cut that leaves room for the mark
            while j < n - i and w + wide(line[i + j]) <= cols:
                w += wide(line[i + j])
                j += 1
                if w <= cap:
                    p = j
            if i + j >= n:
                rows.append(line[i:])
                break
            while p > 0 and (line[i + p - 1] == " " or line[i + p] == " "):
                p -= 1
            if p == 0:
                return None
            rows.append(line[i:i + p] + PERM_MORE)
            i += p
            if len(rows) > PERM_LINES:
                return rows  # more than the card has: the caller calls it too long, no need to measure the rest
    return rows


def rows_word(n, *words):
    one, few, many = words or ("nepromijenjen redak", "nepromijenjena retka", "nepromijenjenih redaka")
    return "%d %s" % (n, one if n % 10 == 1 and n % 100 != 11 else few if 2 <= n % 10 <= 4 and not 12 <= n % 100 <= 14 else many)


def perm_diff(old, new):
    """The change of an Edit as the rows of the card: ([{"k": kind, "t": text}], lines that come, lines that go), or why it cannot be shown whole ("other", "long").
    kind: "-" goes, "+" comes, " " stays, "…" is a mark for unchanged rows left out (its text says how many). A long line is cut as in perm_rows
    (PERM_SIGN columns narrower); all rows of a line have its kind. Only what is shown is looked at twice; the size is capped before anything is compared."""
    if old == new:
        return "other"
    if len(old) + len(new) > PERM_BIG:
        return "long"
    a, b = (old.split("\n") if old else []), (new.split("\n") if new else [])
    cut = lambda line: perm_rows(line, PERM_COLS - PERM_SIGN)
    if any(cut(l) is None for l in a + b):
        return "other"  # a blank at the end of a line, the mark itself, nowhere to cut
    head = 0
    while head < min(len(a), len(b)) and a[head] == b[head]:
        head += 1
    tail = 0
    while tail < min(len(a), len(b)) - head and a[-1 - tail] == b[-1 - tail]:
        tail += 1
    mid_a, mid_b = a[head:len(a) - tail], b[head:len(b) - tail]
    if len(mid_a) + len(mid_b) > PERM_MIDDLE:
        return "long"
    parts = [("=", a[:head])]
    for op, i1, i2, j1, j2 in difflib.SequenceMatcher(None, mid_a, mid_b, autojunk=False).get_opcodes():
        if op == "equal":
            parts.append(("=", mid_a[i1:i2]))
        else:
            parts += [("-", mid_a[i1:i2]), ("+", mid_b[j1:j2])]
    parts.append(("=", a[len(a) - tail:]))
    out, plus, minus = [], 0, 0
    for n, (kind, lines) in enumerate(parts):
        if not lines:
            continue
        if kind == "=":
            before = PERM_KEEP if any(k != "=" and l for k, l in parts[:n]) else 0
            after = PERM_KEEP if any(k != "=" and l for k, l in parts[n + 1:]) else 0
            skip = len(lines) - before - after
            if skip >= PERM_SKIP:
                lines = lines[:before] + [None] + lines[len(lines) - after:]
        else:
            plus, minus = plus + (kind == "+") * len(lines), minus + (kind == "-") * len(lines)
        for line in lines:
            if line is None:
                out.append({"k": "…", "t": rows_word(skip)})
            else:
                out += [{"k": " " if kind == "=" else kind, "t": r} for r in cut(line)]
            if len(out) > PERM_LINES:
                return "long"
    return out, plus, minus


def file_lines(path):
    """Lines the file has now; None when it is too big or unreadable."""
    try:
        if os.path.getsize(path) > 2000000:
            return None
        with open(path, "rb") as f:
            return count_lines(f.read().decode("utf-8", "ignore"))
    except FileNotFoundError:
        return 0
    except OSError:
        return None


def perm_view(tool, given):
    """(the question, what the card shows) of a request for permission, or None for a tool the island does not answer.
    fits: the whole of it, as it is, can be seen on the card. Otherwise `why`: "long" can still be allowed, "other" only refused."""
    if tool not in PERM_TOOLS:
        return None
    kind, question, known = PERM_TOOLS[tool]
    given = given if isinstance(given, dict) else {}
    text = given.get("command" if kind == "bash" else "file_path")
    ok = set(given) <= known and isinstance(text, str) and text.strip() != ""
    lines = ""
    if ok and kind == "bash":
        ok = not given.get("dangerouslyDisableSandbox") and given.get("run_in_background") in (None, False, True)
        if given.get("run_in_background") is True:
            lines = "Radi u pozadini"
    elif ok:
        ok = text.startswith("/")
        if kind == "edit":
            old, new = given.get("old_string"), given.get("new_string")
            ok = ok and isinstance(old, str) and isinstance(new, str) and not given.get("replace_all") and not perm_hidden(old + new, True)
        else:
            content, was = given.get("content"), file_lines(text)
            ok = ok and isinstance(content, str) and was is not None
            if ok:
                old, new = "", content
                lines = "+%d" % count_lines(content) + (" −%d" % was if was else "")
                # Only a new file: of one that is there the card would not show what is lost.
                ok = not os.path.lexists(text) and not perm_hidden(content, True)
    if not isinstance(text, str) or perm_hidden(text, kind == "bash"):
        text, ok = "", False  # it cannot be shown as it is
    why, rows, diff = "" if ok else "other", [], []
    if ok:
        rows = perm_rows(text)
        if rows is None:
            ok, why, rows = False, "other", []
        elif len(rows) > PERM_LINES:
            ok, why, rows = False, "long", []
    if ok and kind == "write":
        new = content[:-1] if content.endswith("\n") else content  # the end of its last line is no row of its own
    if ok and kind != "bash":
        shown = perm_diff(old, new)
        if isinstance(shown, str):
            ok, why, rows = False, shown, []
        elif len(rows) + len(shown[0]) > PERM_LINES:
            ok, why, rows = False, "long", []  # the path and the change share the rows of the card
        else:
            diff, lines = shown[0], " ".join(x for x in ("+%d" % shown[1] if shown[1] else "", "−%d" % shown[2] if shown[2] else "") if x)
    if why == "long" and kind == "bash":
        n = count_lines(text)
        lines = " · ".join(x for x in (lines, "Samo početak" + (", ukupno " + rows_word(n, "redak", "retka", "redaka") if n > 1 else "")) if x)
    elif why == "long":
        lines = "+%d" % count_lines(content if kind == "write" else new) + (" −%d" % count_lines(old) if old else "") + " · sadržaj nije prikazan"
    if len(text) > PERM_SHOWN:
        text = text[:PERM_SHOWN]
    return question, {"kind": kind, "text": text, "rows": rows, "diff": diff, "lines": lines, "fits": ok, "why": why, "limit": PERM_LINES, "long": PERM_OTHER}


def chat_said(chat):
    """The last thing an Orca chat (bot or Damir's own) said, or None when Orca did not answer."""
    r = run("agent", "read", chat, "--limit", "12")
    if r is None:
        return None
    for e in reversed((r or {}).get("entries") or []):
        if e.get("kind") == "message" and e.get("role") == "assistant" and e.get("text"):
            return plain(e["text"])
    return ""


def transcript(d):
    """Where Claude Code keeps a session's conversation."""
    cwd, sid = str(d.get("cwd") or ""), str(d.get("sessionId") or "")
    if not cwd or not re.match(r"^[A-Za-z0-9-]{1,80}$", sid):
        return ""
    return "%s/.claude/projects/%s/%s.jsonl" % (HOME, re.sub(r"[^A-Za-z0-9]", "-", cwd), sid)


files_said = {}  # transcript -> (its time and size, what it said last)


def file_said(path):
    """The last text reply in a Claude Code transcript, read again only when it changed."""
    try:
        s = os.stat(path)
    except (OSError, TypeError):
        return ""
    if files_said.get(path, (0,))[0] != (s.st_mtime_ns, s.st_size):
        if len(files_said) > 50:
            files_said.clear()
        files_said[path] = (s.st_mtime_ns, s.st_size), read_said(path)
    return files_said[path][1]


def read_said(path):
    """Only the end of it is read."""
    try:
        with open(path, "rb") as f:
            f.seek(0, 2)
            f.seek(max(0, f.tell() - 262144))
            data = f.read()
    except OSError:
        return ""
    for line in reversed(data.split(b"\n")):
        if b'"assistant"' not in line:
            continue
        try:
            d = json.loads(line)
        except ValueError:
            continue
        c = (d.get("message") or {}).get("content") if d.get("type") == "assistant" else None
        if isinstance(c, list):
            t = " ".join(str(x.get("text") or "") for x in c if isinstance(x, dict) and x.get("type") == "text").strip()
            if t:
                return plain(t)
    return ""


# ---- what a turn of Claude did, for the card of what is done: only counts, never what is in a file

EDITS = ("Edit", "Write", "MultiEdit", "NotebookEdit")
TESTS = re.compile(r"\b(pytest|unittest|artisan test|(?:npm|pnpm|yarn|bun) (?:run )?test|vitest|jest|phpunit|pest|cargo (?:test|nextest)|go test)\b")
TURN = 4 << 20  # bytes of a transcript's end in which the start of the turn is looked for


def is_prompt(d):
    """What begins a turn: a message, not a tool's result or a note about a task in the background"""
    if d.get("type") != "user" or d.get("isMeta") or d.get("isSidechain") or (d.get("origin") or {}).get("kind") == "task-notification":
        return False
    c = (d.get("message") or {}).get("content")
    if isinstance(c, str):
        return True
    kinds = [x.get("type") for x in c or [] if isinstance(x, dict)]
    return "tool_result" not in kinds and "text" in kinds


def test_result(text):
    """What the output of a test run says, or "" when it does not say it clearly"""
    if re.search(r"^FAILED \(|\b[1-9]\d* failed\b|test result: FAILED", text, re.M):
        return "testovi padaju"
    n = re.search(r"^Ran (\d+) tests?\b.*?^OK\b", text, re.M | re.S) or re.search(r"\b([1-9]\d*) passed\b", text)
    return "testovi prošli (%s)" % n[1] if n else ""


CRASH = re.compile(r"QFATAL|Segmentation fault|core dumped|^Aborted\b", re.M)
SUMMARY = re.compile(r"^Ran \d+ tests?\b|\b[1-9]\d* passed\b|^Totals:|^Datoteka: \d+/\d+|test result: ok|^Tests:\s", re.M)


def test_outcome(text, error=False):
    """{"ok", "text"} of what the output of a test run says ("1035 prolazi", "2 padaju"), or None when it does not say it clearly (or the run
    was broken off): never "ok" unless it is clear that all passed. A failure wins over a pass."""
    sve = re.search(r"^Datoteka: (\d+)/(\d+) prolazi, testova u njima: (\d+)", text, re.M)
    failed = 0
    if sve and int(sve[1]) < int(sve[2]):
        failed = int(sve[2]) - int(sve[1])
    failed = failed or sum(int(n) for m in re.findall(r"^FAILED \((.*?)\)", text, re.M) for n in re.findall(r"(?:failures|errors)=(\d+)", m))
    failed = failed or sum(int(n) for n in re.findall(r"\b([1-9]\d*) failed\b", text))
    failed = failed or sum(int(n) for line in text.split("\n") if re.search(r"\b(?:passed|failed)\b", line) for n in re.findall(r"\b([1-9]\d*) errors?\b", line))
    if failed or re.search(r"^FAILED \(|test result: FAILED", text, re.M):
        n = max(1, failed)
        return {"ok": False, "text": "%d %s" % (n, "pada" if n % 10 == 1 and n % 100 != 11 else "padaju")}
    if error or re.search(r"^(?:Terminated|Interrupted|Killed)\b|KeyboardInterrupt|timed out", text, re.M) or CRASH.search(text):
        return None
    last = text.rfind("Traceback (most recent call last)")
    if last >= 0 and not SUMMARY.search(text, last):
        return None  # a test may print a traceback in its log, but one with no summary after it is the run that fell
    if sve:
        passed = int(sve[3]) if int(sve[1]) == int(sve[2]) > 0 else 0
    else:
        ran = unittest_passed(text)
        passed = ran if ran is not None else sum(int(n) for n in re.findall(r"\b([1-9]\d*) passed\b", text))
    return {"ok": True, "text": "%d prolazi" % passed} if passed else None


def unittest_passed(text):
    """Tests that passed in the runs of unittest in the text (the skipped ones are not those); None where there is no run that ended with OK"""
    total = None
    for chunk in re.split(r"^(?=Ran \d+ tests?\b)", text, flags=re.M):
        ran, ok = re.match(r"Ran (\d+) tests?\b", chunk), re.search(r"^OK\b(?: \((.*?)\))?", chunk, re.M)
        if ran and ok:
            skipped = re.search(r"skipped=(\d+)", ok[1] or "")
            total = (total or 0) + max(0, int(ran[1]) - int(skipped[1] if skipped else 0))
    return total


def files_text(n):
    few = 1 < n % 10 < 5 and not 11 < n % 100 < 15
    return "%d %s" % (n, "datoteka" if n % 10 == 1 and n % 100 != 11 else "datoteke" if few else "datoteka")


def turn_facts(path):
    """"3 datoteke · testovi prošli (72)" of the last turn in a transcript; "" when there is nothing to say.
    Files changed by a shell command are not counted."""
    try:
        with open(path, "rb") as f:
            f.seek(0, 2)
            f.seek(max(0, f.tell() - TURN))
            data = f.read()
    except (OSError, TypeError):
        return ""
    files, results, tests = set(), {}, ""
    for line in reversed(data.split(b"\n")):
        try:
            d = json.loads(line)
            if d.get("isSidechain"):
                continue
            if is_prompt(d):
                return " · ".join(p for p in (files_text(len(files)) if files else "", tests) if p)
            c = (d.get("message") or {}).get("content")
            for x in reversed(c if isinstance(c, list) else []):
                if x.get("type") == "tool_result":
                    results[x.get("tool_use_id")] = bool(x.get("is_error")), result_text(x)
                elif x.get("type") == "tool_use" and x.get("id") in results:
                    failed, out = results[x["id"]]
                    given = x.get("input") or {}
                    target = str(given.get("file_path") or given.get("notebook_path") or "")
                    if x.get("name") in EDITS and not failed and target and not target.startswith("/tmp/"):
                        files.add(target)
                    elif x.get("name") == "Bash" and not tests and TESTS.search(str(given.get("command") or "")):
                        tests = test_result(out)
        except (ValueError, AttributeError, TypeError):
            continue
    return ""  # the turn began before what was read: a part of the count would mislead


# ---- what a session does now (1.71.0): a sign and the step of its plan; never what is in a command or a file

TIMES = HOME + "/.cache/otok/tests.json"  # command (a hash) -> [[end ms, seconds], ...] of its last runs: nothing else of a command is kept
TIMES_KEPT, TIMES_KEYS = 10, 50  # runs kept for a command, commands kept
EXPECT_OF, EXPECT_AT_LEAST = 5, 3  # the expected time is the median of the last 5 runs, and there must be at least 3
RESULT_SHOWN = 8  # s; a result of a test run older than this is not told (the bar hides it after 6)
AGENT_STALE = 2 * 3600  # s; a helper that never reported in so long is not counted
TASK_ENDS = ("completed", "failed", "killed", "stopped", "cancelled")
NOTICE = re.compile(r"<tool-use-id>([^<]{1,100})</tool-use-id>.*?<status>([^<]{1,30})</status>", re.S)
LOOKS = {"cat", "head", "tail", "ls", "find", "wc", "grep", "rg", "pwd", "cd", "stat", "file", "tree", "du", "df", "less", "sort", "uniq", "cut", "tr", "echo", "true"}
LOOKS_GIT = {"log", "show", "diff", "status", "blame", "branch", "rev-parse", "ls-files"}
SEEING = ("Read", "Grep", "Glob", "WebSearch", "WebFetch")
STEPS_AT = 4 << 20  # the first time only this much of the end of a transcript is read
PR_MADE = re.compile(r"\bgh\s+pr\s+create\b")
PR_URL = re.compile(r"https://github\.com/[^\s/]+/[^\s/]+/pull/\d+")
doing_state = {}  # transcript -> {"pos", "id", "doing", "plan": [[title, status], ...], "making": ids of calls that make a pull request, "made": how many did in the session, "made_at": when the last one was made (ms), "size": tokens of the last request, "worker",
#                   "testing": the test run that is on ({"id", "since" ms, "key", "bg"}) or None, "result": what the last one said ({"ok", "text", "at" ms}) or None, "runs": times to be kept,
#                   "agents": id of a call -> {"text", "at" ms, "over", "task"} of the helper agents of the session}
helping = {}  # key -> job of a session that answered but whose helper agents still work: told apart from the sessions in a turn, only for the overview


FIND_RUNS = {"-delete", "-exec", "-execdir", "-ok", "-okdir", "-fprint", "-fprint0", "-fprintf", "-fls"}  # find that does something
BRANCH_LOOKS = {"-a", "-r", "-v", "-vv", "-l", "-i", "--all", "--remotes", "--verbose", "--list", "--show-current", "--contains", "--no-contains",
                "--merged", "--no-merged", "--points-at", "--sort", "--format", "--color", "--no-color", "--column", "--no-column", "--abbrev",
                "--no-abbrev", "--ignore-case"}  # git branch that only lists
BRANCH_TAKES = {"-l", "--list", "--contains", "--no-contains", "--merged", "--no-merged", "--points-at"}  # after these a word is a pattern or a commit


def reads(word, words):
    """One tool of LOOKS with the words it was given: does it only read?"""
    if word == "sed":
        return "-n" in words and not any(x.startswith("-") and "i" in x[1:] and not x.startswith("--") for x in words)
    if word == "git":
        if len(words) < 2 or words[1] not in LOOKS_GIT:
            return False
        if words[1] != "branch":
            return True
        rest = words[2:]
        if any(x.startswith("-") and x.split("=")[0] not in BRANCH_LOOKS for x in rest):
            return False
        return all(x.startswith("-") for x in rest) or any(x.split("=")[0] in BRANCH_TAKES for x in rest)
    if word == "find":
        return not FIND_RUNS & set(words)
    if word == "sort":
        return not any(x.startswith("--output") or x.startswith("--compress-program") or (x.startswith("-") and not x.startswith("--") and "o" in x[1:]) for x in words)
    return word in LOOKS


def looks_only(cmd):
    """A shell command that only reads: every part of it is one of LOOKS, and nothing is written."""
    if ">" in cmd or "`" in cmd or "$(" in cmd:
        return False
    for part in re.split(r"&&|\|\||;|\|", cmd):
        words = part.split()
        while words and re.match(r"^\w+=", words[0]):
            words = words[1:]
        if not words:
            continue
        if not reads(os.path.basename(words[0]), words):
            return False
    return True


RUNNERS = {"pytest", "py.test", "vitest", "jest", "phpunit", "pest", "qmltestrunner", "qmltestrunner6", "qmltestrunner-qt6", "sve.sh"}
SUBST = re.compile(r"\$\(([^()]*)\)|`([^`]*)`")
KEYWORDS = {"do", "then", "else", "elif", "if", "while", "until", "!", "{", "(", "time", "exec", "command", "nohup", "setsid"}
ASSIGN = re.compile(r"^(?:\w+=\S*\s+)+")
LEAD = re.compile(r"^(?:(?:do|then|else|elif|if|while|until|!|\{|\()\s+|\w+\s*\(\)\s*\{?\s*)+")  # also the start of a function: `run() { timeout 60 pytest`
VALUED = {"timeout": {"-s", "--signal", "-k", "--kill-after"}, "env": {"-u", "--unset", "-C", "--chdir", "-S"}, "nice": {"-n", "--adjustment"},
          "ionice": {"-c", "-n", "-p"}, "sudo": {"-u", "-g", "-h", "-p", "-C", "-D", "-R", "-T", "-U"}, "doas": {"-u", "-C"}, "xargs": {"-n", "-I", "-P", "-L", "-d", "-E", "-s", "-a"},
          "systemd-run": {"-p", "-u", "-E", "-H", "-M", "--property", "--unit", "--slice", "--setenv", "--description", "--working-directory", "--uid", "--gid", "--nice", "--service-type"},
          "exec": {"-e", "--env", "-w", "--workdir", "-u", "--user", "--env-file", "--index"},
          "run": {"-e", "--env", "-w", "--workdir", "-u", "--user", "--env-file", "--name", "-v", "--volume", "--entrypoint", "-p", "--network", "--index"},
          "pkg": {"--prefix", "-C", "--dir", "-w", "--workspace", "--filter", "-F"}, "npx": {"-p", "--package"}, "php": {"-d", "-c", "-z", "-f"}}


def project_of(cwd):
    """The project a session works in, by the folder it works from: a copy of a project (a worktree) is the project; where it is not known, the name of the folder"""
    cwd = str(cwd or "").rstrip("/")
    for pattern in (r"^(.*?)/\.claude/worktrees/[^/]+", r"/\.t3/worktrees/([^/]+)/[^/]+", r"/orca/workspaces/([^/]+)/[^/]+", r"/Projekti/([^/]+)"):
        m = re.search(pattern, cwd)
        if m:
            return os.path.basename(m[1])
    return os.path.basename(cwd)


def split_command(cmd):
    """The commands of a line, split at && || ; | & and a new line, but not inside quotes (`echo "a && b"` is one)"""
    parts, cur, quote, i = [], [], "", 0
    while i < len(cmd):
        c = cmd[i]
        if quote:
            cur.append(c)
            if c == "\\" and quote == '"' and i + 1 < len(cmd):
                cur.append(cmd[i + 1])
                i += 1
            elif c == quote:
                quote = ""
        elif c == "\\" and i + 1 < len(cmd):
            cur.append(cmd[i:i + 2])
            i += 1
        elif c in "'\"":
            quote = c
            cur.append(c)
        elif c in ";|\n" or (c == "&" and cmd[i - 1:i] not in (">", "<") and cmd[i + 1:i + 2] != ">"):
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(c)
        i += 1
    parts.append("".join(cur))
    return [p.strip().strip("(){} \t") for p in parts if p.strip().strip("(){} \t")]


def skip_opts(words, valued=()):
    """The words after the options at the start (an option that takes a value takes the next word too)"""
    while words and words[0].startswith("-") and words[0] != "-":
        if words[0] == "--":
            return words[1:]
        words = words[2:] if words[0] in valued else words[1:]
    return words


def runs_tests(words, depth=0, funcs=()):
    """Is the word at the place of the command (after the wrappers: env, timeout, sudo, bash -c, xargs, docker exec ...) a test runner?"""
    while words and depth < 8:
        word = words[0].lstrip("(") or "("
        base = os.path.basename(word)
        rest = words[1:]
        if re.match(r"^\w+=", word) or base in KEYWORDS:
            words = skip_opts(rest) if base == "time" else rest
        elif base in ("timeout", "env", "nice", "ionice", "sudo", "doas", "xargs", "systemd-run"):
            words = skip_opts(rest, VALUED[base])
            if base == "timeout" and words and re.match(r"^\d+(\.\d+)?[smhd]?$", words[0]):
                words = words[1:]
        elif base == "lerd" or base in funcs:  # a function the line defines (`run() { timeout 60 "$@"; }; run qmltestrunner`) wraps what follows
            words = rest
        elif base == "mise" and rest[:1] in (["x"], ["exec"]):
            words = rest[rest.index("--") + 1:] if "--" in rest else []
        elif base in ("docker", "docker-compose", "podman", "podman-compose"):
            if base.endswith("compose") or (rest[:1] == ["compose"]):
                rest = rest[1:] if rest[:1] == ["compose"] else rest
            if rest[:1] not in (["exec"], ["run"]):
                return False
            words = skip_opts(rest[1:], VALUED[rest[0]])[1:]  # the container (or the service) is not the command
        elif base in ("uv", "poetry", "pipenv", "pdm"):
            if rest[:1] != ["run"]:
                return False
            words = skip_opts(rest[1:])
        elif base in ("npx", "bunx", "pnpx"):
            words = skip_opts(rest, VALUED["npx"])
        elif base in ("sh", "bash", "zsh", "dash"):
            opts = [w for w in rest[:3] if w.startswith("-")]
            if any(re.match(r"^-[a-z]*c$", o) for o in opts):
                k = next(i for i, w in enumerate(rest) if re.match(r"^-[a-z]*c$", w))
                return k + 1 < len(rest) and test_part(rest[k + 1], depth + 1) is not None
            script = skip_opts(rest, {"-o", "-O", "--rcfile", "--init-file"})
            return bool(script) and os.path.basename(script[0]) == "sve.sh"
        elif base in ("npm", "pnpm", "yarn", "bun"):
            rest = skip_opts(rest, VALUED["pkg"])
            if rest[:1] in (["exec"], ["dlx"], ["x"]):
                words = skip_opts(rest[1:], VALUED["npx"])
            else:
                rest = rest[1:] if rest[:1] in (["run"], ["run-script"]) else rest
                return bool(rest) and re.match(r"^test(?::|$)", rest[0]) is not None
        elif re.match(r"^python[\d.]*$", base):
            rest = skip_opts_keep_m(rest)
            return rest[:1] == ["-m"] and bool(rest[1:2]) and rest[1].split(".")[0] in ("unittest", "pytest", "py.test")
        elif base == "php":
            script = skip_opts(rest, VALUED["php"])
            return bool(script) and (os.path.basename(script[0]) in ("pest", "phpunit") or (os.path.basename(script[0]) == "artisan" and script[1:2] == ["test"]))
        elif base == "artisan":
            return rest[:1] == ["test"]
        elif base == "cargo":
            rest = rest[1:] if rest[:1] and rest[0].startswith("+") else rest
            return rest[:1] in (["test"], ["nextest"])
        elif base == "go":
            return rest[:1] == ["test"]
        else:
            return base in RUNNERS
    return False


def skip_opts_keep_m(words):
    """The options of python before `-m` (not `-m` itself)"""
    while words and words[0].startswith("-") and words[0] != "-m":
        words = words[2:] if words[0] in ("-W", "-X") else words[1:]
    return words


def test_part(cmd, depth=0):
    """The part of a command that runs tests, without a `NAME=value` before it (it may hold a secret) and without a `cd x &&`; None for one that does not.
    A runner counts only at the place of the command, after the usual wrappers: `cat x.log`, `grep pytest` and `echo "npm test"` run no tests."""
    for m in SUBST.finditer(cmd) if depth < 8 else ():  # a run inside `$(...)` or backticks, e.g. in `echo "$f $(timeout 60 qmltestrunner ...)"`
        inner = test_part(m[1] or m[2], depth + 1)
        if inner is not None:
            return inner
    funcs = set(re.findall(r"(?:^|[;&|\n{(]\s*)(\w+)\s*\(\)", cmd))
    for part in split_command(cmd):
        part = ASSIGN.sub("", LEAD.sub("", part), count=1).strip()
        try:
            words = shlex.split(part)
        except ValueError:
            words = part.split()
        if words and runs_tests(words, depth, funcs):
            return part
    return None


def sign_of(name, given):
    """"write", "test", "read", "run", or "" for a tool that says nothing"""
    if name in EDITS:
        return "write"
    if name in SEEING:
        return "read"
    if name == "Bash":
        cmd = str(given.get("command") or "")
        return "test" if test_part(cmd) is not None else "read" if looks_only(cmd) else "run"
    return ""


def move_plan(plan, given):
    """update_plan: a new list (`items`), or a move in the old one: `advance`, `done` and `start` (from 1)"""
    items = given.get("items")
    if isinstance(items, list):
        return [[str(t.get("content") or ""), str(t.get("status") or "")] for t in items if isinstance(t, dict)]
    plan = [list(t) for t in plan]
    if given.get("advance") is True:
        now = next((t for t in plan if t[1] == "in_progress"), None)
        if now:
            now[1] = "completed"
        nxt = next((t for t in plan if t[1] == "pending"), None)
        if nxt:
            nxt[1] = "in_progress"
    for key, status in (("done", "completed"), ("start", "in_progress")):
        for n in given.get(key) if isinstance(given.get(key), list) else [given.get(key)] if isinstance(given.get(key), int) else []:
            if isinstance(n, int) and 1 <= n <= len(plan):
                plan[n - 1][1] = status
    return plan


def steps_of(plan):
    """{"n", "of", "text"}: the step that is in progress, else the first that waits; None for a plan of one step or a finished one"""
    if len(plan) < 2:
        return None
    n = next((i for i, t in enumerate(plan) if t[1] == "in_progress"), None)
    if n is None:
        n = next((i for i, t in enumerate(plan) if t[1] != "completed"), None)
    return None if n is None else {"n": n + 1, "of": len(plan), "text": clip(plan[n][0], 80)}


MADE_NEW = 120  # s; a pull request made longer ago is not news when a session is read (the first time, or again)


def recent(d):
    """Was this line written lately? One without a time (or one that cannot be read) counts as lately"""
    try:
        at = datetime.fromisoformat(str(d.get("timestamp")).replace("Z", "+00:00")).timestamp()
    except ValueError:
        return True
    return time.time() - at < MADE_NEW


# How full a conversation is: the tokens of the request of its last answer, as ~/.claude/hooks/puna-glavna.py counts them, against
# the limit that hook warns at (300,000; 200,000 for a worker, a session that was told "Ti si radna").
LOAD_LIMIT, WORKER_LIMIT, LOAD_SHOWN = 300_000, 200_000, 80  # tokens, tokens, percent from which the number is told
USAGE = ("input_tokens", "cache_read_input_tokens", "cache_creation_input_tokens")
STARTED_BY_SESSION = "Background (from the session that started this one)"
NEW_MAIN_RE = re.compile(r"^Task:\s*Ti si glavna\b", re.MULTILINE | re.IGNORECASE)
# What an app may put before the instruction, as the hook has it: reminders, the one-line introduction of T3 Code ("[T3 Code: ...]") and
# its line about the role ("Act as the ... sub-agent for this task."). The group is atomic: without it many reminders take minutes to check.
INTRO = r"(?><system-reminder>.*?</system-reminder>|\[T3 Code:[^\n]*\]|Act as the [^\n]*sub-agent for this task\.)"
WORKER_RE = re.compile(rf"(?:\s*{INTRO})*\s*Ti si radna\b", re.DOTALL | re.IGNORECASE)
HEAD = 16 << 20  # bytes from the start of a transcript in which its first message is looked for (read once per file)


def request_size(usage):
    """Tokens of the request an answer was made for; 0 where it says none"""
    if not isinstance(usage, dict):
        return 0
    return sum(v for v in (usage.get(k) for k in USAGE) if isinstance(v, int) and not isinstance(v, bool) and v > 0)


def is_worker(first):
    return (STARTED_BY_SESSION in first and not NEW_MAIN_RE.search(first)) or bool(WORKER_RE.match(first))


def first_worker(path):
    """Is this a worker's conversation: its first message (not of a helper agent) tells; only the start of the file is read, line by
    line up to HEAD bytes, so a long first message (a task with a whole plan in it) is read to its end.
    None while there is no whole first message to tell by (an empty file, a message still being written)."""
    try:
        with open(path, "rb") as f:
            read = 0
            while read < HEAD:
                line = f.readline(HEAD - read)
                if not line:
                    return None
                read += len(line)
                try:
                    d = json.loads(line)
                except ValueError:
                    continue
                if not isinstance(d, dict) or d.get("isSidechain") or d.get("type") != "user":
                    continue
                c = (d.get("message") or {}).get("content")
                text = c if isinstance(c, str) else " ".join(str(x.get("text") or "") for x in c or [] if isinstance(x, dict))
                return is_worker(text)
    except (OSError, TypeError):
        return None
    return False  # a start that is all read and has none will not get one


def result_text(x):
    r = x.get("content")
    return "\n".join(str(p.get("text") or "") for p in r if isinstance(p, dict)) if isinstance(r, list) else str(r or "")


def line_ms(d):
    """When a line of a transcript was written, in ms; now where it says none"""
    try:
        return int(datetime.fromisoformat(str(d.get("timestamp")).replace("Z", "+00:00")).timestamp() * 1000)
    except ValueError:
        return int(time.time() * 1000)


def notice_of(d):
    """(id of the call, status) of the note that a task in the background has ended, in any of the three forms it is written in; None for another line.
    Only a note that the program wrote counts, never a message of Damir that has the same words in it."""
    if d.get("type") == "queue-operation":
        text = d.get("content") if d.get("operation") == "enqueue" else None
    elif d.get("type") == "attachment":
        a = d.get("attachment")
        text = a.get("prompt") if isinstance(a, dict) and a.get("type") == "queued_command" else None
    elif d.get("type") == "user" and (d.get("origin") or {}).get("kind") == "task-notification":
        c = (d.get("message") or {}).get("content")
        text = c if isinstance(c, str) else " ".join(str(x.get("text") or "") for x in c or [] if isinstance(x, dict))
    else:
        return None
    m = NOTICE.search(text) if isinstance(text, str) and text.lstrip().startswith("<task-notification>") else None
    return (m[1], m[2].strip().lower()) if m else None


def clean_branch(v):
    """Normalized git branch name without refs/heads/; "" for empty, HEAD, too long or control/space chars."""
    b = str(v or "").strip()
    if b.startswith("refs/heads/"):
        b = b[11:]
    if not b or b == "HEAD" or len(b) > 200 or re.search(r"[\x00-\x20\x7f]", b):
        return ""
    return b


def git_branch(path):
    """Current branch in a local git folder, "" for detached HEAD, or None when unavailable."""
    if not isinstance(path, str) or not path or not os.path.isdir(path):
        return None
    try:
        p = subprocess.run(["git", "-C", path, "branch", "--show-current"], stdout=subprocess.PIPE,
                           stderr=subprocess.DEVNULL, text=True, timeout=GIT_WAIT, env=ENV, stdin=subprocess.DEVNULL)
        if p.returncode == 0:
            return clean_branch(p.stdout)
    except (OSError, subprocess.SubprocessError):
        pass
    return None


repos = {}  # folder -> "owner/name" of its origin on GitHub, or ""


def git_repo(path):
    """The repository of a folder, "" when it is not known (no git, no origin, not GitHub); asked once for a folder."""
    if not path or path in repos:
        return repos.get(path, "")
    if not os.path.isdir(path):
        return ""
    try:
        p = subprocess.run(["git", "-C", path, "remote", "get-url", "origin"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True,
                           timeout=GIT_WAIT, env=ENV, stdin=subprocess.DEVNULL)
    except (OSError, subprocess.SubprocessError):
        return ""  # asked again at the next reading
    m = re.search(r"github\.com[:/]+([^/\s]+)/([^/\s]+?)(?:\.git)?/?$", p.stdout.strip()) if p.returncode == 0 else None
    if len(repos) > 200:
        repos.clear()
    repos[path] = "%s/%s" % m.groups() if m else ""
    return repos[path]


def amp_tree(t):
    """(local folder or "", branch from repository.ref or "") from an Amp thread export."""
    env = t.get("env")
    init = env.get("initial") if isinstance(env, dict) else None
    trees = init.get("trees") if isinstance(init, dict) else None
    if not isinstance(trees, list):
        return "", ""
    dicts = [x for x in trees if isinstance(x, dict)]
    if not dicts:
        return "", ""
    chosen = next((x for x in dicts if isinstance(x.get("repository"), dict) and clean_branch(x["repository"].get("ref"))), dicts[0])
    repo = chosen.get("repository")
    ref_branch = clean_branch(repo.get("ref")) if isinstance(repo, dict) else ""
    folder = ""
    uri = chosen.get("uri")
    if isinstance(uri, str) and uri.startswith("file://"):
        u = urllib.parse.urlparse(uri)
        if u.scheme == "file" and u.netloc in ("", "localhost"):
            path = urllib.parse.unquote(u.path)
            if os.path.isabs(path) and ".." not in path.split("/"):
                folder = path
    return folder, ref_branch


def take_turns(state, data):
    """Lines of a transcript, in order, into the state of what its session does"""
    for line in data.split(b"\n"):
        if (b'"user"' not in line and b'"tool_use"' not in line and b'"tool_result"' not in line and b'"usage"' not in line and b"compact_boundary" not in line
                and b"task-notification" not in line and b'"gitBranch"' not in line):
            continue
        try:
            d = json.loads(line)
            if not isinstance(d, dict) or d.get("isSidechain"):
                continue
            if isinstance(d.get("cwd"), str) and d["cwd"]:
                state["cwd"] = d["cwd"]
            if isinstance(d.get("gitBranch"), str) and d["gitBranch"]:
                state["branch"] = clean_branch(d["gitBranch"])
            note = notice_of(d)
            if note:
                if state["testing"] and state["testing"]["id"] == note[0] and note[1] in TASK_ENDS:
                    state["testing"] = None
                if note[0] in state["agents"] and note[1] in TASK_ENDS:
                    state["agents"][note[0]]["over"] = True
                continue
            if d.get("type") == "system" and d.get("subtype") == "compact_boundary":
                state["size"] = 0  # the conversation was made short: the old number is not true any more
            elif d.get("type") == "assistant":
                state["size"] = request_size((d.get("message") or {}).get("usage")) or state["size"]
            if is_prompt(d):
                state["doing"], state["plan"] = "", []  # `made` and `making` stay: a count of the session, a new message does not take it back
                state["testing"], state["result"] = None, None
                state["agents"] = {k: a for k, a in state["agents"].items() if not a["over"]}  # those that ended are of the turn that is over; those that work go on
                continue
            c = (d.get("message") or {}).get("content")
            for x in c if isinstance(c, list) else []:
                if not isinstance(x, dict):
                    continue
                if x.get("type") == "tool_result":
                    ident, given = x.get("tool_use_id"), d.get("toolUseResult") if isinstance(d.get("toolUseResult"), dict) else {}
                    helper = state["agents"].get(ident)
                    if helper and (x.get("is_error") or not given.get("isAsync")):
                        helper["over"] = True  # one that is waited for ends with its own answer; one in the background only says it began
                    elif helper:
                        helper["task"] = str(given.get("agentId") or "")[:100]
                    run = state["testing"]
                    if run and run["id"] == ident and given.get("backgroundTaskId"):
                        run["task"] = str(given["backgroundTaskId"])[:100]
                    if run and run["id"] == ident and not run["bg"]:
                        out = test_outcome(result_text(x), bool(x.get("is_error")))
                        at, state["testing"] = line_ms(d), None
                        if given.get("backgroundTaskId"):
                            state["testing"] = dict(run, bg=True)  # only the word that it began: the end is in a note later
                        elif out:
                            state["result"] = dict(out, at=at)
                            if 0 < at - run["since"] < AGENT_STALE * 1000:
                                state["runs"].append((run["key"], at, round((at - run["since"]) / 1000, 1)))
                    # A pull request is made when its call has an answer that is not an error: only then GitHub is asked.
                    if x.get("tool_use_id") in state["making"]:
                        state["making"].discard(x.get("tool_use_id"))
                        if not x.get("is_error"):
                            state["made_at"] = line_ms(d)
                            state["made"] += 1 if recent(d) else 0
                    continue
                if d.get("type") != "assistant" or x.get("type") != "tool_use" or not isinstance(x.get("name"), str):
                    continue
                name, given = x["name"], x.get("input") if isinstance(x.get("input"), dict) else {}
                if name.endswith("update_plan"):
                    state["plan"] = move_plan(state["plan"], given)
                elif name == "TodoWrite" and isinstance(given.get("todos"), list):
                    state["plan"] = [[str(t.get("content") or ""), str(t.get("status") or "")] for t in given["todos"] if isinstance(t, dict)]
                else:
                    state["doing"] = sign_of(name, given) or state["doing"]
                    if name in ("Agent", "Task") and isinstance(x.get("id"), str):
                        state["agents"][x["id"]] = {"text": clip(str(given.get("description") or ""), 80), "at": line_ms(d), "over": False, "task": ""}
                    elif name == "TaskStop":
                        stopped = str(given.get("task_id") or given.get("shell_id") or "")
                        if stopped and state["testing"] and state["testing"].get("task") == stopped:
                            state["testing"] = None  # the run of tests in the background was stopped: it does not run any more
                        for a in state["agents"].values():
                            a["over"] = a["over"] or bool(a["task"] and a["task"] == given.get("task_id"))
                    part = test_part(str(given.get("command") or "")) if name == "Bash" else None
                    if part is not None and isinstance(x.get("id"), str):
                        state["testing"] = {"id": x["id"], "since": line_ms(d), "bg": bool(given.get("run_in_background")), "task": "",
                                            "key": hashlib.sha1((project_of(state["cwd"]) + "\0" + part).encode("utf-8", "replace")).hexdigest()[:16]}
                        state["result"] = None
                    if name == "Bash" and PR_MADE.search(str(given.get("command") or "")) and isinstance(x.get("id"), str):
                        state["making"].add(x["id"])
        except (ValueError, AttributeError, TypeError):
            continue


def file_doing(path):
    """(sign, steps, pull requests made by the session) of what a Claude session does: read again only from where it was read before; a file that
    is shorter or another one is read from its end again. Half a line waits until it is whole."""
    try:
        s = os.stat(path)
    except (OSError, TypeError):
        return "", None, 0
    state = doing_state.get(path)
    if state and (state["id"] != (s.st_dev, s.st_ino) or s.st_size < state["pos"]):
        state = None
    first = not state
    if first:
        if len(doing_state) > 50:
            doing_state.clear()
        state = doing_state[path] = {"id": (s.st_dev, s.st_ino), "pos": max(0, s.st_size - STEPS_AT), "doing": "", "plan": [], "making": set(), "made": 0, "made_at": 0, "size": 0, "worker": None, "looked": 0,
                                        "testing": None, "result": None, "runs": [], "agents": {}, "cwd": "", "branch": ""}
        first = state["pos"] > 0  # it begins inside a line
    if state["worker"] is None and s.st_size > state["looked"]:  # not told yet: looked for again when the file has grown
        state["looked"], state["worker"] = s.st_size, first_worker(path)
    if s.st_size > state["pos"]:
        try:
            with open(path, "rb") as f:
                f.seek(state["pos"])
                data = f.read(s.st_size - state["pos"])
        except OSError:
            return state["doing"], steps_of(state["plan"]), state["made"]
        end, cut = data.rfind(b"\n") + 1, 0
        if first:
            cut = data.find(b"\n") + 1  # the rest of that line is not a whole one
        if end > cut:
            state["pos"] += end
            take_turns(state, data[cut:end])
    return state["doing"], steps_of(state["plan"]), state["made"]


def finished_job(job):
    """The job of a "done" event: its last words, what the turn did and, in "made", whether a pull request was made in it: the
    count of the session (at least 1, also when it was too old to count as news) or 0. `since` is when the turn began."""
    tx = job["tx"]
    made = file_doing(tx)[2]
    here = doing_state.get(tx, {}).get("made_at", 0) >= job["since"]
    return dict(job, said=file_said(tx) or job.get("said", ""), facts=turn_facts(tx), made=max(made, 1) if here else 0)


def file_load(path):
    """How full the conversation is, in percent, once it is 80 or more (it goes past 100); else 0. Read by `file_doing`, which reads the file."""
    state = doing_state.get(path)
    if not state:
        return 0
    limit = WORKER_LIMIT if state["worker"] else LOAD_LIMIT
    return state["size"] * 100 // limit if state["size"] * 100 >= LOAD_SHOWN * limit else 0


def file_branch(path):
    """Latest gitBranch seen in the transcript by `file_doing`, or ""."""
    state = doing_state.get(path)
    return state["branch"] if state else ""


def load_times():
    """{command: [[end ms, seconds], ...]} from the file; what is not as it should be (a missing or broken file, a wrong entry) is as if it were not there"""
    try:
        with open(TIMES) as f:
            data = json.load(f)
        return {k: [[int(r[0]), float(r[1])] for r in v if isinstance(r, list) and len(r) == 2 and all(isinstance(n, (int, float)) and not isinstance(n, bool) for n in r)]
                for k, v in data.items() if isinstance(k, str) and isinstance(v, list)}
    except (OSError, ValueError, TypeError, AttributeError, IndexError, OverflowError):
        return {}


def keep_times(runs):
    """Put the runs of a transcript, each once, among those kept; few of each command and few commands"""
    times = load_times()
    for key, end, secs in runs:
        have = times.setdefault(key, [])
        if all(r[0] != end for r in have):
            have.append([end, secs])
    times = {k: sorted(v)[-TIMES_KEPT:] for k, v in times.items() if v}
    for k in sorted(times, key=lambda k: times[k][-1][0])[:max(0, len(times) - TIMES_KEYS)]:
        del times[k]
    save(TIMES, times)
    return times


def expected(times, key):
    """Seconds a run of this command takes, by its last runs (the median of 5); 0 where there are too few to say"""
    last = sorted(times.get(key) or [])[-EXPECT_OF:]
    if len(last) < EXPECT_AT_LEAST:
        return 0
    secs = sorted(r[1] for r in last)
    return round(secs[len(secs) // 2] if len(secs) % 2 else (secs[len(secs) // 2 - 1] + secs[len(secs) // 2]) / 2, 1)


def file_live(path):
    """What a session does that the bar shows as it goes: {"testing": {"since" ms, "expect" s or 0} | None, "result": {"ok", "text", "at"} | None
    (the last run of tests, while it is news), "agents": {"n", "done", "text"} | None (helper agents of the turn, while one works)}.
    Read by `file_doing`, which reads the file; the runs it found are put among the times here."""
    none = {"testing": None, "result": None, "agents": None}
    state = doing_state.get(path)
    if not state:
        return none
    now = int(time.time() * 1000)
    times = None
    if state["runs"]:
        times, state["runs"] = keep_times(state["runs"]), []
    out = dict(none)
    run = state["testing"]
    if run and now - run["since"] < AGENT_STALE * 1000:
        times = times if times is not None else load_times()
        out["testing"] = {"since": run["since"], "expect": 0 if run["bg"] else expected(times, run["key"])}
    res = state["result"]
    if res and now - res["at"] < RESULT_SHOWN * 1000:
        out["result"] = dict(res)
    own = [a for a in state["agents"].values() if now - a["at"] < AGENT_STALE * 1000]
    if any(not a["over"] for a in own):
        out["agents"] = {"n": len(own), "done": sum(a["over"] for a in own), "text": own[0]["text"] if len(own) == 1 else ""}
    return out


def is_mail(prompt):
    """From Orca or another agent, not written by Damir"""
    return prompt.startswith(("────", "[Orca"))


PROMPT_CUT = 200  # Orca gives a prompt as one line, cut after so many characters


def no_image(text):
    """Without the marks a message has for its pictures ("[Image #1]"); only pictures are "Slika"."""
    t = clip(re.sub(r"\[Image #\d+\]", " ", str(text or "")), PROMPT_CUT)
    return t or ("Slika" if clip(text) else "")


def topic(prompt):
    """What a turn is about; mail between agents shows its subject, not its envelope."""
    p = str(prompt or "")
    if is_mail(p):
        m = re.search(r'\(item \d+ "([^"]+)"?', p) or re.search(r"Subject: (?:Re: )?(.+?)(?: {2}|\n|$)", p)
        if not m:
            return GOES_ON
        t = m.group(1)
        if m.end(1) == len(p) and len(p) >= PROMPT_CUT - 1:
            # Cut there: the last word may be half. One character short, the cut fell on a space and the word is whole.
            t = (t.rsplit(" ", 1)[0] if len(p) >= PROMPT_CUT else t).rstrip() + "…"
        return clip(t)
    return clip(no_image(p))


def told_topic(prompt, name="", generic=()):
    """What an event says a turn is about: never Damir's own message, "" when there is only that."""
    p, name = str(prompt or ""), clip(no_image(name), 60)
    if is_mail(p):
        return topic(p)
    # A chat can be named after the message itself, cut short.
    return "" if name in ("", *generic) or topic(p).startswith(name[:30].rstrip("….")) else name


def detect_tools():
    """Which supported desktop/CLI tools are installed on this machine."""
    def has(*items):
        for p in items:
            if not p:
                continue
            if "/" in p:
                if os.access(p, os.X_OK):
                    return True
            elif shutil.which(p):
                return True
        return False

    return {
        "claude": has("claude-desktop", "/usr/bin/claude-desktop", "/usr/local/bin/claude-desktop"),
        "t3": has("t3code", "/usr/bin/t3code", "/usr/lib/t3code/t3code"),
        "github": has("github-desktop", "/usr/bin/github-desktop", "/usr/local/bin/github-desktop", "/opt/github-desktop/github-desktop"),
        "amp": bool(AMP) or has("amp-desktop", "amp", "/usr/bin/amp-desktop", "/opt/amp/amp-desktop"),
        "orca": has(CLI, "orca-ide", "orca", HOME + "/Applications/orca-linux.AppImage", *orca_shims()),
    }


def avatar_of(name):
    if not name or "/" in name or "\\" in name or name in (".", ".."):
        return ""
    return name if os.path.isfile(os.path.join(ASSETS, name + ".png")) else ""


def who(name):
    return {"app": "orca", "name": clip(name, 30), "avatar": avatar_of(name)}


def chat_key(w, a):
    return "bot:%s:%s" % (w["bot"], a.get("orcaSessionId") or a.get("paneKey"))


def read_turns(ps, now):
    """(bots and Damir's own agents working now, those stopped at a prompt)"""
    active, blocked = {}, {}
    for w in (ps.get("worktrees") or [])[:500]:
        rows = (w.get("agents") or [])[:20]
        workers.update(sid_of(a) for a in rows if given_task(a))
        # An agent under another one is its worker or helper, not a turn of its own.
        agents = [a for a in rows if not a.get("parentPaneKey")]
        if not (w.get("bot") and w.get("botHome")):
            for a in agents:
                read_own(a, w, active, blocked, now)
            continue
        job = dict(who(str(w["bot"])), bot=str(w["bot"]), selector="")
        turn = [a for a in agents if a.get("state") in ("working", "blocked", "waiting")]  # still in its turn while it asks
        # A helper or worker in the bot's home can stop at a prompt too.
        stuck = [a for a in (w.get("agents") or [])[:20] if a.get("state") in ("blocked", "waiting")]
        for a in turn:  # each chat is a job of its own, so one that ends is told while another goes on
            key = chat_key(w, a)
            branch = clean_branch(a.get("gitBranch") or w.get("branch"))
            active[key] = dict(job, key=key, text=topic(a.get("prompt")), topic=told_topic(a.get("prompt")), since=a.get("stateStartedAt") or now,
                               chat=str(a.get("orcaSessionId") or ""), branch=branch)
        for a in stuck:
            k = "%s:%s" % (chat_key(w, a), a.get("stateStartedAt"))
            branch = clean_branch(a.get("gitBranch") or w.get("branch"))
            blocked[k] = dict(job, key=k, kind="need", text="Čeka tvoj odgovor u chatu",
                              chat=str(a.get("orcaSessionId") or ""), branch=branch)
    return active, blocked


workers = set()  # sessions once given an Orca task; the work list reports those
own_topics = {}  # session -> (text, topic) of the last message of Damir's own there


def sid_of(a):
    return str(a.get("orcaSessionId") or a.get("paneKey") or "")


def given_task(a):
    """Given a Task by Orca. It fills both fields from the dispatch record; the brief is the fallback."""
    return bool(a.get("parentPaneKey") or a.get("taskTitle") or str(a.get("prompt") or "").startswith("You are working inside Orca"))


def read_own(a, w, active, blocked, now):
    """Claude Code that Damir started himself in an Orca workspace"""
    sid, prompt = sid_of(a), str(a.get("prompt") or "")
    if a.get("agentType") != "claude" or not sid or sid in workers:
        return
    wid = str(w.get("worktreeId") or "")
    branch = clean_branch(a.get("gitBranch") or w.get("branch"))
    text, about = topic(prompt), told_topic(prompt, a.get("conversationName"), ("Claude", "Claude Code"))
    if is_mail(prompt):  # a report to Damir's thread: it goes on with what he asked for
        text, about = own_topics.get(sid, ("", ""))
    elif text:
        own_topics[sid] = text, about
    job = {"app": "orca", "name": "Claude Code", "avatar": "", "bot": "", "chat": "", "key": "own:" + sid,
           "text": text or clip(w.get("displayName")) or branch,
           "topic": about, "since": a.get("stateStartedAt") or now,
           "selector": "id:" + wid if wid and not wid.startswith("folder:") else "",
           "branch": branch}
    if a.get("state") in ("working", "blocked", "waiting"):
        active[job["key"]] = job  # still in its turn while it asks
    if a.get("state") in ("blocked", "waiting"):
        k = "%s:%s" % (job["key"], a.get("stateStartedAt"))
        blocked[k] = dict(job, key=k, kind="need", text="Čeka tvoj odgovor u chatu")


def parents(pid):
    """pid and the processes above it, to find the window it runs in"""
    out = []
    while pid > 1 and len(out) < 20:
        out.append(pid)
        try:
            with open("/proc/%d/stat" % pid) as f:
                pid = int(f.read().rsplit(")", 1)[1].split()[1])
        except (OSError, ValueError, IndexError):
            break
    return out


def in_orca(pids):
    """Orca reports its own agents, also one started with ~/.claude as its home."""
    for p in pids:
        try:
            exe = os.readlink("/proc/%d/exe" % p)
        except OSError:
            continue
        if os.path.basename(exe).startswith("orca") or "/.mount_orca" in exe or "/orca/appimage/" in exe:
            return True
    return False


orca_sessions = {}  # (pid, start) -> whether it runs in Orca
last_whole = {}  # session file -> what it said when it was last read whole


def session_files():
    out = {}
    for folder, names in ((SESSIONS, r"^\d+\.json$"), (ASKS, r"^[0-9a-fA-F-]{36}\.json$")):
        try:
            for e in os.scandir(folder):
                if re.match(names, e.name):
                    out[folder + e.name] = e.stat().st_mtime_ns
        except OSError:
            pass
    return out


def watching():
    """Whether a watch.py runs that shows the questions and clears them."""
    try:
        with open(ASKS + "pid") as f, open("/proc/%d/cmdline" % int(f.read()), "rb") as c:
            return b"watch.py" in c.read()
    except (OSError, ValueError):
        return False


def ask_questions(qs):
    """The questions of a file of several (ask.py), each ready for the card; [] when the file is not whole and right (then only the first one is shown)."""
    if not isinstance(qs, list) or not 1 <= len(qs) <= 4:
        return []
    out = []
    for q in qs:
        if not isinstance(q, dict) or not isinstance(q.get("question"), str) or not q["question"] or not isinstance(q.get("multi"), bool):
            return []
        o = q.get("options")
        if not isinstance(o, list) or not 2 <= len(o) <= 4 or not all(isinstance(x, str) and x for x in o):
            return []
        notes = q.get("notes") if isinstance(q.get("notes"), list) else []
        best = q.get("best") if isinstance(q.get("best"), int) and not isinstance(q.get("best"), bool) else -1
        out.append({"ask": paras(q["question"], ASK), "options": o, "notes": [str(n) for n in notes][:len(o)], "best": best, "multi": q["multi"]})
    return out


bound = {}  # question id -> since when its session waits for it
perms = {}  # session -> [since when it waits, the card of the permission it showed, when its file was found gone]


def read_ask(sid, waiting, since, now):
    """What ask.py can answer of a session, in this state since then; a question no longer asked is removed."""
    try:
        with open(ASKS + sid + ".json") as f:
            a = json.load(f)
        # The hook and Claude's own question start together; another request of one waiting comes when it comes.
        near = abs(a["at"] - since) < ASK_NEAR or (isinstance(a.get("perm"), dict) and perms.get(sid, (None,))[0] == since)
        if waiting and near and bound.setdefault(a["id"], since) == since:
            if isinstance(a.get("perm"), dict):
                perm = a["perm"]
                # To allow only what ask.py offered whole, or as too long; a file that says otherwise is not trusted.
                allow = (perm.get("fits") is True or (perm.get("fits") is False and perm.get("why") == "long")) and a.get("options") == PERM_OPTIONS
                refuse = perm.get("fits") is False and a.get("options") == PERM_REFUSE
                ask = a["question"] if allow else PERM_OTHER
                got = {"perm": dict(perm, id=a["id"]), "text": plain(ask, 90), "ask": ask, "said": ""}
                return dict(got, to="ask:" + a["id"], options=a["options"], notes=[], best=-1) if allow or refuse else got
            got = {"to": "ask:" + a["id"], "options": a["options"], "notes": a.get("notes") or [], "best": a.get("best", -1), "text": plain(a["question"], 90), "ask": paras(a["question"], ASK), "said": ""}
            qs = ask_questions(a.get("qs"))
            return dict(got, qs=qs) if qs else got
        if a["id"] in bound or now - a["at"] > ASK_NEAR or (not waiting and since > a["at"]):
            bound.pop(a["id"], None)
            with open(ASKS + sid + ".json") as f:
                same = json.load(f).get("id") == a["id"]  # ask.py may have put a newer one there meanwhile
            if same:
                os.remove(ASKS + sid + ".json")
    except (OSError, ValueError, KeyError, TypeError):
        pass
    return {}


T3_ENVIRONMENT = HOME + "/.t3/userdata/environment-id"
T3_ID = re.compile(r"[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}")
T3_THREAD = re.compile("(?:mcp:)?" + T3_ID.pattern)  # a thread started by `t3 thread start` has "mcp:" before its id
t3_threads = {}  # (pid, its start) -> "<environment>/<thread>" of a session in T3 Code


def t3_chat(pid):
    """"<environment>/<thread>" of the T3 Code thread a Claude process works in, or "": the thread is the one key read from the
    environment of the process (nothing else of it is kept) and the environment is in a file of T3 Code. Both must be ids."""
    try:
        with open("/proc/%d/environ" % pid, "rb") as f:
            entries = f.read(1 << 20).split(b"\0")
        thread = next((e[17:].decode("ascii", "replace") for e in entries if e.startswith(b"T3CODE_THREAD_ID=")), "")
        with open(T3_ENVIRONMENT) as f:
            env = f.read(100).strip()
    except (OSError, ValueError):
        return ""
    return env + "/" + thread if T3_THREAD.fullmatch(thread) and T3_ID.fullmatch(env) else ""


def session_job(d, pid, app, key, at, chat=""):
    """The job of a Claude session that is in a turn: its words, the sign of what it does now and the step of its plan"""
    job = {"app": app, "name": "Claude", "avatar": "",
           "bot": "", "selector": "", "chat": chat or str(d.get("hostSessionId") or ""), "key": key, "since": at,
           "text": clip(d.get("name") or os.path.basename(str(d.get("cwd") or ""))),
           "pids": parents(pid) if app == "terminal" else [], "tx": transcript(d)}
    job["said"] = file_said(job["tx"])
    job["doing"], job["steps"], job["made"] = file_doing(job["tx"])
    job["load"] = file_load(job["tx"])
    job["branch"] = file_branch(job["tx"]) or clean_branch(d.get("gitBranch"))
    job["repo"] = git_repo(doing_state.get(job["tx"], {}).get("cwd") or d.get("cwd"))
    job.update(file_live(job["tx"]))
    return job


def read_sessions(files, now):
    """(sessions in a turn, sessions asking Damir, keys of those that are idle)"""
    active, needs, idle = {}, {}, set()
    helping.clear()
    live = set()
    left = {p[len(ASKS):-5] for p in files if p.startswith(ASKS)}
    for path in [p for p in last_whole if p not in files]:
        del last_whole[path]
    for path in files:
        if not path.startswith(SESSIONS):
            continue
        try:
            try:
                with open(path) as f:
                    d = json.load(f)
            except ValueError:  # half of it (or half a letter, UnicodeDecodeError)
                d = last_whole[path]  # caught while Claude rewrites it in place: it said what it said last time
            pid, sid = int(d["pid"]), str(d["sessionId"])
            # The same pid can be another program by now.
            with open("/proc/%d/stat" % pid) as f:
                started = f.read().rsplit(")", 1)[1].split()[19]
            last_whole[path] = d
        except (OSError, ValueError, KeyError, IndexError, TypeError):
            continue
        if d.get("kind") != "interactive" or str(d.get("procStart") or started) != started:
            continue
        desktop, t3 = d.get("entrypoint") == "claude-desktop", d.get("entrypoint") == "t3-code"
        if not (desktop or t3):
            if (pid, started) not in orca_sessions:
                orca_sessions[pid, started] = d.get("entrypoint") == "orca" or in_orca(parents(pid))
            if orca_sessions[pid, started]:
                continue
        key, at, status = "cc:" + sid, d.get("statusUpdatedAt") or now, d.get("status")
        if status == "waiting" and d.get("waitingFor") == "dialog open":
            status = "idle"  # a menu Damir opened himself
        ask = read_ask(sid, status == "waiting", at, now) if sid in left else {}
        left.discard(sid)
        live.add(sid)
        if status != "waiting":
            perms.pop(sid, None)
        elif ask.get("perm"):
            perms[sid] = [at, {k: v for k, v in ask.items() if k not in ("to", "options", "notes", "best")}, None]
        elif sid in perms and (ask or os.path.exists(ASKS + sid + ".json")):
            perms[sid][1] = {}  # something else is asked by now: the old card is over
        elif perms.get(sid, (None,))[0] == at:
            # Answered or timed out: for a moment the same card, only to open, not a new alert; then an ordinary one.
            perms[sid][2] = perms[sid][2] or now
            if now - perms[sid][2] < PERM_GRACE:
                ask = perms[sid][1]
        busy = status in ("busy", "waiting")
        if not busy:
            idle.add(key)
            if transcript(d) not in doing_state:
                continue  # never read (it was not in a turn since the program began): not read for a quiet session
        chat = ""
        if t3:
            chat = t3_threads.get((pid, started)) or t3_chat(pid)  # an unreadable one is tried again, a good one is kept
            if chat:
                if len(t3_threads) > 50:
                    t3_threads.clear()
                t3_threads[pid, started] = chat
        job = session_job(d, pid, "claude" if desktop else "t3" if t3 else "terminal", key, at, chat)
        if not busy:
            if job["agents"]:
                helping[key] = job  # it answered, so its card is "done" as ever; the helpers that still work are told on their own
            continue
        active[key] = job  # still in its turn while it asks
        if status == "waiting":
            k = "%s:%s" % (key, at)
            if ask.get("perm"):
                k += ":" + ask["perm"]["id"]  # a new request is a new card, whatever was open for the old one
            needs[k] = dict(job, key=k, kind="need") | ask
            if ask:
                needs[k]["where"] = job["text"]  # which session asks: the question takes its "text"
    for sid in left:
        read_ask(sid, False, 0, now)  # its session is gone
    for sid in set(perms) - live:
        del perms[sid]
    return active, needs, idle


# ---- Amp threads: what each works on, and what it waits on (a question, an approval, an error)

IDLE_AMP = ("idle", "error", "cancelled", "done")  # agent states of a thread whose turn ended
CONFIRM = ("error", "approval")  # needs that pass: told only when two readings in a row show them


amp_error = [""]  # told once, not every few seconds while offline
SLEEPING = [False]  # the screen is locked: calls still queued in the pool end at once, without the CLI


def amp(*args):
    """What the Amp CLI prints as JSON, or None"""
    if SLEEPING[0]:
        return None
    try:
        out = call([AMP, *args])
        return None if out is None else json.loads(out)
    except Exception as e:
        err = "amp %s: %s" % (" ".join(args[:2]), clip(repr(e), 200))
        if err != amp_error[0]:
            amp_error[0] = err
            print(err, file=sys.stderr, flush=True)
        return None


def epoch_ms(v, default):
    try:
        return int(datetime.fromisoformat(str(v).replace("Z", "+00:00")).timestamp() * 1000)
    except ValueError:
        return default


def replies_of(text):
    """(a reply without its <suggested-replies> block, the answers the block offers)"""
    m = re.search(r"\s*<suggested-replies>(.*?)(?:</suggested-replies>\s*)?\Z", text, flags=re.S)
    if not m:
        return text, []
    return text[: m.start()], [o for o in (plain(l, 300) for l in m.group(1).splitlines()) if o][:5]


def amp_turn(msgs):
    """Where the turn of an Amp thread begins: at Damir's last message (the results of tools are user messages too)"""
    for n in range(len(msgs) - 1, -1, -1):
        c = msgs[n].get("content")
        if msgs[n].get("role") == "user" and (isinstance(c, str) or any(isinstance(x, dict) and x.get("type") == "text" for x in c or [])):
            return n
    return 0


def amp_made(blocks):
    """How many pull requests these blocks of messages made: the call ended well and printed the address of one"""
    calls, made = set(), 0
    for c in blocks:
        if c.get("type") == "tool_use":
            given = c.get("input")
            if isinstance(given, dict) and PR_MADE.search(str(given.get("command") or "")):
                calls.add(str(c.get("id")))
        elif c.get("type") == "tool_result" and str(c.get("toolUseID")) in calls:
            run = c.get("run") if isinstance(c.get("run"), dict) else {}
            out = run.get("result") if isinstance(run.get("result"), dict) else {}
            made += run.get("status") == "done" and out.get("exitCode") == 0 and bool(PR_URL.search(str(out.get("output") or "")))
    return made


def amp_thread(t, now):
    """What an exported thread shows: whether it works, since when, its status, last words, and what it waits on.
    None when the export has no agent state: that is a failed reading, not a finished thread."""
    meta = t.get("meta") or {}
    state = meta.get("lastKnownAgentState") or {}
    if not state.get("state"):
        return None
    kind = str(state["state"])
    working = kind not in IDLE_AMP
    msgs = [m for m in t.get("messages") or [] if isinstance(m, dict)]
    blocks = lambda m: [c for c in m.get("content") or [] if isinstance(c, dict)] if isinstance(m.get("content"), list) else []
    answered = {c.get("toolUseID") for m in msgs if m.get("role") == "user" for c in blocks(m) if c.get("type") == "tool_result"}
    # What Damir wrote last (not the results of tools, which are user messages too).
    wrote = max([epoch_ms(m.get("createdAt"), 0) for m in msgs if m.get("role") == "user"
                 and (isinstance(m.get("content"), str) or any(c.get("type") == "text" for c in blocks(m)))] or [0])
    said, open_tools = "", []
    for n, m in enumerate(reversed(msgs)):
        if m.get("role") != "assistant":
            continue
        for c in blocks(m):
            # Only the last reply can still wait for an answer.
            if n == 0 and c.get("type") == "tool_use" and c.get("id") not in answered:
                open_tools.append(c)
            if c.get("type") == "text" and c.get("text"):
                said = c["text"]
        if said:
            break
    body, offered_replies = replies_of(said)
    made = amp_made([b for m in msgs[amp_turn(msgs):] for b in blocks(m)])
    status = meta.get("statusMessage") or {}
    asked = next((c for c in open_tools if c.get("name") == "ask_user_choice"), None)
    need = None
    if asked and working:
        q = asked.get("input") or {}
        raw = [o for o in (q.get("options") or []) if o][:5]
        labels = [o.get("label") if isinstance(o, dict) else o for o in raw]
        need = {"kind": "ask", "id": str(asked.get("id")), "ask": paras(q.get("question"), ASK),
                "text": plain(q.get("question"), 90) or "Čeka tvoj odgovor u niti", "said": plain(body),
                "options": [short(l) for l in labels if l], "more": extras(raw)}
    elif kind == "awaiting_approval" and open_tools:
        c = open_tools[-1]
        inp = c.get("input") or {}
        need = {"kind": "approval", "id": str(c.get("id")), "text": "Čeka odobrenje: %s" % clip(c.get("name"), 40),
                "ask": clip(inp.get("command") or json.dumps(inp, ensure_ascii=False), 300), "said": "", "options": []}
    elif kind == "error":
        need = {"kind": "error", "id": str(state.get("messageID") or ""), "text": "Nit je stala na grešci",
                "ask": "Nit je stala na grešci", "said": "", "options": []}
    elif kind == "idle" and status.get("waitingOnInput") is True and status.get("text") \
            and epoch_ms(status.get("updatedAt"), 0) >= wrote:  # an older status is from before Damir's last message
        last = [p for p in re.split(r"\n[ \t]*\n", body) if p.strip()][-1:]
        need = {"kind": "text", "id": str(state.get("messageID") or ""), "ask": clip(status["text"], 300),
                "text": clip(status["text"]), "said": plain(last[0], 500) if last else "", "options": offered_replies}
    exec_kind = EXEC.get(str(meta.get("executorType") or ""), "")
    folder, ref_branch = amp_tree(t)
    # Local runner threads may switch branches after start; orbs keep the branch from the export.
    if exec_kind == "runner" and folder:
        cur = git_branch(folder)
        branch = cur if cur is not None else ref_branch
    else:
        branch = ref_branch
    return {"working": working, "exec": exec_kind, "made": made,
            "since": epoch_ms(state.get("updatedAt"), now),
            "status": clip(status.get("text")), "said": plain(body), "need": need, "branch": branch, "cwd": folder}


def amp_settle(old, got):
    """Adds to a reading what the one before it tells: how many readings in a row show the thread
    finished (ended, at most 2) and the same need (same). A thread seen for the first time counts as settled."""
    ident = lambda g: (g["need"]["kind"], g["need"]["id"]) if g["need"] else None
    got["ended"] = 0 if got["working"] else min(old["ended"] + 1, 2) if old else 2
    got["same"] = min(old["same"] + 1, 9) if old and ident(old) == ident(got) else 1 if old else 2
    return got


def amp_due(x, got, failed, t, now, eager=False):
    """Whether a listed thread is read again: x is its entry of the list, got what was read of it, failed
    when (monotonic) a reading failed. eager: Damir asks for the latest (the overview opens)."""
    if failed is not None and t - failed <= AMP_AGAIN:
        return False
    if not got or (eager and got["working"]):
        return True
    if got["seen"] != x.get("updated"):
        # A thread that works changes its entry all the time: reading it every time costs more than it
        # tells. One that asks, or showed an error or approval, is read at once.
        return eager or not got["working"] or bool(got["need"]) or t - got["read"] >= AMP_WORKING
    need = got["need"]
    # An error or approval seen once: read at once to be sure.
    if need and need["kind"] in CONFIRM and got["same"] < 2:
        return True
    # A thread that goes on may not change its list entry: a minute is the longest it is left alone,
    # a finished one that changed lately three. (A working thread has ended == 0: it comes before the next.)
    if got["working"]:
        return t - got["read"] > AMP_AGAIN
    if got["ended"] < 2:
        return True  # just stopped: read at once to be sure
    if now - got["since"] <= AMP_WATCH:
        return t - got["read"] > AMP_QUIET
    return False


def amp_gap(info, now, whole=True):
    """s between lists of threads: short while a thread works or has just changed (AMP_EVERY),
    longer for two hours after the last change (AMP_IDLE), else slow (AMP_COLD). Short too
    until the first picture is whole (whole is False): it takes rounds of AMP_READS threads."""
    if not whole or any(g["working"] or g["ended"] < 2 or now - g["since"] <= AMP_BUSY for g in info.values()):
        return AMP_EVERY
    if any(now - g["since"] <= AMP_WATCH for g in info.values()):
        return AMP_IDLE
    return AMP_COLD


def read_amp(listed, info):
    """(threads working, threads waiting on Damir, keys of the finished ones)"""
    active, needs, idle = {}, {}, set()
    for t in listed:
        tid = str(t.get("id") or "")
        got = info.get(tid)
        key = "amp:" + tid
        if not got:
            idle.add(key)
            continue
        title = clip(t.get("title")) or "Amp nit"
        job = {"app": "amp", "name": "Amp", "avatar": "", "bot": "", "selector": "", "chat": tid, "key": key,
               "since": got["since"], "text": got["status"] or title, "topic": title, "said": got["said"], "exec": got["exec"],
               "branch": got.get("branch") or "", "made": got.get("made", 0)}
        need = got["need"]
        held = bool(need) and (need["kind"] not in CONFIRM or got["same"] >= 2)
        if got["working"] or got["ended"] < 2:
            active[key] = job  # still in its turn while it asks
        elif not held:
            idle.add(key)  # a thread that waits on Damir is not done
        if held:
            k = "%s:%s" % (key, need["id"])
            needs[k] = dict(job, key=k, kind="error" if need["kind"] == "error" else "need", text=need["text"],
                            ask=need["ask"], said=need["said"], where=title) | (need.get("more") or {})
    return active, needs, idle


def read_items(items):
    """Cards, the only questions of Orca answered from the island ("to"): a chat stopped at a prompt
    would queue the message behind that very prompt, so its row only opens the chat."""
    out = {}
    for i in items:
        if i.get("status") != "needs_you":
            continue
        bot, q = str((i.get("owner") or {}).get("name") or ""), i.get("question")
        tag = hashlib.sha1(json.dumps(q, sort_keys=True).encode()).hexdigest()[:10]
        k = "item:%s:%s" % (i.get("uid"), tag)
        chat = str((i.get("chat") or {}).get("id") or "")
        prompt, opts = ask_of(q)
        more = extras(offered(q)[1]) if opts else {}
        out[k] = dict(who(bot), key=k, kind="need", bot=bot, selector="", text=clip(i.get("title")), chat=chat,
                      ask=paras(prompt, ASK), said=paras(explain(q, prompt), ASK),
                      to=chat if re.match(UUID, chat) else "", options=opts,
                      # What the bot reads with the answer, as on its card.
                      about="stavku #%s%s" % (i.get("number"), ": " + clip(prompt, 120) if prompt else "") if i.get("number") else "") | more
    return out


def explain(q, prompt):
    """What a card says about its question, without the question and the offered answers."""
    if not isinstance(q, dict):
        return ""
    if prompt and isinstance(q.get("ask"), dict) and q["ask"].get("context"):
        return q["ask"]["context"]
    lines = str(q.get("text") or "").splitlines()
    while prompt and lines and (not lines[-1].strip() or re.match(r"^\s*[-•]\s+\S", lines[-1])):
        lines.pop()
    return "\n".join(l for l in lines if not l.strip() or l.strip() != prompt.strip())


def offered(q):
    """(the question, its offered answers as the card has them); answers only when it asks one thing."""
    if not isinstance(q, dict):
        return "", []
    asks = ((q.get("ask") or {}).get("questions") if isinstance(q.get("ask"), dict) else None) or q.get("questions") or []
    if isinstance(asks, list) and len(asks) == 1 and isinstance(asks[0], dict):
        a = asks[0]
        return str(a.get("prompt") or ""), (a.get("options") or [])[:5]
    if asks:
        return "", []
    # Written out: a question line, then its answers as "- " lines.
    lines = str(q.get("text") or "").splitlines()
    for n in range(len(lines) - 1, -1, -1):
        if lines[n].rstrip().endswith("?"):
            opts = [re.sub(r"^\s*[-•]\s+", "", l) for l in lines[n + 1:] if re.match(r"^\s*[-•]\s+\S", l)]
            if 1 < len(opts) <= 5 and len(opts) == len([l for l in lines[n + 1:] if l.strip()]):
                return lines[n].strip(), opts
            break
    return "", []


def ask_of(q):
    """(the question, its offered answers) of a card, as the island shows them."""
    prompt, options = offered(q)
    labels = [o.get("label") if isinstance(o, dict) else o for o in options]
    return prompt, [short(l) for l in labels if l]


def read_work(works, ps, now):
    """{id: job with its state} of each bot's workers from the last day"""
    paths = {str(w.get("displayName")): str(w.get("worktreeId") or "") for w in ps.get("worktrees") or []}
    branches = {str(w.get("displayName")): clean_branch(w.get("branch")) for w in ps.get("worktrees") or []}
    out = {}
    for bot, work in works.items():
        for it in work[:200]:
            ws = str(it.get("workspace") or "")
            wid = paths.get(ws, "")
            k = "work:%s" % (it.get("dispatchId") or it.get("id"))
            out[k] = {"key": k, "app": "orca", "name": "Radnik", "avatar": avatar_of(bot), "worker": True, "bot": bot, "chat": "", "text": clip(it.get("title")),
                      "selector": "id:" + wid if wid and not wid.startswith("folder:") else "",
                      "since": it.get("startedAt") or now, "state": work_state(it.get("state")),
                      "branch": clean_branch(it.get("branch") or branches.get(ws, ""))}
    return out


WORK_STATES = {"dispatched": "running", "running": "running", "working": "running", "active": "running",
               "completed": "done", "succeeded": "done",
               "failed": "failed", "circuit_broken": "failed", "timed_out": "failed"}


def work_state(s):
    # Queued, stopped, abandoned, waiting on its coordinator: nothing to announce.
    return WORK_STATES.get(str(s or "").lower(), "other")


class Tracker:
    """Turns two snapshots into events: start, done, need, error."""

    def __init__(self, seen):
        self.seen = seen  # one list for all trackers
        self.active, self.wait, self.first = {}, {}, True
        self.helping = {}  # sessions that answered but whose helper agents work on: for the overview, not "in a turn"

    def update(self, turns, needs, work, now, idle=None, helping=None):
        active = dict(turns)
        active.update({k: j for k, j in work.items() if j["state"] == "running"})
        wait = dict(needs)
        for k, j in work.items():
            # The list says when a worker started, not when it failed: one followed until it
            # failed counts however long it ran, others only from the last day.
            if j["state"] == "failed" and (k in self.active or k in self.wait or now - j["since"] <= DAY):
                wait[k] = dict(j, kind="error")
        wait = {k: j for k, j in wait.items() if k not in self.seen}
        events = []
        if not self.first:
            asking = {j["chat"] for j in wait.values() if j["chat"]}
            for k, j in active.items():
                if k not in self.active:
                    events.append({"k": "start", "job": j})
            for k, j in self.active.items():
                if k in active:
                    continue
                # A bot that ended its turn with a question needs Damir, it is not "done".
                ended = (k in idle if k.startswith(("cc:", "amp:")) else j["chat"] not in asking if k.startswith(("bot:", "own:"))
                         else work.get(k, {}).get("state") == "done")
                if ended:
                    events.append({"k": "done", "job": dict(j, ms=max(0, now - j["since"]))})
            events += [{"k": "alert", "job": j} for k, j in wait.items() if k not in self.wait]
        # A turn keeps the time it began, through the questions in it.
        for k, j in active.items():
            if k in self.active:
                active[k] = dict(j, since=min(j["since"], self.active[k]["since"]))
        # A new reply in a turn that goes on, or a way to answer, changes only what a row shows.
        said = lambda d: {k: (j.get("said"), j.get("to"), j.get("doing"), j.get("steps"), j.get("made"), j.get("testing"), j.get("result"), j.get("agents"), j.get("branch")) for k, j in d.items()}
        changed = (self.first or bool(events) or set(active) != set(self.active) or set(wait) != set(self.wait)
                   or said(active) != said(self.active) or said(wait) != said(self.wait) or said(helping or {}) != said(self.helping))
        self.active, self.wait, self.first = active, wait, False
        self.helping = dict(helping or {})
        return changed, events

    def mark(self, key):
        # Also before the first snapshot: a click can arrive while this restarts.
        self.wait.pop(key, None)
        self.seen[:] = ([k for k in self.seen if k != key] + [key])[-300:]


def load_seen():
    try:
        with open(SEEN) as f:
            return [str(k) for k in json.load(f)][-300:]
    except Exception:
        return []


OLD_NAMES = ("Claude Work", "Claude Desktop")  # what steps saved before 1.61.1 call Claude


def load_done():
    try:
        with open(DONE) as f:
            return [dict(j, name="Claude") if j["name"] in OLD_NAMES else j for j in json.load(f) if isinstance(j, dict) and all(isinstance(j.get(k), t) for k, t in
                    (("at", int), ("ms", int), ("name", str), ("text", str)))][:DONE_KEPT]
    except Exception:
        return []


def save(path, data):
    try:
        os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
        with open(path + ".tmp", "w") as f:
            json.dump(data, f)
        os.replace(path + ".tmp", path)
    except OSError as e:
        print("otok: %s se ne da spremiti: %s" % (path, e), file=sys.stderr, flush=True)


def add_done(done, job, now):
    """The jobs done, newest first. Several turns on one thing are one job, with their time together."""
    text = str(job.get("topic") or job.get("text") or "").strip()
    if not text or text == GOES_ON or text.lower() in GENERIC_DONE:
        return done
    day = time.localtime(now / 1000)[:3]
    done = [j for j in done if time.localtime(j["at"] / 1000)[:3] == day]
    # Not by name alone: the terminal and the desktop are both "Claude".
    same = next((j for j in done if (j["name"], j["text"]) == (job["name"], text) and j.get("app") in (None, job.get("app"))
                 and (j.get("chat") or j.get("key")) == (job.get("chat") or job.get("key"))), None)
    new = {k: job.get(k) for k in ("key", "app", "name", "avatar", "bot", "chat", "selector", "pids")}
    said = plain(job.get("said"), DONE_SAID) or (same or {}).get("said", "")  # the newer reply, else the older
    new.update(text=text, at=now, ms=job.get("ms", 0) + (same["ms"] if same else 0), said=said,
               branch=job.get("branch") or (same or {}).get("branch") or "")
    return [new, *(j for j in done if j is not same)][:DONE_KEPT]


# A job is what Damir worked on: steps (turns in done.json) with one mark, or else one chat. The mark is
# in the words of a step: "h-102", or a project and its version ("otok 1.60.0"), whatever the app.
# h-1 to h-9999; without the dash h and 2 or 3 digits, but not 24 (hours) and the codecs h264 and h265
MARK_TICKET = re.compile(r"(?<!\w)h(?:-(\d{1,4})|(?!24(?!\d)|26[45])(\d{2,3}))(?!\w)", re.I)
# "otok 1.60.0", or "otok 1.60"; not a date ("otok 16.12.2026") or a count ("otok 3.5 puta")
MARK_VERSION = re.compile(r"(?<!\w)otok\s+v?(\d\.\d{1,2}\.\d{1,2}|1\.\d\d)(?!\.?\d)", re.I)
MARK_OTOK = re.compile(r"(?<!\w)otok\w*", re.I)
WEAK_NEAR = 2 * 3600000  # ms: a bare "otok" of Orca joins the job "otok x.y.z" this close in time


def mark_of(text):
    """(mark, where it starts) of the first strong mark in the words, or None."""
    found = []
    m = MARK_TICKET.search(text)
    if m:
        found.append((m.start(), "h-" + (m.group(1) or m.group(2))))
    for m in MARK_VERSION.finditer(text):
        ver = m.group(1) + (".0" if m.group(1).count(".") == 1 else "")
        found.append((m.start(), "otok " + ver))
    return min(found) if found else None


def late_said(done, chat, said):
    """done with the reply that came after the step was saved: it goes to the newest step of that chat."""
    for i, s in enumerate(done):
        if said_id(s) == chat:
            return done[:i] + [dict(s, said=plain(said, DONE_SAID))] + done[i + 1:]
    return done


def starts_with_mark(text):
    found = mark_of(text)
    return bool(found and found[0] == 0 or MARK_OTOK.match(text))


def done_jobs(done):
    """The jobs of the steps in done (newest first): [{the last step, text: title, at, ms: all, steps, id}]."""
    steps = sorted(done, key=lambda s: s["at"])  # oldest first, so a chat remembers its marks as they came
    marks = []
    for s in steps:
        found = mark_of(s["text"])
        marks.append(found[1] if found else "otok" if s.get("app") == "orca" and MARK_OTOK.search(s["text"]) else None)
    day = lambda s: time.localtime(s["at"] / 1000)[:3]
    for i, s in enumerate(steps):
        if marks[i] == "otok":  # the weak mark goes to the nearest "otok x.y.z" of the same day
            near = [(abs(t["at"] - s["at"]), -t["at"], marks[k]) for k, t in enumerate(steps)
                    if (marks[k] or "").startswith("otok ") and day(t) == day(s) and abs(t["at"] - s["at"]) <= WEAK_NEAR]
            if near:
                marks[i] = min(near)[2]
    last = {}  # chat -> its last mark
    ids = []
    for i, s in enumerate(steps):
        chat = s.get("chat") or s.get("key") or ""
        if marks[i]:
            last[chat] = marks[i]
        elif s.get("app") == "orca" and chat in last:
            marks[i] = last[chat]
        ids.append("mark:" + marks[i] if marks[i] else "chat:" + chat)
    jobs = {}
    for s, id in zip(reversed(steps), reversed(ids)):  # newest first
        jobs.setdefault(id, []).append(s)
    out = []
    for id, group in jobs.items():
        titles = [s["text"] for s in group if s.get("app") in ("claude", "terminal", "t3")]
        if titles:
            title = titles[0]
        else:
            first = [s["text"] for s in reversed(group) if starts_with_mark(s["text"])]
            title = first[0] if first else group[0]["text"]
        job = {k: group[0].get(k) for k in ("key", "app", "name", "avatar", "bot", "chat", "selector", "pids")}
        branch = next((s.get("branch") for s in group if s.get("branch")), "")
        out.append(dict(job, said=group[0].get("said") or "", text=title, at=group[0]["at"], ms=sum(s["ms"] for s in group), steps=group, id=id, branch=branch))
    return sorted(out, key=lambda j: -j["at"])


def stamps():
    out = {}
    for name in WATCHED:
        try:
            s = os.stat(ORCA + name)
            out[name] = (s.st_mtime_ns, s.st_size)
        except OSError:
            out[name] = None
    return out


def main():
    global AMP
    seen = load_seen()
    tracker, claude, amps = Tracker(seen), Tracker(seen), Tracker(seen)  # apart, so a closed Orca does not touch the others
    amp_info, amp_failed = {}, {}  # thread -> what was read of it (see amp_due); thread -> when a reading of it failed
    data, seen_files, said_by, said_at = {"ps": {}, "items": {}, "work": {}}, {}, {}, {}
    owing = {}  # chat -> (until when, the reply the step was saved with): its last reply may come after the step
    sessions, sessions_at = None, 0
    done, bots = load_done(), []
    installed = detect_tools()
    orca_installed = installed["orca"]

    def report(events):
        nonlocal done
        ended = [e["job"] for e in events if e["k"] == "done"]
        now = int(time.time() * 1000)
        for j in ended:
            done = add_done(done, j, now)
        if ended:
            save(DONE, done)
        print(json.dumps({"active": [*tracker.active.values(), *claude.active.values(), *amps.active.values()],
                          "wait": [*tracker.wait.values(), *claude.wait.values(), *amps.wait.values()], "events": events,
                          "helping": [*claude.helping.values()],
                          "done": done_jobs(done), "tools": {"installed": installed, "orcaUp": orca_installed and orca_up()},
                          "health": dict(HEALTH)}), flush=True)

    dirty, last, full, buf = {"turns", "items", "work"}, 0, 0, b""
    misses = partial = 0  # failed readings in a row: Orca itself, or one bot
    down, fails = False, {}  # Orca closed; (what, bot) -> since when its answers fail
    failing = 0  # since when Orca's answers fail
    os.umask(0o077)  # done.json holds the topics of Damir's chats
    try:
        os.chmod(os.path.dirname(DONE), 0o700)
    except OSError:
        pass
    os.makedirs(ASKS, mode=0o700, exist_ok=True)
    for e in os.scandir(ASKS):
        try:
            if e.name.endswith((".answer", ".tmp")) and time.time() - e.stat().st_mtime > 60:
                os.remove(e.path)
        except OSError:
            pass  # just taken
    with open(ASKS + "pid", "w") as f:
        f.write(str(os.getpid()))
    # Orca is asked beside the loop, one step a tick: its CLI takes a while, and Claude's sessions
    # are looked at meanwhile. All that changes anything still runs here, in one thread.
    pool = ThreadPoolExecutor(max_workers=3)

    def until(answers):
        while not all(a.done() for a in answers):
            yield

    def read_orca(want):
        nonlocal tracker, dirty, bots, misses, partial, last, down, failing, done
        if not orca_up():
            # Closed: ask nothing (Damir 6.12.2026.), say it once, and start afresh when it is back.
            last, dirty = time.monotonic(), dirty | want
            misses = 6
            HEALTH.pop("orca", None)  # closed is not blind (Damir 6.12.2026.)
            if not down:
                down = True
                print("otok: Orca je ugašena, ne pitam je dok se ne upali", file=sys.stderr, flush=True)
                if not tracker.first:
                    tracker, dirty, bots = Tracker(seen), {"turns", "items", "work"}, []
                    report([])
            return
        ps = pool.submit(run, "worktree", "ps")
        yield from until([ps])
        if down and ps.result() is not None:
            down, misses = False, 0
            print("otok: Orca je opet upaljena", file=sys.stderr, flush=True)
        if ps.result() is not None:
            bots = sorted({str(w["bot"]) for w in ps.result().get("worktrees") or [] if w.get("botHome") and w.get("bot")})
        asked = {}  # (what, bot) -> its answer
        for b in bots if ps.result() is not None else []:
            if "items" in want:
                asked["items", b] = pool.submit(run, "bot", "item", "list", "--status", "needs-you", "--bot", b)
            if "work" in want:
                asked["work", b] = pool.submit(run, "bot", "work", "list", "--bot", b)
        yield from until(asked.values())
        last = time.monotonic()
        now = int(time.time() * 1000)
        if ps.result() is None:
            # Running but slow: ask again later and keep what is known, so nothing that happens
            # meanwhile is lost (a fresh tracker would take it all in silently). Failing for
            # minutes is not slowness: then start afresh, or old cards would stay forever.
            dirty |= want
            misses = min(misses + 1, 6)
            HEALTH.setdefault("orca", now_ms())
            failing = failing or time.monotonic()
            if time.monotonic() - failing > STUCK and not tracker.first:
                tracker, dirty, bots, failing = Tracker(seen), {"turns", "items", "work"}, [], 0
                report([])
            return
        failing = 0
        HEALTH.pop("orca", None)
        data["ps"] = ps.result()
        failed = set()
        for (what, b), answer in asked.items():
            if answer.result() is None:
                failed.add(what)
                fails.setdefault((what, b), time.monotonic())
                if time.monotonic() - fails[what, b] > STUCK:
                    data[what].pop(b, None)  # an old card of a bot that keeps failing would stay forever
            else:
                fails.pop((what, b), None)
                data[what][b] = answer.result().get("items") or []
        misses, partial = 0, partial + 1 if failed else 0
        if partial < 3:
            dirty |= failed  # else one bot keeps failing: leave it to the next full reading, the rest goes on
        if tracker.first and 0 < partial < 3:
            return  # the first picture has to be whole, or old news would look new
        turns, needs = read_turns(data["ps"], now)
        needs.update(read_items(i for b in bots for i in data["items"].get(b, [])))
        # What each chat said last: for the row Damir looks closer at, and the line under "done".
        # Each read costs a CLI call, so a chat that keeps working is read again only every
        # SAID_EVERY; one that just ended or asks is read at once.
        ended = [j for k, j in tracker.active.items() if k not in turns and said_id(j)]  # not the workers
        working = {said_id(j) for j in turns.values()}
        for c in [c for c, (until_, _) in owing.items() if now > until_ or c in working]:
            del owing[c]  # given up, or a new turn began: what it says now is not the end of the step
        late, fetched = False, set()
        if "turns" in want or ended or owing:
            want_ids = [c for c in owing if now - said_at.get(c, 0) >= 5000]
            for j in [*ended, *([*needs.values(), *turns.values()] if "turns" in want else [])]:
                c = said_id(j)
                if not c or str(j.get("key")).startswith("item:") or c in want_ids:
                    continue
                fresh = now - said_at.get(c, 0) < SAID_EVERY
                if j in ended or (j in needs.values() and c not in said_by) or not fresh:
                    want_ids.append(c)
            want_ids = want_ids[:6]
            got = {c: pool.submit(chat_said, c) for c in want_ids}
            yield from until(got.values())
            for c, f in got.items():
                if f.result() is not None:
                    fetched.add(c)
                    said_by[c], said_at[c] = f.result(), now
                    if c in owing and f.result() != owing[c][1]:  # it came after the step was saved
                        done, late = late_said(done, c, f.result()), True
                        del owing[c]
            if late:
                save(DONE, done)
            keep = {said_id(j) for j in [*turns.values(), *needs.values(), *ended]} | set(owing)
            for c in list(said_by):
                if c not in keep:
                    said_by.pop(c, None)
                    said_at.pop(c, None)
        for j in [*turns.values(), *needs.values()]:
            if said_id(j) in said_by and not j.get("said"):
                j["said"] = said_by[said_id(j)]
        changed, events = tracker.update(turns, needs, read_work({b: data["work"].get(b, []) for b in bots}, data["ps"], now), now)
        for e in events:
            c = said_id(e["job"])
            if e["k"] == "done" and c in said_by:
                # The same words as while it worked, or no new reading: the last reply may not be there yet.
                if c not in fetched or said_by[c] == e["job"].get("said"):
                    owing[c] = (now + OWING, said_by[c])
                e["job"] = dict(e["job"], said=said_by[c])
        if changed or late:
            report(events)

    def read_amps(eager=False):
        """One round: the list of threads, then those that changed since they were read (and, when eager, the working ones again)."""
        listed = pool.submit(amp, "threads", "list", "--json", "--limit", "20")
        yield from until([listed])
        amp_health(listed.result())
        if not isinstance(listed.result(), list):
            return  # offline or signed out: keep what is known
        now, t = int(time.time() * 1000), time.monotonic()
        recent = [x for x in listed.result() if isinstance(x, dict) and re.match(r"^T-[0-9a-f-]{36}\Z", str(x.get("id")))
                  and now - epoch_ms(x.get("updated"), 0) <= DAY]
        stale = [x for x in recent if amp_due(x, amp_info.get(x["id"]), amp_failed.get(x["id"]), t, now, eager)]
        def load_amp(tid):
            raw = amp("threads", "export", tid)
            return amp_thread(raw, now) if isinstance(raw, dict) else None
        got = {x["id"]: (x.get("updated"), pool.submit(load_amp, x["id"])) for x in stale[:AMP_READS]}
        yield from until([f for _, f in got.values()])
        for tid, (updated, f) in got.items():
            read = f.result()
            if read is None:
                amp_failed[tid] = t  # kept as it was; tried again in a minute
                continue
            amp_failed.pop(tid, None)
            amp_info[tid] = amp_settle(amp_info.get(tid), dict(read, seen=updated, read=t))
        for tid in set(amp_info) | set(amp_failed):
            if tid not in {x["id"] for x in recent}:
                amp_info.pop(tid, None)
                amp_failed.pop(tid, None)
        if amps.first and len(stale) > len(got):
            return  # the first picture has to be whole, or old news would look new
        active, needs, idle = read_amp(recent, amp_info)
        changed, events = amps.update(active, needs, {}, now, idle)
        for e in events:
            if e["k"] == "done" and amp_info.get(e["job"]["chat"], {}).get("said"):
                e["job"] = dict(e["job"], said=amp_info[e["job"]["chat"]]["said"])  # its last words, not those while it worked
        if changed:
            report(events)

    reading, runtime_at = None, None
    told_health = {}
    amp_reading, amp_at, amp_eager = None, 0, False
    asleep = False  # the screen is locked
    beat = time.monotonic()
    while True:
        if time.monotonic() - beat > BEAT:
            beat = time.monotonic()
            print('{"beat": true}', flush=True)
        if select.select([0], [], [], ASLEEP if asleep else TICK)[0]:
            chunk = os.read(0, 4096)
            if not chunk:
                for g in list(RUNNING):
                    try:
                        os.killpg(g, 9)
                    except OSError:
                        pass
                os._exit(0)  # not waiting for the Orca calls still in the pool
            buf += chunk
            *lines, buf = buf.split(b"\n")
            for line in lines:
                cmd, _, key = line.decode("utf-8", "replace").partition(" ")
                if cmd == "seen" and key:
                    tracker.mark(key)
                    claude.mark(key)
                    amps.mark(key)
                    save(SEEN, seen)
                elif cmd.strip() == "sleep":
                    asleep, amp_reading = True, None  # a round in flight is let go
                    SLEEPING[0] = True
                elif cmd.strip() == "wake" and asleep:
                    asleep, amp_at, amp_eager = False, 0, True
                    SLEEPING[0] = False
                    dirty |= {"turns", "items", "work"}
                    last = full = 0
                elif cmd.strip() == "poke" and not asleep:
                    amp_at, amp_eager = 0, True
        # A session that was killed leaves its file as it was, so look at all of them now and then.
        found, t = session_files(), time.monotonic()
        if found != sessions or (t - sessions_at > 5 and (claude.active or claude.helping or any(p.startswith(ASKS) for p in found))):
            sessions, sessions_at, now = found, t, int(time.time() * 1000)
            active, needs, idle = read_sessions(found, now)
            changed, events = claude.update(active, needs, {}, now, idle, dict(helping))
            for e in events:
                if e["k"] == "done" and e["job"].get("tx"):
                    e["job"] = finished_job(e["job"])
            if changed:
                report(events)
        if HEALTH != told_health:
            told_health = dict(HEALTH)
            report([])
        t = time.monotonic()
        if orca_installed:
            files = stamps()
            try:
                rt = os.stat(ORCA + "orca-runtime.json").st_mtime_ns
            except OSError:
                rt = None
            if rt != runtime_at:
                runtime_at, misses = rt, 0  # Orca started or stopped: look at once, not after the wait
                if not orca_up():
                    HEALTH.pop("orca", None)
            dirty |= {WATCHED[n] for n in files if files[n] != seen_files.get(n)}
            seen_files = files
            if t - full > FULL and not asleep:
                dirty |= {"turns", "items", "work"}
            gap = GAP if "items" in dirty else SLOW  # a bot that writes changes its database all the time
            if not reading and dirty and t - last >= min(FULL, gap * 2 ** misses):  # slower while Orca does not answer
                if len(dirty) == 3:
                    full = t
                reading, dirty = read_orca(dirty), set()
            if reading and next(reading, True):
                reading = None
        if not asleep and not amp_reading and (amp_at == 0 or t - amp_at >= amp_gap(amp_info, int(time.time() * 1000), not amps.first)):
            amp_at, had, AMP = t, AMP, amp_path()
            if bool(AMP) != bool(had):
                installed["amp"] = detect_tools()["amp"]
                report([])
            if AMP:
                amp_reading, amp_eager = read_amps(amp_eager), False
            else:
                # Removed is not blind: as if it was never installed, and nothing of it is "done".
                HEALTH.pop("amp", None)
                amp_info.clear()
                amp_failed.clear()
                if not amps.first:
                    amps = Tracker(seen)
                    report([])
        if amp_reading and next(amp_reading, True):
            amp_reading = None


def said_id(job):
    """The Orca session a job's words can be read from: a bot's chat, or Damir's own agent."""
    k = str(job.get("key") or "")
    c = job.get("chat") or (k[4:] if k.startswith("own:") else "")
    c = str(c).rsplit(":", 1)[0] if k.startswith("own:") and not job.get("chat") else str(c)
    return c if re.match(UUID, c) else ""


if __name__ == "__main__":
    main()
