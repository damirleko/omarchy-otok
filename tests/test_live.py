"""live.py: the recording and the reminders."""
import json, os, tempfile, unittest
from otok import load

live = load("live")


class Live(unittest.TestCase):
    def test_reminders(self):
        rows = [{"timer": "omarchy-reminder-30m-1780000000.timer", "message": " Ručak\n u 13 ", "at": 1780001800},
                {"timer": "omarchy-reminder-5m-1780000000.timer", "message": "", "at": 1780000300}, {"timer": "tudi.timer", "at": 1}]
        got = live.read_reminders(json.dumps({"reminders": rows}))
        self.assertEqual([(r["label"], r["total"]) for r in got], [("Podsjetnik", 300000), ("Ručak u 13", 1800000)])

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
