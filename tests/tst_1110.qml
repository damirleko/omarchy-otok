import QtQuick
import QtTest
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/theme"
import "izvor.js" as Izvor

// 1.110.0: the red circle on the capsule's corner while the headset's microphone is muted. Real Service, Island, BarWidget
// and MicWatch.qml (the file itself is read on a real Quickshell in test_mic.py).
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var fakeBar: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })

  // As on the bar: the clock's slot and the island's right after it. The clock takes clicks, as Omarchy's does.
  Component {
    id: barRow
    Item {
      property alias slot: mine
      property alias clicks: clock.clicks
      width: 1920; height: 26
      Item {
        x: 800; width: 120; height: 26
        property string widgetKey: "clock"; property string moduleName: "omarchy.clock"
        property Item activeItem: Item { property bool opened: false }
        MouseArea { id: clock; property int clicks: 0; x: -20; width: 160; height: 26; onClicked: clicks++ }
      }
      Item { id: mine; x: 920; width: 40; height: 26; property string widgetKey: "otok"; property string moduleName: "damir.otok" }
    }
  }
  Component {
    id: noteComp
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
      property var hints: ({ "x-lhub-mic": '{"muted":true}', transient: true })
      property bool resident: false
      property real expireTimeout: 0
      signal closed(int reason)
      function dismiss() { closed(1) }
      function expire() { closed(0) }
    }
  }

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name) { if (!item) return null; if (item.objectName === name) return item; var k = item.children || []; for (var i = 0; i < k.length; i++) { var f = find(k[i], name); if (f) return f } return null }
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
  function bar(svc, screen) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var row = barRow.createObject(root, { y: screen === "HDMI-A-1" ? 100 : 0 })
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "' + (screen || "DP-1") + '"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    var w = Qt.createQmlObject(src, row.slot, Qt.resolvedUrl("../src/BarWidget.qml"))
    w.findClock()
    return { row: row, w: w }
  }

  TestCase {
    id: driver
    name: "Mikrofon1110"
    when: windowShown
    property var s: null
    property var b: null
    property var isl: null

    function init() { Style.reduceMotion = false; Style.durationScale = 1; Commons.Color.background = "#08090A"; mouseMove(root, 5, 890) }
    function cleanup() {
      if (s && s.covered) fullscreen(false)
      if (isl) isl.destroy()
      if (b) b.row.destroy()
      if (s) s.destroy()
      isl = b = s = null
    }
    function start(withIsland) {
      s = root.service()
      b = root.bar(s)
      tryVerify(function() { return b.w.withClock }, 2000, "pilula uz sat")
      if (withIsland) { isl = root.island(s); isl.backingWindowVisible = true }
    }
    function badge(w) { return root.find((w || b.w).clockSlot, "micBadge") }
    // What LHub wrote, as the FileView reads it.
    function file(text) {
      var f = findChild(s, "micFile")
      if (text === null) { f.loadFailed(); return }
      f.setText(text)
      f.loaded()
    }
    function note(muted) {
      return noteComp.createObject(root, { summary: muted ? "Mikrofon ugašen" : "Mikrofon uključen", hints: { "x-lhub-mic": JSON.stringify({ muted: muted }), transient: true } })
    }
    function cardOpens() {
      tryVerify(function() { return isl.up === true })
      isl.out = true  // the mock window never says it is on screen
      tryVerify(function() { return isl.micUp })
    }
    // Watches the circle for a while: it must never show.
    function neverFor(ms) {
      var end = Date.now() + ms
      while (Date.now() < end) { verify(!badge().visible, "kružić se vidi prerano"); wait(20) }
    }

    function test_01_only_a_muted_true_shows_it() {
      start(false)
      verify(!badge().visible, "bez datoteke")
      file('{"muted":true}')
      tryVerify(function() { return badge().visible }, 1500)
      file('{"muted":false}')
      verify(!badge().visible, "upaljen: odmah nestaje")
      ;["", "nije json", '{"muted":tr', "{}", '{"muted":"true"}', '{"muted":1}', "true"].forEach(function(v) {
        file('{"muted":true}')
        tryVerify(function() { return badge().visible }, 1500)
        file(v)
        verify(!badge().visible, "oštećeno: " + v)
      })
      file('{"muted":true}')
      tryVerify(function() { return badge().visible }, 1500)
      file(null)
      verify(!badge().visible, "datoteka obrisana")
      file('{"muted":true}')
      tryVerify(function() { return badge().visible }, 1500)
    }

    function test_02_it_waits_until_the_card_went_back_into_the_capsule() {
      start(true)
      file('{"muted":true}')  // LHub writes, and only then sends the notification
      wait(100)
      verify(!badge().visible)
      s.notes.receive(note(true))
      cardOpens()
      neverFor(900)
      verify(s.micBadge === false)
      s.close()
      verify(isl.up, "kartica se još vraća u pilulu")
      verify(!badge().visible, "dok se vraća")
      tryVerify(function() { return !isl.up }, 3000)
      tryVerify(function() { return badge().visible }, 500)
      // Switched on again while the green card is up: it is gone at once, and stays gone.
      file('{"muted":false}')
      s.notes.receive(note(false))
      verify(!badge().visible)
      neverFor(600)
    }

    function test_03_unmuted_while_the_red_card_is_up() {
      start(true)
      file('{"muted":true}')
      s.notes.receive(note(true))
      cardOpens()
      file('{"muted":false}')  // the headset was switched off: no notification
      s.close()
      tryVerify(function() { return !isl.up }, 3000)
      neverFor(600)
    }

    function test_04_the_card_queued_behind_another_one_does_not_hide_it() {
      start(true)
      s.notes.receive(noteComp.createObject(root, { appName: "Signal", summary: "Marko", hints: {} }))
      tryVerify(function() { return isl.up })
      file('{"muted":true}')
      s.notes.receive(note(true))
      tryVerify(function() { return badge().visible }, 1500)
    }

    function test_05_without_a_card_it_is_there_right_away() {
      start(true)
      s.toggleQuiet()
      file('{"muted":true}')
      s.notes.receive(note(true))
      tryVerify(function() { return badge().visible }, 1000)
      verify(!isl.micUp)
    }

    // The focused monitor shows a video over the whole screen, or does no longer.
    function fullscreen(on) {
      Hyprland.toplevels = { values: on ? [{ workspace: { id: 7 }, lastIpcObject: { fullscreen: 2 } }] : [] }
      Hyprland.focusedMonitor = { name: "DP-1", activeWorkspace: on ? { id: 7, hasFullscreen: true } : null }
      compare(s.covered, on)
    }

    // The bar of another screen is still in view, and no card can open: the circle is there.
    function test_08_a_card_that_waits_for_the_end_of_fullscreen_does_not_hide_it() {
      start(true)
      fullscreen(true)
      file('{"muted":true}')
      s.notes.receive(note(true))
      verify(!!s.pending.note && !s.shown, "kartica čeka")
      tryVerify(function() { return badge().visible }, 1500)
      // Out of fullscreen the card comes: the circle makes way, and comes back after it.
      fullscreen(false)
      verify(s.isNote)
      verify(!badge().visible, "dok je kartica vani")
      cardOpens()
      neverFor(300)
      s.close()
      tryVerify(function() { return !isl.up }, 3000)
      tryVerify(function() { return badge().visible }, 500)
    }

    function test_09_fullscreen_over_an_open_card_gives_it_back() {
      start(true)
      file('{"muted":true}')
      s.notes.receive(note(true))
      cardOpens()
      fullscreen(true)
      tryVerify(function() { return badge().visible }, 3000)
      fullscreen(false)
    }

    function test_06_where_it_sits_and_what_it_leaves_alone() {
      start(false)
      var pill = root.find(b.w.clockSlot, "barPill"), width = pill.width
      file('{"muted":true}')
      tryVerify(function() { return badge().visible }, 1500)
      var c = badge(), p = pill.mapToItem(b.row, 0, 0), q = c.mapToItem(b.row, 0, 0)
      compare(pill.width, width, "pilula nije šira")
      compare(c.width, 21)
      compare(c.height, 21)
      fuzzyCompare(q.x, p.x - 13, 0.01)  // whole pixels, so that the sign is sharp
      fuzzyCompare(q.y, p.y - 2, 0.01)  // the pill of 1.114.0 starts 2 px down: the circle stops at the top of the screen
      verify(Qt.colorEqual(c.color, "#000000"))
      var red = c.children[0]
      compare(red.width, 18)
      verify(Qt.colorEqual(red.color, Theme.headsetLow))
      var sign = root.find(c, "micBadgeSign")
      compare(sign.text, "\u{F036D}")
      verify(Qt.colorEqual(sign.color, s.filledInk))
      // A click on it is a click on the clock under it: the circle has no mouse of its own.
      mouseClick(c, c.width / 2, c.height / 2)
      compare(b.row.clicks, 1)
    }

    function test_07_the_same_on_every_screen() {
      start(false)
      var other = root.bar(s, "HDMI-A-1")
      tryVerify(function() { return other.w.withClock }, 2000)
      file('{"muted":true}')
      tryVerify(function() { return badge().visible && badge(other.w).visible }, 1500)
      file('{"muted":false}')
      verify(!badge().visible && !badge(other.w).visible)
      other.row.destroy()
    }
  }
}
