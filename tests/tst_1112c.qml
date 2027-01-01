import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.112.0, what the first review found: a shrink that is cancelled, a silent notification that is replaced, the quiet, words
// over the ball, jobs done or a card opened during a handover, the logo of a shrinking card, the number of several done, and
// a question that only ends with a question mark.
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
    name: "Pregled1112"
    when: windowShown

    function init() { Style.reduceMotion = false; mouseMove(root, 5, 890) }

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
    function drops() { var s = root.service(""); s.addMini(root.mini()); return s }
    function ev(k, key) { return { k: k, job: root.job(key) } }
    function send(s, list) { s.queue(list); s.take({ events: [] }) }

    function test_01_a_cancelled_shrink_keeps_the_cards_time() {
      var c = open("")
      c.s.hold = 0  // its time ran out while the ball was on its way
      c.s.frontId = "orca"
      verify(c.s.shrinking)
      c.s.pump()
      wait(100)
      c.s.frontId = ""
      tryCompare(c.s, "shown", null, 3000)
      done(c)
    }

    function test_02_a_replaced_silent_one_leaves_the_silent_ones() {
      var s = root.service("orca")
      var f = root.fake({ expireTimeout: 400 })
      s.notes.receive(f)
      compare(s.notesSilent.length, 1)
      f.urgency = 2
      tryVerify(function() { return !!s.shown && s.shown.k === "urgent" })
      compare(s.notesSilent.length, 0)
      wait(8500)
      compare(f.expired, 0)
      s.destroy()
    }

    function test_03_after_the_quiet_the_silent_ones_expire_again() {
      var s = root.service("orca")
      s.notes.receive(root.fake({ expireTimeout: 9000 }))
      s.hushed = true
      s.hushed = false
      verify(s.quietAge.running)
      s.hushed = true
      verify(s.quietAge.running)
      s.destroy()
    }

    function test_04_a_message_while_it_shrinks_stays_off_the_ball() {
      var c = open("")
      c.s.frontId = "orca"
      tryVerify(function() { return c.isl.rowsShown === 0 }, 1000)
      c.s.notes.receive(root.fake({ body: "Druga" }))
      compare(c.s.shown.jobs[0].notes.length, 2)
      wait(60)
      compare(c.isl.rowsShown, 0)
      tryCompare(c.s, "shown", null, 3000)
      done(c)
    }

    function test_05_a_handed_over_job_that_is_done_has_no_start_after_it() {
      var s = drops()
      send(s, [ev("done", "a"), ev("start", "b")])
      tryVerify(function() { return s.dropping }, 2000)
      verify(!!s.dropNext)
      send(s, [ev("done", "b")])
      tryVerify(function() { return s.dropCount === 2 }, 1000)
      compare(s.pending.start, undefined)
      s.destroy()
    }

    function test_06_a_card_over_the_handover_leaves_the_start_waiting() {
      var s = drops()
      send(s, [ev("done", "a"), ev("start", "b")])
      tryVerify(function() { return s.dropping }, 2000)
      verify(!!s.dropNext)
      s.dropRun(s.dropIn + 200)
      s.dropAbort()
      verify(!!s.pending.start, "it waits, as before 1.112.0")
      compare(s.pending.start.jobs[0].key, "b")
      s.destroy()
    }
    function test_07_after_the_handover_is_over_it_was_seen() {
      var s = drops()
      send(s, [ev("done", "a"), ev("start", "b")])
      tryVerify(function() { return s.dropping }, 2000)
      s.dropRun(s.dropIn + 2000)
      s.dropAbort()
      compare(s.pending.start, undefined)
      s.destroy()
    }

    function test_07b_a_start_already_done_does_not_come_back() {
      var s = drops()
      send(s, [ev("done", "a"), ev("start", "b")])
      tryVerify(function() { return s.dropping }, 2000)
      verify(!!s.dropNext)
      s.dropRun(s.dropIn + 1050)  // too late to join them
      send(s, [ev("done", "b")])
      tryVerify(function() { return !!s.pending.done }, 1000)
      s.dropAbort()
      compare(s.pending.start, undefined, "done:b is not to be followed by start:b")
      compare(s.pending.done.jobs[0].key, "b")
      s.destroy()
    }

    function test_08_the_logo_is_seen_all_the_way_into_the_ball() {
      var c = open("")
      c.s.frontId = "orca"
      tryVerify(function() { return c.isl.flow < 790 }, 1000)
      var logo = root.one(c.isl, "shrinkLogo")
      verify(!!logo)
      verify(logo.visible && logo.opacity > 0.99)
      var far = Math.abs(logo.x + logo.width / 2 - c.isl.width / 2)
      verify(far > 40, "it starts where the card had it")
      tryVerify(function() { return c.isl.flow < 600 }, 1000)
      verify(logo.visible)
      var edge = root.one(c.isl, "cardDrop")
      verify(Math.abs(logo.x + logo.width / 2 - c.isl.width / 2) < far / 2, "well on its way to the middle")
      verify(logo.x > edge.x - edge.half, "inside the card")
      tryVerify(function() { return c.isl.flow < 500 }, 1000)
      verify(!logo.visible, "the ball's own logo has it")
      verify(root.one(c.isl, "shrinkMark").visible)
      tryCompare(c.s, "shown", null, 2000)
      tryVerify(function() { return c.isl.flow < 340 }, 1000)
      var face = root.find(root.one(c.isl, "shrinkMark"), "dropFace")[0]
      verify(root.one(c.isl, "shrinkMark").visible && face.visible && face.parent.scale > 0.5 && !!face.d, "it takes the logo home")
      verify(!logo.visible)
      done(c)
    }

    function test_09_the_logos_fade_together_into_the_number() {
      var d = Qt.createQmlObject(root.read("AgentDrop.qml"), root, Qt.resolvedUrl("../src/AgentDrop.qml"))
      d.done = true; d.rootY = 24; d.at = 440; d.count = 3
      d.many = [{ avatar: "", appIcon: "" }, { avatar: "", appIcon: "" }, { avatar: "", appIcon: "" }]
      for (var life = 1180; life <= 1600; life += 30) {
        d.life = life
        var faces = root.find(d, "dropFace").map(function(f) { return f.visible ? f.opacity * f.parent.opacity : 0 })
        var number = root.find(d, "dropCount")[0]
        var n = number.visible ? number.opacity : 0
        verify(Math.max.apply(null, faces) - Math.min.apply(null, faces) < 0.3 || faces.every(function(o) { return o < 0.3 }), "together at " + life + ": " + faces)
        verify(n > 0.2 || faces.filter(function(o) { return o > 0.6 }).length !== 1, "no ball with one logo at " + life + ": " + faces + " / " + n)
      }
      d.life = 1370  // half way into one
      var half = root.find(d, "dropCount")[0]
      verify(half.visible && half.opacity > 0.05 && half.opacity < 0.95, "the number comes out of the merge")
      var at = half.mapToItem(d, half.width / 2, half.height / 2)
      verify(Math.abs(at.x) < 1, "in the middle: " + at.x)
      d.destroy()
    }

    function test_10_a_question_mark_at_the_end_is_a_question() {
      var programs = [["Claude", "com.anthropic.Claude"], ["Orca", "orca-ide"], ["T3 Code", "com.t3tools.T3Code"], ["Amp", "amp-desktop"]]
      programs.forEach(function(p) {
        var n = root.note({ app: p[0], entry: p[1], summary: "otok", body: "Želiš li da ostane? \n " })
        verify(N.needsDamir(n), p[0] + " body")
        verify(N.needsDamir(root.note({ app: p[0], entry: p[1], summary: "Da spojim?" })), p[0] + " title")
        verify(N.focusSilent(n, p[1]), p[0] + " over its own window: no card (1.123.0)")
      })
      verify(N.focusSilent(root.note({ app: "Signal", entry: "", summary: "Marko", body: "Kada dolaziš?" }), "signal"), "a chat is not an agent")
      verify(N.focusSilent(root.note({ body: "Je li? Gotovo." }), "orca"))
    }
  }
}
