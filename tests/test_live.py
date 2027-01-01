"""live.py: the recording and the reminders."""
import json, os, sys, tempfile, unittest, unittest.mock
from otok import load

live = load("live")


class Live(unittest.TestCase):
    def test_reminders(self):
        rows = [{"timer": "omarchy-reminder-30m-1780000000.timer", "message": " Ručak\n u 13 ", "at": 1780001800},
                {"timer": "omarchy-reminder-5m-1780000000.timer", "message": "", "at": 1780000300}, {"timer": "tudi.timer", "at": 1}]
        got = live.read_reminders(json.dumps({"reminders": rows}))
        self.assertEqual([(r["label"], r["total"]) for r in got], [("Podsjetnik", 300000), ("Ručak u 13", 1800000)])

    def test_a_program_that_prints_what_is_not_utf8_is_still_read(self):
        # The title of a window can be in any encoding; it must not stop the whole reading.
        out = live.run(sys.executable, "-c", "import sys; sys.stdout.buffer.write(b'ab\\xff\\xfecd')")
        self.assertEqual(out.stdout, "ab\ufffd\ufffdcd")

    def test_no_answer_is_not_empty(self):
        self.assertIsNone(live.read_reminders(""))
        self.assertEqual(live.read_reminders('{"reminders": []}'), [])

    def test_drop_only_reminders(self):
        ran, old = [], live.run
        live.run = lambda *a: ran.append(a)
        try:
            live.drop(["ssh.service", "omarchy-reminder-5m-1.timer.x", "--all"])
        finally:
            live.run = old
        self.assertEqual(ran, [])

    def test_recording_needs_a_recorder(self):
        with tempfile.TemporaryDirectory() as d:
            old, live.RUN = live.RUN, d
            try:
                self.assertEqual(live.recording(), 0)
                for pid in (str(os.getpid()), "x", "99999999"):
                    with open(d + "/omarchy-screenrecord-pid", "w") as f:
                        f.write(pid)
                    self.assertEqual(live.recording(), 0)
            finally:
                live.RUN = old


def node(i, cls, state="running", **props):
    return {"id": i, "type": "PipeWire:Interface:Node", "info": {"state": state, "props": dict({"media.class": cls}, **{k.replace("_", "."): v for k, v in props.items()})}}


def link(out, into):
    return {"id": 900 + into, "type": "PipeWire:Interface:Link", "info": {"output-node-id": out, "input-node-id": into}}


MIC = node(1, "Audio/Source", node_name="alsa_input.usb")
SINK = node(2, "Audio/Sink", node_name="alsa_output.pci")
WEBCAM = node(3, "Video/Source", device_api="v4l2")
SCREEN = node(4, "Video/Source", node_name="xdg-desktop-portal-hyprland")


def chrome(i, cls="Stream/Input/Audio", state="running", **props):
    return node(i, cls, state, application_name="Google Chrome input", application_process_id=50, **props)


