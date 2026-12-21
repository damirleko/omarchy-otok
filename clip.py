#!/usr/bin/env python3
"""One change of the clipboard, for the overview's Međuspremnik (otok 1.87.0).

Run by `wl-paste --type text --watch` at each change, as Omarchy's own clipboard plugin does: the text of that very offer
comes on stdin, so the clipboard is never asked again (a password copied in between could slip in). Says the text as one
JSON line on stdout, or nothing. Never writes anything anywhere else (no file, no log, nothing on stderr): the history
lives only in the island's memory. Nothing is said when wl-paste marks the offer as sensitive (CLIPBOARD_STATE=sensitive:
a password manager's x-kde-passwordManagerHint), when there is no text (an image, an empty clipboard), for bytes that
are not text, for blank text and for text longer than MOST.
"""
import json
import os
import sys

MOST = 20000  # characters; longer is not kept at all (the row would only show its start, and a copy of a cut text is wrong)


def kept(text):
    if not text or not text.strip() or len(text) > MOST or "\0" in text:
        return None
    return text


def line(text):
    return json.dumps({"text": text}, ensure_ascii=False)


def drain(stream):
    try:
        while stream.read(65536):
            pass
    except (OSError, ValueError):
        pass


def main():
    stream = sys.stdin.buffer
    if os.environ.get("CLIPBOARD_STATE") != "data":  # sensitive, nil or clear: not even read
        drain(stream)
        return
    raw = stream.read(4 * MOST + 1)  # UTF-8 has at most 4 bytes a character
    if len(raw) > 4 * MOST:
        drain(stream)
        return
    try:
        text = raw.decode("utf-8")
    except UnicodeDecodeError:
        return
    text = kept(text)
    if text is not None:
        sys.stdout.write(line(text) + "\n")
        sys.stdout.flush()


if __name__ == "__main__":
    try:
        main()
    except Exception:  # never a traceback: it could hold the text
        pass
