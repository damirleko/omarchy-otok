import QtQuick
import QtTest
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.123.0: what an agent asks while its window is in front gets no card, only the pill; the card comes once, when Damir goes
// to another program. The real Service and BarWidget.
Item {
  id: root
  width: 1920
  height: 900

  property var fakeBar: null

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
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

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  TestCase {
    name: "Fokus1123"
    when: windowShown
    property var s: null
    property var b: null

    function init() {
      Style.reduceMotion = false
      ToplevelManager.activeToplevel = { appId: "com.anthropic.Claude", activated: true }
      s = root.service()
      s.settleMs = 60
      s.repeatMs = 60000
      b = root.bar(s)
      wait(100)
    }
    function cleanup() { if (b) b.destroy(); s.destroy(); b = s = null; ToplevelManager.activeToplevel = null; wait(10) }

    function front(appId) { ToplevelManager.activeToplevel = { appId: appId, activated: true } }
    function need(key, over) { return root.need(key, Object.assign({ app: "claude" }, over || {})) }
    // As a reading of watch.py: all that waits, and an event for what is new.
    function read(jobs, fresh) { s.take({ wait: jobs, events: (fresh || []).map(function(j) { return { k: "alert", job: j } }) }) }
    function card() { return s.shown && s.shown.k === "alert" ? s.shown.jobs.map(function(j) { return j.key }).join() : "" }
    function part(name) { return root.find(b, name) }

    function test_01_in_front_no_card_only_the_pill() {
      var a = need("a")
      read([a], [a])
      wait(700)
      compare(card(), "")
      compare(s.calls, 1)
      verify(part("callRim").visible && part("callDot").visible)
      verify(!root.find(b, "pillGlow").pulsing, "the light does not pulse under it")
      compare(root.find(b, "glowLight").opacity, 0)
    }
    function test_02_another_program_in_front_a_card_as_before() {
      front("signal")
      var a = need("a")
      read([a], [a])
      tryVerify(function() { return card() === "a" }, 1500)
      compare(s.calls, 0)
      verify(!part("callDot").visible)
    }
    function test_03_leaving_the_window_opens_the_card_once() {
      var a = need("a")
      read([a], [a])
      wait(600)
      front("signal")
      tryVerify(function() { return card() === "a" }, 1500)
      verify(!part("callDot").visible, "the pill is as always again")
      s.close()
      wait(200)
      front("com.anthropic.Claude")
      wait(100)
      front("signal")
      wait(400)
      compare(card(), "", "no second card")
      compare(s.calls, 1)
    }
    function test_04_a_passing_focus_opens_nothing() {
      var a = need("a")
      read([a], [a])
      wait(600)
      s.settleMs = 300
      front("signal")
      wait(80)
      front("com.anthropic.Claude")
      wait(600)
      compare(card(), "")
      verify(part("callDot").visible)
    }
    function test_05_answered_meanwhile_nothing() {
      var a = need("a")
      read([a], [a])
      wait(600)
      read([])
      front("signal")
      wait(400)
      compare(card(), "")
      verify(!part("callDot").visible)
    }
    function test_06_another_agent_is_not_held_up() {
      var a = need("a"), c = need("c", { app: "orca" })
      read([a], [a])
      wait(600)
      read([a, c], [c])
      tryVerify(function() { return card() === "c" }, 1500)
      s.close()
      wait(200)
      front("signal")
      tryVerify(function() { return card() === "a" }, 1500, "the held one still comes")
    }
    function test_07_comes_while_a_card_is_open() {
      var c = need("c", { app: "orca" }), a = need("a")
      read([c], [c])
      tryVerify(function() { return card() === "c" }, 1500)
      read([c, a], [a])
      wait(700)
      compare(card(), "c")
      compare(s.calls, 1)
      s.close()
      wait(200)
      front("signal")
      tryVerify(function() { return card() === "a" }, 1500)
    }
    function test_08_urgent_note_is_not_blocked() {
      var a = need("a")
      read([a], [a])
      wait(600)
      s.noteCame({ id: "1", app: "Signal", entry: "", summary: "Hitno", body: "", urgency: 2, at: Date.now(), actions: [], group: "signal", icon: "" })
      tryVerify(function() { return !!s.shown && s.shown.k === "urgent" }, 1500)
    }
    function test_09_repeats_once() {
      s.repeatMs = 400
      var a = need("a")
      read([a], [a])
      compare(s.calls, 1)
      tryVerify(function() { return s.calls === 2 }, 2000)
      wait(1000)
      compare(s.calls, 2)
      read([a])
      wait(600)
      compare(s.calls, 2)
    }
    function test_10_none_one_two_and_back() {
      var a = need("a"), c = need("c")
      compare(s.holding, false)
      read([a], [a])
      compare(s.heldJobs.length, 1)
      read([a, c], [c])
      compare(s.heldJobs.length, 2)
      compare(s.calls, 2)
      read([c])
      compare(s.heldJobs.length, 1)
      read([])
      compare(s.holding, false)
      verify(!part("callDot").visible && !part("callRim").visible)
    }
    function test_11_shakes_and_waves_then_rests() {
      var a = need("a")
      read([a], [a])
      var call = part("pillCall")
      tryVerify(function() { return call.calling }, 1000)
      tryVerify(function() { return call.jx !== 0 }, 400)
      verify(part("callWave").visible)
      tryVerify(function() { return !call.calling }, 2000)
      compare(call.jx, 0)
      verify(!part("callWave").visible)
      verify(part("callRim").visible && part("callDot").visible)
      compare(String(call.tone), String(s.attention))
    }
    function test_12_without_motion_rim_and_dot_at_once() {
      Style.reduceMotion = true
      var a = need("a")
      read([a], [a])
      tryVerify(function() { return part("callDot").visible }, 1000)
      verify(!part("pillCall").calling)
      compare(part("pillCall").jx, 0)
      verify(part("callRim").visible && part("callDot").visible)
    }
    function test_13_an_error_is_held_too() {
      var e = need("e", { kind: "error" })
      read([e], [e])
      wait(600)
      compare(card(), "")
      verify(part("callDot").visible)
      front("signal")
      tryVerify(function() { return card() === "e" }, 1500)
    }
    function test_14_a_terminal_by_its_window() {
      Hyprland.activeToplevel = { lastIpcObject: { pid: 7 } }
      front("Alacritty")
      var a = need("a", { app: "terminal", pids: [7] })
      read([a], [a])
      wait(600)
      compare(card(), "")
      Hyprland.activeToplevel = { lastIpcObject: { pid: 8 } }
      tryVerify(function() { return card() === "a" }, 1500, "another terminal")
      Hyprland.activeToplevel = null
    }
    function test_15_lock_keeps_it() {
      var a = need("a")
      read([a], [a])
      wait(600)
      s.shell = { sessionLocked: true }
      ToplevelManager.activeToplevel = null
      wait(200)
      compare(card(), "")
      front("com.anthropic.Claude")
      s.shell = null
      wait(300)
      compare(card(), "")
      front("signal")
      tryVerify(function() { return card() === "a" }, 1500)
    }
    function test_16_notification_of_the_agent_in_front() {
      var note = { app: "Claude", entry: "com.anthropic.Claude", summary: "Claude is waiting for you", body: "", urgency: 1 }
      verify(N.focusSilent(note, "com.anthropic.Claude"))
      verify(!N.focusSilent(note, "signal"))
      verify(!N.focusSilent(Object.assign({}, note, { urgency: 2 }), "com.anthropic.Claude"))
      verify(!N.focusSilent({ app: "Slack", entry: "slack", summary: "Marko asked you", body: "", urgency: 1 }, "slack"), "a person asks")
    }
    function note(id, over) {
      return Object.assign({ id: id, app: "Claude", entry: "com.anthropic.Claude", summary: "Claude is waiting for you", body: "", urgency: 1,
        at: Date.now(), actions: [], group: "claude", icon: "" }, over || {})
    }
    function island(svc) {
      testOtok = svc
      svc.at = "DP-1"
      var src = Izvor.strict(root.read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
        .replace("anchors { top: true; left: true; right: true }", "width: 1920")
        .replace("required property var otok", "property var otok: root.testOtok")
        .replace("required property var modelData", "property var modelData: root.testScreen").text
      var isl = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
      isl.height = 1080
      tryVerify(function() { return isl.up === true && isl.rows.length > 0 }, 2000)
      isl.out = true  // the mock window never says it is on screen
      return isl
    }

    function test_21_seen_on_the_card_of_another_agent() {
      var a = need("a"), c = need("c", { app: "orca" })
      read([a], [a])
      wait(100)
      read([a, c], [c])
      tryVerify(function() { return card() === "c" }, 1500)
      compare(s.heldJobs.length, 1, "not seen before the card is drawn")
      var isl = island(s)
      tryVerify(function() { return isl.rows.length === 2 }, 1500)
      tryVerify(function() { return s.heldJobs.length === 0 }, 3000, "it was on that card")
      isl.destroy()
      s.close()
      wait(200)
      front("signal")
      wait(400)
      compare(card(), "", "no card of its own after that")
    }
    function test_22_not_seen_if_the_card_is_gone_at_once() {
      var a = need("a"), c = need("c", { app: "orca" })
      read([a], [a])
      wait(100)
      read([a, c], [c])
      tryVerify(function() { return card() === "c" }, 1500)
      var isl = island(s)
      s.close()
      wait(1000)
      compare(s.heldJobs.length, 1)
      isl.destroy()
    }
    function test_23_a_notification_does_not_swallow_a_later_question() {
      s.nearMs = 200
      s.active = [root.job("w")]
      wait(300)
      s.noteCame(note("1"))
      compare(s.pings, 1)
      wait(300)
      var a = need("a")
      read([a], [a])
      compare(s.calls, 1, "a question that watch.py tells of shakes")
    }
    function test_24_filled_in_later_it_is_the_same_question() {
      var bare = need("cc:s:5", { ask: undefined, to: undefined, options: undefined, text: "posao" })
      read([bare], [bare])
      compare(s.calls, 1)
      read([need("cc:s:5")])
      compare(s.calls, 1, "ask.py's file came later")
      compare(s.heldJobs.length, 1)
      read([])
      var other = need("cc:t:6", { ask: undefined, to: undefined, options: undefined })
      read([other], [other])
      compare(s.calls, 2)
      var perm = need("cc:t:6:i9", { to: "ask:i9", perm: { id: "i9", kind: "bash", rows: ["ls"], diff: [], fits: false, why: "long" } })
      read([perm], [perm])
      compare(s.calls, 2, "a permission changes the key too")
    }
    function perm(id) { return need("cc:s:5:" + id, { to: "ask:" + id, perm: { id: id, kind: "bash", rows: ["ls"], diff: [], fits: false, why: "long" } }) }
    function bare() { return need("cc:s:5", { ask: undefined, to: undefined, options: undefined, text: "posao" }) }
    function test_26_a_new_permission_does_not_take_the_state_of_a_bare_one_after_another() {
      read([perm("i1")], [perm("i1")])
      read([bare()])
      var before = s.calls
      var at = Date.now()
      read([perm("i2")], [perm("i2")])
      compare(s.calls, before + 1, "a new one shakes")
      compare(s.heldJobs.length, 1)
      verify(s.askOf(s.heldJobs[0]).at >= at && !s.askOf(s.heldJobs[0]).again, "its repeat starts anew")
    }
    function test_27_a_late_question_does_not_inherit_the_card_of_the_bare_one() {
      s.nearMs = 200
      front("signal")
      read([bare()], [bare()])
      tryVerify(function() { return card() === "cc:s:5" }, 1500)
      s.close()
      wait(300)
      front("com.anthropic.Claude")
      read([perm("i2")], [perm("i2")])
      wait(100)
      compare(s.calls, 1)
      compare(s.heldJobs.length, 1)
    }
    function test_25_going_to_the_window_of_a_card_that_is_open() {
      front("signal")
      var a = need("a")
      read([a], [a])
      tryVerify(function() { return card() === "a" }, 1500)
      front("com.anthropic.Claude")
      wait(1000)
      compare(card(), "a", "the card stays its time")
      compare(s.calls, 0)
      compare(s.holding, false)
      s.close()
      wait(200)
      front("signal")
      wait(300)
      compare(card(), "", "and does not come again")
    }
    function test_17_a_notification_alone_calls_once_and_leaves_nothing() {
      s.repeatMs = 200
      var call = part("pillCall")
      s.active = [root.job("w")]  // the pill is there
      wait(300)
      s.noteCame(note("1"))
      tryVerify(function() { return call.calling }, 1000)
      tryVerify(function() { return part("callWave").visible && part("callRim").visible }, 500)
      verify(!part("callDot").visible)
      tryVerify(function() { return !call.calling }, 2000)
      verify(!part("callRim").visible && !part("callDot").visible, "nothing stays")
      s.noteCame(note("1"))
      s.noteCame(note("2", { summary: "Approval needed" }))
      wait(500)
      compare(s.pings, 1)
      compare(s.calls, 0)
      compare(card(), "")
    }
    function test_18_the_notification_first_then_watch() {
      var a = need("a"), call = part("pillCall")
      s.active = [root.job("w")]
      wait(300)
      s.noteCame(note("1"))
      tryVerify(function() { return call.calling }, 1000)
      tryVerify(function() { return !call.calling }, 2000)
      read([a], [a])
      wait(300)
      verify(!call.calling, "not played twice")
      compare(s.calls, 0)
      verify(part("callRim").visible && part("callDot").visible, "but it stands as held")
    }
    function test_19_watch_first_then_the_notification() {
      var a = need("a")
      read([a], [a])
      s.noteCame(note("1"))
      compare(s.calls, 1)
      compare(s.pings, 0)
      read([])
      s.noteCame(note("2"))
      compare(s.pings, 0, "answered at once: still the same one")
    }
    function test_20_a_plain_one_does_not_call_and_without_motion_the_rim_only_passes() {
      s.active = [root.job("w")]
      wait(300)
      s.noteCame(note("1", { summary: "Gotovo" }))
      compare(s.pings, 0)
      Style.reduceMotion = true
      s.noteCame(note("2"))
      tryVerify(function() { return part("callRim").visible }, 1000)
      compare(part("pillCall").jx, 0)
      verify(!part("callWave").visible)
      tryVerify(function() { return !part("callRim").visible }, 2000)
    }
  }
}
