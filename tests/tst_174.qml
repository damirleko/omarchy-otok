import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.74.0: bilješke u velikom pregledu složene kao limiti: velika kartica (najnovija) i male desno. Overview, mock otoka.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  property var fakeBar: null

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  // demo: no processes of its own; without it the service starts the watchers (mocks here) and asks inbox.py.
  function service(demo) {
    // Besides: the runs of inbox.py are kept in `ran`, for a test to end them.
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").replace("property int inboxCalls: 0", "property int inboxCalls: 0; property var ran: []")
      .replace(".concat(args); p.running = true }", ".concat(args); p.running = true; root.ran = root.ran.concat([p]) }").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = demo !== false
    return s
  }
  function island(svc) {
    testOtok = svc
    return Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
  }
  function bar(svc) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "DP-1"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/BarWidget.qml"))
  }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function findByName(item, name) { var r = find(item, name); return r.length ? r[0] : null }
  function findAllByName(item, name) { return find(item, name) }
  function need(key, min, over) { return Object.assign({ key: key, kind: "need", app: "terminal", name: "Claude", avatar: "", text: key, where: key, ask: "Što s " + key + "?", to: "ask:" + key, options: ["A", "B"], notes: ["", ""], best: -1, said: "", since: Date.now() - min * 60000, pids: [] }, over || {}) }
  function setWait(s, l) { s.rawWait = l; s.applyWait() }
  function signal(n) { return { appName: "Signal", summary: "Marko", body: "Bok " + (n || ""), urgency: 1, hints: {}, actions: [], dismiss: function() {} } }

  Component {
    id: mockOtokComp
    QtObject {
      property double now: Date.now()
      property string t3Icon: ""
      property var ampOrbs: []
      property var ampRunner: []
      property int orbsMost: 2
      property var openPrs: []
      property var limits: []
      property var doneToday: []
      property var jots: []
      property var jotLost: []
      function jotDrop() {}
      property string typed: ""
      property bool looking: false
      function jot(t) {}
      function leaveField(t) {}
      property string typingKey: ""
      property int longMs: 30 * 60000
      property var openedJobs: []
      function openJob(j) { openedJobs = openedJobs.concat([j]) }
      property var activeTools: []
      property var wait: []
      property var music: null
      property double musicPausedAt: 0
      property var clock: null
      property int stops: 0
      property var dropped: []
      function setFilm(rec, reminders, time) { film = { some: rec > 0 || reminders.length > 0, rec: rec, recTime: rec > 0 ? time || "05:43" : "", reminders: reminders, part: function(r) { return r.part || 60 }, until: function(r) { return "10 min" } } }
      property var film: ({ some: false, rec: 0, recTime: "", reminders: [], part: function(r) { return 60 }, until: function(r) { return "10 min" } })
      function stopFilm() { stops++ }
      function dropReminder(r) { dropped = dropped.concat([r.timer]) }
      property bool hushed: false
      property color attention: "#FF5A1F"
      property color waitColor: "#FF5A1F"
      property color filledInk: "#0F1215"
      property color capsule: "#000000"
      property color cardGround: "#C70F1215"
      property bool limitsUsed: false
      function startJot() { typingKey = "jot" }
      property var notes: null
      property bool hideEchoes: false
      readonly property bool light: Commons.Color.background.hslLightness > 0.5
      function dim(p) { return Util.alpha(Commons.Color.popups.text, light ? Math.max(0.9, p) : p) }
      function ink(c) { return light ? Qt.darker(c, 1.7) : c }
      function isMainLimit(l) { return l.main === true }
      property double dayStart: 0
      function tick(n) { ticked = ticked.concat([n.id]) }
      function percent(n) { return n + " %" }
      function limitLabel(l) { return l.rowLabel || "" }
      function limitLeft(l) { return Math.max(0, 100 - l.pct) }
      function limitShown(l) { return limitsUsed ? Math.max(0, Math.min(100, l.pct)) : Math.max(0, 100 - l.pct) }
      function brief(j) { return "" }
      function renewsIn(l) { return "3 h 24 min" }
      property var ticked: []
      function runsOut(l) { return !!l && !!l.forecast && String(l.forecast.text || "") !== "" }
      function limitTint(left) { return left <= 5 ? Commons.Color.urgent : left <= 20 ? Commons.Color.warning : Commons.Color.accent }
      function duration(ms) { return Math.max(1, Math.round(ms / 60000)) + " min" }
      function appIcon(j) { return "" }
      function appBadge(j) { return j.app === "t3" ? t3Icon : "" }
      function toggleQuiet() {}
      function settleAll() {}
      // What a question of an agent asks of the service.
      property var picks: ({})
      property var replies: ({})
      property string replyKey: ""
      property double replyAt: 0
      property bool keys: false
      property string talked: ""
      property var permOptions: ["Dozvoli", "Odbij"]
      function talk(j) { return j }
      function view(j) { return null }
      function alertTitle(j) { return j.name }
      function openLabel(j, pr) { return pr ? "Otvori PR" : j.app === "t3" ? "Otvori T3 Code" : j.app === "amp" ? "Otvori nit" : "Otvori Claude" }
      function startTitle(js) { return js[0].name }
      function permShown(k) {}
      function snooze(j) {}
      function settle(j, o) {}
      function click(j, t) {}
    }
  }

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: false } }
  Component { id: playerComp; QtObject { property string trackTitle: "Pjesma"; property string trackArtist: "Izvođač"; property string identity: "Chrome"; property string trackArtUrl: ""; property bool isPlaying: true
    property bool lengthSupported: true; property bool positionSupported: true; property real length: 210; property real position: 80; property bool canGoPrevious: true; property bool canTogglePlaying: true; property bool canGoNext: true } }
  function player(over) { return playerComp.createObject(root, over || {}) }
  function setup(props, rows) {
    var otok = mockOtokComp.createObject(root, props || {})
    var view = overviewComp.createObject(root, { otok: otok, rows: rows || [] })
    return { otok: otok, view: view }
  }
  function gone(s) { s.view.destroy(); s.otok.destroy() }
  property double t0: Date.now() / 1000
  // One limit as news.py gives it; `main` is what the mock reads in isMainLimit.
  function lim(o) {
    return Object.assign({ provider: "claude", accountId: "max", account: "Max", accountFull: "Claude Max", plan: "Max 5x", active: true, paused: false, group: "Claude", short: "5h", rowLabel: "5 h",
      name: "Claude Max 5 sati", pct: 21, stale: false, resetsAt: t0 + 4350, resets: "", fetched: 1, main: true }, o || {})
  }
  function five(id, name, active, o) { return lim(Object.assign({ accountId: id, accountFull: name, active: active }, o || {})) }
  function week(id, name, active, o) { return lim(Object.assign({ accountId: id, accountFull: name, active: active, short: "tj", rowLabel: "Tj.", pct: 60, resetsAt: t0 + 194430 }, o || {})) }
  function fable(id, name, active, pct) { return week(id, name, active, { group: "Claude Fable", rowLabel: "Fable", pct: pct }) }
  function other(group, short, pct, o) { return Object.assign({ provider: group.toLowerCase(), accountId: "", account: "", accountFull: "", plan: "", active: true, paused: false, group: group, short: short, rowLabel: short === "5h" ? "5 h" : "Tj.",
    name: group, pct: pct, stale: false, resetsAt: t0 + (short === "5h" ? 31530 : 164430), resets: "", fetched: 1, main: false }, o || {}) }
  // Damir's day: Claude Max (active), Claude Pro, Gemini, Google.
  function day(over) {
    over = over || {}
    return [five("max", "Claude Max", over.maxActive !== false), week("max", "Claude Max", over.maxActive !== false),
      five("pro", "Claude Pro", over.maxActive === false, { pct: 100 }), week("pro", "Claude Pro", over.maxActive === false, { pct: 30 }),
      other("Gemini", "5h", 20), other("Gemini", "tj", 77), other("Google", "tj", 50)]
  }
  function jots(n) { var out = []; for (var i = 0; i < n; i++) out.push({ id: "n" + i, text: "bilješka " + i, at: "2025-12-13 22:40" }); return out }
  function cardsOf(view) { return findAllByName(view, "limitCard") }
  function bigOf(view) { var b = cardsOf(view).filter(function(c) { return c.big }); return b.length ? b[0] : null }
  function minisOf(view) { return cardsOf(view).filter(function(c) { return !c.big }).sort(function(a, b) { return a.mapToItem(view, 0, 0).y - b.mapToItem(view, 0, 0).y || a.mapToItem(view, 0, 0).x - b.mapToItem(view, 0, 0).x }) }
  function metersOf(card) { return findAllByName(card, "limitMeter").sort(function(a, b) { return a.y - b.y }) }
  function snap(view) {
    var jot = findByName(view, "jotPart"), lim = findByName(view, "limitsPart")
    return { h: view.implicitHeight, jotY: jot.y, limY: lim.y, jotH: jot.implicitHeight, limH: lim.implicitHeight,
      areaJ: findByName(view, "jotArea").height, areaL: findByName(view, "limitsArea").height, w: view.width }
  }

  TestCase {
    name: "Biljeske174"
    when: windowShown
    function near(a, b, eps, what) { verify(Math.abs(a - b) <= (eps || 0.01), (what || "") + ": " + a + " ≠ " + b) }
    function init() { Style.reduceMotion = false }
    function longNote() { return "vrlo dugačka bilješka ".repeat(12) }

    function rows(view) { return findAllByName(view, "jotRow") }
    function bigRow(view) { var b = rows(view).filter(function(r) { return r.big }); return b.length ? b[0] : null }
    function smallRows(view) { return rows(view).filter(function(r) { return !r.big }).sort(function(a, b) { return a.mapToItem(view, 0, 0).y - b.mapToItem(view, 0, 0).y }) }
    function pos(item, view) { return item.mapToItem(view, 0, 0) }
    function park(s) { mouseMove(s.view, s.view.width - 2, s.view.height - 2); wait(250) }
    function hover(item, x, y) { mouseMove(item, x - 3, y); mouseMove(item, x, y); wait(450) }

    // 0 notes: nothing; 1: the big card over the whole width; 2 to 5: the big one and the small ones; never more than 5; area always 126.
    function test_the_big_card_is_the_newest_and_the_rest_are_small() {
      ;[0, 1, 2, 3, 5, 7].forEach(function(n) {
        var s = setup({ limits: day(), jots: jots(n) }, [])
        wait(40)
        var all = rows(s.view), big = bigRow(s.view), small = smallRows(s.view)
        compare(all.length, Math.min(n, 5), n + " bilješki: kartica")
        compare(all.filter(function(r) { return r.big }).length, n > 0 ? 1 : 0, n + " bilješki: jedna velika")
        if (n > 0) compare(big.note.id, "n0", "velika je najnovija")
        compare(small.length, Math.max(0, Math.min(n, 5) - 1))
        compare(findByName(s.view, "jotArea").height, 162, n + " bilješki: područje")
        gone(s)
      })
    }
    function test_the_window_does_not_change_with_the_number_of_notes() {
      var base = null
      ;[0, 1, 2, 3, 5, 7].forEach(function(n) {
        var s = setup({ limits: day(), jots: jots(n) }, [])
        wait(40)
        var sn = snap(s.view)
        if (!base) base = sn
        compare(sn.h, base.h, n + " bilješki: visina prozora")
        compare(sn.jotY, base.jotY)
        compare(sn.jotH, base.jotH)
        gone(s)
      })
    }
    function test_a_single_note_is_a_big_card_over_the_whole_width_and_two_make_it_202() {
      var one = setup({ limits: day(), jots: jots(1) }, [])
      wait(40)
      var area = findByName(one.view, "jotArea"), b = bigRow(one.view)
      compare(b.height, 162)
      compare(b.width, area.width, "jedna bilješka: cijela širina, bez rupe")
      gone(one)
      var two = setup({ limits: day(), jots: jots(2) }, [])
      wait(40)
      compare(bigRow(two.view).width, 202)
      compare(smallRows(two.view)[0].mapToItem(findByName(two.view, "jotArea"), 0, 0).x, 210, "razmak 8")
      gone(two)
    }
    // The big card looks like the big limit card: 202 x 126, radius 16, the tone of the note (yellow) at 0.11 and 0.36; bold words.
    function test_the_big_card_has_the_measures_and_colors_of_the_big_limit_card() {
      var s = setup({ limits: day(), jots: jots(3) }, [])
      wait(60)
      var b = bigRow(s.view), tile = findByName(b, "jotTile"), lc = bigOf(s.view), text = findByName(b, "jotText")
      compare(b.width, lc.width); compare(b.height, lc.height); compare(tile.radius, lc.radius); compare(tile.radius, 16)
      compare(String(tile.color), String(Util.alpha(Commons.Color.warning, 0.11)))
      compare(String(tile.border.color), String(Util.alpha(Commons.Color.warning, 0.36)))
      compare(tile.border.width, 1)
      verify(text.font.bold, "tekst podebljan")
      compare(text.maximumLineCount, 4)
      verify(text.y <= 14, "tekst od vrha: " + text.y)
      compare(text.font.pixelSize, findByName(lc, "cardName").font.pixelSize, "ista veličina kao naziv računa")
      compare(pos(b, s.view).y, pos(lc, s.view).y - findByName(s.view, "limitsArea").mapToItem(s.view, 0, 0).y + findByName(s.view, "jotArea").mapToItem(s.view, 0, 0).y, "isti redak")
      gone(s)
    }
    // A small card is a small limit card: 38 high, 6 apart, radius 14, gray ground and edge; the ring where the ring of the limit is.
    function test_a_small_card_is_the_size_and_look_of_a_small_limit_card() {
      var s = setup({ limits: day(), jots: jots(4) }, [])
      wait(60)
      var small = smallRows(s.view), mini = minisOf(s.view)[0]
      compare(small.length, 3)
      small.forEach(function(r) { compare(r.height, 36); compare(findByName(r, "jotTile").radius, 14) })
      compare(pos(small[1], s.view).y - pos(small[0], s.view).y, 36 + 6, "razmak 6")
      var tile = findByName(small[0], "jotTile")
      compare(String(tile.color), String(Util.alpha(Commons.Color.popups.text, 0.07)))
      compare(String(tile.border.color), String(Util.alpha(Commons.Color.popups.text, 0.12)))
      compare(tile.radius, mini.radius)
      var tick = findByName(small[0], "jotTick"), ring = findByName(small[0], "jotRing")
      near(tick.mapToItem(small[0], tick.width / 2, tick.height / 2).x, 24, 0.5, "krug je na mjestu prstena limita")
      near(tick.mapToItem(small[0], tick.width / 2, tick.height / 2).y, 18, 0.5, "i usred visine")
      compare(findByName(small[0], "jotText").x, 47, "tekst kao ime računa")
      compare(ring.width, 22)
      compare(findByName(small[0], "jotText").maximumLineCount, 1)
      gone(s)
    }
    function test_the_ring_is_an_empty_ring_in_the_color_of_the_notes_with_a_check_only_on_the_mouse() {
      var s = setup({ limits: day(), jots: jots(3) }, [])
      wait(60)
      ;[bigRow(s.view), smallRows(s.view)[0]].forEach(function(r, i) {
        var tick = findByName(r, "jotTick"), ring = findByName(r, "jotRing"), check = findByName(r, "jotCheck")
        verify(tick.width >= 28 && tick.height >= 28, "mjesto za klik barem 28 x 28: " + tick.width + " x " + tick.height)
        compare(ring.width, 22); compare(ring.height, 22)
        compare(String(ring.color), "#00000000", "prazan krug")
        var rim = ring.border.color, ink = Qt.color(s.view.signInk.jot)
        verify(Math.abs(rim.r - ink.r) < 0.01 && Math.abs(rim.g - ink.g) < 0.01 && Math.abs(rim.b - ink.b) < 0.01, "boja bilješki iz teme")
        verify(rim.a < 1 && rim.a > 0.3, "bez miša prigušena: " + rim.a)
        compare(check.opacity, 0, "bez miša nema kvačice")
        var p = tick.mapToItem(r, tick.width / 2, tick.height / 2)
        mouseMove(r, p.x - 3, p.y); mouseMove(r, p.x, p.y); wait(450)
        compare(check.opacity, 1, "na krugu je kvačica")
        compare(ring.border.color.a, 1, "krug u punoj boji")
        park(s)
      })
      gone(s)
    }
    function test_a_click_on_a_ring_ticks_exactly_that_note() {
      var s = setup({ limits: day(), jots: jots(5) }, [])
      wait(60)
      var big = bigRow(s.view), small = smallRows(s.view)
      var p = findByName(big, "jotTick").mapToItem(s.view, 14, 14)
      mouseClick(s.view, p.x, p.y)
      compare(s.otok.ticked, ["n0"], "velika")
      s.otok.ticked = []
      p = findByName(small[1], "jotTick").mapToItem(s.view, 14, 14)
      mouseClick(s.view, p.x, p.y)
      compare(s.otok.ticked, ["n2"], "druga mala")
      s.otok.ticked = []
      // a click on the card, away from the ring, ticks nothing
      p = small[0].mapToItem(s.view, 150, 19)
      mouseClick(s.view, p.x, p.y)
      compare(s.otok.ticked, [])
      gone(s)
    }
    function test_when_the_big_one_is_ticked_the_next_one_becomes_big() {
      var s = setup({ limits: day(), jots: jots(3) }, [])
      wait(60)
      s.otok.jots = jots(3).slice(1)
      wait(60)
      compare(rows(s.view).length, 2)
      compare(bigRow(s.view).note.id, "n1", "sljedeća je velika")
      compare(smallRows(s.view).length, 1)
      s.otok.jots = jots(3).slice(2)
      wait(60)
      compare(bigRow(s.view).note.id, "n2")
      compare(bigRow(s.view).width, findByName(s.view, "jotArea").width, "jedina: cijela širina")
      gone(s)
    }
    function test_the_big_one_ticked_while_the_list_is_scrolled_brings_the_next_one_and_the_list_to_the_top() {
      var s = setup({ limits: day(), jots: jots(5) }, [])
      wait(60)
      var list = findByName(s.view, "jotList")
      list.fixed = 120; wait(40)  // since 1.100.0 all four fit the area: made lower, so there is something to scroll
      list.contentY = list.most
      verify(list.contentY > 0, "pomaknuto")
      s.otok.jots = jots(5).slice(1)
      wait(60)
      compare(bigRow(s.view).note.id, "n1")
      compare(smallRows(s.view).map(function(r) { return r.note.id }), ["n2", "n3", "n4"])
      compare(list.contentY, 0, "sve tri male su u vidu")
      gone(s)
    }
    function test_with_five_the_fourth_small_one_comes_with_the_wheel_and_the_big_one_stays() {
      var s = setup({ limits: day(), jots: jots(5) }, [])
      wait(60)
      var list = findByName(s.view, "jotList"), big = bigRow(s.view)
      compare(rows(s.view).length, 5)
      compare(smallRows(s.view).length, 4)
      compare(list.most, 0, "sve četiri male su cijele u području")
      list.fixed = 120; wait(40)  // made lower, so there is something to scroll
      near(list.most, 4 * 36 + 3 * 6 - 120, 0.5, "četiri male čine 162")
      var bigAt = pos(big, s.view).y
      var spot = list.mapToItem(s.view, list.width / 2, list.height / 2)
      mouseWheel(s.view, spot.x, spot.y, 0, -120)
      verify(list.contentY > 0, "kotačić pomiče male: " + list.contentY)
      for (var i = 0; i < 8; i++) mouseWheel(s.view, spot.x, spot.y, 0, -120)
      near(list.contentY, list.most, 0.5, "do kraja")
      compare(pos(big, s.view).y, bigAt, "velika se ne pomiče")
      verify(findAllByName(list, "listTrack").length > 0 && findAllByName(list, "listTrack")[0].visible, "tanka oznaka")
      // the wheel on the big card scrolls nothing
      var on = big.mapToItem(s.view, 60, 60)
      var was = list.contentY
      mouseWheel(s.view, on.x, on.y, 0, 120)
      compare(list.contentY, was, "kotačić na velikoj ne pomiče")
      compare(snap(s.view).areaJ, 162)
      gone(s)
    }
    function test_up_to_four_notes_have_no_track_and_no_wheel() {
      var s = setup({ limits: day(), jots: jots(4) }, [])
      wait(60)
      compare(findByName(s.view, "jotList").most, 0)
      gone(s)
    }
    // The date shows on the mouse: at the bottom right of the big card, at the right of a small one, which gets shorter only then;
    // "Gotovo" stands in its place on the ring. Nothing else moves.
    function test_the_date_and_done_are_where_they_should_be_and_the_small_words_shorten_only_on_the_mouse() {
      var s = setup({ limits: day(), jots: [{ id: "a", text: "prva", at: "2025-12-13 22:40" }, { id: "b", text: "kratko", at: "2025-12-12 18:10" }] }, [])
      s.otok.dayStart = new Date(2025, 11, 13).getTime()
      wait(60)
      park(s)
      var big = bigRow(s.view), small = smallRows(s.view)[0]
      var bw = findByName(big, "jotWhen"), bd = findByName(big, "jotDone")
      compare(bw.opacity, 0, "bez miša nema datuma")
      hover(big, 100, 60)
      compare(bw.text, "danas 22:40"); compare(bw.opacity, 1, "datum na velikoj")
      verify(bw.mapToItem(big, bw.width, 0).x <= big.width && bw.mapToItem(big, 0, bw.height).y > big.height / 2, "dolje desno")
      var tick = findByName(big, "jotTick"), p = tick.mapToItem(big, 14, 14)
      mouseMove(big, p.x - 3, p.y); mouseMove(big, p.x, p.y); wait(450)
      compare(bd.opacity, 1, "Gotovo na krugu"); compare(bw.opacity, 0)
      compare(bd.x + bd.width, bw.x + bw.width, "isti desni rub"); compare(bd.y, bw.y, "ista visina")
      park(s)
      var st = findByName(small, "jotText"), sw = findByName(small, "jotWhen"), sd = findByName(small, "jotDone")
      var restW = st.width
      compare(sw.opacity, 0)
      hover(small, 120, 19)
      compare(sw.text, "jučer 18:10"); compare(sw.opacity, 1)
      verify(sw.mapToItem(small, sw.width, 0).x <= small.width, "datum desno unutar kartice")
      verify(st.x + st.contentWidth <= sw.x + 0.5, "datum ne leži na riječima")
      verify(st.width < restW, "tekst je kraći dok je miš na kartici")
      var t2 = findByName(small, "jotTick"), q = t2.mapToItem(small, 14, 14)
      mouseMove(small, q.x - 3, q.y); mouseMove(small, q.x, q.y); wait(450)
      compare(sd.opacity, 1); compare(sw.opacity, 0); compare(sd.x + sd.width, sw.x + sw.width); compare(sd.y, sw.y)
      park(s)
      compare(st.width, restW, "bez miša tekst opet ima cijelo mjesto")
      gone(s)
    }
    // The bubble is for words that do not fit; measured at full width, so the date alone does not light it.
    function test_the_bubble_is_only_for_words_that_do_not_fit_and_not_because_of_the_date() {
      var s = setup({ limits: day(), jots: [{ id: "a", text: "prva", at: "2025-12-13 22:40" }, { id: "b", text: "kratko", at: "2025-12-12 18:10" }, { id: "c", text: longNote(), at: "2025-12-12 18:10" }] }, [])
      wait(60)
      park(s)
      var tip = findByName(s.view, "jotTip"), small = smallRows(s.view)
      hover(rows(s.view)[0], 100, 60); verify(!tip.visible, "kratka velika nema oblačić")
      park(s)
      hover(small[0], 120, 19); verify(!tip.visible, "kratka mala nema oblačić")
      park(s)
      hover(small[1], 120, 19)
      verify(tip.visible, "duga mala ima oblačić"); compare(tip.text, longNote())
      park(s)
      // words that fit the card at full width, but not beside the date
      var edge = ""
      var probe = setup({ limits: day(), jots: [{ id: "a", text: "prva", at: "2025-12-13 22:40" }, { id: "b", text: "x", at: "2025-12-12 18:10" }] }, [])
      wait(60)
      var pt = findByName(smallRows(probe.view)[0], "jotText"), full = pt.width
      for (var k = 1; k < 60 && edge === ""; k++) {
        pt.text = "m".repeat(k)
        if (pt.implicitWidth > full - 8) edge = "m".repeat(k - 1)
      }
      gone(probe)
      var e = setup({ limits: day(), jots: [{ id: "a", text: "prva", at: "2025-12-13 22:40" }, { id: "b", text: edge, at: "2025-12-12 18:10" }] }, [])
      wait(60)
      var row = smallRows(e.view)[0], et = findByName(row, "jotText"), etip = findByName(e.view, "jotTip")
      verify(!et.truncated, "na cijeloj širini stane")
      hover(row, 120, 19)
      verify(!etip.visible, "datum sam ne pali oblačić")
      gone(e)
      var l = setup({ limits: day(), jots: [{ id: "a", text: longNote(), at: "2025-12-13 22:40" }] }, [])
      wait(60)
      hover(bigRow(l.view), 100, 60)
      verify(findByName(l.view, "jotTip").visible, "duga velika ima oblačić")
      compare(findByName(l.view, "jotTip").text, longNote())
      gone(l)
      gone(s)
    }
    function test_typing_moves_nothing() {
      var s = setup({ limits: day(), jots: jots(5) }, [])
      wait(60)
      var before = rows(s.view).map(function(r) { var p = pos(r, s.view); return [p.x, p.y, r.width, r.height].join() })
      var h = s.view.implicitHeight
      s.otok.startJot()
      var input = findByName(s.view, "jotInput")
      input.text = "nova ideja za bilješku"
      wait(100)
      compare(rows(s.view).map(function(r) { var p = pos(r, s.view); return [p.x, p.y, r.width, r.height].join() }), before)
      compare(s.view.implicitHeight, h)
      gone(s)
    }
    function test_the_cards_use_the_colors_of_the_theme_and_not_a_fixed_one() {
      var block = ["JotTick", "JotRow"].map(function(name) { return Izvor.component(read, name) }).join("\n")
      verify(!/#[0-9a-fA-F]{3,8}\b/.test(block), "u kartici bilješke nema tvrdo upisane boje")
    }
  }
}
