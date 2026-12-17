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
        # Several questions, or several answers to one, are for Claude's window.
        if d.get("tool_name") != "AskUserQuestion" or len(asks) != 1 or asks[0].get("multiSelect"):
            return
        question, labels = asks[0]["question"], [o["label"] for o in asks[0]["options"]]
        shown = [short(l) for l in labels]
        if not question or not all(shown) or len(set(shown)) < len(shown):
            return  # nothing to show, or two that look the same
        decide = lambda text: {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {
            "behavior": "allow", "updatedInput": dict(tool, answers={question: dict(zip(shown, labels)).get(text, text)})}}}
        fields = {"question": question, "options": shown, **extras(asks[0]["options"])}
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
