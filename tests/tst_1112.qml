import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.112.0: no card for an app whose window Damir looks at, an open card shrinks when he goes to it, and the drop of what is
// done hands over to the drop of what starts. The pure rule (Notes.js), the real Service and the real Island and AgentDrop.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function one(item, name) { return find(item, name)[0] || null }
  function mini() {
    return { withClock: true, screenName: "DP-1", calendarOpen: false, clock: null,
      spout: function() { return Qt.point(960, 26) }, box: function() { return Qt.rect(900, 0, 120, 26) } }
  }
  function service(front) {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.at = "DP-1"
    s.frontId = front || ""
    return s
  }
  function island(svc) {
    testOtok = svc
    return Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
  }

  Component {
    id: fakeComp
    QtObject {
      property bool tracked: false
      property string appName: "Orca"
      property string appIcon: ""
      property string desktopEntry: "orca-ide"
      property string image: ""
      property string summary: "otok - Claude finished"
      property string body: "Gotovo"
      property int urgency: 1
      property var actions: []
      property var hints: ({})
      property bool resident: false
      property int dismissed: 0
      property int expired: 0
      property real expireTimeout: 0
      signal closed(int reason)
      function dismiss() { dismissed++; closed(1) }
      function expire() { expired++; closed(0) }
    }
  }
  function fake(props) { return fakeComp.createObject(root, props || {}) }
  function note(props) {
    return Object.assign({ app: "Orca", entry: "orca-ide", summary: "otok - Claude finished", body: "Gotovo", urgency: 1, sticky: false, headset: null, mic: null }, props || {})
  }
  function job(key, app) {
    return { app: app || "claude", avatar: "", bot: "", selector: "", chat: "", text: "posao", said: "", to: "", options: [], about: "", key: key, name: "Claude", since: 0 }
  }

  TestCase {
    name: "Tisina1112"
    when: windowShown

    function init() { Style.reduceMotion = false; mouseMove(root, 5, 890) }

    // ---- the rule

    function test_01_the_front_app_is_quiet() {
      verify(N.focusSilent(note(), "orca"))
      verify(N.focusSilent(note({ app: "Claude", entry: "com.anthropic.Claude", summary: "Opus workflow" }), "com.anthropic.Claude"))
      verify(N.focusSilent(note({ app: "T3 Code", entry: "com.t3tools.T3Code", summary: "Thread completed" }), "com.t3tools.T3Code"))
      verify(N.focusSilent(note({ app: "Signal", entry: "", summary: "Marko" }), "signal"))
    }
    function test_02_other_windows_and_no_window_show() {
      verify(!N.focusSilent(note(), ""))
      verify(!N.focusSilent(note(), "com.anthropic.Claude"))
      verify(!N.focusSilent(note({ app: "Nepoznato", entry: "" }), "orca"))
    }
    function test_03_what_still_comes() {
      var claude = { app: "Claude", entry: "com.anthropic.Claude" }, front = "com.anthropic.Claude"
      function shows(extra) { return !N.focusSilent(note(Object.assign({}, claude, extra)), front) }
      verify(shows({ urgency: 2 }))
      verify(shows({ sticky: true }))
      // 1.123.0: what an agent asks over its own window has no card either, only the pill.
      verify(!shows({ summary: "Claude is waiting for you · repo · “x”", body: "Allow Claude to run ls" }))
      verify(!shows({ summary: "Approval needed" }))
      verify(!shows({ summary: "Input needed" }))
      verify(!shows({ summary: "x - Claude needs input" }))
      verify(!shows({ summary: "❓ Pitanje" }))
      verify(!shows({ summary: "x asked you" }))
      verify(!shows({ body: "❓ Da spojim?" }))
      verify(shows({ headset: { percent: 5, charging: false } }))
      verify(shows({ mic: { muted: true } }))
    }
    function test_04_browser_and_terminal_show() {
      ;["chromium", "google-chrome", "firefox", "brave-browser", "chrome-mail.google.com__-Default"].forEach(function(id) {
        verify(!N.focusSilent(note({ app: "Chromium", entry: id }), id), id)
      })
      ;["com.mitchellh.ghostty", "Alacritty", "kitty", "foot", "org.omarchy.agent", "org.omarchy.terminal"].forEach(function(id) {
        verify(!N.focusSilent(note({ app: "", entry: id }), id), id)
      })
    }

    // ---- the island's cards

    function test_05_the_front_app_opens_no_card_but_stays_in_the_history() {
      var s = root.service("orca")
      var f = root.fake()
      s.notes.receive(f)
      compare(s.shown, null)
      compare(s.pending.note, undefined)
      compare(s.notes.history.length, 1)
      compare(s.notesMissed.length, 0)
      s.destroy()
    }
    function test_06_quiet_does_not_count_it() {
      var s = root.service("orca")
      s.hushed = true
      s.notes.receive(root.fake())
      compare(s.notesMissed.length, 0)
      s.destroy()
    }
    function test_07_another_window_opens_the_card() {
      var s = root.service("com.anthropic.Claude")
      s.notes.receive(root.fake())
      verify(s.isNote)
      s.destroy()
    }
    function test_08_a_waiting_one_of_the_front_app_is_let_go() {
      var s = root.service("")
      s.notes.receive(root.fake({ appName: "Signal", desktopEntry: "signal", summary: "A" }))
      s.notes.receive(root.fake())
      verify(!!s.pending.note)
      s.frontId = "orca"
      s.close()
      wait(80)
      compare(s.shown, null)
      compare(s.pending.note, undefined)
      s.destroy()
    }

    // ---- the card shrinks

    function open(front, props) {
      var s = root.service(front), isl = null
      s.addMini(root.mini())
      isl = root.island(s)
      s.notes.receive(root.fake(props))
      tryVerify(function() { return isl.up === true })
      isl.out = true  // the mock window never says it is on screen
      tryVerify(function() { return isl.flow === 800 }, 3000)
      return { s: s, isl: isl }
    }
    function done(c) { c.isl.destroy(); c.s.destroy() }

    function test_09_going_to_the_app_shrinks_its_card() {
      var c = open("")
      c.s.frontId = "orca"
      verify(c.s.shrinking)
      var mark = root.one(c.isl, "shrinkMark")
      tryVerify(function() { return Math.abs(c.isl.flow - 440) < 1 && mark.visible }, 2000)
      compare(c.isl.rowsShown, 0)
      verify(!!c.s.shown, "it stands in the ball")
      verify(!root.find(mark, "dropFace")[0].d.appIcon)
      compare(root.find(mark, "dropFace")[0].d.mark, "\u{F009A}", "a bell, not Claude's sign, for one without an icon")
      tryCompare(c.s, "shown", null, 2000)
      tryCompare(c.isl, "flow", 0, 1500)
      verify(!mark.visible)
      done(c)
    }
    function test_10_not_under_the_mouse_but_once_it_leaves() {
      var c = open("")
      c.s.hovered = true
      c.s.frontId = "orca"
      wait(100)
      verify(!c.s.shrinking)
      c.s.hovered = false
      verify(c.s.shrinking)
      tryCompare(c.s, "shown", null, 3000)
      done(c)
    }
    function test_11_typing_on_the_card_holds_it() {
      var c = open("")
      c.s.keys = true
      c.s.frontId = "orca"
      verify(!c.s.shrinking)
      done(c)
    }
    function test_12_going_back_before_the_end_keeps_it() {
      var c = open("")
      c.s.frontId = "orca"
      tryVerify(function() { return c.isl.flow < 700 }, 1000)
      c.s.frontId = ""
      verify(!c.s.shrinking)
      tryCompare(c.isl, "flow", 800, 2000)
      tryCompare(c.isl, "rowsShown", 1, 1000)
      verify(!!c.s.shown)
      done(c)
    }
    function test_13_the_next_one_waits_for_the_ball_to_be_home() {
      var c = open("")
      c.s.notes.receive(root.fake({ appName: "Signal", desktopEntry: "signal", summary: "Marko" }))
      c.s.frontId = "orca"
      tryCompare(c.s, "shown", null, 3000)
      wait(100)
      compare(c.s.shown, null)
      tryVerify(function() { return c.s.isNote && c.s.shown.jobs[0].notes[0].app === "Signal" }, 2000)
      done(c)
    }
    function test_14_reduced_motion_only_closes() {
      Style.reduceMotion = true
      var s = root.service("")
      s.notes.receive(root.fake())
      verify(s.isNote)
      s.frontId = "orca"
      wait(20)
      verify(!s.shrinking)
      compare(s.shown, null)
      s.destroy()
    }
    // 1.123.0: the notification card of a question shrinks like any other once he is in that window: he sees it there.
    function test_15b_the_card_of_a_question_shrinks_too() {
      var c = open("", { summary: "x asked you" })
      c.s.frontId = "orca"
      tryVerify(function() { return c.s.shrinking })
      done(c)
    }
    function test_15_a_card_with_another_kind_stays() {
      var c = open("", { hints: { "omarchy-sticky": true } })
      c.s.frontId = "orca"
      wait(50)
      verify(!c.s.shrinking)
      done(c)
    }

    // ---- the handover

    function drops() {
      var s = root.service("")
      s.addMini(root.mini())
      return s
    }
    function ev(k, key) { return { k: k, job: root.job(key) } }
    function send(s, list) { s.queue(list); s.take({ events: [] }) }

    function test_20_done_and_start_together_are_one_drop() {
      var s = drops()
      send(s, [ev("done", "a"), ev("start", "b")])
      tryVerify(function() { return s.dropping }, 2000)
      compare(s.dropKind, "done")
      verify(!!s.dropNext)
      compare(s.dropHang, 2300)
      compare(s.pending.start, undefined)
      verify(s.startComing, "the new one is not in the pill yet")
      tryCompare(s, "dropping", false, 5000)
      verify(!s.startComing)
      compare(s.pending.start, undefined)
      s.destroy()
    }
    function test_21_a_start_that_comes_while_it_hangs_joins_it() {
      var s = drops()
      send(s, [ev("done", "a")])
      tryVerify(function() { return s.dropping }, 2000)
      compare(s.dropNext, null)
      compare(s.dropHang, s.dropStay)
      send(s, [ev("start", "b")])
      tryVerify(function() { return !!s.dropNext }, 1000)
      compare(s.dropHang, 2300)
      verify(s.dropping)
      s.destroy()
    }
    function test_22_the_same_job_is_two_drops() {
      var s = drops()
      send(s, [ev("done", "a")])
      tryVerify(function() { return s.dropping }, 2000)
      send(s, [ev("start", "a")])
      wait(500)
      compare(s.dropNext, null)
      verify(!!s.pending.start)
      s.destroy()
    }
    function test_23_too_late_it_is_its_own_drop() {
      var s = drops()
      send(s, [ev("done", "a")])
      tryVerify(function() { return s.dropping }, 2000)
      s.dropRun(s.dropIn + 1100)
      send(s, [ev("start", "b")])
      wait(500)
      compare(s.dropNext, null)
      verify(!!s.pending.start)
      s.destroy()
    }
    function test_24_the_balls_split_and_merge() {
      var make = function(life) {
        return Qt.createQmlObject(read("AgentDrop.qml"), root, Qt.resolvedUrl("../src/AgentDrop.qml"))
      }
      var d = make()
      d.done = true
      d.d = { avatar: "", appIcon: "" }
      d.next = { avatar: "", appIcon: "" }
      d.rootY = 24
      d.at = 440
      d.life = 500
      var fresh = root.one(d, "dropNext")
      verify(!fresh.visible)
      d.life = 1400
      verify(fresh.visible)
      var old = root.one(d, "dropMark")
      verify(old.x < fresh.x, "they go apart")
      verify(d.split)
      d.life = 2300
      compare(old.opacity, 0)
      compare(fresh.x, 0)
      verify(!d.split)
      d.destroy()
    }
  }
}
