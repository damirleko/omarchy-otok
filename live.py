"""The screen recording and the reminders that run now, and who uses the microphone or camera, as one JSON line.

    live.py                  {"rec": since ms or 0, "reminders": [{timer, label, at, total}]}, without the
                             reminders if Omarchy does not tell them
    live.py rec              only the recording; starts no other program
    live.py drop <timer>...  stops those reminders first (omarchy-reminder can only clear all)
    live.py use              only {"use": {"apps": [{name, at, mic, cam}], "watch": bool}}; watch: a microphone
                             or camera may start without PipeWire telling, so ask again soon
"""
import glob, json, os, re, subprocess, sys

RUN = os.environ.get("XDG_RUNTIME_DIR") or "/run/user/%d" % os.getuid()
TIMER = re.compile(r"omarchy-reminder-(\d{1,6})m-(\d{1,12})\.timer")
# The part of a window's title that says which call it is.
CALLS = {"Meet", "Zoom", "Zoom Meeting", "Microsoft Teams", "Discord", "WhatsApp", "Slack", "Messenger", "Jitsi Meet", "Webex"}
# Programs whose own name is not how they are called.
NAMES = {"chrome": "Google Chrome", "obs": "OBS", "ffmpeg": "FFmpeg"}
# They hold the camera for others.
SERVERS = ("pipewire", "wireplumber")


def run(*args):
    try:
        return subprocess.run(args, capture_output=True, encoding="utf-8", errors="replace", timeout=10)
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


def parent(pid):
    try:
        with open("/proc/%d/stat" % pid) as f:
            return int(f.read().rsplit(")", 1)[1].split()[1])
    except (OSError, ValueError, IndexError):
        return 0


def holders(proc="/proc"):
    """(pid, program) of those that have a camera open without PipeWire."""
    def link(path):
        try:
            return os.readlink(path)
        except OSError:
            return ""  # closed meanwhile
    out = []
    for pid in filter(str.isdigit, os.listdir(proc)):
        base = os.path.join(proc, pid)
        try:
            if not any(link(os.path.join(base, "fd", fd)).startswith("/dev/video") for fd in os.listdir(os.path.join(base, "fd"))):
                continue
            exe = os.path.basename(os.readlink(os.path.join(base, "exe"))).removesuffix(" (deleted)")
        except OSError:
            continue
        if not exe.startswith(SERVERS):
            out.append((int(pid), exe))
    return out


def yes(v):
    return str(v).lower() in ("true", "1")


def pw_users(objects):
    """(pid, name, "mic" or "cam") of the streams that run now, and whether there is a stream that may run without PipeWire telling."""
    nodes, feeds = {}, {}
    for o in objects:
        info = o.get("info") or {}
        if o.get("type") == "PipeWire:Interface:Node":
            nodes[o["id"]] = (info.get("state"), info.get("props") or {})
        elif o.get("type") == "PipeWire:Interface:Link":
            feeds.setdefault(info.get("input-node-id"), []).append(info.get("output-node-id"))
    found, any_stream = [], False
    for i, (state, p) in nodes.items():
        sources = [nodes[n][1] for n in feeds.get(i, []) if n in nodes]
        if p.get("media.class") == "Stream/Input/Audio":
            # What is played, taken back (recorders, level meters), is not the microphone.
            if yes(p.get("stream.capture.sink")) or yes(p.get("stream.monitor")) or (sources and all(s.get("media.class") == "Audio/Sink" for s in sources)):
                continue
            kind = "mic"
        elif p.get("media.class") == "Stream/Input/Video":
            # A shared screen comes the same way, but not from a camera.
            if not any(s.get("media.class") == "Video/Source" and (s.get("device.api") in ("v4l2", "libcamera") or s.get("media.role") == "Camera") for s in sources):
                continue
            kind = "cam"
        else:
            continue
        # A passive stream (a loopback) only waits for someone else; it would keep the asking on for good.
        if state == "running" or not yes(p.get("node.passive")):
            any_stream = True
        if state == "running":
            try:
                pid = int(p.get("application.process.id") or 0)
            except ValueError:
                pid = 0
            found.append((pid, str(p.get("application.name") or p.get("node.name") or ""), kind))
    return found, any_stream


def app_name(name):
    name = " ".join(name.split()).removesuffix(" input")
    return NAMES.get(name, name[:1].upper() + name[1:] if name.islower() else name)[:40] or "Nepoznato"


def call(pid, windows, up):
    """The call named by a window of this program or of the one that started it, or ""."""
    for _ in range(6):
        if not pid or pid == 1:
            break
        titles = [str(w.get("title") or "") for w in windows if w.get("pid") == pid]
        if titles:
            for title in titles:
                for part in re.split(r"\s[-–—|·]\s|: ", re.sub(r"^\(\d+\)\s*", "", title)):
                    if part in CALLS:
                        return part
            return ""
        pid = up(pid)
    return ""


def read_use(dump, windows, held, device, up=parent):
    """From pw-dump, the windows of Hyprland and holders(); None if pw-dump told nothing."""
    try:
        found, any_stream = pw_users(json.loads(dump))
    except (ValueError, KeyError, TypeError, AttributeError):
        return None
    apps = {}
    for pid, name, kind in found + [(pid, exe, "cam") for pid, exe in held]:
        name = app_name(name)
        row = apps.setdefault(name, {"name": name, "at": "", "mic": False, "cam": False})
        row[kind] = True
        at = call(pid, windows, up)
        if at and at != name:
            row["at"] = at
    return {"apps": sorted(apps.values(), key=lambda r: r["name"])[:6], "watch": bool(any_stream or held or device)}


def use():
    r = run("pw-dump")
    if not r or r.returncode != 0:
        return None
    device = bool(glob.glob("/dev/video*"))
    held = holders() if device else []
    got = read_use(r.stdout, [], held, device)
    if got and got["apps"]:  # only now are the windows worth asking about
        w = run("hyprctl", "clients", "-j")
        try:
            got = read_use(r.stdout, json.loads(w.stdout), held, device)
        except (ValueError, AttributeError):
            pass
    return got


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
    if sys.argv[1:] == ["use"]:
        got = use()
        print(json.dumps({} if got is None else {"use": got}))
        sys.exit()
    if sys.argv[1:2] == ["drop"]:
        drop(sys.argv[2:])
    out = {"rec": recording()}
    if sys.argv[1:] != ["rec"]:
        r = run("omarchy-reminder", "show", "--json")
        rows = read_reminders(r.stdout) if r else None
        if rows is not None:
            out["reminders"] = rows
    print(json.dumps(out))
