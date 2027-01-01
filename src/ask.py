#!/usr/bin/env python3
"""Claude Code hook (PermissionRequest): lets Damir answer Claude's question (AskUserQuestion), or allow or
refuse a command or a change of a file (Bash, Edit, Write), from the island as well. Claude shows its own dialog
meanwhile; the first answer counts.

It never decides by itself: without an answer it ends silently. A permission is decided only by the exact
words of the two buttons; anything else ends it silently, and what the card could not show as it is (not just too long) can only be refused.
One file per session says what is asked (watch.py shows it, and removes it once Claude no longer waits); reply.sh brings the answer.
"""
import json, os, re, sys, time, uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from watch import ASKS, PERM_OPTIONS, PERM_REFUSE, UUID, extras, in_orca, parents, perm_view, short, watching

WAIT = 3500  # s; the hook's own timeout is 3600
ALONE = 15  # s without watch.py; it is back sooner when the shell restarts


def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return ""


def decision(behavior, **more):
    return {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": dict(behavior=behavior, **more)}}


def deliver(out, raw, mine, asked):
    """Prints what was decided; a permission only while its card is still the one in the file (a newer one gave way to is not this one's)."""
    if out and (not raw or read(mine) == asked):
        print(json.dumps(out), flush=True)
        return True
    return False


MOST, FEWEST, OPTIONS = 4, 1, (2, 4)  # questions Claude asks at once (it asks up to 4), and the answers it offers to each
OWN = 2000  # characters of Damir's own words to one question


def questions(asks, many):
    """The questions as the island shows them, or [] when something cannot be shown as it is (that is for Claude's window)."""
    qs = []
    try:
        if not FEWEST <= len(asks) <= MOST:
            return []
        for a in asks:
            question, options = a["question"], a["options"]
            if not isinstance(question, str) or not question or not isinstance(options, list) or any(not isinstance(o, dict) for o in options):
                return []
            shown = [short(o.get("label")) for o in options]
            if many and not OPTIONS[0] <= len(shown) <= OPTIONS[1]:
                return []
            if not all(shown) or len(set(shown)) < len(shown):
                return []  # nothing to show, or two that look the same
            qs.append({"question": question, "options": shown, "multi": bool(a.get("multiSelect")), **extras(options)})
    except (KeyError, TypeError, AttributeError):
        return []
    if len({q["question"] for q in qs}) < len(qs):
        return []  # the answers come by the text of the question
    return qs


def answers(qs, asks, tool, text):
    """What Damir's JSON answer ({"a": [[answer, ...], ...]}, one list for each question) decides, or None when it is not whole and right:
    the right number of answers to each, an offered one as shown or words of his own (one), nothing empty or twice."""
    try:
        given = json.loads(text)["a"]
        if not isinstance(given, list) or len(given) != len(qs):
            return None
        out = {}
        for q, ask, items in zip(qs, asks, given):
            if not isinstance(items, list) or not items or len(items) > (len(q["options"]) + 1 if q["multi"] else 1):
                return None
            if any(not isinstance(i, str) or not i.strip() or len(i) > OWN for i in items):
                return None
            items = [i.strip() for i in items]
            labels = dict(zip(q["options"], [o["label"] for o in ask["options"]]))
            if len(set(items)) < len(items) or sum(i not in labels for i in items) > 1:
                return None
            out[q["question"]] = ", ".join(labels.get(i, i) for i in items)
    except (ValueError, KeyError, TypeError):
        return None
    return {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {"behavior": "allow", "updatedInput": dict(tool, answers=out)}}}


def main():
    d = json.load(sys.stdin)
    sid, tool = str(d.get("session_id")), d.get("tool_input") or {}
    # Orca has its own cards.
    if (not re.match(UUID, sid) or os.environ.get("CLAUDE_CODE_ENTRYPOINT") == "orca" or os.environ.get("ORCA_PANE_KEY")
            or in_orca(parents(os.getpid()))):
        return
    perm = perm_view(d.get("tool_name"), tool)
    if perm:
        shown = PERM_OPTIONS if perm[1]["fits"] or perm[1]["why"] == "long" else PERM_REFUSE
        # Nothing else than the exact words, taken as they come, and only those that were offered.
        decide = lambda text: {PERM_OPTIONS[0]: decision("allow"), PERM_OPTIONS[1]: decision("deny", message="Odbijeno s otoka.")}.get(text) if text in shown else None
        fields = {"question": perm[0], "options": list(shown), "perm": perm[1]}
        raw = True
    else:
        asks = tool.get("questions") or []
        if d.get("tool_name") != "AskUserQuestion" or not asks:
            return
        many = len(asks) != 1 or bool(asks[0].get("multiSelect"))
        qs = questions(asks, many)
        if not qs:
            return  # nothing to show, or two that look the same: for Claude's window
        if many:
            decide = lambda text: answers(qs, asks, tool, text)
            fields = {"question": qs[0]["question"], "options": qs[0]["options"], "notes": qs[0]["notes"], "best": qs[0]["best"], "qs": qs}
        else:
            question, labels = asks[0]["question"], [o["label"] for o in asks[0]["options"]]
            decide = lambda text: {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {
                "behavior": "allow", "updatedInput": dict(tool, answers={question: dict(zip(qs[0]["options"], labels)).get(text, text)})}}}
            fields = {"question": question, "options": qs[0]["options"], "notes": qs[0]["notes"], "best": qs[0]["best"]}
        raw = False
    os.umask(0o077)
    os.makedirs(ASKS, exist_ok=True)
    me, parent = uuid.uuid4().hex, os.getppid()
    mine, answer = ASKS + sid + ".json", ASKS + me + ".answer"
    asked = json.dumps({"id": me, "at": int(time.time() * 1000), **fields})
    with open(ASKS + me + ".tmp", "w") as f:
        f.write(asked)
    os.replace(ASKS + me + ".tmp", mine)
    end = time.monotonic() + WAIT
    alone = time.monotonic() + ALONE
    # Until it is answered in Claude (the file goes), a newer question takes its place, or nobody looks.
    while read(mine) == asked and os.getppid() == parent and time.monotonic() < min(end, alone):
        time.sleep(0.2)
        if watching():
            alone = time.monotonic() + ALONE
        text = read(answer) if raw else read(answer).strip()
        if text.strip():
            os.remove(answer)  # reply.sh sees it was taken; if it gave up first, this fails
            # Shown as a new file, but one came there while the card waited: Claude's own question stays.
            stale = raw and d["tool_name"] == "Write" and text == PERM_OPTIONS[0] and os.path.lexists(tool["file_path"])
            out = None if stale else decide(text)
            deliver(out, raw, mine, asked)
            if out or raw:
                break
    if read(mine) == asked:
        os.remove(mine)


if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        print("otok: %s" % e, file=sys.stderr)  # Claude's own question stays
