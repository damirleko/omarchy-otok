import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.71.0: oblačići, 3 s, agent kaže što radi, novi PR. Pravi Service, Overview, Tip, ActivityCard i IslandRow.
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
      function tick(n) {}
      function percent(n) { return n + " %" }
      function limitLabel(l) { return l.rowLabel || "" }
      function limitLeft(l) { return 100 }
      function limitShown(l) { return l.pct || 0 }
      function brief(j) { return "" }
      function renewsIn(l) { return "3 h 24 min" }
      function runsOut(l) { return false }
      function limitTint(l) { return Commons.Color.accent }
      function duration(ms) { return Math.max(1, Math.round(ms / 60000)) + " min" }
      function appIcon(j) { return "" }
      function appBadge(j) { return "" }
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
      function openLabel(j, pr) { return "Otvori" }
      function startTitle(js) { return js[0].name }
      function permShown(k) {}
      function snooze(j) {}
      function settle(j, o) {}
      function click(j, t) {}
    }
  }
  Component { id: overviewMore; Overview { width: 940; rows: []; fresh: ({}); more: 3; live: true } }
  Component { id: playerComp; QtObject { property string trackTitle: "Pjesma"; property string trackArtist: "Izvođač"; property string identity: "Chrome"; property string trackArtUrl: ""; property bool isPlaying: true
    property bool lengthSupported: true; property bool positionSupported: true; property real length: 210; property real position: 80; property bool canGoPrevious: true; property bool canTogglePlaying: true; property bool canGoNext: true } }

  function player(over) { return playerComp.createObject(root, over || {}) }
  // An agent that works: `n` of them, ids a0, a1 ...; `app` "amp" is Amp's (no card).
  function work(n, app, since) {
    var list = []
    for (var i = 0; i < n; i++) list.push({ id: "a" + i, kind: "work", jobs: [{ key: "a" + i, name: "Agent " + i, text: "Posao " + i, app: app || "orca", said: "Zadnja riječ " + i, since: since || Date.now() - 60000 }] })
    return list
  }
  function reminder(i, label) { return { timer: "t" + i, label: label || "Nazovi servis " + i, at: Date.now() + 600000 * (i + 1), total: 1200000 } }
  function done(id, hoursAgo) {
    var at = Date.now() - hoursAgo * 3600000
    return { id: "mark:" + id, key: id, at: at, app: "orca", name: "Doktor", text: id, ms: 30000, steps: [{ key: id, at: at, app: "orca", name: "Doktor", text: id, ms: 30000 }] }
  }
  function prList(n) {
    var prs = []
    for (var k = 0; k < n; k++) prs.push({ url: "https://github.com/o/r/pull/" + (k + 1), repo: "r", text: "PR " + k, kind: "pr" })
    return prs
  }
  function jotList(n) {
    var jots = []
    for (var i = 0; i < n; i++) jots.push({ id: "n" + i, text: "bilješka " + i, at: "2025-12-13 22:40" })
    return jots
  }
  function accountList() {
    var out = []
    ;["a", "b"].forEach(function(id) {
      ;["5h", "tj"].forEach(function(sh) { out.push({ provider: "claude", accountId: id, account: id, active: true, group: "Claude", short: sh, rowLabel: sh, pct: 10, stale: false, main: true }) })
    })
    return out
  }
  // The eight rings of Damir's day: Claude Max (3), Claude Pro (2), Gemini (2), Google (1).
  function eightRings() {
    var out = [], lim = function(g, id, name, sh, label, main) { out.push({ provider: main ? "claude" : g.toLowerCase(), accountId: id, account: name, accountFull: name, active: true, group: g, short: sh, rowLabel: label, pct: 20, stale: false, main: main }) }
    lim("Claude", "max", "Claude Max", "5h", "5 h", true); lim("Claude", "max", "Claude Max", "7d", "Tj.", true); lim("Claude Fable", "max", "Claude Max", "7d", "Fable", true)
    lim("Claude", "pro", "Claude Pro", "5h", "5 h", true); lim("Claude", "pro", "Claude Pro", "7d", "Tj.", true)
    lim("Gemini", "", "", "5h", "5 h", false); lim("Gemini", "", "", "7d", "Tj.", false); lim("Google", "", "", "7d", "Tj.", false)
    return out
  }
  function setup(props, rows) {
    var otok = mockOtokComp.createObject(root, props || {})
    var view = overviewComp.createObject(root, { otok: otok, rows: rows || [] })
    return { otok: otok, view: view }
  }
  function gone(s) { s.view.destroy(); s.otok.destroy() }
  function cards(view) { return findAllByName(findByName(view, "strip"), "actCard").sort(function(a, b) { return a.x - b.x }) }
  function titles(view) { return cards(view).map(function(c) { return findByName(c, "cardTitle").text }) }
  function tops(view) {
    var jot = findByName(view, "jotPart"), lim = findByName(view, "limitsPart")
    return { left: jot.y - view.leftGapH, right: lim.y - view.rightGapH, jot: jot.y, lim: lim.y }
  }
  Component { id: cardComp; NoteCard { width: 420 } }
  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: false } }
  Component { id: rowComp; IslandRow { width: 500; kind: "need"; big: true; live: true } }
  Component { id: liveComp2; Live { demo: true; script: "x" } }
  Component { id: liveComp; Live { script: "live.py" } }

  TestCase {
    name: "Oblacici171"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function longNote() { return "vrlo dugačka bilješka ".repeat(12) }
    // Any open bubble in the item, whatever its name is.
    function openTip(item) {
      var k = item.children || []
      for (var i = 0; i < k.length; i++) if (k[i].open === true || openTip(k[i])) return true
      return false
    }

    // 1: the date of a note is in its row, on the mouse; "Gotovo" in the same place on the check; the words do not move.
    function test_1_the_date_and_done_are_in_the_row_and_the_words_do_not_move() {
      var s = setup({ jots: [{ id: "a", text: "kratko", at: "2025-12-13 22:40" }, { id: "b", text: longNote(), at: "2025-12-12 18:10" }] }, [])
      s.otok.dayStart = new Date(2025, 11, 13).getTime()
      mouseMove(s.view, s.view.width - 2, s.view.height - 2)  // the mouse of the test before may stand where a note is now
      wait(250)
      var rows = findAllByName(s.view, "jotRow")
      compare(rows.length, 2)
      rows.forEach(function(r, i) {
        var text = findByName(r, "jotText"), when = findByName(r, "jotWhen"), done = findByName(r, "jotDone")
        verify(when && done, "datum i „Gotovo” su u retku " + i)
        // From 1.74.0 a small card gives the date its room (the words are shorter) only while the mouse is on it; so no width here.
        var before = [text.x, text.y, text.height, text.truncated, text.lineCount]
        var wide = text.width
        compare(when.opacity, 0, "bez miša nema datuma")
        mouseMove(r, 40, 10); mouseMove(r, 43, 11)
        wait(450)
        compare(when.text, i === 0 ? "danas 22:40" : "jučer 18:10")
        compare(when.opacity, 1, "datum na retku")
        compare(done.opacity, 0)
        verify(when.x >= text.x + (text.truncated ? text.width : text.contentWidth) - 1, "datum ne leži na riječima")
        compare([text.x, text.y, text.height, text.truncated, text.lineCount].join(), before.join(), "riječi se ne miču")
        var tick = findByName(r, "jotTick")
        var p = tick.mapToItem(r, tick.width / 2, tick.height / 2)
        mouseMove(r, p.x - 3, p.y); mouseMove(r, p.x, p.y)
        wait(450)
        compare(done.text, "Gotovo")
        compare(done.opacity, 1, "na kvačici piše Gotovo")
        compare(when.opacity, 0, "a datum se gasi")
        compare(done.x + done.width, when.x + when.width, "isti desni rub"); compare(done.y, when.y)
        compare([text.x, text.y, text.height, text.truncated, text.lineCount].join(), before.join(), "riječi se ne miču ni na kvačici")
        verify(!openTip(tick), "kvačica nema oblačić “Gotovo”")
        if (r.big) compare(text.width, wide, "riječi velike kartice ne mijenjaju širinu")
        mouseMove(s.view, s.view.width - 2, s.view.height - 2)
      })
      gone(s)
    }
    // 1: only a note that does not fit has a bubble, with its whole text and no date.
    function test_1_only_a_long_note_has_a_bubble_with_the_whole_text() {
      var s = setup({ jots: [{ id: "a", text: "kratko", at: "2025-12-13 22:40" }, { id: "b", text: longNote(), at: "2025-12-12 18:10" }] }, [])
      wait(60)
      var rows = findAllByName(s.view, "jotRow")
      var short = findByName(s.view, "jotTip"), long = short
      mouseMove(rows[0], 40, 10); mouseMove(rows[0], 43, 11); wait(450)
      verify(!short.visible, "kratka bilješka nema oblačić")
      mouseMove(rows[1], 40, 10); mouseMove(rows[1], 43, 11); wait(450)
      verify(long.visible)
      compare(long.text, longNote(), "cijeli tekst, bez datuma")
      gone(s)
    }
    // 1: one look for all the bubbles: a dark full ground and an edge, the color of the words of the popups; it opens after 0.3 s.
    function test_1_the_tip_is_dark_and_opens_after_a_third_of_a_second() {
      var s = setup({ jots: [{ id: "b", text: longNote(), at: "2025-12-12 18:10" }] }, [])
      wait(60)
      var row = findByName(s.view, "jotRow"), tip = findByName(s.view, "jotTip")
      var bg = Commons.Color.popups.background
      compare(String(tip.color), String(Qt.rgba(bg.r, bg.g, bg.b, 1)), "puna tamna podloga")
      compare(tip.border.width, 1)
      compare(String(tip.border.color), String(Commons.Color.popups.border))
      var label = find(tip, "tipText")[0]
      compare(String(label.color), String(Commons.Color.popups.text), "riječi su boje teksta")
      mouseMove(row, 40, 10); mouseMove(row, 43, 11)
      wait(150)
      verify(!tip.visible, "prije 0,3 s ga nema")
      wait(300)
      verify(tip.visible, "nakon 0,3 s je tu")
      mouseMove(s.view, s.view.width - 2, s.view.height - 2)
      wait(20)
      verify(!tip.visible, "nestaje odmah")
      mouseMove(row, 40, 10); mouseMove(row, 43, 11); wait(150)
      mouseMove(s.view, s.view.width - 2, s.view.height - 2); wait(300)
      verify(!tip.visible, "miš koji je otišao prije 0,3 s ne otvara oblačić")
      gone(s)
    }
    // 1 (A, B): the bubble of a long note is the overview's own, over every rule, and covers no note: under the last one, inside the
    // card; where that leaves no room (the foot), above the field; where there is none either, still under the last note.
    function bubble(tall) {
      var s = setup({ jots: [{ id: "a", text: "kratko", at: "2025-12-13 22:40" }, { id: "b", text: longNote(), at: "2025-12-12 18:10" }, { id: "c", text: "Kupiti kabel", at: "2025-12-13 11:05" }] }, [])
      wait(60)
      if (tall) s.view.height = s.view.height + tall
      var rows = findAllByName(s.view, "jotRow"), tip = findByName(s.view, "jotTip")
      compare(tip.parent, s.view, "oblačić je pregleda, ne retka")
      verify(tip.z >= 100, "iznad svega")
      mouseMove(rows[1], 40, 10); mouseMove(rows[1], 43, 11); wait(450)
      verify(tip.visible)
      compare(tip.color.a, 1, "puna podloga: crte ispod se ne vide")
      var tb = tip.mapToItem(s.view, 0, 0)
      rows.forEach(function(r, i) {
        var rb = r.mapToItem(s.view, 0, 0)
        verify(tb.y >= rb.y + r.height || tb.y + tip.height <= rb.y || tb.x >= rb.x + r.width || tb.x + tip.width <= rb.x, "oblačić ne pokriva bilješku " + i)
      })
      var fb = findByName(s.view, "jotField").mapToItem(s.view, 0, 0)
      verify(tb.y >= fb.y + findByName(s.view, "jotField").height || tb.y + tip.height <= fb.y || tb.x >= fb.x + findByName(s.view, "jotField").width, "ni polje za pisanje nije pokriveno")
      return { s: s, tb: tb, tip: tip, rows: rows }
    }
    function test_1_the_bubble_of_a_long_note_is_under_the_last_note_inside_the_card() {
      var r = bubble(120)
      var last = r.rows[2].mapToItem(r.s.view, 0, r.rows[2].height).y
      verify(r.tb.y >= last, "ispod zadnje bilješke")
      verify(r.tb.y + r.tip.height <= r.s.view.height && r.tb.x >= 0 && r.tb.x + r.tip.width <= r.s.view.width, "unutar kartice")
      gone(r.s)
    }
    // 1 (nalaz 7): 1 to 5 notes, with the eight rings or none, with pull requests or none: the bubble is always inside the card and covers no note.
    function test_1_the_bubble_is_always_inside_the_card_and_covers_no_note() {
      var bad = []
      for (var n = 1; n <= 5; n++) for (var rings = 0; rings < 2; rings++) for (var prs = 0; prs < 2; prs++) {
        var jots = []
        for (var i = 0; i < n; i++) jots.push({ id: "n" + i, text: longNote(), at: "2025-12-13 22:40" })  // every one is long: whichever are shown has a bubble
        var s = setup({ jots: jots, limits: rings ? eightRings() : [], openPrs: prs ? prList(2) : [] }, [])
        wait(80)
        // From 1.73.0 the notes are in an area of 126: those past it wait for the wheel and have no mouse.
        var area = findByName(s.view, "jotArea")
        var rows = findAllByName(s.view, "jotRow").filter(function(r) { return r.mapToItem(area, 0, 0).y + r.height <= area.height + 1 }).sort(function(a, b) { return a.y - b.y })
        var tip = findByName(s.view, "jotTip"), at = "n=" + n + " prstenovi=" + rings + " pr=" + prs + ": "
        mouseMove(rows[rows.length - 1], 40, 10); mouseMove(rows[rows.length - 1], 43, 11); wait(450)
        if (!tip.visible) { bad.push(at + "nema oblačića"); gone(s); continue }
        var tb = tip.mapToItem(s.view, 0, 0)
        if (tb.y < 0 || tb.y + tip.height > s.view.height || tb.x < 0 || tb.x + tip.width > s.view.width) bad.push(at + "izvan kartice y=" + tb.y + "+" + tip.height + " od " + s.view.height)
        rows.forEach(function(r, k) { var rb = r.mapToItem(s.view, 0, 0); if (!(tb.y >= rb.y + r.height || tb.y + tip.height <= rb.y || tb.x >= rb.x + r.width || tb.x + tip.width <= rb.x)) bad.push(at + "pokriva bilješku " + k) })
        var f = findByName(s.view, "jotField"), fb = f.mapToItem(s.view, 0, 0)
        if (!(tb.y >= fb.y + f.height || tb.y + tip.height <= fb.y || tb.x >= fb.x + f.width || tb.x + tip.width <= fb.x)) bad.push(at + "pokriva polje")
        gone(s)
      }
      compare(bad.join("\n"), "")
    }
    function test_1_the_bubble_of_a_long_note_with_no_room_goes_to_the_right_column() {
      var r = bubble(0)
      verify(r.tb.x >= findByName(r.s.view, "limitsPart").mapToItem(r.s.view, 0, 0).x - 1, "u desnom stupcu")
      verify(r.tb.y >= 0 && r.tb.y + r.tip.height <= r.s.view.height, "unutar kartice")
      gone(r.s)
    }
    // 1: from a row to the next one the 0.3 s start again: the words do not skip at once.
    function test_1_the_delay_starts_again_from_row_to_row() {
      var s = setup({ jots: [{ id: "a", text: longNote(), at: "2025-12-13 22:40" }, { id: "b", text: "druga " + longNote(), at: "2025-12-12 18:10" }] }, [])
      wait(60)
      var rows = findAllByName(s.view, "jotRow"), tip = findByName(s.view, "jotTip")
      mouseMove(rows[0], 40, 10); mouseMove(rows[0], 43, 11); wait(450)
      verify(tip.visible)
      var first = tip.text
      mouseMove(rows[1], 40, 10); mouseMove(rows[1], 43, 11)
      wait(100)
      verify(!tip.visible || tip.text === first, "nova riječ ne preskače odmah")
      wait(350)
      verify(tip.visible && tip.text.indexOf("druga") === 0, "nakon 0,3 s kaže drugu")
      gone(s)
    }
    // 1: the shared bubble of the rows goes from one row to another without a pause in which it is closed: the 0.3 s start again.
    function test_1_the_bubble_of_the_rows_waits_again_when_it_moves_to_another_row() {
      var s = setup({ jots: [{ id: "a", text: "prva", at: "2025-12-13 22:40" }, { id: "b", text: "druga", at: "2025-12-12 18:10" }] }, [])
      wait(60)
      var rows = findAllByName(s.view, "jotRow"), tip = findByName(s.view, "rowTip")
      s.view.tipOn(rows[0], "prva riječ"); wait(450)
      verify(tip.visible && tip.text === "prva riječ")
      s.view.tipOn(rows[1], "druga riječ"); wait(100)
      verify(!tip.visible || tip.text === "prva riječ", "druga riječ ne preskače odmah")
      wait(350)
      verify(tip.visible && tip.text === "druga riječ")
      gone(s)
    }
    // 1: a tip has one look; it takes no color of its own from the call.
    function test_1_a_tip_takes_no_ink_of_its_own() {
      var s = setup({ jots: [{ id: "b", text: longNote(), at: "2025-12-12 18:10" }] }, [])
      wait(60)
      compare(findByName(s.view, "jotTip").ink, undefined, "Tip nema svoje boje teksta")
      compare(findByName(s.view, "headTip").ink, undefined)
      gone(s)
    }
  }

  TestCase {
    name: "Zatvaranje171"
    when: windowShown
    function init() { Style.reduceMotion = false }
    // How long after the mouse left (ms) it stays; `cap` when it does not go.
    function stays(s, cap) {
      var t0 = Date.now()
      s.hovered = false
      while (s.shown && Date.now() - t0 < cap) wait(50)
      return s.shown ? cap : Date.now() - t0
    }
    function opened(s, k, age) {
      s.at = "DP-1"; s.since = Date.now() - (age || 0); s.hold = s.holdMs[k]; s.shown = { k: k, jobs: [] }
      s.hovered = true; wait(100)
    }

    // 2: the overview, and the clock's own, stay 3 s after the mouse leaves (1 s till 1.71.0).
    function test_2_the_overview_stays_three_seconds_after_the_mouse_leaves() {
      var s = service()
      ;["all", "live"].forEach(function(k) {
        opened(s, k)
        var t = stays(s, 5000)
        verify(t >= 2900 && t <= 3500, k + " se zatvorio nakon " + t + " ms")
      })
      s.destroy()
    }
    // 2: a mouse that comes back keeps it, and the 3 s begin again from the next leaving.
    function test_2_a_mouse_that_comes_back_keeps_the_overview_open() {
      var s = service()
      opened(s, "all")
      s.hovered = false; wait(2000)
      verify(s.shown, "nakon 2 s je još otvoren")
      s.hovered = true; wait(2000)
      verify(s.shown, "miš se vratio, drži otvoreno")
      var t = stays(s, 5000)
      verify(t >= 2900 && t <= 3500, "opet 3 s od drugog odlaska, bilo " + t)
      s.destroy()
    }
    // 2: the small card that the mouse only passes over the pill stays 1.5 s (0.6 s till 1.71.0).
    function test_2_the_card_opened_by_passing_stays_one_and_a_half_seconds() {
      var s = service()
      s.looking = true; s.lookJob = { key: "x", kind: "work", name: "Claude", text: "radi", app: "terminal", since: Date.now() - 60000 }
      opened(s, "list")
      s.looking = true
      var t = stays(s, 4000)
      verify(t >= 1400 && t <= 2000, "kartica se zatvorila nakon " + t + " ms")
      s.destroy()
    }
    // 2: a list that a click opened stays as it was if that is 3 s or more after leaving, else 3 s.
    function test_2_a_list_opened_by_a_click_stays_at_least_three_seconds() {
      var s = service()
      opened(s, "list", 9000)  // its 10 s are nearly over
      var t = stays(s, 5000)
      verify(t >= 2900 && t <= 3500, "lista se zatvorila nakon " + t + " ms")
      opened(s, "list", 1000)  // 9 s of its 10 s are left
      t = stays(s, 4000)
      compare(t, 4000, "dulje od 3 s ostaje kako jest")
      s.shown = null
      s.destroy()
    }
    // 2: not touched: the card of a notification keeps its own time.
    function test_2_the_card_of_a_notification_keeps_its_own_hold() {
      var s = service()
      s.at = "DP-1"; s.since = Date.now(); s.hold = 600; s.shown = { k: "pr", jobs: [] }
      s.hovered = true; wait(100)
      var t = stays(s, 3000)
      verify(t < 2000, "kartica obavijesti se zatvorila nakon " + t + " ms")
      s.destroy()
    }
  }

  // A Claude that works: `over` is what watch.py adds (doing, steps).
  function claude(i, over) {
    return { id: "c" + i, kind: "work", jobs: [Object.assign({ key: "cc:" + i, name: "Claude", app: "terminal", avatar: "", text: "otok 1.71.0 agent kaže što radi " + i, said: "Zadnja riječ", since: Date.now() - 120000 }, over || {})] }
  }
  TestCase {
    name: "Agent171"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function sign(c) { return findByName(c, "cardSign") }

    // 3 (nalaz 5): over 12 steps the line is not cut in pieces: one line, filled as n / of. The text stays.
    function test_3_a_long_plan_is_one_filled_line_not_cut_pieces() {
      var s = setup({}, [claude(0, { doing: "run", steps: { n: 5, of: 20, text: "Peti" } }), claude(1, { doing: "run", steps: { n: 3, of: 12, text: "Treći" } })])
      wait(60)
      var cs = cards(s.view)
      compare(findAllByName(cs[0], "cardStep").length, 0, "nema 20 dijelova")
      var bar = findByName(cs[0], "cardStepBar"), fill = findByName(cs[0], "cardStepFill")
      verify(bar && bar.visible && fill, "jedna crta")
      verify(Math.abs(fill.width / bar.width - 5 / 20) < 0.01, "ispunjena po n / of: " + fill.width / bar.width)
      compare(findByName(cs[0], "cardStepsText").text, "5 / 20")
      compare(findAllByName(cs[1], "cardStep").length, 12, "do 12 koraka dijelovi kao prije")
      verify(!findByName(cs[1], "cardStepBar").visible)
      gone(s)
    }
    // 3: the card of an agent has the sign of what it does, on the right, in the color of that.
    function test_3_the_card_has_the_sign_and_the_step_of_its_plan() {
      var s = setup({}, [claude(0, { doing: "test", steps: { n: 3, of: 6, text: "Pokrenuti testove" } })])
      wait(60)
      var c = cards(s.view)[0]
      verify(sign(c).visible)
      compare(sign(c).text, "\u{F0093}")
      compare(String(sign(c).color), String(s.otok.ink(Qt.color("#3FB950"))), "testovi su zeleni")
      compare(findByName(c, "cardStepsText").text, "3 / 6")
      verify(findByName(c, "cardStepsText").visible)
      gone(s)
    }
    function test_3_every_sign_has_its_glyph_and_color() {
      var want = { write: ["\u{F03EB}", "#E3B341"], run: ["\u{F018D}", "#58A6FF"], read: ["\u{F0349}", "#BC8CFF"], test: ["\u{F0093}", "#3FB950"] }
      Object.keys(want).forEach(function(k) {
        var s = setup({}, [claude(0, { doing: k })])
        wait(40)
        var c = cards(s.view)[0]
        compare(sign(c).text, want[k][0], k)
        compare(String(sign(c).color), String(s.otok.ink(Qt.color(want[k][1]))), k)
        gone(s)
      })
    }
    function test_3_without_steps_only_the_sign_and_without_both_the_card_as_before() {
      var s = setup({}, [claude(0, { doing: "run" })])
      wait(40)
      var c = cards(s.view)[0]
      verify(sign(c).visible)
      verify(!findByName(c, "cardStepsText").visible, "bez koraka nema broja")
      compare(findAllByName(c, "cardStep").length, 0, "crta bez koraka je svjetlo kao prije")
      verify(findByName(c, "cardLight").visible)
      gone(s)
      s = setup({}, [claude(0, {})])
      wait(40)
      c = cards(s.view)[0]
      verify(!sign(c).visible && !findByName(c, "cardStepsText").visible)
      verify(findByName(c, "cardLight").visible)
      gone(s)
    }
    function test_3_the_line_is_divided_by_steps_done_are_full_and_the_present_one_lights() {
      var s = setup({}, [claude(0, { doing: "write", steps: { n: 3, of: 6, text: "x" } })])
      wait(60)
      var c = cards(s.view)[0], parts = findAllByName(c, "cardStep").sort(function(a, b) { return a.x - b.x })
      compare(parts.length, 6)
      compare(parts.map(function(p) { return p.state }).join(), "done,done,now,next,next,next")
      verify(parts[0].width > 0 && Math.abs(parts[0].width - parts[5].width) < 1, "jednaki dijelovi")
      verify(!findByName(c, "cardLight").visible, "svjetlo ide samo po sadašnjem koraku")
      verify(findByName(c, "cardStepLight").visible)
      gone(s)
    }
    function test_3_the_bubble_says_the_step() {
      var s = setup({}, [claude(0, { doing: "test", steps: { n: 3, of: 6, text: "Pokrenuti testove" } })])
      wait(60)
      var c = cards(s.view)[0]
      verify(c.tipText.indexOf("Claude \u00B7 Korak 3 od 6: Pokrenuti testove") === 0, c.tipText)  // the name is not on the card: it leads the bubble
      verify(c.tipText.indexOf("Zadnja riječ") > 0, "ono što je već pisalo ostaje")
      gone(s)
    }
    // 3: a new sign does not build the card again nor move anything.
    function test_3_a_new_sign_changes_neither_the_cards_nor_their_places() {
      var rows = [claude(0, { doing: "read" }), claude(1, { doing: "run" }), claude(2, { doing: "write" })]
      var s = setup({}, rows)
      wait(60)
      var before = cards(s.view), places = before.map(function(c) { return [c.x, c.y, c.width, c.height].join() })
      var title = findByName(before[0], "cardTitle")
      var rebuilt = 0
      s.view.fresh = { c0: { id: "c0", kind: "work", jobs: [Object.assign({}, rows[0].jobs[0], { doing: "test", steps: { n: 1, of: 4, text: "Prvi" } })] } }
      wait(60)
      var after = cards(s.view)
      compare(after.length, 3)
      for (var i = 0; i < 3; i++) {
        compare(after[i], before[i], "ista kartica " + i)
        compare([after[i].x, after[i].y, after[i].width, after[i].height].join(), places[i], "isto mjesto " + i)
      }
      compare(sign(after[0]).text, "\u{F0093}", "znak se promijenio")
      compare(findByName(after[0], "cardTitle"), title)
      gone(s)
    }
    // 3: three cards in a row (the narrowest): the words do not run under the sign and the steps.
    function test_3_the_narrow_card_fits() {
      var rows = [0, 1, 2].map(function(i) { return claude(i, { doing: "test", steps: { n: 12, of: 14, text: "x" }, text: "vrlo dugačak naslov razgovora koji ne stane ni u jedan redak " + i }) })
      var s = setup({}, rows)
      wait(80)
      cards(s.view).forEach(function(c, i) {
        verify(c.narrow, "uska kartica")
        var ends = findByName(c, "cardEnds"), title = findByName(c, "cardTitle")
        var t = title.mapToItem(c, title.width, 0).x, e = ends.mapToItem(c, 0, 0).x
        verify(t <= e + 0.5, "naslov " + i + " završava na " + t + ", znak počinje na " + e)
        verify(e + ends.width <= c.width, "znak je unutar kartice")
        verify(title.width > Style.space(40), "ima mjesta za riječi: " + title.width)
      })
      gone(s)
    }
  }

  function prnew(n, over) {
    return Object.assign({ key: "prnew:https://github.com/damir/omarchy-otok/pull/" + n, kind: "prnew", app: "news", url: "https://github.com/damir/omarchy-otok/pull/" + n,
      title: "PR #" + n + " otvoren", text: "Otok 1.71.0: agent kaže što radi", since: 0 }, over || {})
  }
  function prfail(n) {
    return { key: "pr:https://github.com/damir/omarchy-otok/pull/" + n, kind: "prfail", app: "news", url: "https://github.com/damir/omarchy-otok/pull/" + n, title: "PR #" + n, text: "x", critical: true, since: 0 }
  }
  // Every text in an item that has one, drawn.
  function words(item, out) {
    out = out || []
    if (!item) return out
    if (item.visible !== false && typeof item.text === "string" && item.text !== "") out.push(item.text)
    var k = item.children || []
    for (var i = 0; i < k.length; i++) words(k[i], out)
    return out
  }
  TestCase {
    name: "NoviPr171"
    when: windowShown
    function init() { Style.reduceMotion = false }

    // 4: the card says "PR #58 otvoren", the title of the pull request, a button "Otvori PR", and stays 7 s.
    function test_4_the_card_of_a_new_pr() {
      var s = service(), isl = island(s); s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prnew(58) }], prs: [] }); wait(900)
      compare(s.shown.k, "pr")
      compare(s.hold, 7000)
      var rows = find(isl.contentItem || isl, "rowTitle").filter(function(t) { return t.visible })
      compare(rows.length, 1)
      compare(rows[0].text, "PR #58 otvoren")
      compare(find(isl.contentItem || isl, "rowLine").filter(function(t) { return t.visible })[0].text, "Otok 1.71.0: agent kaže što radi")
      verify(words(isl.contentItem || isl).indexOf("Otvori PR") >= 0, "gumb Otvori PR: " + words(isl.contentItem || isl).join(" | "))
      var face = find(isl.contentItem || isl, "rowFace")[0]
      compare(String(face.ink), String(Qt.color(s.light ? "#6D4AC8" : "#A78BFA")), "ljubičast znak")
      isl.destroy(); s.destroy()
    }
    // 4 (C): the new pull request has no check on the right: it would say the checks have passed. A finished one keeps it.
    function test_4_the_new_pr_has_no_check_mark() {
      var s = service(), isl = island(s); s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prnew(58) }], prs: [] }); wait(900)
      var ring = find(isl.contentItem || isl, "rowRing").filter(function(r) { return r.visible })
      compare(ring.length, 0, "kvačice nema")
      isl.destroy(); s.destroy()
      var s2 = service(), i2 = island(s2); s2.at = "DP-1"
      s2.takeNews({ events: [{ k: "pr", job: Object.assign(prnew(59), { kind: "prdone", key: "pr:https://github.com/damir/omarchy-otok/pull/59", title: "PR #59 prošao" }) }], prs: [] }); wait(900)
      compare(find(i2.contentItem || i2, "rowRing").filter(function(r) { return r.visible }).length, 1, "prošao PR ima kvačicu")
      i2.destroy(); s2.destroy()
    }
    // 4: a click on the button opens the pull request and closes the card.
    function test_4_the_button_opens_the_pr() {
      var s = service(), isl = island(s); s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prnew(58) }], prs: [] }); wait(900)
      verify(s.shown && s.shown.k === "pr")
      s.openJob(s.shown.jobs[0])
      wait(50)
      verify(!s.shown, "kartica se zatvara")
      isl.destroy(); s.destroy()
    }
    // 4: the news of the pull request and its result in one reading are two cards' rows, neither swallows the other.
    function test_4_the_news_and_the_result_are_both_told() {
      var s = service(), isl = island(s); s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prnew(58) }, { k: "pr", job: prfail(58) }], prs: [prfail(58)] }); wait(900)
      compare(s.shown.k, "pr")
      compare(s.shown.jobs.map(function(j) { return j.kind }), ["prnew", "prfail"])
      // 4 (nalaz 2): the failure leads the card and the card is red, whichever came first.
      compare(isl.rows.map(function(r) { return r.kind }), ["prfail", "prnew"])
      verify(isl.alarm, "kartica je crvena")
      isl.destroy(); s.destroy()
    }
    // 4: Ne ometaj holds it back as it does the other pull request cards, and it comes once.
    function test_4_do_not_disturb_holds_it_back_and_it_comes_once() {
      var s = service(), isl = island(s); s.hushed = true; s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prnew(58) }], prs: [] }); wait(700)
      verify(!s.shown, "utišano: nema kartice")
      s.hushed = false; wait(700)
      verify(s.shown && s.shown.k === "pr" && s.shown.jobs.length === 1 && s.shown.jobs[0].kind === "prnew", "dolazi kad se utišavanje ugasi")
      s.close(); wait(700)
      verify(!s.shown, "samo jednom")
      isl.destroy(); s.destroy()
    }
    // 4 (nalaz 6): a new pull request that waited (Ne ometaj, the lock) over an hour is no news any more; its result stays as it is.
    function test_4_a_new_pr_that_waited_over_an_hour_is_not_shown() {
      var s = service(), isl = island(s); s.hushed = true; s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prnew(58, { made: Date.now() - 2 * 3600000 }) }], prs: [] }); wait(700)
      s.hushed = false; wait(900)
      verify(!s.shown, "star PR se ne pokazuje")
      s.hushed = true
      s.takeNews({ events: [{ k: "pr", job: prnew(61, { made: Date.now() - 2 * 3600000 }) }, { k: "pr", job: prfail(61) }], prs: [] }); wait(700)
      s.hushed = false; wait(900)
      verify(s.shown && s.shown.k === "pr", "rezultat ostaje")
      compare(s.shown.jobs.map(function(j) { return j.kind }), ["prfail"], "stari prnew otpada, prfail ostaje")
      isl.destroy(); s.destroy()
    }
    // 4: a Claude that made a pull request: GitHub is asked at once, once for each, not for a call that has no answer yet.
    function test_4_a_pr_made_by_claude_asks_github_at_once() {
      var s = service()
      var job = function(made) { return { key: "cc:s1", app: "terminal", name: "Claude", avatar: "", text: "x", since: Date.now(), pids: [], made: made } }
      s.take({ active: [job(0)], events: [], wait: [], done: [] })
      compare(s.prAsked, 0, "bez pull requesta se ne pita")
      s.take({ active: [job(0)], events: [], wait: [], done: [] })
      compare(s.prAsked, 0)
      s.take({ active: [job(1)], events: [], wait: [], done: [] })
      compare(s.prAsked, 1, "pull request je napravljen")
      s.take({ active: [job(1)], events: [], wait: [], done: [] })
      compare(s.prAsked, 1, "isti se ne broji dvaput")
      s.take({ active: [], events: [{ k: "done", job: Object.assign(job(2), { ms: 1000 }) }], wait: [], done: [] })
      compare(s.prAsked, 2, "ni onaj napravljen u zadnjem trenutku, kad je razgovor već gotov")
      s.take({ active: [], events: [], wait: [], done: [] })
      s.take({ active: [job(1)], events: [], wait: [], done: [] })
      compare(s.prAsked, 2, "isti ključ se vraća s manjim brojem: to nije novi PR (1.71.0: pamti se i za one koji su otišli)")
      s.destroy()
    }
    // 4 (treći pregled 2): a session that leaves `active` and comes back with the same count is not asked for again; with one more it is.
    function test_4_a_session_that_leaves_and_comes_back_is_asked_for_only_what_is_new() {
      var s = service()
      var job = function(made) { return { key: "cc:s1", app: "terminal", name: "Claude", avatar: "", text: "x", since: Date.now(), pids: [], made: made } }
      s.take({ active: [job(1)], events: [], wait: [], done: [] })
      compare(s.prAsked, 1)
      s.take({ active: [], events: [], wait: [], done: [] })
      s.take({ active: [job(1)], events: [], wait: [], done: [] })
      compare(s.prAsked, 1, "isti broj nakon izlaska: ne pita se opet")
      s.take({ active: [], events: [], wait: [], done: [] })
      s.take({ active: [job(2)], events: [], wait: [], done: [] })
      compare(s.prAsked, 2, "jedan više: pita se")
      s.take({ active: [job(0)], events: [], wait: [], done: [] })
      s.take({ active: [job(1)], events: [], wait: [], done: [] })
      compare(s.prAsked, 3, "broj je pao na 0 pa opet 1: spušten kao sada, novi PR")
      s.destroy()
    }
    // 4: what is kept of the sessions that are away is at most 50.
    function test_4_what_is_kept_of_sessions_that_are_away_is_at_most_fifty() {
      var s = service()
      var jobs = []
      for (var i = 0; i < 70; i++) jobs.push({ key: "cc:s" + i, app: "terminal", name: "Claude", avatar: "", text: "x", since: Date.now(), pids: [], made: 1 })
      s.take({ active: jobs, events: [], wait: [], done: [] })
      s.take({ active: [], events: [], wait: [], done: [] })
      compare(Object.keys(s.madeSeen).length, 50)
      s.destroy()
    }
    // 4 (nalaz 1): the count goes back to 0 at a new message of the same talk; the next pull request of it is asked for again.
    function test_4_a_second_pr_in_the_same_talk_asks_again() {
      var s = service()
      var job = function(made) { return { key: "cc:s1", app: "terminal", name: "Claude", avatar: "", text: "x", since: Date.now(), pids: [], made: made } }
      s.take({ active: [job(1)], events: [], wait: [], done: [] })
      compare(s.prAsked, 1)
      s.take({ active: [job(0)], events: [], wait: [], done: [] })
      compare(s.prAsked, 1, "nova poruka: ništa se ne pita")
      s.take({ active: [job(1)], events: [], wait: [], done: [] })
      compare(s.prAsked, 2, "drugi pull request iste sesije")
      s.take({ active: [job(1)], events: [], wait: [], done: [] })
      compare(s.prAsked, 2)
      s.destroy()
    }
  }
}
