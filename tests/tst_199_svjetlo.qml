import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.99.0: svjetlo oko pilule. Narančasto dok agent pita (oko 10 s pulsira, pa mirno), zeleno jednom kad je gotov,
// inače ništa. Pravi Service i BarWidget.
Item {
  id: root
  width: 1920
  height: 900

  property var fakeBar: null

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    return s
  }
  function bar(svc, screen) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 28; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "' + (screen || "DP-1") + '"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/BarWidget.qml"))
  }
  function find(item, name) {
    if (!item) return null
    if (item.objectName === name) return item
    var k = item.children || []
    for (var i = 0; i < k.length; i++) { var r = find(k[i], name); if (r) return r }
    return null
  }
  function all(item, name, out) {
    out = out || []
    if (!item) return out
    if (item.objectName === name) out.push(item)
    var k = item.children || []
    for (var i = 0; i < k.length; i++) all(k[i], name, out)
    return out
  }
  function need(key, over) { return Object.assign({ key: key, kind: "need", app: "terminal", name: "Claude", avatar: "", text: key, where: key, ask: "Što s " + key + "?", to: "ask:" + key, options: ["A", "B"], notes: ["", ""], best: -1, said: "", since: Date.now(), pids: [] }, over || {}) }
  function job(key) { return { key: key, app: "terminal", name: "Claude", avatar: "", text: key, said: "", since: Date.now() - 120000, ms: 120000, pids: [] } }
  function setWait(s, l) { s.rawWait = l; s.applyWait() }

  TestCase {
    name: "Svjetlo199"
    when: windowShown
    property var s: null
    property var b: null

    function init() {
      Style.reduceMotion = false
      s = root.service()
      b = root.bar(s)
      wait(100)
    }
    function cleanup() { if (b) b.destroy(); s.destroy(); b = s = null; wait(10) }

    function glow(w) { return root.find(w || b, "pillGlow") }
    function light(w) { return root.find(w || b, "glowLight") }
    // Short beats, so that the seven of them pass in a moment.
    function quick(w) { glow(w).beat = 30 }
    // Without a clock the pill grows from nothing, so the light comes a moment after the question.
    function ask(key, over) { root.setWait(s, [root.need(key, over)]); tryVerify(function() { return light().opacity > 0 }) }
    // The pulses are over and the light stands.
    function still(w) { return !glow(w).pulsing && light(w).opacity === 1 }

    function test_ask_pulses_seven_times_then_stands_full() {
      var g = glow()
      verify(g !== null, "pilula ima svjetlo")
      compare(g.beat, 700)
      compare(g.cycles, 7)
      quick()
      ask("a")
      compare(b.face.rhythm, "ask")
      verify(g.pulsing)
      compare(String(g.tint), String(s.attention))
      tryVerify(function() { return light().opacity < 0.9 }, 1000, "pulsira")
      tryVerify(function() { return still() }, 3000, "stane i ostane na punoj jačini")
      wait(150)
      verify(still(), "ništa se više ne vrti")
    }
    function test_new_question_pulses_again_the_same_one_does_not() {
      quick()
      ask("a")
      tryVerify(function() { return still() }, 3000)
      ask("a")
      verify(still(), "isto pitanje u novom čitanju")
      root.setWait(s, [root.need("a"), root.need("c")])
      wait(20)
      verify(glow().pulsing, "novo pitanje dok staro čeka")
      tryVerify(function() { return still() }, 3000)
      root.setWait(s, [root.need("a"), root.need("c", { ask: "Još nešto?", to: "ask:c2" })])
      wait(20)
      verify(glow().pulsing, "isti agent, novo pitanje")
      tryVerify(function() { return still() }, 3000)
      root.setWait(s, [root.need("a")])
      wait(20)
      verify(still(), "odgovoreno jedno: ostalo pitanje nije novo")
    }
    function test_open_island_and_lock_put_it_out_and_do_not_pulse_again() {
      quick()
      ask("a")
      tryVerify(function() { return still() }, 3000)
      s.shown = { k: "list", jobs: [] }
      wait(20)
      compare(light().opacity, 0)
      verify(!glow().pulsing)
      s.shown = null
      wait(20)
      verify(still(), "nakon zatvaranja samo mirno")
      s.shell = { sessionLocked: true }
      wait(20)
      compare(light().opacity, 0)
      s.shell = null
      wait(20)
      verify(still(), "nakon otključavanja samo mirno")
    }
    function test_question_that_comes_unseen_pulses_once_when_seen() {
      quick()
      s.shell = { sessionLocked: true }
      root.setWait(s, [root.need("a")])
      wait(300)
      verify(!glow().pulsing)
      compare(light().opacity, 0)
      s.shell = null
      tryVerify(function() { return glow().pulsing })
      // cut short: the light only stands after that
      s.shown = { k: "list", jobs: [] }
      wait(20)
      verify(!glow().pulsing)
      s.shown = null
      wait(20)
      verify(still())
    }
    // While the island gathers news before it may open (opening), the pill is still seen: the light stays, and a new
    // question starts its pulses only after that, so that the card that may follow does not use them up.
    function test_news_on_the_way_neither_puts_it_out_nor_uses_up_the_pulses() {
      quick()
      ask("a")
      tryVerify(function() { return still() }, 3000)
      s.opening = true
      wait(20)
      verify(still(), "svjetlo ne trepne")
      root.setWait(s, [root.need("a"), root.need("c")])
      wait(20)
      verify(still(), "čeka da se vidi otvara li se kartica")
      s.opening = false
      wait(20)
      verify(glow().pulsing)
    }
    function test_made_anew_does_not_pulse_again_and_screens_have_their_own() {
      quick()
      var other = root.bar(s, "HDMI-A-1")
      wait(100)
      quick(other)
      ask("a")
      verify(glow().pulsing)
      tryVerify(function() { return glow(other).pulsing }, 1000, "i drugi zaslon")
      tryVerify(function() { return still() && still(other) }, 3000)
      other.destroy()
      b.destroy()
      wait(20)
      b = root.bar(s)
      wait(100)
      verify(still(), "nova komponenta za isto pitanje")
    }
    function test_done_is_green_once() {
      s.nudge([root.job("a")])
      wait(20)
      var g = glow()
      compare(b.face.rhythm, "done")
      compare(String(g.tint).toLowerCase(), "#3fb950")
      tryVerify(function() { return light().opacity > 0.9 }, 1000)
      tryCompare(light(), "opacity", 0, 3000)
      s.shown = { k: "list", jobs: [] }
      wait(20)
      s.shown = null
      wait(100)
      compare(light().opacity, 0, "zatvaranje otoka")
      s.shell = { sessionLocked: true }
      wait(20)
      s.shell = null
      wait(100)
      compare(light().opacity, 0, "otključavanje")
      b.destroy()
      wait(20)
      b = root.bar(s)
      wait(100)
      compare(b.face.rhythm, "done")
      compare(light().opacity, 0, "nova komponenta")
    }
    function test_done_recreated_within_a_moment_does_not_light_again() {
      s.nudge([root.job("a")])
      wait(100)
      verify(light().opacity > 0)
      b.destroy()
      wait(20)
      b = root.bar(s)
      wait(100)
      compare(light().opacity, 0)
    }
    // With motion on, a job that is done comes as a drop and the capsule gets no mark: the light is for it too.
    function test_done_that_comes_as_a_drop_lights_too() {
      s.active = [root.job("b")]  // the pill is there
      wait(300)
      s.drop(root.job("a"), "start", "DP-1")
      wait(100)
      compare(light().opacity, 0, "početak posla ne svijetli")
      s.drop(root.job("a"), "done", "DP-1")
      wait(300)
      verify(light().opacity > 0.9)
      compare(String(glow().tint).toLowerCase(), "#3fb950")
      tryCompare(light(), "opacity", 0, 3000)
    }
    function test_no_light_for_anything_else() {
      compare(light().opacity, 0, "mir")
      s.active = [root.job("a")]
      wait(50)
      compare(b.face.rhythm, "work")
      compare(light().opacity, 0, "rad")
      s.active = []
      root.setWait(s, [root.need("e", { kind: "error" })])
      wait(50)
      compare(b.face.rhythm, "error")
      compare(light().opacity, 0, "greška")
      verify(!glow().pulsing)
    }
    function test_reduce_motion_stands_at_once() {
      Style.reduceMotion = true
      ask("a")
      verify(still())
      root.setWait(s, [])
      wait(20)
      s.nudge([root.job("b")])
      wait(50)
      compare(light().opacity, 1)
      wait(700)
      compare(light().opacity, 1, "bez prijelaza")
      tryCompare(light(), "opacity", 0, 2000)
    }
    function test_stays_within_the_bar_and_takes_no_click() {
      ask("a")
      var rings = root.all(b, "glowRing")
      compare(rings.length, 4)
      compare(glow().reach, 2)  // a pill of 24 on a bar of 28 leaves 2 px
      rings.forEach(function(r) {
        var top = r.mapToItem(b, 0, 0).y
        verify(top >= 0 && top + r.height <= b.barSize, "prsten unutar trake: " + top + " + " + r.height)
      })
    }
    // The pill shows the question and the failed agent in turns; the light is for the question, whichever is shown.
    function test_a_failed_agent_beside_a_question_does_not_put_it_out() {
      quick()
      var e = root.need("e", { kind: "error" })
      root.setWait(s, [e, root.need("a")])  // the newest is shown first: the question, then the failed one
      tryVerify(function() { return light().opacity > 0 })
      tryVerify(function() { return still() }, 3000)
      s.turn = 1
      wait(20)
      compare(b.face.rhythm, "error", "pilula pokazuje grešku")
      verify(still(), "svjetlo stoji dok pitanje čeka")
      compare(String(glow().tint), String(s.attention))
      s.shown = { k: "list", jobs: [] }
      wait(20)
      compare(light().opacity, 0, "otvoren otok")
      s.shown = null
      wait(20)
      verify(still())
      s.shell = { sessionLocked: true }
      wait(20)
      compare(light().opacity, 0, "zaključano")
      s.shell = null
      wait(20)
      verify(still())
      root.setWait(s, [e])
      wait(20)
      compare(light().opacity, 0, "samo greška")
    }
    // A question that comes while the pill shows the failed agent pulses, and the turn of the pill does not cut it short.
    function test_the_pulses_go_on_while_the_pill_takes_turns() {
      quick()
      glow().beat = 200
      var e = root.need("e", { kind: "error" })
      root.setWait(s, [e])
      wait(20)
      s.turn = 0
      root.setWait(s, [e, root.need("a")])
      tryVerify(function() { return glow().pulsing }, 1000, "novo pitanje pulsira")
      s.turn++
      wait(20)
      verify(glow().pulsing)
      s.turn++
      wait(20)
      verify(glow().pulsing)
    }
  }
}
