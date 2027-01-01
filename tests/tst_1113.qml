import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.113.0: a click beside the island closes what Damir opened himself, on every screen. Real Service and Island, real clicks.
Item {
  id: root
  width: 4000
  height: 900

  property var testOtok: null

  // What lies under the island: a window or the bar. A click the island uses up never gets here.
  MouseArea { id: under; anchors.fill: parent; acceptedButtons: Qt.AllButtons; property int clicks: 0; onClicked: clicks++ }

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name) { if (!item) return null; if (item.objectName === name) return item; var k = item.children || []; for (var i = 0; i < k.length; i++) { var f = find(k[i], name); if (f) return f } return null }
  function mini() {
    return { withClock: true, screenName: "DP-1", calendarOpen: false, clock: null,
      spout: function() { return Qt.point(960, 26) }, box: function() { return Qt.rect(900, 0, 120, 26) } }
  }
  function service() {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}")
      .replace("function openJob(job) {", "property int jobsOpened: 0\n  function openJob(job) { jobsOpened++").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.at = "DP-1"
    return s
  }
  function island(svc, screen) {
    testOtok = svc
    var i = Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: ({ name: '" + screen + "', width: 1920, height: 900 })").text, root, Qt.resolvedUrl("../src/Island.qml"))
    i.backingWindowVisible = true
    return i
  }
  // Whether the window takes the pointer there, as Quickshell's Region says.
  function takes(region, x, y) {
    var i = region.item
    if (i) { var p = i.mapToItem(null, 0, 0), o = region.win.mapToItem(null, 0, 0); if (x >= p.x - o.x && x < p.x - o.x + i.width && y >= p.y - o.y && y < p.y - o.y + i.height) return true }
    var k = region.regions || []
    for (var n = 0; n < k.length; n++) if (takes({ item: k[n].item, regions: k[n].regions, win: region.win }, x, y)) return true
    return false
  }
  function masked(isl, x, y) { return takes({ item: isl.mask.item, regions: isl.mask.regions, win: isl }, x, y) }

  Component {
    id: fakeComp
    QtObject {
      property bool tracked: false
      property string appName: "Signal"
      property string appIcon: ""
      property string desktopEntry: "signal"
      property string image: ""
      property string summary: "Marko"
      property string body: "Bok"
      property int urgency: 1
      property var actions: []
      property var hints: ({})
      property bool resident: false
      property real expireTimeout: 0
      signal closed(int reason)
      function dismiss() { closed(1) }
      function expire() { closed(0) }
    }
  }
  function job(key, kind) {
    return { app: "claude", kind: kind || "", avatar: "", bot: "", selector: "", chat: "", text: "posao", said: "", to: "", options: [], about: "", key: key, name: "Claude", since: 0, url: "https://example.test/1", made: 0 }
  }

  TestCase {
    name: "KlikIzvan1113"
    when: windowShown

    property var s: null
    property var a: null  // the island of the screen with the card
    property var b: null  // the island of the other screen

    function init() {
      Style.reduceMotion = true
      s = root.service()
      a = root.island(s, "DP-1")
      b = root.island(s, "HDMI-A-1")
      b.x = 2000
      under.clicks = 0
      mouseMove(root, 1960, 890)
    }
    function cleanup() { a.destroy(); b.destroy(); s.destroy(); wait(1) }

    function pill() { return root.find(a, "islandPill") }
    function up() {
      tryVerify(function() { return a.out && pill().width > 100 })
      wait(30)
    }
    function hand(k) { s.openFor(k, "DP-1"); up() }
    // Beside the card: to its left, under the bar.
    function beside(isl, button) { mouseClick(isl || a, 40, 600, button || Qt.LeftButton) }

    function test_01_what_he_opened_closes_on_every_screen_data() {
      var rows = []
      ;["list", "all", "live", "trail"].forEach(function(k) {
        ;[["left", Qt.LeftButton], ["right", Qt.RightButton], ["middle", Qt.MiddleButton]].forEach(function(m) {
          rows.push({ tag: k + " " + m[0], k: k, button: m[1], other: false })
          rows.push({ tag: k + " " + m[0] + ", other screen", k: k, button: m[1], other: true })
        })
      })
      return rows
    }
    function test_01_what_he_opened_closes_on_every_screen(d) {
      hand(d.k)
      var isl = d.other ? b : a
      verify(root.masked(isl, 40, 600), "the window takes the click")
      verify(root.masked(isl, 1900, 890))
      beside(isl, d.button)
      compare(s.shown, null)
      compare(under.clicks, 0, "used up")
      verify(!root.masked(a, 40, 600), "gone as soon as it closes")
      verify(!root.masked(b, 40, 600))
    }
    // The card of the other screen is not drawn (opacity 0), but it lies where one would be, with the rows it had last.
    function middleOfHidden() {
      var p = root.find(b, "islandPill")
      compare(p.opacity, 0)
      mouseClick(p, p.width / 2, p.height / 2)
    }
    function test_09_the_hidden_card_of_another_screen_data() {
      return [{ tag: "had a question", asked: true }, { tag: "never opened", asked: false }]
    }
    function test_09_the_hidden_card_of_another_screen(d) {
      if (d.asked) {
        var q = Object.assign(root.job("q", "need"), { to: "chat", options: ["Da", "Ne"], said: "Da spojim?" })
        s.rawWait = [q]
        s.applyWait()
        s.open("alert", [q], "HDMI-A-1")
        tryVerify(function() { return b.out && root.find(b, "islandPill").width > 100 })
        wait(30)
        s.close()
        tryVerify(function() { return !b.up }, 3000)
      }
      hand("all")
      middleOfHidden()
      compare(s.jobsOpened, 0, "nothing of the old card was pressed")
      compare(Object.keys(s.replies).length, 0)
      compare(s.shown, null)
      compare(under.clicks, 0)
    }
    // The same place on the screen where the card is does press its row.
    function test_10_the_card_in_view_keeps_its_clicks() {
      var q = Object.assign(root.job("q", "need"), { to: "chat", options: ["Da", "Ne"], said: "Da spojim?" })
      s.rawWait = [q]
      s.applyWait()
      hand("all")
      var p = pill()
      var rows = []
      var walk = function(i) { if (!i) return; if (i.objectName === "ownWords") rows.push(i); var k = i.children || []; for (var n = 0; n < k.length; n++) walk(k[n]) }
      s.startReply(q)
      tryVerify(function() { rows = []; walk(p); return rows.length > 0 && rows[0].visible && rows[0].width > 0 })
      wait(400)
      mouseClick(rows[0])
      compare(s.typingKey, "q")
      verify(!!s.shown)
    }
    function test_02_by_keyboard() {
      s.toggleKeys()
      verify(s.keys)
      up()
      beside(b)
      compare(s.shown, null)
      verify(!s.keys)
    }
    function test_03_the_bar_is_left_alone() {
      hand("all")
      var h = Style.bar.sizeHorizontal
      ;[a, b].forEach(function(isl) {
        verify(!root.masked(isl, 40, 0))
        verify(!root.masked(isl, 40, h - 1))
        verify(root.masked(isl, 40, h))
        mouseClick(isl, 40, h - 1)
      })
      compare(under.clicks, 2)
      verify(!!s.shown)
    }
    function test_04_what_comes_by_itself_takes_nothing_beside_it_data() {
      return ["note", "urgent", "pr", "limit", "linear", "alert", "look", "noteKeys"].map(function(k) { return { tag: k, k: k } })
    }
    function test_04_what_comes_by_itself_takes_nothing_beside_it(d) {
      s.addMini(root.mini())
      if (d.k === "note" || d.k === "noteKeys") {
        s.notes.receive(fakeComp.createObject(root, {}))
        if (d.k === "noteKeys") s.keys = true
      } else if (d.k === "urgent") s.notes.receive(fakeComp.createObject(root, { urgency: 2 }))
      else if (d.k === "look") {
        s.active = [root.job("w")]
        s.look({ job: s.active[0] }, "DP-1")
        verify(s.looking)
      } else s.open(d.k, [root.job("k", d.k === "pr" ? "prnew" : d.k === "linear" ? "linear" : "")])
      verify(!!s.shown, "a card")
      tryVerify(function() { return a.out })
      wait(30)
      var p = pill()
      ;[a, b].forEach(function(isl) {
        verify(!root.masked(isl, 40, 600))
        verify(!root.masked(isl, 1900, 890))
      })
      verify(!root.masked(a, p.x - 2, p.y + 5), "only the card")
      verify(!root.masked(a, p.x + 5, p.y + p.height + 2))
      var was = s.shown
      beside(a); beside(b)
      compare(s.shown, was)
    }
    function test_05_written_words_stay() {
      hand("all")
      s.startJot()
      s.typed = "kupi mlijeko"
      beside(a)
      beside(b, Qt.RightButton)
      verify(!!s.shown)
      compare(s.typed, "kupi mlijeko")
      compare(s.typingKey, "jot")
      compare(under.clicks, 0, "used up all the same")
      s.typed = "  "
      beside(a)
      compare(s.shown, null)
    }
    function test_06_inside_the_card_nothing_closes() {
      hand("all")
      var p = pill()
      ;[Qt.LeftButton, Qt.RightButton, Qt.MiddleButton].forEach(function(button) {
        mouseClick(p, 4, 4, button)
        mouseClick(p, p.width - 4, p.height - 4, button)
      })
      verify(!!s.shown)
      compare(under.clicks, 0)
    }
    function test_07_a_task_let_go_beside_the_board_keeps_it() {
      hand("all")
      var p = pill()
      mousePress(p, 4, 4)
      s.linearDragging = true
      mouseMove(a, 40, 600)
      mouseRelease(a, 40, 600)
      verify(!!s.shown)
    }
    function test_08_leaving_without_a_click_is_as_before() {
      hand("all")
      var p = pill()
      mouseMove(p, p.width / 2, p.height / 2)
      tryVerify(function() { return s.hovered })
      mouseMove(a, 40, 600)
      tryVerify(function() { return !s.hovered })
      mouseMove(a, 60, 620)
      verify(!s.hovered, "only the card holds it")
      var age = Date.now() - s.since
      verify(Math.abs(s.hold - age - 3000) < 200, "3 s: " + (s.hold - age))
      verify(!!s.shown)
    }
  }
}
