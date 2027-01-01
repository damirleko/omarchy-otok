import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.112.0: a job that made a pull request turns its drop into the sign of it, and jobs that are done together are one drop
// with their number. The real Service and AgentDrop.
Item {
  id: root
  width: 400
  height: 200

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shown(item, name) { return find(item, name).filter(function(x) { return x.visible && x.opacity > 0.01 }) }
  function service() {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.addMini({ withClock: true, screenName: "DP-1", calendarOpen: false, clock: null,
      spout: function() { return Qt.point(100, 26) }, box: function() { return Qt.rect(80, 0, 100, 26) } })
    return s
  }
  function job(key, extra) {
    return Object.assign({ app: "claude", avatar: "", bot: "", selector: "", chat: "", text: "posao", said: "", to: "", options: [], about: "", key: key, name: "Claude", since: 0 }, extra || {})
  }
  function ev(k, key, extra) { return { k: k, job: job(key, extra) } }
  function send(s, list) { s.queue(list); s.take({ events: [] }) }
  function running(s) { return function() { return s.dropping } }

  TestCase {
    name: "Gotovi1112"
    when: windowShown
    function init() { Style.reduceMotion = false }

    // ---- idea 4: the pull request

    function test_01_a_job_that_made_a_pr_turns_into_its_sign() {
      var s = root.service()
      root.send(s, [root.ev("done", "a", { made: 1 }), root.ev("start", "b")])
      tryVerify(root.running(s), 2000)
      verify(s.dropNext.pr)
      compare(s.dropHang, s.dropPass)
      verify(!!s.pending.start, "the start is a drop of its own")
      s.destroy()
    }
    function test_02_no_pr_is_a_check() {
      var s = root.service()
      root.send(s, [root.ev("done", "a", { made: 0 })])
      tryVerify(root.running(s), 2000)
      compare(s.dropNext, null)
      s.destroy()
    }
    function test_03_the_pr_does_not_hold_the_pill() {
      var s = root.service()
      root.send(s, [root.ev("done", "a", { made: 2 })])
      tryVerify(root.running(s), 2000)
      verify(!s.startComing)
      s.destroy()
    }
    function test_04_made_zero_of_a_done_keeps_what_was_seen() {
      var s = root.service()
      s.madePrs([root.job("a", { made: 2 })], [])
      compare(s.prAsked, 1)
      s.madePrs([], [root.ev("done", "a", { made: 0 })])
      compare(s.madeSeen.a, 2)
      s.madePrs([root.job("a", { made: 2 })], [])
      compare(s.prAsked, 1, "no second question to GitHub")
      s.destroy()
    }

    // ---- idea 5: several done together

    function test_10_done_together_are_one_drop_with_their_number() {
      var s = root.service()
      root.send(s, [root.ev("done", "a", { made: 1 }), root.ev("done", "b"), root.ev("done", "c"), root.ev("done", "d"), root.ev("start", "e")])
      tryVerify(root.running(s), 2000)
      compare(s.dropCount, 4)
      compare(s.dropFaces.length, 3)
      compare(s.dropNext, null, "a pull request among them still gives the number")
      compare(s.dropHang, s.dropPass)
      compare(s.pending.done, undefined)
      verify(!!s.pending.start, "the start comes after, as its own drop")
      s.destroy()
    }
    function test_11_a_second_one_while_it_hangs_joins_it() {
      var s = root.service()
      root.send(s, [root.ev("done", "a")])
      tryVerify(root.running(s), 2000)
      s.dropRun(s.dropIn + 300)
      root.send(s, [root.ev("done", "b")])
      tryVerify(function() { return s.dropCount === 2 }, 1000)
      verify(s.dropManyFrom >= 300 && s.dropManyFrom < s.dropPassBy)
      compare(s.dropHang, s.dropManyFrom + s.dropPass)
      root.send(s, [root.ev("done", "c")])
      tryVerify(function() { return s.dropCount === 3 }, 1000)
      s.destroy()
    }
    function test_12_too_late_it_waits() {
      var s = root.service()
      root.send(s, [root.ev("done", "a")])
      tryVerify(root.running(s), 2000)
      s.dropRun(s.dropIn + 1100)
      root.send(s, [root.ev("done", "b")])
      wait(500)
      compare(s.dropCount, 1)
      compare(s.pending.done.jobs.length, 1)
      s.destroy()
    }
    function test_13_the_start_of_a_handover_is_given_back() {
      var s = root.service()
      root.send(s, [root.ev("done", "a"), root.ev("start", "b")])
      tryVerify(root.running(s), 2000)
      verify(!!s.dropNext)
      root.send(s, [root.ev("done", "c")])
      tryVerify(function() { return s.dropCount === 2 }, 1000)
      compare(s.dropNext, null)
      compare(s.pending.start.jobs[0].key, "b")
      s.destroy()
    }
    function test_14_reduced_motion_as_before() {
      Style.reduceMotion = true
      var s = root.service()
      root.send(s, [root.ev("done", "a"), root.ev("done", "b")])
      wait(500)
      verify(!s.dropping)
      verify(!!s.ended)
      s.destroy()
    }

    // ---- Orca's own window is "orca-ide"

    function test_15_orca_window_is_in_front() {
      var s = root.service()
      compare(s.frontOf("orca-ide"), "orca")
      compare(s.frontOf("orca"), "orca")
      compare(s.frontOf("com.anthropic.Claude"), "claude")
      compare(s.frontOf("com.t3tools.T3Code"), "t3")
      compare(s.frontOf("amp-desktop"), "amp")
      compare(s.frontOf("com.mitchellh.ghostty"), "other")
      compare(s.frontOf("google-chrome"), "other")
      verify(!s.awayFrom(s.frontOf("orca-ide"), 0, root.job("o", { app: "orca" })))
      verify(s.awayFrom(s.frontOf("orca-ide"), 0, root.job("c")))
      s.destroy()
    }

    function test_16_the_first_card_of_a_question_still_comes_over_orca() {
      var front = ToplevelManager.activeToplevel
      ToplevelManager.activeToplevel = { appId: "orca-ide", activated: true }
      var s = root.service()
      var ask = root.job("bot:q", { app: "orca", name: "Doktor", kind: "need", ask: "Koja grana?" })
      compare(s.frontApp, "orca")
      s.rawWait = [ask]
      s.applyWait()
      s.queue([{ k: "alert", job: ask }])
      tryVerify(function() { return !!s.shown && s.shown.k === "alert" }, 2000)
      verify(!s.away(ask), "no banner or card once more while he looks at Orca")
      ToplevelManager.activeToplevel = front
      s.destroy()
    }

    // ---- what is drawn

    function ball() {
      var d = Qt.createQmlObject(read("AgentDrop.qml"), root, Qt.resolvedUrl("../src/AgentDrop.qml"))
      d.done = true
      d.rootY = 24
      d.at = 440
      return d
    }
    function test_20_the_sign_of_a_pr() {
      var d = ball()
      d.d = { avatar: "", appIcon: "" }
      d.next = { pr: true }
      d.life = 2300
      compare(shown(d, "dropPr").length, 1)
      compare(shown(d, "dropNextFace").length, 0)
      d.destroy()
    }
    function test_21_logos_part_get_checks_and_become_one_number() {
      var d = ball()
      d.many = [{ avatar: "", appIcon: "" }, { avatar: "", appIcon: "" }, { avatar: "", appIcon: "", amp: { id: "T-01a26112-c1b5-77c2-b557-fc45ee5228df", shape: "orb" } }]
      d.count = 5
      d.life = 900
      var marks = find(d, "dropMark")
      compare(marks.length, 3)
      verify(marks[0].x < marks[1].x && marks[1].x < marks[2].x)
      compare(shown(d, "dropCheck").length, 3, "each gets a check, the orb too")
      compare(shown(d, "dropAmp").length, 1)
      verify(d.split)
      compare(shown(d, "dropCount").length, 0)
      d.life = 2300
      compare(shown(d, "dropCount").length, 1)
      compare(shown(d, "dropCount")[0].text, "5")
      compare(shown(d, "dropFace").length, 0)
      compare(shown(d, "dropCheck").length, 1)
      compare(marks[0].x, 0)
      verify(!d.split)
      d.life = 1550  // almost merged
      compare(marks[0].opacity, 1, "no empty ball before the number")
      d.destroy()
    }
  }
}
