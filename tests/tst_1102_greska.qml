import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.102.0: kad nastane greška, znak agenta i crvena crta zatresu se jednom. Pravi Service, Island, BarWidget, PillFace i PillEnd;
// lažan samo Quickshell (tests/mock_qs).
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var fakeBar: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    s.at = "DP-1"
    return s
  }
  function island(svc) {
    testOtok = svc
    var i = Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
    i.backingWindowVisible = true
    return i
  }
  function bar(svc, screen) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "' + (screen || "DP-1") + '"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/BarWidget.qml"))
  }
  function job(key, kind, over) {
    return Object.assign({ key: key, kind: kind || "error", app: "amp", name: "Amp", avatar: "", text: "Sučelje ne odgovara", where: key, ask: "", to: "", options: [], notes: [], best: -1, said: "", since: Date.now(), pids: [] }, over || {})
  }
  // A reading of watch.py: the events that are new, and all that wait.
  function say(s, fresh, wait) { s.take({ events: fresh.map(function(j) { return { k: "alert", job: j } }), wait: wait || fresh, active: [] }) }

  TestCase {
    name: "Greska1102"
    when: windowShown
    property var s: null
    property var b: null
    property var other: null
    property var isl: null
    property int starts: 0
    property real farthest: 0

    function init() {
      Style.reduceMotion = false
      Commons.Color.background = "#08090A"
      s = root.service()
      isl = root.island(s)
      b = root.bar(s)
      watch(b)
      wait(100)
    }
    function cleanup() {
      if (isl) isl.destroy()
      ;[b, other].forEach(function(w) { if (w) w.destroy() })
      s.destroy()
      b = other = isl = s = null
      wait(10)
    }
    function watch(w) {
      var last = 1
      starts = 0; farthest = 0
      w.shookChanged.connect(function() { if (w.shook < last) starts++; last = w.shook })
      w.joltChanged.connect(function() { farthest = Math.max(farthest, Math.abs(w.jolt)) })
    }
    function ran() { tryVerify(function() { return starts > 0 }, 3000, "trešnja"); tryVerify(function() { return b.shook === 1 }, 2000) }
    function still(ms) { wait(ms || 1500); compare(starts, 0, "bez trešnje") }

    function test_a_new_error_shakes_once_as_the_pill_turns_red() {
      root.say(s, [root.job("e1")])
      compare(starts, 0, "lice je još zamrznuto")
      tryVerify(function() { return starts === 1 }, 3000)
      compare(b.face.rhythm, "error")
      var sign = root.find(b, "pillFace")[0]
      tryVerify(function() { return sign.jolt !== 0 }, 300)
      tryVerify(function() { return b.shook === 1 }, 2000)
      verify(farthest > 1.5 && farthest <= 3, "do 3: " + farthest)
      compare(sign.jolt, 0)
      wait(800)
      compare(starts, 1, "jednom")
    }
    function test_two_at_once_are_one_and_one_more_while_the_card_is_up_is_none() {
      var a = root.job("e1"), c = root.job("e2")
      root.say(s, [a])
      root.say(s, [c], [a, c])
      tryVerify(function() { return starts === 1 }, 3000)
      tryVerify(function() { return !!s.shown && s.shown.k === "alert" && b.shook === 1 }, 3000)
      var d = root.job("e3")
      root.say(s, [d], [a, c, d])
      wait(1500)
      compare(starts, 1, "kartica greške je otvorena")
    }
    function test_one_after_the_card_closed_shakes_again() {
      root.say(s, [root.job("e1")])
      ran()
      s.close()
      root.say(s, [], [])
      wait(100)
      starts = 0
      root.say(s, [root.job("e2")])
      tryVerify(function() { return starts === 1 }, 3000)
    }
    function test_old_errors_after_a_restart_do_not_shake() {
      s.rawWait = [root.job("e1")]
      s.applyWait()
      still()
      compare(b.face.rhythm, "error")
      var again = root.bar(s, "HDMI-A-1")
      other = again
      watch(again)
      still(300)
    }
    function test_a_question_and_a_failed_pull_request_do_not_shake() {
      root.say(s, [root.job("q", "need", { to: "ask:q", ask: "Može?" })])
      still()
      s.close()
      root.say(s, [], [])
      s.takeNews({ events: [{ k: "pr", job: { key: "prfail:x", app: "news", kind: "prfail", url: "https://github.com/damir/otok/pull/9", title: "PR #9", text: "x", critical: true, since: 0 } }],
        prs: [{ key: "prfail:x", kind: "prfail", url: "https://github.com/damir/otok/pull/9", title: "PR #9" }] })
      still()
    }
    function test_nothing_is_made_up_after_the_lock_the_calendar_or_a_held_face() {
      s.shell = { sessionLocked: true }
      root.say(s, [root.job("e1")])
      wait(700)
      s.shell = null
      still(1200)
      s.close()
      root.say(s, [], [])
      wait(300)
      // the mouse holds the old face
      s.active = [{ key: "w", app: "amp", name: "Amp", avatar: "", text: "rad", said: "", since: Date.now(), pids: [] }]
      wait(300)
      mouseMove(b, b.width / 2, b.height / 2)
      wait(100)
      root.say(s, [root.job("e2")])
      wait(900)
      compare(b.face.rhythm, "work", "miš drži staro lice")
      mouseMove(root, root.width - 1, root.height - 1)
      still(900)
    }
    function test_no_shake_without_motion() {
      Style.reduceMotion = true
      root.say(s, [root.job("e1")])
      still()
    }
    function test_each_screen_shakes_once() {
      other = root.bar(s, "HDMI-A-1")
      var n = 0, last = 1
      other.shookChanged.connect(function() { if (other.shook < last) n++; last = other.shook })
      wait(100)
      root.say(s, [root.job("e1")])
      tryVerify(function() { return starts === 1 && n === 1 }, 3000)
      wait(800)
      compare(starts, 1)
      compare(n, 1)
    }

    // Linear's card has the pill for a moment (its sign, lilac): the shake waits for the red.
    function linearCard() {
      s.takeNews({ events: [{ k: "linear", job: { key: "linear:H-5", app: "news", kind: "linearnew", ident: "H-5", number: 5, title: "Z", url: "https://linear.app/horvind/issue/H-5/z", priority: 2, state: "unstarted", stateName: "Todo",
        team: "H", author: "Ana", initials: "A", avatar: "", text: "", made: Date.now() - 1000, critical: false, since: 0 } }], trail: [] })
      tryVerify(function() { return !!s.shown && s.shown.k === "linear" && b.face.linear !== "" }, 2000)
    }
    // On the bar flush() ends `opening` at once when a card is already drawn; the island here is not one of the service's own.
    function sayUnder(j) { root.say(s, [j]); wait(600); s.opened() }
    function test_an_error_under_a_new_linear_card_shakes_when_the_pill_turns_red() {
      linearCard()
      sayUnder(root.job("e1"))
      wait(300)
      compare(starts, 0, "pilula je još Linearova")
      tryVerify(function() { return starts === 1 }, 4000)
      compare(b.face.rhythm, "error")
    }
    function test_the_mouse_on_the_pill_meanwhile_gives_the_shake_up() {
      linearCard()
      sayUnder(root.job("e1"))
      mouseMove(b, b.width - 10, b.height / 2)  // right of the clock: there the face stands under the mouse
      wait(300)
      compare(b.face.linear !== "", true, "miš drži Linearovo lice")
      mouseMove(root, root.width - 1, root.height - 1)
      s.close()  // Linear's card goes, the pill turns red
      tryVerify(function() { return b.face.rhythm === "error" }, 2000)
      still(1000)
    }
  }
  Component { id: miniFace; MiniFace {} }
  TestCase {
    name: "Prsten1102"
    when: windowShown
    function test_the_ring_turns_red_in_80_ms_and_everything_else_in_240() {
      var f = miniFace.createObject(root, { d: { sign: "claude", tone: Commons.Color.accent } })
      wait(300)
      f.d = { sign: "claude", tone: Commons.Color.urgent }
      wait(150)
      verify(Qt.colorEqual(f.border.color, Commons.Color.urgent), "crveno za 80 ms: " + f.border.color)
      f.d = { sign: "claude", tone: Commons.Color.accent }
      wait(120)
      verify(!Qt.colorEqual(f.border.color, Commons.Color.accent), "natrag 240 ms: " + f.border.color)
      wait(300)
      verify(Qt.colorEqual(f.border.color, Commons.Color.accent))
      f.d = { tone: Commons.Color.accent }
      wait(300)
      f.d = { tone: Commons.Color.urgent }
      wait(150)
      verify(Qt.colorEqual(f.color, Commons.Color.urgent), "i pun krug")
      f.destroy()
    }
  }
}
