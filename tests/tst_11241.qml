import QtQuick
import QtTest
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.124.1: each pill stands still only for fullscreen on ITS monitor (or the lock), wherever the mouse is.
// The real Service and BarWidget on two monitors; only Quickshell is faked (tests/mock_qs).
Item {
  id: root
  width: 1920
  height: 900

  property var fakeBar: null

  Component {
    id: monitorComp
    QtObject { property string name; property var activeWorkspace: null }
  }
  Component {
    id: spaceComp
    QtObject { property int id; property bool hasFullscreen: false }
  }
  Component {
    id: windowComp
    QtObject { property var workspace: null; property var lastIpcObject: ({ fullscreen: 0 }) }
  }

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function service() {
    // The two slow clocks of the pill run fast here, to see whether they run at all.
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}")
      .replace("interval: 60000; repeat: true; triggeredOnStart: true", "interval: 50; repeat: true; triggeredOnStart: true")
      .replace("Timer { interval: 8000; repeat: true;", "Timer { interval: 50; repeat: true;").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    return s
  }
  function bar(svc, screen) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "' + screen + '"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/BarWidget.qml"))
  }
  function job(key, kind) {
    return { key: key, kind: kind || "work", app: "amp", name: "Amp", avatar: "", text: key, where: key, ask: "", to: "", options: [], notes: [], best: -1, said: "",
      since: Date.now() - 60000, steps: null, doing: "", agents: null, testing: null, branch: "", repo: "", pids: [], tx: "" }
  }

  TestCase {
    name: "Monitori11241"
    when: windowShown
    property var s: null
    property var one: null    // DP-1, with the video
    property var two: null    // HDMI-A-1
    property var dp: null
    property var hdmi: null
    property var video: null
    property var none: null

    function init() {
      Style.reduceMotion = false
      Commons.Color.background = "#08090A"
      dp = monitorComp.createObject(root, { name: "DP-1", activeWorkspace: spaceComp.createObject(root, { id: 1 }) })
      hdmi = monitorComp.createObject(root, { name: "HDMI-A-1", activeWorkspace: spaceComp.createObject(root, { id: 2 }) })
      video = windowComp.createObject(root, { workspace: dp.activeWorkspace })
      Hyprland.monitors = { values: [dp, hdmi] }
      Hyprland.toplevels = { values: [video] }
      Hyprland.focusedMonitor = dp
      Quickshell.screens = [{ name: "DP-1" }, { name: "HDMI-A-1" }]
      s = root.service()
      one = root.bar(s, "DP-1")
      two = root.bar(s, "HDMI-A-1")
      s.take({ events: [], wait: [], active: [root.job("a"), root.job("b")] })
      wait(100)
    }
    function cleanup() {
      one.destroy(); two.destroy(); s.destroy()
      Hyprland.focusedMonitor = { name: "DP-1", activeWorkspace: null }
      Hyprland.monitors = { values: [] }
      Hyprland.toplevels = { values: [] }
      Quickshell.screens = []
      wait(10)
    }
    // As Hyprland says it: the window and its workspace. 2 is fullscreen, 1 maximized, 0 neither.
    function fullscreen(mode) {
      video.lastIpcObject = { fullscreen: mode }
      video.workspace.hasFullscreen = mode > 0
    }
    function moves(bar) {
      var rhythm = root.find(bar, "pillRhythm")[0], face = root.find(bar, "pillFace")[0]
      var glow = root.find(bar, "pillGlow")[0], call = root.find(bar, "pillCall")[0]
      return [rhythm.live, face.live, glow.live, call.live]
    }
    readonly property var on: [true, true, true, true]
    readonly property var off: [false, false, false, false]
    function check(a, b, why) {
      compare(moves(one), a ? on : off, "DP-1, " + why)
      compare(moves(two), b ? on : off, "HDMI-A-1, " + why)
    }

    function test_the_other_monitor_moves_while_the_mouse_is_on_the_video() {
      check(true, true, "bez videa")
      fullscreen(2)
      check(false, true, "miš na videu")
      Hyprland.focusedMonitor = hdmi
      check(false, true, "miš na drugom")
      fullscreen(0)
      check(true, true, "izlaz iz cijelog zaslona na monitoru bez miša")
      fullscreen(2)
      check(false, true, "opet cijeli zaslon na monitoru bez miša")
    }
    function test_a_maximized_window_stops_nothing() {
      fullscreen(1)
      check(true, true, "maksimiziran")
    }
    function test_another_workspace_on_the_monitor_of_the_video() {
      fullscreen(2)
      Hyprland.focusedMonitor = hdmi
      var films = dp.activeWorkspace
      dp.activeWorkspace = spaceComp.createObject(root, { id: 3 })
      check(true, true, "drugi radni prostor")
      dp.activeWorkspace = films
      check(false, true, "natrag na video")
    }
    function test_the_lock_stops_all() {
      s.shell = { sessionLocked: true }
      check(false, false, "zaključano")
      s.shell = null
      check(true, true, "otključano")
    }
    function test_one_monitor() {
      Hyprland.monitors = { values: [dp] }
      Quickshell.screens = [{ name: "DP-1" }]
      fullscreen(2)
      compare(moves(one), off)
      verify(s.unwatched)
      fullscreen(0)
      compare(moves(one), on)
      verify(!s.unwatched)
    }
    function ticks() {
      s.minute = 0
      var turn = s.turn
      wait(200)
      return [s.minute > 0, s.turn > turn, s.sound.allowed]
    }
    function test_clocks_and_music_stand_only_when_no_pill_is_seen() {
      fullscreen(2)
      compare(ticks(), [true, true, true], "jedan monitor pokriven, miš na njemu")
      var other = windowComp.createObject(root, { workspace: hdmi.activeWorkspace, lastIpcObject: { fullscreen: 2 } })
      Hyprland.toplevels = { values: [video, other] }
      hdmi.activeWorkspace.hasFullscreen = true
      check(false, false, "oba pokrivena")
      compare(ticks(), [false, false, false], "oba pokrivena")
      fullscreen(0)
      check(true, false, "izlaz na jednom")
      compare(ticks(), [true, true, true], "jedan opet vidljiv")
    }
    function test_an_error_shakes_only_the_pill_that_is_seen() {
      s.take({ events: [], wait: [], active: [] })
      fullscreen(2)
      var shaken = []
      one.shookChanged.connect(function() { if (one.shook < 1) shaken.push("DP-1") })
      two.shookChanged.connect(function() { if (two.shook < 1) shaken.push("HDMI-A-1") })
      var e = root.job("e1", "error")
      s.take({ events: [{ k: "alert", job: e }], wait: [e], active: [] })
      tryVerify(function() { return shaken.length > 0 }, 3000, "trešnja")
      wait(600)
      verify(shaken.indexOf("DP-1") < 0, "pokrivena pilula se ne trese")
      fullscreen(0)
      wait(600)
      verify(shaken.indexOf("DP-1") < 0, "i ne nadoknađuje")
    }
  }
}
