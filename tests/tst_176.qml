import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.76.0: živa PR kartica: znakovi i riječi, prsten, sukob koji zacrveni pa se smiri, spojeno i odlazak. Overview i mock otoka.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  property var fakeBar: null
  property bool liveOn: false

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
      property string prsView: "cards"
      property string todayView: "cards"
      property string linearView: "cards"
      function setView(list, name) { var v = name === "rows" ? "rows" : "cards"; if (list === "linear") linearView = v; else prsView = v; return v }
      function toggleTodayView() { todayView = todayView === "rows" ? "cards" : "rows"; return todayView }
      property var openedPrs: []
      property var openedNotes: []
      function noteOpen(g) { openedNotes = openedNotes.concat([g.key]) }
      property var seenPrs: []
      function openPr(p) { openedPrs = openedPrs.concat([p.url]) }
      function seenPr(p) { seenPrs = seenPrs.concat([p.url]) }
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

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: root.liveOn } }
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
  function loadRealService() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
  }
  function prefsOf(svc) {
    for (var i = 0; i < svc.data.length; i++)
      if (svc.data[i] && String(svc.data[i].path || "").endsWith("/prefs.json")) return svc.data[i]
    return null
  }
  // A pull request as the service gives it; `author` is empty for Damir's own.
  function pr(n, o) { return Object.assign({ url: "https://github.com/o/r/pull/" + n, repo: "horvind-admin", text: "Naslov broj " + n, kind: "prdone", author: "", draft: false }, o || {}) }
  function prs(n) { var out = []; for (var i = 1; i <= n; i++) out.push(pr(i)); return out }

  TestCase {
    name: "ZivaKartica176"
    when: windowShown
    function init() { Style.reduceMotion = false; root.liveOn = false }
    function cleanup() { Style.reduceMotion = false }

    function big(s) { return findByName(s.view, "prBig") }
    function smalls(s) { return findAllByName(s.view, "prCard").concat(findAllByName(s.view, "prRow")) }
    function sign(c) { return findByName(c, "prSign") }
    function ringOf(c) { return findByName(c, "prRing") }
    function open(list, extra, live) {
      root.liveOn = live === true
      var s = setup(Object.assign({ openPrs: list }, extra || {}), [])
      wait(60)
      return s
    }
    function warm(s) { s.view.live = true; wait(900); verify(s.view.warm, "pregled je topao") }
    function near(a, b, eps, msg) { verify(Math.abs(a - b) <= eps, (msg || "") + " " + a + " vs " + b) }

    // ---------- the sign, heaviest first ----------
    function test_01_the_sign_is_the_heaviest_of_what_is_the_matter() {
      var list = [
        pr(1, { kind: "prfail", conflict: true, comments: 3 }),   // checks failed
        pr(2, { kind: "prwait", conflict: true, comments: 3, done: 2, total: 5 }),  // checks run
        pr(3, { kind: "prdone", conflict: true, comments: 3 }),   // conflict
        pr(4, { kind: "prdone", comments: 2 }),                   // comments
        pr(5, { kind: "prdone" }),                                // passed
        pr(6, { kind: "prdone", draft: true, conflict: true, comments: 1 })  // a draft keeps its sign
      ]
      var s = open(list, { prsView: "rows" })
      var want = ["\u{F015A}", "\u{F0150}", "\u{F0026}", "\u{F0188}", "\u{F05E1}", "\u{F4DD}"], marks = ["fail", "wait", "conf", "comm", "ok", "draft"]
      var cards = smalls(s)
      compare(cards.length, 6)
      cards.forEach(function(c, i) {
        compare(c.mark, marks[i], "PR " + (i + 1)); compare(c.sign, want[i], "PR " + (i + 1))
      })
      compare(cards[0].word, ""); compare(cards[1].word, "2 / 5"); compare(cards[2].word, "", "sukob: samo znak"); compare(cards[3].word, "2 komentara"); compare(cards[4].word, "")
      compare(cards[5].word, "", "nacrt: znak nacrta, bez riječi")
      verify(ringOf(cards[1]).visible && !findByName(cards[1], "prChecks").visible, "provjere traju: prsten umjesto znaka")
      verify(findByName(cards[0], "prChecks").visible && !ringOf(cards[0]).visible)
      compare(sign(cards[0]).text, "\u{F04C2}", "u retku znak lijevo kaže što je PR, ne što je s njim")
      compare(sign(cards[5]).text, "\u{F4DD}", "nacrt")
      gone(s)
    }
    function test_02_Karlos_conflict_is_a_gray_triangle_without_a_word_and_his_comments_do_not_show() {
      var s = open([pr(1, { kind: "prdone", author: "karlo", conflict: true, comments: 4 }), pr(2, { kind: "prdone", author: "karlo", comments: 4 }), pr(3, { kind: "prwait", author: "karlo", done: 1, total: 4 })], { prsView: "rows" })
      var c = smalls(s)
      compare(c[0].sign, "\u{F0026}"); compare(c[0].word, "")
      verify(String(c[0].signInk) !== String(s.view.otok.ink(Commons.Color.urgent)), "siv, ne crven")
      compare(c[1].mark, "ok", "komentari se ne pokazuju"); compare(c[1].word, ""); compare(c[1].moreText, "")
      compare(c[2].word, "", "Karlovi provjere bez broja"); verify(!ringOf(c[2]).visible)
      gone(s)
    }
    function test_03_one_check_or_an_unknown_number_is_a_ring_that_turns_without_a_number() {
      root.liveOn = true
      var s = setup({ openPrs: [pr(1, { kind: "prwait", done: 0, total: 1 }), pr(2, { kind: "prwait" })], prsView: "rows" }, []); wait(60)
      var c = smalls(s)
      c.forEach(function(x) { compare(x.word, ""); verify(ringOf(x).visible); verify(ringOf(x).spin) })
      var r0 = ringOf(c[0]).rotation; wait(300)
      verify(ringOf(c[0]).rotation !== r0, "vrti se")
      Style.reduceMotion = true; wait(60); var r1 = ringOf(c[0]).rotation; wait(200)
      compare(ringOf(c[0]).rotation, r1, "uz reduceMotion miruje")
      gone(s)
    }
    function test_04_the_ring_goes_as_far_as_the_checks_that_are_done() {
      var s = open([pr(1, { kind: "prwait", done: 5, total: 7 })])
      var c = big(s)
      compare(c.word, "5 / 7"); verify(!ringOf(c).spin); wait(500)
      near(ringOf(c).pct, 100 * 5 / 7, 0.5)
      s.otok.openPrs = [pr(1, { kind: "prwait", done: 6, total: 7 })]; wait(500)
      compare(big(s).word, "6 / 7"); near(ringOf(big(s)).pct, 100 * 6 / 7, 0.5)
      gone(s)
    }
    function test_04b_the_ring_that_stops_turning_starts_from_the_top() {
      var s = open([pr(1, { kind: "prwait", done: 0, total: 1 })], {}, true); wait(300)
      verify(ringOf(big(s)).spin)
      verify(ringOf(big(s)).rotation !== 0, "vrtio se")
      s.otok.openPrs = [pr(1, { kind: "prwait", done: 3, total: 7 })]; wait(500)
      verify(!ringOf(big(s)).spin)
      compare(ringOf(big(s)).rotation, 0, "prsten kreće od vrha")
      gone(s)
    }
    function test_05_comments_in_the_singular_and_the_plural() {
      var s = open([1, 2, 5, 11, 21, 22, 25].map(function(n) { return pr(n, { comments: n }) }), { prsView: "rows" })
      var words = smalls(s).map(function(c) { return c.word })
      compare(words, ["1 komentar", "2 komentara", "5 komentara", "11 komentara", "21 komentar", "22 komentara", "25 komentara"])
      var tips = smalls(s).map(function(c) { return c.moreText })
      compare(tips[0], "1 neriješen komentar"); compare(tips[1], "2 neriješena komentara"); compare(tips[2], "5 neriješenih komentara"); compare(tips[3], "11 neriješenih komentara")
      gone(s)
    }
    function test_06_the_bubble_says_more_than_the_card() {
      var s = open([pr(1, { kind: "prwait", done: 5, total: 7, conflict: true, comments: 2 }), pr(2)], { prsView: "rows" })
      var c = smalls(s)
      compare(c[0].tipWords, "horvind-admin\nProvjere traju\nsukob s mainom\n2 neriješena komentara\n5 od 7 provjera gotovo")
      compare(c[1].tipWords, "horvind-admin\nProvjere su prošle", "redak nema repozitorij: prvi je redak oblačića")
      gone(s)
    }
    function test_07_the_big_one_is_Damirs_failing_then_Damirs_whose_checks_run_then_as_before() {
      function bigN(list) { var s = open(list), c = big(s), n = c ? c.modelData.url.split("/").pop() : ""; gone(s); return n }
      compare(bigN([pr(1, { kind: "prdone" }), pr(2, { kind: "prwait" }), pr(3, { kind: "prfail" })]), "3")
      compare(bigN([pr(1, { kind: "prdone" }), pr(2, { kind: "prwait", author: "karlo" }), pr(3, { kind: "prwait" }), pr(4, { kind: "prwait" })]), "3")
      compare(bigN([pr(1, { kind: "prwait", author: "karlo" }), pr(2, { kind: "prdone" })]), "2")
      compare(bigN([pr(1, { kind: "prwait", author: "karlo" }), pr(2, { kind: "prdone", draft: true })]), "1", "kao u 1.75.0")
    }

    // ---------- the big card and the small ones, in both views ----------
    function test_08_the_word_stands_where_the_view_has_a_place_for_it() {
      var list = [pr(1, { kind: "prdone", conflict: true }), pr(2, { kind: "prdone", comments: 2 }), pr(3, { kind: "prdone", conflict: true })]
      var s = open(list, { prsView: "cards" })
      var b = big(s); compare(b.word, "", "sukob nema riječi, znak ostaje")
      verify(!findByName(b, "prWord").visible); compare(b.sign, "\u{F0026}")
      verify(b.moreText.indexOf("sukob s mainom") >= 0, "riječ je u oblačiću")
      compare(findByName(b, "prTagBox").children[0].text, "horvind-admin", "velika: oznaka ostaje")
      var small = smalls(s)
      compare(findByName(small[0], "prWordSmall").text, "2 komentara"); verify(findByName(small[0], "prWordSmall").visible)
      s.otok.prsView = "rows"; wait(120)
      var wide = smalls(s)
      compare(wide.length, 3)
      verify(findByName(wide[0], "prConflict").visible && !findByName(wide[0], "prComments").visible, "redak: sukob je znak bez riječi")
      verify(findByName(wide[1], "prComments").visible && !findByName(wide[1], "prConflict").visible)
      compare(findByName(wide[1], "prCommentCount").text, "2", "komentari s brojem")
      verify(!findByName(wide[0], "prTagBox").visible, "repozitorij nije u retku, nego u oblačiću")
      gone(s)
    }
    function test_09_a_wide_card_of_Karlo_keeps_its_tag() {
      var s = open([pr(1, { author: "karlo", conflict: true })], { prsView: "rows" })
      compare(findByName(smalls(s)[0], "prTagBox").children[0].text, "karlo")
      gone(s)
    }
    function test_10_the_height_and_the_places_of_the_overview_are_the_same_whatever_the_state() {
      function frame(list, mode) {
        var s = open(list, { prsView: mode, limits: day(), jots: jots(3) }), a = findByName(s.view, "prsArea")
        var r = { h: s.view.implicitHeight, area: a.height, prCardH: s.view.prCardH, bigY: big(s) ? big(s).y : -1, bigH: big(s) ? big(s).height : -1, ys: smalls(s).map(function(c) { return c.y }) }
        gone(s); return r
      }
      ;["cards", "rows"].forEach(function(mode) {
        var plain = [pr(1), pr(2), pr(3), pr(4)]
        var busy = [pr(1, { kind: "prwait", done: 5, total: 7 }), pr(2, { conflict: true }), pr(3, { comments: 2 }), pr(4, { kind: "prfail" })]
        compare(frame(busy, mode), frame(plain, mode), mode)
      })
    }

    // ---------- the motion ----------
    function test_11_a_conflict_that_comes_turns_the_card_red_and_then_it_calms() {
      var s = open([pr(1), pr(2), pr(3)], {}, true); warm(s)
      var c = big(s); compare(c.heat, 0)
      s.otok.openPrs = [pr(1, { conflict: true }), pr(2), pr(3)]
      wait(500)
      c = big(s)
      verify(c.heat > 0.8, "zacrvenila " + c.heat); compare(c.mark, "conf")
      verify(!Qt.colorEqual(c.ink, s.view.signInk.prs), "boja ide prema crvenoj")
      var area = findByName(s.view, "prsArea"), h = area.height, y = big(s).y
      wait(800)
      compare(area.height, h, "visina ista dok traje"); compare(big(s).y, y)
      wait(1700)
      compare(big(s).heat, 0, "smirila se"); verify(Qt.colorEqual(big(s).ink, s.view.signInk.prs), "boja se vratila")
      compare(big(s).mark, "conf", "znak ostaje"); compare(sign(big(s)).scale, 1)
      gone(s)
    }
    function test_12_the_triangle_shakes_while_the_card_is_red_and_stands_still_after() {
      var s = open([pr(1)], {}, true); warm(s)
      s.otok.openPrs = [pr(1, { conflict: true })]
      var moved = false, t = Date.now()
      while (Date.now() - t < 600) { wait(20); if (Math.abs(sign(big(s)).transform[0].x) > 0.5) moved = true }
      verify(moved, "zatresao se")
      wait(500); compare(sign(big(s)).transform[0].x, 0, "miruje")
      gone(s)
    }
    function test_13_with_reduceMotion_the_new_state_is_simply_there() {
      Style.reduceMotion = true
      var s = open([pr(1), pr(2)], {}, true); warm(s)
      s.otok.openPrs = [pr(1, { conflict: true }), pr(2)]; wait(120)
      var c = big(s)
      compare(c.mark, "conf"); compare(c.sign, "\u{F0026}"); compare(c.heat, 0); compare(s.view.fxHot, 0); compare(sign(c).scale, 1); compare(c.opacity, 1)
      s.otok.openPrs = [pr(1, { kind: "prwait", done: 1, total: 3 }), pr(2)]; wait(120)
      verify(!findByName(big(s), "prLine").visible, "bez crte")
      gone(s)
    }
    function test_14_nothing_is_played_for_what_already_stands_there_when_the_overview_opens() {
      var s = open([pr(1, { conflict: true }), pr(2, { kind: "prdone" })], {}, true)
      wait(300)
      compare(s.view.fxUrl, ""); compare(s.view.fxHot, 0); compare(big(s).heat, 0)
      compare(big(s).opacity, 1); compare(big(s).scale, 1)
      gone(s)
    }
    function test_15_what_comes_while_the_overview_is_closed_or_only_just_opened_is_not_played() {
      var s = open([pr(1), pr(2)], {}, false)
      s.otok.openPrs = [pr(1, { conflict: true }), pr(2)]; wait(60)  // closed
      compare(s.view.fxUrl, "")
      s.view.live = true
      s.otok.openPrs = [pr(1, { conflict: true }), pr(2, { conflict: true })]; wait(100)  // opened a moment ago
      compare(s.view.fxUrl, ""); compare(s.view.fxHot, 0)
      wait(1200)
      s.otok.openPrs = [pr(1, { conflict: true }), pr(2, { conflict: true }), pr(3, { conflict: true })]; wait(100)
      compare(s.view.fxUrl, "", "stanja koja već traju se ne igraju")
      gone(s)
    }
    function test_16_Karlos_conflict_and_checks_play_nothing() {
      var s = open([pr(1, { author: "karlo" }), pr(2)], {}, true); warm(s)
      s.otok.openPrs = [pr(1, { author: "karlo", conflict: true }), pr(2)]; wait(100)
      compare(s.view.fxUrl, ""); compare(s.view.fxHot, 0)
      gone(s)
    }
    function test_17_a_PR_whose_checks_pass_gets_its_sign_with_a_bounce() {
      var s = open([pr(1, { kind: "prwait", done: 6, total: 7 })], {}, true); warm(s)
      s.otok.openPrs = [pr(1, { kind: "prdone", done: 7, total: 7 })]
      var seen = false, t = Date.now()
      while (Date.now() - t < 400) { wait(20); if (sign(big(s)).scale < 0.99 || sign(big(s)).scale > 1.01) seen = true }
      verify(seen, "znak odskoči")
      wait(400); compare(sign(big(s)).scale, 1); compare(big(s).sign, "\u{F05E1}"); compare(big(s).heat, 0)
      gone(s)
    }
    function test_18_a_merged_one_says_so_a_second_and_goes_and_the_next_comes() {
      var s = open([pr(1), pr(2, { conflict: true })], {}, true); warm(s)
      var url = "https://github.com/o/r/pull/1"
      s.otok.openPrs = [pr(1, { kind: "prmerged" }), pr(2, { conflict: true })]
      wait(250)
      var c = big(s)
      compare(c.modelData.url, url); compare(c.word, "spojeno"); compare(c.sign, "\u{F062D}")
      compare(c.heat, 0.88); compare(c.opacity, 1)
      var area = findByName(s.view, "prsArea"), h = area.height, ys = smalls(s).map(function(x) { return x.y })
      wait(500)  // 0.75 s: still there
      compare(big(s).opacity, 1); compare(findByName(big(s), "prSign").text, "\u{F062D}")
      wait(500)  // 1.25 s: on its way
      verify(big(s).opacity < 0.95 && big(s).opacity > 0, "bljedi " + big(s).opacity)
      verify(big(s).transform[0].x < 0 && big(s).transform[0].x > -61, "ide ulijevo " + big(s).transform[0].x)
      compare(area.height, h, "visina ista dok odlazi"); compare(smalls(s).map(function(x) { return x.y }), ys, "raspored isti")
      wait(300)  // 1.55 s
      verify(big(s).opacity < 0.05, "otišla")
      // the news takes it off the list; the next one is big and comes in
      s.otok.openPrs = [pr(2, { conflict: true })]; wait(60)
      var n = big(s)
      compare(n.modelData.url.split("/").pop(), "2")
      verify(n.opacity < 1 || n.scale < 1, "sljedeća dolazi")
      wait(500); compare(big(s).opacity, 1); compare(big(s).scale, 1)
      gone(s)
    }
    function test_19_a_click_during_the_motion_opens_the_PR_that_stands_there() {
      var s = open([pr(1), pr(2, { conflict: true }), pr(3)], {}, true); warm(s)
      s.otok.openPrs = [pr(1, { kind: "prmerged" }), pr(2, { conflict: true }), pr(3)]
      wait(300)
      var c = big(s)
      mouseClick(c, c.width / 2, c.height / 2)
      compare(s.otok.openedPrs[s.otok.openedPrs.length - 1], "https://github.com/o/r/pull/1", "velika kartica je #1 koja se spaja")
      s.otok.openPrs = [pr(2, { conflict: true }), pr(3)]; wait(60)
      c = big(s); mouseClick(c, c.width / 2, c.height / 2)
      compare(s.otok.openedPrs[s.otok.openedPrs.length - 1], "https://github.com/o/r/pull/2")
      gone(s)
    }
    function test_20_the_big_card_stays_the_same_card_while_its_readings_change() {
      var s = open([pr(1, { kind: "prwait", done: 1, total: 4 }), pr(2)], {}, true); warm(s)
      var c = big(s)
      s.otok.openPrs = [pr(1, { kind: "prwait", done: 2, total: 4 }), pr(2)]; wait(60)
      verify(big(s) === c, "isti objekt")
      compare(big(s).word, "2 / 4")
      gone(s)
    }
    function test_21_the_line_along_the_bottom_is_only_for_the_big_card_while_checks_run() {
      var s = open([pr(1, { kind: "prwait", done: 1, total: 4 }), pr(2, { kind: "prwait", done: 1, total: 4 })], { prsView: "cards" }, true)
      verify(findByName(big(s), "prLine").visible)
      verify(!findByName(smalls(s)[0], "prLine").visible, "male je nemaju")
      s.otok.openPrs = [pr(1), pr(2)]; wait(60)
      verify(!findByName(big(s), "prLine").visible)
      gone(s)
    }
    function test_22_an_old_list_without_the_new_fields_looks_as_in_1_75_0() {
      var s = open([pr(1), pr(2, { kind: "prfail" }), pr(3, { kind: "prwait" })], { prsView: "rows" })
      var c = smalls(s)
      compare(c.map(function(x) { return x.word }), ["", "", ""])
      compare(c.map(function(x) { return x.sign }), ["\u{F05E1}", "\u{F015A}", "\u{F0150}"])
      compare(c.map(function(x) { return findByName(x, "prChecks").visible || findByName(x, "prRing").visible }), [true, true, true], "svaki redak ima znak provjera")
      gone(s)
    }
  }

  // ---------- C: the card "PR #530 ima sukob" ----------
  function prconf(n, over) {
    return Object.assign({ key: "prconf:https://github.com/damir/omarchy-otok/pull/" + n, kind: "prconf", app: "news", url: "https://github.com/damir/omarchy-otok/pull/" + n,
      title: "PR #" + n + " ima sukob", text: "Predane košare pokazuju samo radnikov dio", since: 0, made: Date.now() - 600000 }, over || {})
  }
  function words(item, out) {
    out = out || []
    if (!item) return out
    if (item.visible !== false && typeof item.text === "string" && item.text !== "") out.push(item.text)
    var k = item.children || []
    for (var i = 0; i < k.length; i++) words(k[i], out)
    return out
  }
  TestCase {
    name: "KarticaSukoba176"
    when: windowShown
    function init() { Style.reduceMotion = false }

    function test_c1_the_card_says_the_conflict_and_has_a_button_to_the_PR() {
      var s = service(), isl = island(s); s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prconf(530) }], prs: [] }); wait(900)
      compare(s.shown.k, "pr"); compare(s.hold, 7000)
      var c = isl.contentItem || isl
      var titles = find(c, "rowTitle").filter(function(t) { return t.visible })
      compare(titles.length, 1); compare(titles[0].text, "PR #530 ima sukob")
      verify(words(c).indexOf("Predane košare pokazuju samo radnikov dio") >= 0, "naslov PR-a")
      verify(words(c).indexOf("Otvori PR") >= 0, "gumb Otvori PR: " + words(c).join(" | "))
      verify(findByName(c, "rowMain").visible, "gumb je na kartici")
      var face = find(c, "rowFace")[0]
      compare(face.sign, "\u{F0026}", "trokut")
      verify(Qt.colorEqual(face.ink, s.ink(Commons.Color.urgent)), "crven znak")
      compare(find(c, "rowRing").filter(function(r) { return r.visible }).length, 0, "bez kvačice")
      isl.destroy(); s.destroy()
    }
    function test_c2_the_button_opens_the_PR_and_the_card_goes() {
      var s = service(), isl = island(s); s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prconf(530) }], prs: [] }); wait(900)
      var b = findByName(isl.contentItem || isl, "rowMain"); verify(b && b.visible)
      mouseClick(b, b.width / 2, b.height / 2); wait(300)
      verify(!s.shown, "kartica je otišla")
      isl.destroy(); s.destroy()
    }
    function test_c3_it_comes_once() {
      var s = service(), isl = island(s); s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prconf(530) }], prs: [] }); wait(900)
      verify(s.shown); s.close(); wait(700)
      verify(!s.shown)
      s.takeNews({ events: [], prs: [] }); wait(700)
      verify(!s.shown, "ne vraća se sama")
      isl.destroy(); s.destroy()
    }
    function test_c4_do_not_disturb_holds_it_back_and_it_comes_when_it_ends() {
      var s = service(), isl = island(s); s.hushed = true; s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prconf(530) }], prs: [] }); wait(700)
      verify(!s.shown, "utišano: nema kartice")
      s.hushed = false; wait(900)
      verify(s.shown && s.shown.k === "pr" && s.shown.jobs[0].kind === "prconf", "dolazi kad se utišavanje ugasi")
      isl.destroy(); s.destroy()
    }
    function test_c5_a_conflict_settled_while_the_card_waited_is_not_shown() {
      var s = service(), isl = island(s); s.hushed = true; s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: prconf(530) }], prs: [], open: [{ url: "https://github.com/damir/omarchy-otok/pull/530", kind: "prdone", conflict: true }] }); wait(700)
      s.takeNews({ events: [], prs: [], open: [{ url: "https://github.com/damir/omarchy-otok/pull/530", kind: "prdone", conflict: false }] }); wait(300)
      s.hushed = false; wait(900)
      verify(!s.shown, "sukob je riješen: nema vijesti")
      isl.destroy(); s.destroy()
    }
    function test_c5b_a_card_that_waited_is_not_shown_when_its_PR_is_not_on_the_list_any_more() {
      var s = service(), isl = island(s); s.hushed = true; s.at = "DP-1"
      var u = "https://github.com/damir/omarchy-otok/pull/530"
      s.takeNews({ events: [{ k: "pr", job: prconf(530) }], prs: [], open: [{ url: u, kind: "prdone", conflict: true }] }); wait(700)
      s.takeNews({ events: [], prs: [], open: [] }); wait(300)  // merged or closed meanwhile
      s.hushed = false; wait(900)
      verify(!s.shown, "PR je nestao s popisa: nema vijesti")
      isl.destroy(); s.destroy()
    }
    function test_c5c_a_new_conflict_comes_whatever_the_list_was_before() {
      var u = "https://github.com/damir/omarchy-otok/pull/530"
      var before = [[], [{ url: u, kind: "prdone", conflict: false }], [{ url: "https://github.com/damir/omarchy-otok/pull/1", kind: "prdone", conflict: true }]]
      for (var i = 0; i < before.length; i++) {
        var s = service(), isl = island(s); s.at = "DP-1"
        s.takeNews({ events: [], prs: [], open: before[i] }); wait(100)
        s.takeNews({ events: [{ k: "pr", job: prconf(530) }], prs: [], open: [{ url: u, kind: "prdone", conflict: true }] }); wait(900)
        verify(s.shown && s.shown.k === "pr" && s.shown.jobs[0].kind === "prconf", "nov sukob izlazi, popis prije: " + i)
        isl.destroy(); s.destroy()
      }
    }
    function test_c6_it_does_not_swallow_the_news_of_the_same_PR_nor_the_other_way() {
      var s = service(), isl = island(s); s.at = "DP-1"
      var fail = { key: "pr:https://github.com/damir/omarchy-otok/pull/530", kind: "prfail", app: "news", url: "https://github.com/damir/omarchy-otok/pull/530", title: "PR #530", text: "x", critical: true, since: 0 }
      s.takeNews({ events: [{ k: "pr", job: prconf(530) }, { k: "pr", job: fail }], prs: [fail] }); wait(900)
      compare(s.shown.jobs.map(function(j) { return j.kind }).sort(), ["prconf", "prfail"])
      isl.destroy(); s.destroy()
    }
  }
}
