import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.102.0: kartica kojoj je isteklo vrijeme odleti uz sat. Pravi Service, Island, TrailFlight, PillEnd i BarWidget uz sat;
// lažan samo Quickshell (tests/mock_qs). Trajanja su skraćena.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var fakeBar: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  readonly property string avatarFile: Qt.resolvedUrl("karlo-avatar.png").toString().replace("file://", "")
  readonly property string pr: "https://github.com/karlocicko/horvind-admin/pull/"

  // As on the bar: the clock's slot and the island's right after it.
  Component {
    id: barRow
    Item {
      property alias slot: mine
      width: 1920; height: 26
      Item { x: 800; width: 120; height: 26; property string widgetKey: "clock"; property string moduleName: "omarchy.clock"; property Item activeItem: Item { property bool opened: false } }
      Item { id: mine; x: 920; width: 40; height: 26; property string widgetKey: "otok"; property string moduleName: "damir.otok" }
    }
  }

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shownOf(item, name) { return find(item, name).filter(function(t) { return t.visible }) }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    s.at = "DP-1"
    s.holdMs.pr = 1500
    s.holdMs.linear = 1500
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
    var row = barRow.createObject(root)
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "' + (screen || "DP-1") + '"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    var w = Qt.createQmlObject(src, row.slot, Qt.resolvedUrl("../src/BarWidget.qml"))
    w.findClock()
    return w
  }
  function karlo(kind, n) {
    return { key: "karlo:" + kind + ":" + root.pr + n, app: "news", kind: kind, url: root.pr + n, title: "Karlo: " + kind + " #" + n, text: "Naslov PR-a " + n, critical: false, number: n, repo: "horvind-admin",
      adds: 6, dels: 1, files: 2, author: "karlocicko", avatar: root.avatarFile, made: Date.now() - 60000, since: 0 }
  }
  function row(kind, n) {
    var own = kind === "mainok"
    return { id: (own ? "damir/otok" : "karlocicko/horvind-admin") + "#" + n, kind: kind, number: n, repo: own ? "otok" : "horvind-admin", url: (own ? "https://github.com/damir/otok/pull/" : root.pr) + n, title: "t" + n, text: "Naslov " + n,
      adds: 6, dels: 1, files: 2, author: own ? "" : "karlocicko", avatar: own ? "" : root.avatarFile, made: Date.now() - 600000, at: Date.now() - 600000 }
  }
  // The news of a card: the event comes and news.py tells the trail that it is in it.
  function news(s, jobs, older) {
    s.takeNews({ events: jobs.map(function(j) { return { k: "pr", job: j } }), trail: jobs.filter(function(j) { return j.kind !== "prfail" })
      .map(function(j) { return Object.assign(root.row(j.kind, j.number), { made: j.made }) }).concat(older || []) })
  }

  TestCase {
    name: "Let1102"
    when: windowShown
    property var s: null
    property var b: null
    property var isl: null
    property var extra: []

    function init() { Style.reduceMotion = false; Style.durationScale = 1; Commons.Color.background = "#08090A"; Quickshell.execLog = [] }
    function start(noIsland) {
      s = root.service()
      b = root.bar(s)
      isl = noIsland ? null : root.island(s)
      tryVerify(function() { return b.withClock }, 2000, "pilula uz sat")
    }
    function cleanup() {
      Style.durationScale = 1
      Style.reduceMotion = false
      if (isl) isl.destroy()
      extra.concat([b]).forEach(function(w) { if (w) w.parent.parent.destroy() })
      if (s) s.destroy()
      s = b = isl = null; extra = []
      wait(10)
    }
    function tail(w) { return root.find(w || b, "trailPic")[0].parent.parent }
    function count(w) { return root.find(w || b, "trailCount")[0].text }
    function pic(w) { return root.find(w || b, "trailPic")[0] }
    function cardUp(jobs, older) {
      root.news(s, jobs || [root.karlo("karlomerged", 1)], older)
      tryVerify(function() { return !!s.shown }, 2000)
    }
    function flies() { tryVerify(function() { return !!s.flight }, 5000, "let") }

    function test_expiry_flies_and_the_number_comes_at_the_end() {
      start()
      cardUp(null, [root.row("mainok", 9)])
      tryVerify(function() { return count() === "1" }, 1000, "stari broj dok je kartica gore")
      var oldTone = String(root.find(b, "trailBadge")[0].color)
      var landed = s.landed, from = 0
      flies(); from = Date.now()
      compare(s.trailRows.length, 2, "trag je točan odmah")
      compare(count(), "1", "uz sat stoji stari broj")
      compare(String(root.find(b, "trailBadge")[0].color), oldTone, "i stara boja")
      tryVerify(function() { return root.shownOf(isl, "flightBall").length === 1 }, 500, "kuglica")
      verify(!s.shown)
      tryVerify(function() { return !s.flight }, 2000)
      var took = Date.now() - from
      verify(took > 560 && took < 900, "640 ms: " + took)
      compare(s.landed, landed + 1)
      compare(count(), "2")
      var badge = root.find(b, "trailBadge")[0]
      tryVerify(function() { return badge.scale > 1.3 }, 400, "broj poskoči")
      tryVerify(function() { return badge.scale === 1 }, 600)
      compare(root.shownOf(isl, "flightBall").length, 0)
      verify(!isl.up, "otok je spreman krenuti ispod sata")
    }
    function test_the_ball_is_28_at_62_and_ends_on_the_picture() {
      Style.durationScale = 6
      start()
      cardUp(null, [root.row("mainok", 9)])
      flies()
      var ball = root.find(isl, "flightBall")[0]
      verify(!!ball)
      verify(ball.width > 300, "počinje kao kartica: " + ball.width)
      tryVerify(function() { return Math.abs(ball.width - 28) < 0.4 && Math.abs(ball.y + ball.height / 2 - 62) < 1.5 }, 4000, "kuglica 28 na 62")
      var spot = b.trailSpot()
      tryVerify(function() { return Math.abs(ball.width - 16) < 0.2 }, 4000, "na kraju 16, koliko je slika na traci 26")
      spot = b.trailSpot()
      verify(Math.abs(ball.x + ball.width / 2 - spot.x) < 2 && Math.abs(ball.y + ball.height / 2 - spot.y) < 3, "na mjestu slike: " + ball.x + " " + ball.y + " / " + spot)
    }
    function test_first_unseen_opens_an_empty_place() {
      Style.durationScale = 4
      start()
      cardUp()
      flies()
      var t = tail()
      verify(t.trailEmpty)
      compare(pic().opacity, 0, "mjesto je prazno")
      verify(pic().visible && t.implicitWidth > 0, "ali otvoreno")
      tryVerify(function() { return !s.flight }, 5000)
      compare(pic().opacity, 1)
      compare(count(), "1")
    }
    function test_a_click_a_close_and_the_x_do_not_fly() {
      start()
      cardUp()
      s.close()
      wait(300)
      compare(s.flight, null)
      compare(s.landed, 0)
      cardUp([root.karlo("karlomerged", 2)])
      s.openPr(s.shown.jobs[0])
      wait(300)
      compare(s.flight, null)
      s.takeNews({ events: [{ k: "linear", job: { key: "linear:H-5", app: "news", kind: "linearnew", ident: "H-5", number: 5, title: "Z", url: "https://linear.app/horvind/issue/H-5/z", priority: 2, state: "unstarted", stateName: "Todo",
        team: "H", author: "Ana", initials: "A", avatar: "", text: "", made: Date.now() - 1000, critical: false, since: 0 } }], trail: [{ id: "linear:H-5", kind: "linearnew", ident: "H-5", made: Date.now() - 1000, url: "https://linear.app/horvind/issue/H-5/z", title: "Z" }] })
      tryVerify(function() { return !!s.shown && s.shown.k === "linear" }, 2000)
      s.linearDismiss(s.shown.jobs[0])
      wait(300)
      compare(s.flight, null)
      compare(s.landed, 0)
    }
    function test_a_new_event_cuts_the_flight_short() {
      Style.durationScale = 4
      start()
      cardUp(null, [root.row("mainok", 9)])
      flies()
      var landed = s.landed
      root.news(s, [root.karlo("karloopen", 3)], [root.row("karlomerged", 1), root.row("mainok", 9)])
      compare(s.flight, null, "odmah")
      compare(s.landed, landed, "bez poskoka")
      compare(count(), "2", "broj je odmah točan")
      verify(!isl.up)
      tryVerify(function() { return !!s.shown && isl.up }, 2000, "nova kartica")
      verify(isl.flow < 800, "kreće ispod sata: " + isl.flow)
    }
    function test_lock_calendar_recording_and_opening_something_cut_it() {
      Style.durationScale = 6
      var cuts = [function() { s.shell = { sessionLocked: true } }, function() { b.clockSlot.activeItem.opened = true }, function() { s.toggleAll("DP-1", false) }]
      for (var i = 0; i < cuts.length; i++) {
        start()
        cardUp()
        flies()
        cuts[i]()
        tryVerify(function() { return !s.flight }, 100, "rez " + i)
        compare(s.trailRows.length, 1)
        compare(s.landed, 0)
        cleanup()
        Style.durationScale = 6
      }
    }
    function test_the_other_screen_has_the_number_at_once() {
      Style.durationScale = 4
      start()
      var other = root.bar(s, "HDMI-A-1")
      extra = [other]
      tryVerify(function() { return other.withClock }, 2000)
      cardUp(null, [root.row("mainok", 9)])
      flies()
      compare(count(), "1")
      compare(count(other), "2")
      tryVerify(function() { return !s.flight }, 5000)
      compare(count(), "2")
    }
    function noFlight(why, jobs, before) {
      start()
      cardUp(jobs)
      if (before) before()
      tryVerify(function() { return !s.shown }, 5000)
      compare(s.flight, null, why)
      cleanup()
    }
    function test_no_flight_without_motion_clock_or_an_event_of_the_trail() {
      Style.reduceMotion = true
      noFlight("bez kretanja")
      Style.reduceMotion = false
      noFlight("pilula bez sata", null, function() { s.removeMini(b) })
      noFlight("pao PR", [{ key: "prfail:x", app: "news", kind: "prfail", url: "https://github.com/damir/otok/pull/9", title: "PR #9", text: "x", critical: false, since: 0 }])
      noFlight("Damirov novi PR", [{ key: "prnew:x", app: "news", kind: "prnew", url: "https://github.com/damir/otok/pull/10", title: "PR #10", text: "x", critical: false, since: 0, made: Date.now() }])
      noFlight("više nije u tragu", null, function() { s.trail = [] })
    }
    function test_without_an_island_the_service_still_lands_it() {
      start(true)
      cardUp()
      flies()
      tryVerify(function() { return !s.flight }, 2000)
      compare(count(), "1")
    }

    // A new event in the last 0.4 s: it is still gathered when the time is up, so the card melts into the next as before.
    function test_no_flight_while_a_new_event_is_gathered() {
      start()
      cardUp(null, [root.row("mainok", 9)])
      var flights = 0
      s.onFlightChanged.connect(function() { if (s.flight) flights++ })
      wait(s.since + s.hold - 150 - Date.now())
      root.news(s, [root.karlo("karloopen", 3)], [root.row("karlomerged", 1), root.row("mainok", 9)])
      tryVerify(function() { return !!s.shown && s.shown.jobs[0].number === 3 }, 3000)
      compare(flights, 0)
      compare(count(), "2")
    }
    function test_no_flight_when_another_card_waits_at_expiry() {
      start()
      cardUp()
      var flights = 0
      s.onFlightChanged.connect(function() { if (s.flight) flights++ })
      s.takeNews({ events: [{ k: "limit", job: { key: "limit:a", app: "news", kind: "limit", title: "Limit", text: "x", critical: false, since: 0 } }], trail: [root.row("karlomerged", 1)] })
      tryVerify(function() { return !!s.shown && s.shown.k === "limit" }, 5000)
      compare(flights, 0)
      compare(count(), "1")
    }
    function linear(n) {
      return { key: "linear:H-" + n, app: "news", kind: "linearnew", ident: "H-" + n, number: n, title: "Zadatak " + n, url: "https://linear.app/horvind/issue/H-" + n + "/z", priority: 2, state: "unstarted", stateName: "Todo",
        team: "H", author: "Ana Babić", initials: "AB", avatar: "", text: "", made: Date.now() - 1000, critical: false, since: 0 }
    }
    function linearUp() {
      var j = linear(5)
      s.takeNews({ events: [{ k: "linear", job: j }], trail: [{ id: "linear:H-5", kind: "linearnew", ident: "H-5", made: j.made, url: j.url, title: j.title }] })
      tryVerify(function() { return !!s.shown && s.shown.k === "linear" }, 2000)
    }
    function test_a_linear_card_flies_with_the_logo() {
      Style.durationScale = 4
      start()
      linearUp()
      flies()
      verify(root.find(isl, "flightLinear")[0].visible)
      tryVerify(function() { return !s.flight }, 5000)
      compare(count(), "1")
      verify(root.find(b, "trailLinearLogo")[0].visible)
    }
    function test_the_number_that_jumps_is_not_cut_off() {
      start()
      cardUp()
      flies()
      var badge = root.find(b, "trailBadge")[0], t = tail()
      tryVerify(function() { return badge.scale > 1.3 }, 2000)
      verify(badge.mapToItem(t, 0, 0).y >= 0, "vrh: " + badge.mapToItem(t, 0, 0).y)
    }
    function flightFace() { return root.find(isl, "flightFace")[0] }
    function main(n) {
      return { key: "mainok:damir/otok", app: "news", kind: "mainok", url: "https://github.com/damir/otok/pull/" + n, title: "Main", text: "prolazi", critical: false, number: n, repo: "otok", made: Date.now() - 1000, since: 0 }
    }
    // Read in the first moment of the flight, while it is still the card.
    function atStart(up) {
      Style.durationScale = 30
      start()
      up()
      flies()
      var f = flightFace()
      verify(!!f)
      var from = f.parent.from
      return { size: f.size, x: f.x - from.x, y: f.y - from.y, opacity: f.opacity, high: from.height }
    }
    function test_the_picture_of_main_starts_as_the_sign_on_its_card() {
      var f = atStart(function() { cardUp([main(9)]) })
      verify(Math.abs(f.size - 30) < 0.5, "30: " + f.size)
      verify(Math.abs(f.x - 16) < 1, "x: " + f.x)
      verify(Math.abs(f.y - (f.high - 30) / 2) < 1, "y: " + f.y + " od " + f.high)
      verify(f.opacity < 0.5, "druga slika se pojavi: " + f.opacity)
    }
    function test_karlo_starts_at_48_and_full() {
      var f = atStart(function() { cardUp() })
      verify(Math.abs(f.size - 48) < 0.5 && Math.abs(f.x - 16) < 1 && Math.abs(f.y - 14) < 1, f.size + " " + f.x + " " + f.y)
      compare(f.opacity, 1)
    }
    function test_linear_initials_give_way_to_the_logo() {
      var f = atStart(function() { linearUp() })
      verify(Math.abs(f.size - 48) < 0.5 && Math.abs(f.y - 14) < 1)
      verify(f.opacity < 0.5, String(f.opacity))
    }
    function test_karlo_over_a_mixed_trail_comes_in() {
      var f = atStart(function() { cardUp(null, [root.row("mainok", 9)]) })
      verify(f.opacity < 0.5, String(f.opacity))
      tryVerify(function() { return flightFace().opacity === 1 }, 6000)
      verify(!!s.flight, "puna prije kraja leta")
    }

    // A picture that stands in the middle of its card (main's sign, the list of Linear's) stays in the middle of the shape all the way.
    function inTheMiddle(up, start) {
      Style.durationScale = 6
      this.start()
      up()
      flies()
      var f = flightFace(), flight = f.parent
      var off = function() { return f.y - (flight.box.y + (flight.tall - f.size) / 2) }
      verify(Math.abs(f.size - start) < 0.5, "veličina " + f.size)
      verify(Math.abs(off()) < 0.5, "na početku " + off())
      tryVerify(function() { return flight.one > 0.4 }, 4000)
      verify(flight.one < 0.9 && Math.abs(off()) < 0.01, "u skupljanju " + off() + " pri " + flight.one)
    }
    function linearList(n) {
      var jobs = []
      for (var i = 1; i <= n; i++) jobs.push(linear(i))
      s.takeNews({ events: jobs.map(function(j) { return { k: "linear", job: j } }),
        trail: jobs.map(function(j) { return { id: "linear:" + j.ident, kind: "linearnew", ident: j.ident, made: j.made, url: j.url, title: j.title } }) })
      tryVerify(function() { return !!s.shown && s.shown.k === "linear" && s.shown.jobs.length === n }, 2000)
    }
    function test_the_list_of_two_tasks_stays_in_the_middle() { inTheMiddle(function() { linearList(2) }, 48) }
    function test_the_list_of_three_tasks_stays_in_the_middle() { inTheMiddle(function() { linearList(3) }, 48) }
    function test_the_sign_of_main_stays_in_the_middle() { inTheMiddle(function() { cardUp([main(9)]) }, 30) }
  }
}
