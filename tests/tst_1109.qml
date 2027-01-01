import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/theme"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.109.0: kartica mikrofona (MicCard.qml) kad obična obavijest nosi hint x-lhub-mic. Pravi Service, Island i Notes.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function one(item, name) { return find(item, name)[0] || null }
  function service() {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.at = "DP-1"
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
      property string appName: "LHub"
      property string appIcon: ""
      property string desktopEntry: ""
      property string image: ""
      property string summary: "Mikrofon ugašen"
      property string body: ""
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
  function hintsFor(muted) {
    return { "x-lhub-mic": JSON.stringify({ muted: muted }), transient: true, "omarchy-exec-argv": JSON.stringify(["lhub", "--tab", "slusalice"]) }
  }
  function mic(muted, props) {
    return fakeComp.createObject(root, Object.assign({ summary: muted ? "Mikrofon ugašen" : "Mikrofon uključen", hints: hintsFor(muted) }, props || {}))
  }
  function headset() {
    return fakeComp.createObject(root, { summary: "G733: 64 %", hints: { "x-lhub-headset": '{"percent":64,"charging":false}', transient: true } })
  }
  function plain(props) { return fakeComp.createObject(root, props || {}) }

  TestCase {
    id: driver
    name: "Mikrofon1109"
    when: windowShown
    function init() { Style.reduceMotion = true; Commons.Color.background = "#08090A"; mouseMove(root, 5, 890) }

    function shown(f) {
      var s = root.service(), isl = root.island(s)
      s.notes.receive(f)
      tryVerify(function() { return isl.up === true })
      isl.out = true  // the mock window never says it is on screen
      tryVerify(function() { return root.one(isl, "micCard") !== null || root.one(isl, "headsetCard") !== null || root.one(isl, "noteTitle") !== null })
      return { s: s, isl: isl, pill: root.one(isl, "islandPill") }
    }
    function drop(c) { c.isl.destroy(); c.s.destroy() }
    function micOf(c) { return root.one(c.isl, "micCard") }
    function bars(c) { return root.find(micOf(c), "micBar") }
    function sign(c) { return root.one(micOf(c), "micSign") }
    function same(a, b) { return Qt.colorEqual(a, b) }

    function test_01_the_hint_is_read_strictly() {
      function of(value) { return N.snapshot({ hints: { "x-lhub-mic": value } }).mic }
      compare(of('{"muted":true}'), { muted: true })
      compare(of('{"muted":false}'), { muted: false })
      ;[undefined, "", "nije json", "null", "true", "[]", "{}", '{"muted":"false"}', '{"muted":0}',
        '{"muted":true,"pad":"' + "x".repeat(2000) + '"}'].forEach(function(v) {
        compare(of(v), null, String(v).slice(0, 60))
      })
      compare(of(true), null)
    }

    function test_02_on_is_a_green_wave_and_microphone() {
      var c = shown(root.mic(false))
      verify(micOf(c) !== null)
      compare(root.find(c.isl, "noteTitle").length, 0, "bez naslova")
      compare(root.find(c.isl, "noteFrom").length, 0, "bez naziva")
      compare(root.find(c.isl, "noteButtons").length, 0, "bez gumba")
      compare(root.find(c.isl, "noteClose").length, 0, "bez ×")
      tryCompare(c.pill, "width", 250)
      tryVerify(function() { return Math.abs(c.pill.height - 82) <= 2 }, 1000, "visina kao kartica slušalica: " + c.pill.height)
      var b = bars(c)
      compare(b.length, 12)
      compare(b.map(function(x) { return x.height }), [8, 14, 24, 12, 30, 20, 34, 16, 26, 10, 18, 8])
      verify(b.every(function(x) { return same(x.color, Theme.adds) }))
      compare(sign(c).text, "\u{F036C}")
      verify(same(sign(c).color, Theme.adds))
      var h = micOf(c), img = root.one(h, "headsetImage")
      tryCompare(img, "status", Image.Ready)
      verify(img.x + img.width < b[0].mapToItem(h, 0, 0).x, "slika lijevo od vala")
      verify(b[11].mapToItem(h, b[11].width, 0).x < sign(c).x, "val lijevo od mikrofona")
      drop(c)
    }

    function test_03_muted_is_grey_dots_and_a_red_crossed_out_microphone() {
      var c = shown(root.mic(true))
      var b = bars(c)
      compare(b.length, 12)
      verify(b.every(function(x) { return x.height === 4 && x.width === 4 }))
      verify(b.every(function(x) { return same(x.color, Theme.fg(0.25)) }))
      compare(sign(c).text, "\u{F036D}")
      verify(same(sign(c).color, Theme.headsetLow))
      drop(c)
    }

    function test_04_a_wrong_hint_or_an_urgent_one_is_the_old_card() {
      var c = shown(root.plain({ hints: { "x-lhub-mic": '{"muted":"yes"}' } }))
      compare(micOf(c), null)
      compare(root.one(c.isl, "noteTitle").text, "Mikrofon ugašen")
      tryCompare(c.pill, "width", 400)
      drop(c)
      c = shown(root.mic(true, { urgency: 2 }))
      compare(micOf(c), null)
      verify(root.one(c.isl, "noteTitle") !== null)
      drop(c)
    }

    function test_05_a_click_anywhere_runs_the_command_and_nothing_stays() {
      var c = shown(root.mic(true))
      var before = Quickshell.execLog.length
      var h = micOf(c)
      wait(300)
      mouseClick(h, h.width - 4, h.height - 4)
      compare(Quickshell.execLog.length, before + 1)
      verify(String(Quickshell.execLog[before]).indexOf("lhub,--tab,slusalice") >= 0, String(Quickshell.execLog[before]))
      verify(!c.s.isNote)
      compare(c.s.notes.history.length, 0)
      drop(c)
    }

    function test_06_quick_presses_change_the_same_card_to_the_last_state() {
      var c = shown(root.mic(true))
      c.s.notes.receive(root.mic(false))
      c.s.notes.receive(root.mic(true))
      c.s.notes.receive(root.mic(false))
      compare(c.s.pending.note, undefined, "jedna kartica, bez reda")
      compare(sign(c).text, "\u{F036C}")
      compare(bars(c)[6].height, 34)
      drop(c)
    }

    function test_07_a_replaced_notification_gets_the_whole_time_again() {
      var f = root.mic(true)
      var c = shown(f)
      c.s.since = Date.now() - 7000
      f.summary = "Mikrofon uključen"
      f.hints = root.hintsFor(false)
      tryVerify(function() { return sign(c).text === "\u{F036C}" })
      verify(c.s.hold >= 15000, "8 s od zamjene: " + c.s.hold)
      compare(c.s.shown.jobs[0].notes.length, 1)
      drop(c)
    }

    function test_08_the_battery_and_the_microphone_never_take_each_others_card() {
      var c = shown(root.headset())
      c.s.notes.receive(root.mic(true))
      verify(root.one(c.isl, "headsetCard") !== null, "kartica slušalica ostaje")
      compare(micOf(c), null)
      compare(c.s.shown.jobs[0].notes.length, 1)
      compare(c.s.pending.note.jobs.length, 1)
      c.s.close()
      tryVerify(function() { return c.s.isNote && micOf(c) !== null }, 2000, "mikrofon dolazi na red")
      compare(root.one(c.isl, "headsetCard"), null)
      c.s.notes.receive(root.headset())
      verify(micOf(c) !== null, "i obrnuto")
      compare(c.s.shown.jobs[0].notes.length, 1)
      compare(c.s.pending.note.jobs.length, 1)
      drop(c)
    }

    function test_09_quiet_neither_shows_counts_nor_sums_it_up() {
      var s = root.service()
      s.notes.receive(root.plain({ appName: "Signal", summary: "Marko" }))
      var waiting = root.mic(true)
      s.notes.receive(waiting)
      s.toggleQuiet()
      compare(waiting.expired, 1, "iz reda odmah van")
      var f = root.mic(false)
      s.notes.receive(f)
      compare(f.expired, 1)
      compare(s.notesMissed.length, 0, "mjesec je ne broji")
      s.close()
      s.toggleQuiet()
      wait(100)
      verify(!s.isNote, "nema sažetka ni kartice")
      compare(s.notes.history.filter(function(n) { return n.summary.indexOf("Mikrofon") === 0 }).length, 0)
      s.destroy()
    }
  }
}
