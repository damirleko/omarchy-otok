#!/usr/bin/env python3
"""Claude Code hook (PermissionRequest, AskUserQuestion): lets Damir answer Claude's question
from the island as well. Claude shows its own question meanwhile; the first answer counts.

It never decides by itself: without an answer it ends silently. One file per session says what
is asked (watch.py shows it, and removes it once Claude no longer waits); reply.sh brings the answer.
"""
import json, os, re, sys, time, uuid

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.dont_write_bytecode = True
from watch import ASKS, UUID, extras, in_orca, parents, short, watching

WAIT = 3500  # s; the hook's own timeout is 3600
ALONE = 15  # s without watch.py; it is back sooner when the shell restarts


def read(path):
    try:
        with open(path) as f:
            return f.read()
    except OSError:
        return ""


def main():
    d = json.load(sys.stdin)
    sid, tool = str(d.get("session_id")), d.get("tool_input") or {}
    asks = tool.get("questions") or []
    # Several questions, or several answers to one, are for Claude's window. Orca has its own cards.
    if (d.get("tool_name") != "AskUserQuestion" or not re.match(UUID, sid) or len(asks) != 1 or asks[0].get("multiSelect")
            or os.environ.get("CLAUDE_CODE_ENTRYPOINT") == "orca" or os.environ.get("ORCA_PANE_KEY") or in_orca(parents(os.getpid()))):
        return
    question, labels = asks[0]["question"], [o["label"] for o in asks[0]["options"]]
    shown = [short(l) for l in labels]
    if not question or not all(shown) or len(set(shown)) < len(shown):
        return  # nothing to show, or two that look the same
    os.umask(0o077)
    os.makedirs(ASKS, exist_ok=True)
    me, parent = uuid.uuid4().hex, os.getppid()
    mine, answer = ASKS + sid + ".json", ASKS + me + ".answer"
    asked = json.dumps({"id": me, "at": int(time.time() * 1000), "question": question, "options": shown, **extras(asks[0]["options"])})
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
        text = read(answer).strip()
        if text:
            os.remove(answer)  # reply.sh sees it was taken; if it gave up first, this fails
            text = dict(zip(shown, labels)).get(text, text)
            print(json.dumps({"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {
                "behavior": "allow", "updatedInput": dict(tool, answers={question: text})}}}), flush=True)
            break
    if read(mine) == asked:
        os.remove(mine)


if __name__ == "__main__":
    try:
        main()
    except Exception as e:
        print("otok: %s" % e, file=sys.stderr)  # Claude's own question stays
