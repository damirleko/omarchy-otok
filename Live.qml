import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Qt.labs.folderlistmodel

// The screen recording and the reminders that run now (Damir, 7.12.2026.). live.py reads them when Omarchy's
// own files say that one started or ended; nothing is checked while there is none.
// Also who uses the microphone or camera (13.12.2026.): asked when PipeWire's streams change, and every 3 s only
// while one is taken, waits, or a camera is plugged in (one opened directly is not told).
Item {
  id: live
  property bool demo: false
  property bool awake: true  // not behind the lock
  required property string script
  // In one piece, so that nothing sees half of a change.
  readonly property var none: ({ rec: 0, reminders: [], use: { apps: [], watch: false } })
  property var all: none
  readonly property double rec: all.rec  // since when the screen is recorded
  readonly property var reminders: all.reminders  // { timer, label, at, total }, the next one first
  readonly property bool some: all.rec > 0 || all.reminders.length > 0
  readonly property var users: all.use.apps  // { name, at, mic, cam }
  readonly property bool mic: users.some(function(a) { return a.mic })
  readonly property bool cam: users.some(function(a) { return a.cam })
  signal started(bool mic, bool cam)  // what nobody used a moment ago
  property bool known: false  // what runs at the start is not a start
  property double now: Date.now()

  // What l does not tell stays.
  function take(l) {
    now = Date.now()
    var next = Object.assign({}, all, l), hadMic = mic, hadCam = cam
    if (JSON.stringify(next) !== JSON.stringify(all)) all = next
    if (!l.use) return
    var newMic = mic && !hadMic, newCam = cam && !hadCam
    if (known && (newMic || newCam)) started(newMic, newCam)
    known = true
  }
  function two(n) { return n < 10 ? "0" + n : "" + n }
  // Like a clock, 05:42 and then 1:05:42; the capsule makes room for it at once.
  readonly property string recTime: {
    var s = Math.max(0, Math.floor((now - rec) / 1000)), m = Math.floor(s / 60)
    return m < 60 ? two(m) + ":" + two(s % 60) : Math.floor(m / 60) + ":" + two(m % 60) + ":" + two(s % 60)
  }
  // At most 6 characters.
  function until(r) {
    var s = Math.max(0, Math.ceil((r.at - now) / 1000)), m = Math.ceil(s / 60)
    return s < 60 ? s + " s" : m < 60 ? m + " min" : m < 6000 ? Math.floor(m / 60) + "h" + two(m % 60) + "m" : "99h+"
  }
  function part(r) { return Math.max(1, Math.min(100, Math.round(100 * (r.at - now) / r.total))) }

  function stop() {
    if (!demo) ending.restart(); else take({ rec: 0 })
  }
  // The card is gone by then, so it is not the end of the film.
  Timer { id: ending; interval: 700; onTriggered: { Quickshell.execDetached(["omarchy-capture-screenrecording", "--stop-recording"]); read.restart() } }
  function keep(test) { take({ reminders: reminders.filter(test) }) }
  function drop(r) {
    keep(function(x) { return x.timer !== r.timer })
    if (!demo) { dropping = dropping.concat([r.timer]); next() }
  }
  property var dropping: []
  property bool again: false  // what the running one tells is old
  function next() {
    again = reader.running
    if (again) return
    start(dropping.length ? ["drop"].concat(dropping) : [])
    dropping = []
  }
  function start(args) { reader.command = ["python3", "-I", script].concat(args); reader.running = true }
  Process {
    id: reader
    stdout: SplitParser {
      onRead: function(line) {
        if (live.demo || live.again) return  // a newer one comes
        try { live.take(JSON.parse(line)) } catch (e) { console.warn("damir.otok:", e) }
      }
    }
    onExited: if (live.again) live.next()
  }
  onDemoChanged: if (!demo) { next(); soon.restart() }
  onAwakeChanged: if (awake) { soon.restart(); read.restart() }  // what was kept while asleep is old
  Timer { id: read; interval: 200; running: true; onTriggered: live.next() }
  // Its file stays until the film is saved, or for good if the recorder fails.
  Timer { interval: 3000; repeat: true; running: live.rec > 0 && !live.demo; onTriggered: if (!reader.running) live.start(["rec"]) }
  Timer {
    interval: live.rec > 0 || live.reminders.some(function(r) { return r.at - live.now < 70000 }) ? 1000 : 5000
    repeat: true; triggeredOnStart: true
    running: live.some && live.awake
    onTriggered: { live.now = Date.now(); if (live.reminders.some(live.over)) live.keep(function(r) { return !live.over(r) }) }
  }

  function over(r) { return r.at < now - 1000 }

  property bool lookAgain: false
  function look() {
    if (demo) return
    if (user.running) lookAgain = true
    else user.running = true
  }
  Process {
    id: user
    command: ["python3", "-I", live.script, "use"]
    stdout: SplitParser {
      onRead: function(line) {
        if (live.demo) return
        try { live.take(JSON.parse(line)) } catch (e) { console.warn("damir.otok:", e) }
      }
    }
    onExited: if (live.lookAgain) { live.lookAgain = false; soon.restart() }
  }
  Timer { id: soon; interval: 300; running: true; onTriggered: live.look() }
  Timer { interval: 3000; repeat: true; running: live.all.use.watch && live.awake && !live.demo; onTriggered: live.look() }
  Connections { target: Pipewire.nodes; function onValuesChanged() { soon.restart() } }
  Connections { target: Pipewire.linkGroups; function onValuesChanged() { soon.restart() } }

  component Watch: FolderListModel {
    showDirs: false
    onCountChanged: read.restart()
    onRowsInserted: read.restart()
    onRowsRemoved: read.restart()
  }
  readonly property string run: "file://" + Quickshell.env("XDG_RUNTIME_DIR")
  Watch { folder: live.run; nameFilters: ["omarchy-screenrecord-pid", "omarchy-screenrecord-starting"] }
  Watch { folder: live.run + "/systemd/transient"; nameFilters: ["omarchy-reminder-*.timer"] }
}