class Use(unittest.TestCase):
    def apps(self, *objects, windows=(), held=(), parent=lambda pid: 0):
        return live.read_use(json.dumps(list(objects)), list(windows), list(held), False, parent)

    def test_microphone(self):
        got = self.apps(MIC, chrome(10), link(1, 10))
        self.assertEqual(got, {"apps": [{"name": "Google Chrome", "at": "", "mic": True, "cam": False}], "watch": True})

    def test_what_is_played_is_not_the_microphone(self):
        for stream, source in ((chrome(10, stream_capture_sink=True), SINK), (chrome(10, stream_monitor="true"), MIC), (chrome(10), SINK)):
            self.assertEqual(self.apps(MIC, SINK, stream, link(source["id"], 10))["apps"], [])

    def test_the_meter_of_the_music_is_not_the_microphone(self):
        # 1.77.0: what Quickshell opens to measure the sound of a song (as pw-dump showed it, 19.12.) is a stream that takes back
        # what is played; with a real microphone beside it, only the microphone is found.
        meter = node(20, "Stream/Input/Audio", node_name="quickshell", application_name="Quickshell Peak Detect",
                     stream_monitor="true", stream_capture_sink="true")
        self.assertEqual(self.apps(SINK, meter, link(2, 20)), {"apps": [], "watch": False})
        self.assertEqual(self.apps(SINK, meter), {"apps": [], "watch": False})
        got = self.apps(MIC, SINK, meter, chrome(10), link(1, 10), link(2, 20))
        self.assertEqual([a["name"] for a in got["apps"]], ["Google Chrome"])

    def test_paused_stream_is_watched(self):
        self.assertEqual(self.apps(MIC, chrome(10, state="idle"), link(1, 10)), {"apps": [], "watch": True})
        self.assertEqual(self.apps(MIC, SINK), {"apps": [], "watch": False})

    def test_a_passive_quiet_stream_is_not_watched(self):
        # 1.118.0: a loopback that only waits (pw-dump shows node.passive) kept the 3 s asking on for good.
        for passive in (True, "true"):
            quiet = chrome(10, state="idle", node_passive=passive)
            self.assertEqual(self.apps(MIC, quiet, link(1, 10)), {"apps": [], "watch": False})

    def test_a_passive_stream_that_runs_is_used_and_watched(self):
        got = self.apps(MIC, chrome(10, node_passive=True), link(1, 10))
        self.assertEqual(got, {"apps": [{"name": "Google Chrome", "at": "", "mic": True, "cam": False}], "watch": True})

    def test_an_ordinary_quiet_stream_beside_a_passive_one_is_watched(self):
        passive = chrome(10, state="idle", node_passive=True)
        for state in ("idle", "suspended", "running"):
            got = self.apps(MIC, passive, chrome(11, state=state), link(1, 10), link(1, 11))
            self.assertTrue(got["watch"], state)

    def test_a_passive_camera_stream(self):
        video = lambda state: chrome(11, "Stream/Input/Video", state, node_passive=True)
        self.assertEqual(self.apps(WEBCAM, video("idle"), link(3, 11)), {"apps": [], "watch": False})
        got = self.apps(WEBCAM, video("running"), link(3, 11))
        self.assertEqual((got["apps"][0]["cam"], got["watch"]), (True, True))

    def test_camera_and_not_a_shared_screen(self):
        video = chrome(11, "Stream/Input/Video")
        self.assertEqual(self.apps(SCREEN, video, link(4, 11))["apps"], [])
        got = self.apps(MIC, WEBCAM, chrome(10), video, link(1, 10), link(3, 11))["apps"]
        self.assertEqual(got, [{"name": "Google Chrome", "at": "", "mic": True, "cam": True}])

    def test_camera_opened_directly(self):
        got = self.apps(held=[(60, "obs")])["apps"]
        self.assertEqual(got, [{"name": "OBS", "at": "", "mic": False, "cam": True}])

    def test_call_is_named_by_the_window_of_a_parent(self):
        windows = [{"pid": 40, "title": "Nice to Meet you - YouTube - Google Chrome"}, {"pid": 40, "title": "Meet - abc-defg-hij - Google Chrome"}]
        got = self.apps(MIC, chrome(10), link(1, 10), windows=windows, parent={50: 40}.get)
        self.assertEqual(got["apps"][0]["at"], "Meet")
        got = self.apps(MIC, chrome(10), link(1, 10), windows=windows[:1], parent={50: 40}.get)
        self.assertEqual(got["apps"][0]["at"], "")

    def test_no_answer_is_not_silence(self):
        self.assertIsNone(live.read_use("", [], [], False))

    def test_holders(self):
        with tempfile.TemporaryDirectory() as d:
            for pid, target, exe in (("7", "/dev/video0", "/usr/bin/obs"), ("8", "/dev/video0", "/usr/bin/wireplumber"), ("9", "/dev/null", "/usr/bin/cat")):
                os.makedirs(f"{d}/{pid}/fd")
                os.symlink(target, f"{d}/{pid}/fd/3")
                os.symlink(exe, f"{d}/{pid}/exe")
            self.assertEqual(live.holders(d), [(7, "obs")])

    def test_holders_past_a_closed_file(self):
        with tempfile.TemporaryDirectory() as d:
            os.makedirs(f"{d}/7/fd")
            os.symlink("/dev/video0", f"{d}/7/fd/3")
            os.symlink("/usr/bin/obs", f"{d}/7/exe")
            open(f"{d}/7/fd/1", "w").close()  # not a link, as one closed meanwhile
            listdir = os.listdir
            with unittest.mock.patch.object(live.os, "listdir", lambda p: sorted(listdir(p))):
                self.assertEqual(live.holders(d), [(7, "obs")])
