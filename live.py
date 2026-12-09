"""The screen recording and the reminders that run now, as one JSON line.

    live.py                  {"rec": since ms or 0, "reminders": [{timer, label, at, total}]}, without the
                             reminders if Omarchy does not tell them
    live.py rec              only the recording; starts no other program
    live.py drop <timer>...  stops those reminders first (omarchy-reminder can only clear all)
"""
import json, os, re, subprocess, sys

RUN = os.environ.get("XDG_RUNTIME_DIR") or "/run/user/%d" % os.getuid()
TIMER = re.compile(r"omarchy-reminder-(\d{1,6})m-(\d{1,12})\.timer")


def run(*args):
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.TimeoutExpired):
        return None


def records(pid):
    """By its name, or by its program if it renamed itself."""
    try:
        with open("/proc/%d/comm" % pid) as f:
            if f.read().strip() in ("gpu-screen-reco", "wf-recorder"):
                return True
        exe = os.path.basename(os.readlink("/proc/%d/exe" % pid)).removesuffix(" (deleted)")
        return exe in ("gpu-screen-recorder", "wf-recorder")
    except (OSError, ValueError):
        return False


def recording():
    try:  # written when the recorder is ready; it stays if the recorder fails
        with open(os.path.join(RUN, "omarchy-screenrecord-pid")) as f:
            pid, since = int(f.read()), os.fstat(f.fileno()).st_mtime
    except (OSError, ValueError):
        return 0
    return int(since * 1000) if records(pid) else 0


def read_reminders(text):
    try:
        rows = json.loads(text)["reminders"]
        out = []
        for r in rows:
            m = TIMER.fullmatch(str(r["timer"]))
            if m:
                label = " ".join(str(r.get("message") or "").split())[:90]
                out.append({"timer": m[0], "label": label or "Podsjetnik", "at": int(r["at"]) * 1000, "total": int(m[1]) * 60000})
    except (ValueError, KeyError, TypeError):
        return None
    return sorted(out, key=lambda r: r["at"])[:20]


def drop(timers):
    timers = [t for t in timers if TIMER.fullmatch(t)]
    if not timers:
        return
    run("systemctl", "--user", "stop", *timers)
    for t in timers:
        r = run("systemctl", "--user", "is-active", "--quiet", t)
        if not r or r.returncode == 0:
            continue  # it still runs
        try:
            os.remove(os.path.join(RUN, "omarchy-reminders", t[:-len(".timer")] + ".message"))
        except OSError:
            pass
    run("omarchy-shell", "-q", "omarchy.indicators", "refresh")


if __name__ == "__main__":
    if sys.argv[1:2] == ["drop"]:
        drop(sys.argv[2:])
    out = {"rec": recording()}
    if sys.argv[1:] != ["rec"]:
        r = run("omarchy-reminder", "show", "--json")
        rows = read_reminders(r.stdout) if r else None
        if rows is not None:
            out["reminders"] = rows
    print(json.dumps(out))
