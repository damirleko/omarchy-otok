import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/theme"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.108.0: kartica slušalica (HeadsetCard.qml) kad obična obavijest nosi hint x-lhub-headset. Pravi Service, Island i Notes.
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
      property string summary: "G733: 64 %"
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
  function headset(percent, charging, props) {
    var hints = { "x-lhub-headset": JSON.stringify({ percent: percent, charging: charging }), transient: true,
      "omarchy-exec-argv": JSON.stringify(["lhub", "--tab", "slusalice"]) }
    return fakeComp.createObject(root, Object.assign({ summary: percent === null ? "G733: puni se" : "G733: " + percent + " %", hints: hints }, props || {}))
  }
  function plain(props) { return fakeComp.createObject(root, props || {}) }

  TestCase {
    id: driver
    name: "Slusalice1108"
    when: windowShown
    function init() { Style.reduceMotion = true; Commons.Color.background = "#08090A"; mouseMove(root, 5, 890) }

    function shown(f) {
      var s = root.service(), isl = root.island(s)
      s.notes.receive(f)
      tryVerify(function() { return isl.up === true })
      isl.out = true  // the mock window never says it is on screen
      tryVerify(function() { return root.one(isl, "headsetCard") !== null || root.one(isl, "noteTitle") !== null })
      return { s: s, isl: isl, pill: root.one(isl, "islandPill") }
    }
    function drop(c) { c.isl.destroy(); c.s.destroy() }
    function headsetOf(c) { return root.one(c.isl, "headsetCard") }
    function colors(c) { var h = headsetOf(c); return { fill: root.one(h, "headsetFill"), number: root.one(h, "headsetNumber"), bolt: root.one(h, "headsetBolt"), bar: root.one(h, "headsetBar") } }
    function same(a, b) { return Qt.colorEqual(a, b) }

    function test_01_the_hint_is_read_strictly() {
      function of(value) { return N.snapshot({ hints: { "x-lhub-headset": value } }).headset }
      compare(of('{"percent":64,"charging":false}'), { percent: 64, charging: false })
      compare(of('{"percent":null,"charging":true}'), { percent: null, charging: true })
      compare(of('{"percent":0,"charging":false}'), { percent: 0, charging: false })
      compare(of('{"percent":100,"charging":false}'), { percent: 100, charging: false })
      ;[undefined, "", "nije json", "null", "64", "[]", '{"charging":false}', '{"percent":64}', '{"percent":101,"charging":false}',
        '{"percent":-1,"charging":false}', '{"percent":"64","charging":false}', '{"percent":6.5,"charging":false}',
        '{"percent":64,"charging":"no"}', '{"percent":64,"charging":false,"pad":"' + "x".repeat(2000) + '"}'].forEach(function(v) {
        compare(of(v), null, String(v).slice(0, 60))
      })
      compare(N.snapshot({ hints: {} }).headset, null)
    }

    function test_02_a_small_card_with_only_the_picture_the_bar_and_the_number() {
      var c = shown(root.headset(64, false))
      var h = headsetOf(c)
      verify(h !== null)
      compare(root.find(c.isl, "noteTitle").length, 0, "bez naslova")
      compare(root.find(c.isl, "noteFrom").length, 0, "bez naziva")
      compare(root.find(c.isl, "noteButtons").length, 0, "bez gumba")
      compare(root.find(c.isl, "noteClose").length, 0, "bez ×")
      tryCompare(c.pill, "width", 250)
      tryVerify(function() { return Math.abs(c.pill.height - 82) <= 2 }, 1000, "visina kao na skici: " + c.pill.height)
      var k = colors(c)
      compare(k.number.text, "64")
      verify(!k.bolt.visible)
      verify(same(k.number.color, Theme.adds))
      verify(same(k.fill.color, Theme.adds))
      verify(same(Theme.adds, "#86D993"))
      fuzzyCompare(k.fill.width, k.bar.width * 0.64, 1)
      var img = root.one(h, "headsetImage")
      tryCompare(img, "status", Image.Ready)
      verify(img.x + img.width < k.bar.x && k.bar.x + k.bar.width < k.number.mapToItem(h, 0, 0).x, "slika lijevo, traka u sredini, broj desno")
      drop(c)
    }

    function test_03_red_at_15_and_under_unless_charging() {
      var c = shown(root.headset(15, false))
      verify(same(Theme.headsetLow, "#FF8A80"))
      verify(same(colors(c).fill.color, Theme.headsetLow))
      verify(same(colors(c).number.color, Theme.headsetLow))
      drop(c)
      c = shown(root.headset(16, false))
      verify(same(colors(c).fill.color, Theme.adds))
      drop(c)
      c = shown(root.headset(12, true))
      verify(same(colors(c).fill.color, Theme.adds), "na punjaču nije crveno")
      verify(colors(c).bolt.visible, "munja uz broj")
      compare(colors(c).number.text, "12")
      drop(c)
    }

    function test_04_no_percent_is_a_bolt_and_an_empty_bar() {
      var c = shown(root.headset(null, true))
      var k = colors(c)
      verify(k.bolt.visible)
      verify(!k.number.visible)
      compare(k.fill.width, 0)
      drop(c)
      c = shown(root.headset(null, false))
      verify(colors(c).bolt.visible)
      verify(!same(colors(c).bolt.color, Theme.headsetLow))
      drop(c)
    }

    function test_05_a_wrong_hint_or_an_urgent_one_is_the_old_card() {
      var c = shown(root.plain({ hints: { "x-lhub-headset": '{"percent":300,"charging":false}' } }))
      compare(headsetOf(c), null)
      compare(root.one(c.isl, "noteTitle").text, "G733: 64 %")
      tryCompare(c.pill, "width", 400)
      drop(c)
      c = shown(root.headset(5, false, { urgency: 2 }))
      compare(headsetOf(c), null)
      verify(root.one(c.isl, "noteTitle") !== null)
      drop(c)
    }

    function test_06_a_click_anywhere_runs_the_command_and_nothing_stays() {
      var c = shown(root.headset(64, false))
      var before = Quickshell.execLog.length
      var h = headsetOf(c)
      wait(300)
      mouseClick(h, h.width - 4, h.height - 4)
      compare(Quickshell.execLog.length, before + 1)
      verify(String(Quickshell.execLog[before]).indexOf("lhub,--tab,slusalice") >= 0, String(Quickshell.execLog[before]))
      verify(!c.s.isNote)
      compare(c.s.notes.history.length, 0)
      drop(c)
    }

    function test_07_it_goes_by_itself_and_stays_out_of_the_history() {
      var f = root.headset(64, false)
      var c = shown(f)
      compare(c.s.hold, 8000)
      compare(c.s.notes.history.length, 0)
      c.s.since = Date.now() - 9000
      c.s.pump()
      verify(!c.s.shown)
      compare(f.expired, 1)
      drop(c)
    }

    function test_08_quiet_keeps_it_away() {
      var s = root.service()
      s.toggleQuiet()
      s.notes.receive(root.headset(64, false))
      verify(!s.isNote)
      s.destroy()
    }

    // The end of the quiet: no card, and nothing for a summary to count.
    function silent(s) {
      compare(s.notesMissed.length, 0, "mjesec je ne broji")
      s.toggleQuiet()
      wait(100)
      verify(!s.isNote, "nema sažetka ni kartice")
      s.destroy()
    }

    function test_13_quiet_neither_counts_it_nor_sums_it_up() {
      var s = root.service()
      s.toggleQuiet()
      var f = root.headset(64, false)
      s.notes.receive(f)
      compare(f.expired, 1, "pošiljatelj čuje da je istekla")
      silent(s)
    }

    function test_14_a_counted_one_that_turns_into_the_headset_leaves_the_count() {
      var s = root.service()
      s.toggleQuiet()
      var f = root.plain({ summary: "G733", hints: { transient: true } })
      s.notes.receive(f)
      compare(s.notesMissed.length, 1, "druge prolazne se broje kao dosad")
      f.hints = root.headset(9, false).hints
      f.summary = "G733: 9 %"
      tryCompare(f, "expired", 1)
      silent(s)
    }

    function test_15_one_that_waits_in_the_queue_or_is_open_as_quiet_starts_is_not_summed_up() {
      var s = root.service()
      s.notes.receive(root.plain({ appName: "Signal", summary: "Marko" }))
      var f = root.headset(64, false)
      s.notes.receive(f)
      compare(s.pending.note.jobs.length, 1)
      s.toggleQuiet()
      compare(f.expired, 1, "iz reda odmah van")
      s.close()
      silent(s)
      var open = root.headset(64, false)
      s = root.service()
      s.notes.receive(open)
      verify(s.isNote)
      s.toggleQuiet()
      s.since = Date.now() - 9000
      s.pump()
      compare(open.expired, 1)
      silent(s)
    }

    function test_09_a_new_one_takes_the_place_with_its_own_percent() {
      var c = shown(root.headset(64, false))
      c.s.notes.receive(root.headset(12, false))
      compare(colors(c).number.text, "12")
      compare(c.s.pending.note, undefined, "jedna kartica, bez reda")
      verify(same(colors(c).fill.color, Theme.headsetLow))
      drop(c)
    }

    function test_10_a_text_notification_and_the_card_never_mix() {
      var text = { summary: "G733: 64 %", body: "Baterija je slaba", hints: {} }
      var c = shown(root.headset(64, false))
      c.s.notes.receive(root.plain(text))
      verify(headsetOf(c) !== null, "kartica slušalica ostaje")
      compare(c.s.pending.note.jobs.length, 1, "tekstualna čeka svoj red")
      drop(c)
      c = shown(root.plain(text))
      c.s.notes.receive(root.headset(64, false))
      compare(headsetOf(c), null, "tekstualna ostaje tekstualna")
      compare(c.s.shown.jobs[0].notes.length, 1)
      compare(c.s.pending.note.jobs.length, 1)
      drop(c)
    }

    function test_11_a_replaced_notification_changes_its_kind_with_it() {
      var f = root.headset(64, false)
      var c = shown(f)
      f.summary = "G733: slaba baterija"
      f.hints = { transient: true }
      tryVerify(function() { return c.s.isNote && headsetOf(c) === null && root.one(c.isl, "noteTitle") !== null }, 2000, "postala tekstualna")
      drop(c)
      var g = root.plain({ summary: "G733: slaba baterija" })
      c = shown(g)
      g.hints = root.headset(9, false).hints
      g.summary = "G733: 9 %"
      tryVerify(function() { return c.s.isNote && headsetOf(c) !== null }, 2000, "postala kartica slušalica")
      compare(c.s.shown.jobs[0].notes.length, 1)
      compare(colors(c).number.text, "9")
      drop(c)
    }

    function test_12_the_next_card_is_as_wide_as_before() {
      var c = shown(root.headset(64, false))
      tryCompare(c.pill, "width", 250)
      c.s.notes.receive(root.plain({ appName: "Signal", summary: "Marko", body: "Stižem" }))
      c.s.close()
      tryVerify(function() { return c.s.isNote && headsetOf(c) === null }, 2000)
      tryCompare(c.pill, "width", 400)
      drop(c)
    }
  }
}
