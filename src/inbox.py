#!/usr/bin/env python3
"""Quick notes from the island into ~/Work/inbox.md (Brza bilješka, Damir, 14.12.2026.).

  inbox.py list        -> one line of JSON: the newest open notes, [{"id", "text", "at"}]
  inbox.py add TEXT    -> a new open note, then the list
  inbox.py done ID     -> the note is ticked ([x]); it stays in the file, the island no longer shows it

The file is plain Markdown that agents and Damir can read and change: "- [ ] 2026-12-14 22:40 text".
A line the island did not write is left as it is; only its own kind of line is read. ID is the line's text with
its time, so a file changed meanwhile never ticks another note."""
import fcntl
import json
import os
import re
import sys
import tempfile
import time

INBOX = os.environ.get("OTOK_INBOX") or os.path.expanduser("~/Work/inbox.md")
HEAD = "# Inbox\n\nBrze bilješke iz otoka. Otok dodaje retke na dno; kvačica u otoku stavlja [x].\n\n"
LINE = re.compile(r"^- \[( |x|X)\] (\d{4}-\d\d-\d\d \d\d:\d\d) (.+)$")
SHOWN = 5
MOST = 500  # characters of one note


def read():
    """The lines as they are (only "\n" splits them; bytes that are not UTF-8 come back the same), None if no file.
    Any other error is raised: a file that is there but cannot be read is never written over."""
    try:
        with open(INBOX, encoding="utf-8", errors="surrogateescape", newline="") as f:
            text = f.read()
    except FileNotFoundError:
        return None
    lines = text.split("\n")
    return lines[:-1] if lines and lines[-1] == "" else lines


def write(lines):
    fd, tmp = tempfile.mkstemp(dir=os.path.dirname(INBOX), prefix=".inbox-", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8", errors="surrogateescape", newline="") as f:
            f.write("\n".join(lines) + "\n")
        os.replace(tmp, INBOX)
    except BaseException:
        os.unlink(tmp)
        raise


class Locked:
    """One change at a time: two quick Enters, a tick, or an agent's own tool."""

    def __enter__(self):
        os.makedirs(os.path.dirname(INBOX), exist_ok=True)
        self.f = open(INBOX + ".lock", "a")
        fcntl.flock(self.f, fcntl.LOCK_EX)

    def __exit__(self, *exc):
        self.f.close()


def notes(lines):
    out = []
    for line in lines or []:
        m = LINE.match(line.rstrip("\r"))
        if m and m.group(1) == " ":
            text = m.group(3).encode("utf-8", "replace").decode("utf-8")
            out.append({"id": m.group(2) + " " + text, "at": m.group(2), "text": text})
    return list(reversed(out))[:SHOWN]


def add(text, now=None):
    text = re.sub(r"\s+", " ", re.sub(r"[\x00-\x1f\x7f\x85\u2028\u2029]", " ", str(text))).strip()[:MOST]
    if not text:
        return
    with Locked():
        lines = read()
        if lines is None:
            lines = HEAD.rstrip("\n").split("\n")
        stamp = time.strftime("%Y-%m-%d %H:%M", time.localtime(now))
        write(lines + ["- [ ] %s %s" % (stamp, text)])


def done(note_id):
    with Locked():
        lines = read() or []
        for i, line in enumerate(lines):
            m = LINE.match(line.rstrip("\r"))
            if m and m.group(1) == " " and m.group(2) + " " + m.group(3).encode("utf-8", "replace").decode("utf-8") == note_id:
                lines[i] = "- [x]" + line[len("- [ ]"):]  # the rest of the line stays as it was
                write(lines)
                return


def main(argv):
    """Prints the list in any case. The exit status is 1 when the change could not be written: the island gives the words back."""
    cmd = argv[1] if len(argv) > 1 else "list"
    failed = 0
    try:
        if cmd == "add" and len(argv) > 2:
            add(" ".join(argv[2:]))
        elif cmd == "done" and len(argv) > 2:
            done(argv[2])
    except OSError as e:
        print("otok: inbox se ne da spremiti: %s" % e, file=sys.stderr, flush=True)
        failed = 1
    try:
        shown = notes(read())
    except OSError as e:
        print("otok: inbox se ne da pročitati: %s" % e, file=sys.stderr, flush=True)
        shown = []
    print(json.dumps(shown), flush=True)
    return failed


if __name__ == "__main__":
    sys.exit(main(sys.argv))
