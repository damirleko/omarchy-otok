"""MicWatch.qml on a real Quickshell, with a runtime folder of its own: LHub writes its file through a rename."""
import json
import os
import queue
import shutil
import subprocess
import tempfile
import threading
import time
import unittest

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(os.environ.get("OTOK_DIR") or os.path.dirname(HERE), "src")
SHELL = """import QtQuick
import Quickshell
ShellRoot {
  MicWatch { id: watch; run: Quickshell.env("XDG_RUNTIME_DIR") }
  Timer { interval: 100; running: true; repeat: true; onTriggered: console.log("muted=" + watch.muted) }
}
"""


@unittest.skipUnless(shutil.which("quickshell"), "nema quickshella")
class MicFile(unittest.TestCase):
    def start(self, first=None):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.run_dir = os.path.join(tmp.name, "run")
        self.folder = os.path.join(self.run_dir, "lhub")
        os.makedirs(self.run_dir, mode=0o700)
        if first is not None:
            self.write(first)
        shell = os.path.join(tmp.name, "shell.qml")
        with open(shell, "w") as f:
            f.write(SHELL)
        for name in ("MicWatch.qml", "Notes.js"):  # alone, or Quickshell reads every file of the plugin
            shutil.copy(os.path.join(SRC, name), tmp.name)
        env = {k: v for k, v in os.environ.items() if k not in ("WAYLAND_DISPLAY", "DISPLAY", "HYPRLAND_INSTANCE_SIGNATURE")}
        env.update(XDG_RUNTIME_DIR=self.run_dir, QT_QPA_PLATFORM="offscreen")
        proc = subprocess.Popen(["quickshell", "--no-color", "-p", shell], env=env, text=True,
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        self.lines = queue.Queue()
        reader = threading.Thread(target=lambda: [self.lines.put(line) for line in proc.stdout], daemon=True)
        reader.start()

        def stop():
            proc.kill()
            proc.wait()
            reader.join(5)
            proc.stdout.close()
        self.addCleanup(stop)
        self.expect(first is not None)

    def expect(self, muted):
        """What it says from now on, within 5 s."""
        time.sleep(0.5)
        while not self.lines.empty():
            self.lines.get()
        said, end = [], time.time() + 5
        while time.time() < end:
            try:
                line = self.lines.get(timeout=0.2)
            except queue.Empty:
                continue
            said.append(line)
            if "muted=" in line and line.strip().endswith("muted=" + json.dumps(muted)):
                return
        self.fail("nije muted=%s:\n%s" % (muted, "".join(said[-15:])))

    def write(self, text):
        """As LHub's write_json: a temporary file renamed over the real one."""
        os.makedirs(self.folder, exist_ok=True)
        tmp = os.path.join(self.folder, "mikrofon.tmp")
        with open(tmp, "w") as f:
            f.write(text)
        os.replace(tmp, os.path.join(self.folder, "mikrofon.json"))

    def test_the_folder_and_the_file_come_after_the_start_and_are_replaced(self):
        self.start()
        self.write('{"muted":true}')
        self.expect(True)
        for muted in (False, True, False, True):
            self.write('{"muted":%s}' % json.dumps(muted))
            self.expect(muted)

    def test_there_at_the_start_damaged_and_removed(self):
        self.start('{"muted":true}')
        for bad in ("{\"muted\":tr", "", '{"muted":"true"}', '{"muted":1}', "[true]"):
            self.write(bad)
            self.expect(False)
            self.write('{"muted":true}')
            self.expect(True)
        os.remove(os.path.join(self.folder, "mikrofon.json"))
        self.expect(False)
        self.write('{"muted":true}')
        self.expect(True)


if __name__ == "__main__":
    unittest.main()
