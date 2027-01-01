import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Doing.js" as D
import "../src/Activities.js" as AC
import "izvor.js" as Izvor

// 1.78.0: testovi uživo (crta kartice, rezultat 6 s, zeleni prsten u piluli), podagenti (2/4, prsten, opis), poslovi koji još pomažu u redu kartica.
// Pravi Service, Island, Overview, ActivityCard, IslandRow, Doing, Rhythm; lažni samo gdje piše.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service(demo) {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = demo !== false
    return s
  }
  function island(svc) {
    testOtok = svc
    return Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
  }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function findByName(item, name) { var r = find(item, name); return r.length ? r[0] : null }
  function findAllByName(item, name) { return find(item, name) }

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
      property string todayView: "rows"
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
      property var mains: []
      property var openedPrs: []
      function openPr(j) { openedPrs = openedPrs.concat([j]) }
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
  function setup(props, rows) {
    var otok = mockOtokComp.createObject(root, props || {})
    var view = overviewComp.createObject(root, { otok: otok, rows: rows || [] })
    return { otok: otok, view: view, rows: rows || [] }
  }
  function gone(s) { s.view.destroy(); s.otok.destroy() }
  function cards(view) { return findAllByName(findByName(view, "strip"), "actCard").sort(function(a, b) { return a.x - b.x }) }
  function words(item, out) {
    out = out || []
    if (!item) return out
    if (item.visible !== false && typeof item.text === "string" && item.text !== "") out.push(item.text)
    var k = item.children || []
    for (var i = 0; i < k.length; i++) words(k[i], out)
    return out
  }
  function claude(i, over) {
    return { id: "c" + i, kind: "work", jobs: [Object.assign({ key: "cc:" + i, name: "Claude", app: "terminal", avatar: "", text: "otok 1.78.0 testovi " + i, said: "Zadnja riječ", since: Date.now() - 120000 }, over || {})] }
  }
  function job(i, over) { return claude(i, over).jobs[0] }
  // What watch.py says of the card now: the same job with `over` added (in the place of what it said before).
  function put(s, i, over) { var f = {}; f["c" + i] = { id: "c" + i, kind: "work", jobs: [Object.assign({}, s.rows[i].jobs[0], over)] }; s.view.fresh = f }
  function vis(item, name) { var x = findByName(item, name); return !!x && x.visible }
  function at(s, ms) { s.otok.now = s.t0 + ms }
  function start(over, n) {
    var rows = []
    for (var i = 0; i < (n || 1); i++) rows.push(claude(i, i === 0 ? over : {}))
    var s = setup({}, rows)
    s.t0 = s.otok.now = Date.now()
    s.view.live = true
    return s
  }
  readonly property color green: Qt.color("#3FB950")

  // ---- crta i brojke (čisto)

  TestCase {
    name: "Brojke178Js"
    function test_the_line_of_a_run_fills_slowly_at_the_end_and_never_gets_there() {
      var last = -1, early = D.testFill(10, 100) - D.testFill(0, 100), late = D.testFill(100, 100) - D.testFill(90, 100)
      for (var s = 0; s <= 1000; s += 5) {
        var f = D.testFill(s, 100)
        verify(f >= last, "ne ide natrag")
        verify(f < 1, "nikad do kraja: " + f)
        last = f
      }
      verify(D.testFill(100, 100) < 0.95 + 1e-9, "u očekivano vrijeme još nije gotovo")
      verify(D.testFill(100, 100) > 0.6, "ali je daleko: " + D.testFill(100, 100))
      verify(late < early, "pri kraju je sporije nego na početku")
      verify(D.testFill(100000, 100) < 1)
    }
    function test_without_an_expected_time_or_a_start_there_is_no_line() {
      compare(D.testFill(30, 0), 0)
      compare(D.testFill(-5, 100), 0)
      compare(D.testFill(NaN, 100), 0)
      compare(D.testFill(5, NaN), 0)
    }
    function test_testing_and_agents_are_read_only_when_they_make_sense() {
      compare(D.testingOf(null), null)
      compare(D.testingOf({ testing: null }), null)
      compare(D.testingOf({ testing: { since: "x", expect: 3 } }), null)
      compare(D.testingOf({ testing: { since: 5, expect: -1 } }).expect, 0, "nejasno trajanje je 0")
      compare(D.testingOf({ testing: { since: 5, expect: 40.5 } }).expect, 40.5)
      compare(D.agentsOf({ agents: null }), null)
      compare(D.agentsOf({ agents: { n: 0, done: 0 } }), null)
      compare(D.agentsOf({ agents: { n: 3, done: 3 } }), null, "svi gotovi: ništa za pokazati")
      compare(D.agentsOf({ agents: { n: 2, done: 5 } }), null)
      var a = D.agentsOf({ agents: { n: 4, done: 2, text: "" } })
      compare(a.n + "/" + a.done, "4/2")
    }
    function test_the_words_of_helpers_have_the_right_case() {
      compare(D.agentsWords({ n: 2, done: 0 }), "2 podagenta")
      compare(D.agentsWords({ n: 4, done: 1 }), "4 podagenta")
      compare(D.agentsWords({ n: 5, done: 1 }), "5 podagenata")
      compare(D.agentsWords({ n: 11, done: 1 }), "11 podagenata")
      compare(D.agentsWords({ n: 12, done: 1 }), "12 podagenata")
      compare(D.agentsWords({ n: 21, done: 1 }), "21 podagent")
      compare(D.agentsWords({ n: 23, done: 1 }), "23 podagenta")
      compare(D.agentsWords({ n: 1, done: 0, text: "Mjesta u kodu" }), "Mjesta u kodu", "jedan: njegov zadatak")
      compare(D.agentsWords({ n: 1, done: 0, text: "" }), "1 podagent")
    }
  }

  // ---- 1 i 2: testovi na kartici

  TestCase {
    name: "Testovi178"
    when: windowShown
    function init() { Style.reduceMotion = false }

    function test_1_the_line_fills_by_the_past_runs_and_never_reaches_the_end() {
      var s = start({ doing: "test", testing: { since: Date.now() - 20000, expect: 60 } })
      wait(60)
      var c = cards(s.view)[0], fill = findByName(c, "cardTestFill"), track = findByName(c, "cardTest")
      verify(track.visible && fill.visible, "crta testova")
      verify(!vis(c, "cardLight"), "svjetlo je ustupilo crti")
      verify(!vis(c, "cardSteps") && !vis(c, "cardStepBar"))
      at(s, 0); var w0 = fill.width
      at(s, 20000); var w1 = fill.width
      at(s, 60000); var w2 = fill.width
      at(s, 600000); var w3 = fill.width
      verify(w0 > 0 && w1 > w0 && w2 > w1, "raste s vremenom: " + [w0, w1, w2])
      verify(w3 >= w2 && w3 < track.width, "ni nakon deset puta duže ne dođe do kraja: " + w3 + " / " + track.width)
      compare(c.testFill, D.testFill((s.otok.now - (Date.now() - 20000)) / 1000, 60), "puni se po since i expect")
      gone(s)
    }
    function test_1_the_card_says_testovi_with_a_flask_and_the_sign_goes() {
      var s = start({ doing: "test", text: "Pokrećem testove", testing: { since: Date.now() - 5000, expect: 60 } })
      wait(60)
      var c = cards(s.view)[0]
      verify(vis(c, "cardTestMark"), "tikvica")
      compare(findByName(c, "cardTestMark").text, D.MARKS.test.glyph)
      compare(findByName(c, "cardDatum").text, "testovi")
      verify(!vis(c, "cardSign"), "znak desno je skriven dok testira")
      put(s, 0, { doing: "test", testing: null })
      wait(60)
      verify(!vis(c, "cardTestMark") && !vis(c, "cardTest"))
      compare(findByName(c, "cardTitle").text, "Pokrećem testove", "kao prije: naslov razgovora")
      verify(vis(c, "cardSign"), "znak se vraća")
      gone(s)
    }
    function test_1_without_a_known_time_the_light_stays_as_today() {
      var s = start({ doing: "test", testing: { since: Date.now() - 5000, expect: 0 } })
      wait(60)
      var c = cards(s.view)[0]
      verify(vis(c, "cardLight"), "današnje svjetlo")
      verify(!vis(c, "cardTestFill"))
      compare(findByName(c, "cardDatum").text, "testovi", "ali kaže da testira")
      gone(s)
      var t = start({ doing: "test", steps: { n: 2, of: 4, text: "x" }, testing: { since: Date.now() - 5000, expect: 0 } })
      wait(60)
      verify(vis(cards(t.view)[0], "cardSteps"), "koraci plana ostaju kao prije")
      gone(t)
    }
    function test_1_no_seconds_are_written() {
      var s = start({ doing: "test", testing: { since: Date.now() - 20000, expect: 60 } })
      wait(60)
      var c = cards(s.view)[0]
      at(s, 30000)
      words(c).concat([c.tipText]).forEach(function(t) { verify(!/\d\s*(s|sek|sekund\w*)\b/i.test(t), "sekunde u: " + t) })
      gone(s)
    }

    function test_2_the_result_stands_6_seconds_green_with_a_check() {
      var s = start({ doing: "test", text: "Pokrećem testove" })
      wait(60)
      var c = cards(s.view)[0]
      verify(!vis(c, "cardResultLine"))
      put(s, 0, { result: { ok: true, text: "1035 prolazi", at: s.t0 - 500 } })
      wait(60)
      verify(vis(c, "cardResultLine"), "puna crta")
      compare(String(findByName(c, "cardResultLine").color), String(s.otok.ink(green)))
      verify(vis(c, "cardResultWash"), "zeleni prijelaz kartice")
      compare(findByName(c, "cardDatum").text, "1035 prolazi")
      verify(vis(c, "cardResultMark"), "kvačica")
      compare(findByName(c, "cardResultMark").kind, "done")
      verify(!vis(c, "cardSign") && !vis(c, "cardLight") && !vis(c, "cardTest"))
      at(s, 5900)
      verify(vis(c, "cardResultLine"), "još stoji")
      at(s, 6100)
      verify(!vis(c, "cardResultLine") && !vis(c, "cardResultMark") && !vis(c, "cardResultWash"), "nakon 6 s nestaje")
      compare(findByName(c, "cardTitle").text, "Pokrećem testove")
      verify(vis(c, "cardLight") && vis(c, "cardSign"), "opet ono što agent radi")
      gone(s)
    }
    function test_2_a_failed_run_is_red_with_a_cross() {
      var s = start({ doing: "test" })
      wait(60)
      var c = cards(s.view)[0]
      put(s, 0, { result: { ok: false, text: "2 padaju", at: s.t0 } })
      wait(60)
      compare(findByName(c, "cardDatum").text, "2 padaju")
      compare(String(findByName(c, "cardResultLine").color), String(s.otok.ink(Commons.Color.urgent)))
      compare(findByName(c, "cardResultMark").kind, "error")
      verify(vis(c, "cardResultWash"))
      gone(s)
    }
    function test_2_the_result_stands_though_watch_py_takes_it_away() {
      var s = start({ doing: "test" })
      wait(60)
      var c = cards(s.view)[0]
      put(s, 0, { result: { ok: true, text: "12 prolazi", at: s.t0 } })
      wait(60)
      verify(vis(c, "cardResultLine"))
      at(s, 3000)
      put(s, 0, { result: null })  // watch.py sends it only while it is young
      wait(60)
      verify(vis(c, "cardResultLine"), "ostaje do 6 s od prvog viđenja")
      compare(findByName(c, "cardDatum").text, "12 prolazi")
      at(s, 6200)
      verify(!vis(c, "cardResultLine"))
      gone(s)
    }
    function test_2_the_same_result_is_not_shown_twice_a_new_one_is() {
      var s = start({ doing: "test" })
      wait(60)
      var c = cards(s.view)[0], r1 = { ok: true, text: "12 prolazi", at: s.t0 }
      put(s, 0, { result: r1 }); wait(60)
      verify(vis(c, "cardResultLine"))
      at(s, 6500)
      verify(!vis(c, "cardResultLine"))
      put(s, 0, { result: Object.assign({}, r1), x: 1 }); wait(60)  // watch.py still sends it (8 s)
      verify(!vis(c, "cardResultLine"), "isti at nema drugi put")
      at(s, 7000)
      verify(!vis(c, "cardResultLine"))
      put(s, 0, { result: { ok: false, text: "1 pada", at: s.t0 + 7000 } }); wait(60)
      verify(vis(c, "cardResultLine"), "nov rezultat se pokazuje")
      compare(findByName(c, "cardDatum").text, "1 pada")
      gone(s)
    }
    function test_2_a_new_run_or_a_new_result_replaces_it_at_once() {
      var s = start({ doing: "test" })
      wait(60)
      var c = cards(s.view)[0]
      put(s, 0, { result: { ok: true, text: "12 prolazi", at: s.t0 } }); wait(60)
      verify(vis(c, "cardResultLine"))
      at(s, 2000)
      put(s, 0, { result: null, testing: { since: s.t0 + 1500, expect: 30 } }); wait(60)
      verify(!vis(c, "cardResultLine") && !vis(c, "cardResultMark"), "novo pokretanje odmah miče rezultat")
      verify(vis(c, "cardTestFill"), "crta ide iznova")
      put(s, 0, { testing: null, result: { ok: false, text: "3 padaju", at: s.t0 + 2500 } }); wait(60)
      compare(findByName(c, "cardDatum").text, "3 padaju", "novi rezultat zamjenjuje stari")
      gone(s)
    }
    function test_2_a_result_first_seen_late_stands_6_seconds_from_the_first_sight() {
      var s = start({ doing: "test" })
      wait(60)
      var c = cards(s.view)[0]
      at(s, 7000)
      put(s, 0, { result: { ok: true, text: "5 prolazi", at: s.t0 + 2000 } }); wait(60)  // it is 5 s old
      verify(vis(c, "cardResultLine"))
      at(s, 12900); verify(vis(c, "cardResultLine"), "5,9 s od prvog viđenja")
      at(s, 13100); verify(!vis(c, "cardResultLine"))
      gone(s)
    }
    // ---- pregled: sat otoka tiktaka samo dok se gleda, pa je pri otvaranju star
    function test_12_a_result_seen_while_the_clock_was_old_stands_6_seconds_from_the_real_sight() {
      var s = start({ doing: "test", text: "Pokrećem testove" })
      wait(60)
      var c = cards(s.view)[0]
      s.otok.now = Date.now() - 3000  // the overview was opened 3 s after the result: the clock did not run
      put(s, 0, { result: { ok: true, text: "5 prolazi", at: Date.now() - 1000 } }); wait(60)
      verify(vis(c, "cardResultLine"), "vidi se")
      wait(3900); s.otok.now = Date.now()
      verify(vis(c, "cardResultLine"), "4 s od prikaza: još stoji (sa starim satom bi već otišlo)")
      wait(2300); s.otok.now = Date.now()
      verify(!vis(c, "cardResultLine"), "6,2 s od prikaza: ne stoji duže")
      gone(s)
    }
    function test_12_the_line_of_a_run_is_by_the_real_time_when_the_clock_is_old() {
      var s = start({ doing: "test", testing: { since: Date.now() - 20000, expect: 60 } })
      s.otok.now = Date.now() - 600000  // the clock stood still for ten minutes
      wait(60)
      var c = cards(s.view)[0]
      verify(Math.abs(c.testFill - D.testFill(20, 60)) < 0.03, "puna crta kao za 20 s, ne nula: " + c.testFill)
      gone(s)
    }
    function test_2_the_result_is_the_line_over_everything_else() {
      var s = start({ doing: "write", steps: { n: 2, of: 4, text: "x" }, agents: { n: 3, done: 1, text: "" }, testing: { since: Date.now() - 5000, expect: 60 } })
      wait(60)
      var c = cards(s.view)[0]
      verify(vis(c, "cardTestFill"))
      put(s, 0, { result: { ok: true, text: "9 prolazi", at: s.t0 }, testing: null }); wait(60)
      verify(vis(c, "cardResultLine") && !vis(c, "cardParts") && !vis(c, "cardSteps") && !vis(c, "cardLight"))
      gone(s)
    }
  }

  // ---- 3 i 4: podagenti

  TestCase {
    name: "Podagenti178"
    when: windowShown
    function init() { Style.reduceMotion = false }

    function test_3_several_helpers_are_a_number_a_count_and_parts_of_the_line() {
      var s = start({ doing: "write", steps: { n: 2, of: 6, text: "x" }, agents: { n: 4, done: 2, text: "" } })
      wait(60)
      var c = cards(s.view)
      verify(vis(c[0], "cardAgentsText"))
      compare(findByName(c[0], "cardAgentsText").text, "2/4", "bez razmaka")
      compare(findByName(c[0], "cardDatum").text, "4 podagenta")
      verify(!vis(c[0], "cardStepsText"), "2/4 je u mjestu koraka")
      verify(!vis(c[0], "cardSign"), "znak je skriven dok rade podagenti")
      verify(!vis(c[0], "cardSteps") && !vis(c[0], "cardLight"), "dijelovi zamjenjuju korake")
      var parts = find(c[0], "cardPart")
      compare(parts.length, 4)
      compare(parts.map(function(p) { return p.state }).join(), "done,done,next,next")
      verify(!vis(c[0], "cardAgentRing"))
      put(s, 0, { agents: { n: 4, done: 3, text: "" } }); wait(60)
      compare(findByName(c[0], "cardAgentsText").text, "3/4")
      compare(find(c[0], "cardPart").map(function(p) { return p.state }).join(), "done,done,done,next")
      gone(s)
    }
    function test_3_one_helper_is_a_ring_and_its_task() {
      var s = start({ doing: "read", agents: { n: 1, done: 0, text: "Mjesta u kodu" } })
      wait(60)
      var c = cards(s.view)[0]
      verify(vis(c, "cardAgentRing"), "prsten")
      verify(!vis(c, "cardAgentsText"), "bez 1/1")
      compare(findByName(c, "cardDatum").text, "Mjesta u kodu")
      verify(!vis(c, "cardSign"))
      compare(find(c, "cardPart").length, 0, "jedan nema dijelova")
      verify(vis(c, "cardLight"), "crta je kao prije: svjetlo")
      gone(s)
    }
    function test_3_without_helpers_nothing_changes() {
      var s = start({ doing: "write", steps: { n: 2, of: 6, text: "x" }, agents: null })
      wait(60)
      var c = cards(s.view)[0]
      verify(vis(c, "cardStepsText") && vis(c, "cardSign") && vis(c, "cardSteps"))
      verify(!vis(c, "cardAgentsText") && !vis(c, "cardAgentRing") && !vis(c, "cardParts"))
      compare(findByName(c, "cardTitle").text, "otok 1.78.0 testovi 0")
      gone(s)
    }
    function test_3_helpers_that_have_all_ended_are_gone_from_the_card() {
      var s = start({ doing: "write", agents: { n: 3, done: 1, text: "" } })
      wait(60)
      var c = cards(s.view)[0]
      verify(vis(c, "cardAgentsText"))
      put(s, 0, { agents: null }); wait(60)
      verify(!vis(c, "cardAgentsText") && !vis(c, "cardParts"))
      verify(vis(c, "cardSign"), "znak se vraća")
      gone(s)
    }
    function test_4_tests_and_helpers_together_the_line_is_the_tests_and_the_count_stays() {
      var s = start({ doing: "test", agents: { n: 4, done: 2, text: "" }, testing: { since: Date.now() - 10000, expect: 60 } })
      wait(60)
      var c = cards(s.view)[0]
      verify(vis(c, "cardTestFill"), "donja crta pripada testovima")
      verify(!vis(c, "cardParts"), "bez dijelova podagenata")
      compare(findByName(c, "cardAgentsText").text, "2/4", "brojka ostaje")
      compare(findByName(c, "cardDatum").text, "testovi")
      verify(!vis(c, "cardSign"))
      put(s, 0, { testing: { since: Date.now() - 10000, expect: 0 } }); wait(60)
      verify(!vis(c, "cardTestFill") && vis(c, "cardParts"), "testovi bez crte: dijelovi podagenata")
      gone(s)
    }
    function test_3_the_ring_turns_only_when_it_is_seen() {
      var s = start({ doing: "read", agents: { n: 1, done: 0, text: "Mjesta u kodu" } })
      wait(60)
      var ring = findByName(cards(s.view)[0], "cardAgentRing")
      verify(ring.live, "pregled je otvoren")
      s.view.live = false
      verify(!ring.live, "pregled nije na ekranu")
      gone(s)
    }
    function test_3_an_ended_card_keeps_its_words_but_shows_nothing_of_it() {
      var s = start({ doing: "write", agents: { n: 3, done: 1, text: "" } })
      wait(60)
      var c = cards(s.view)[0]
      s.view.fresh = {}
      s.view.rows = []
      wait(100)
      verify(!vis(c, "cardAgentsText") && !vis(c, "cardResultLine") && !vis(c, "cardParts") && !vis(c, "cardTestFill"))
      gone(s)
    }
  }

  // ---- redak malog popisa, pilula

  TestCase {
    name: "Pilula178"
    when: windowShown
    function init() { Style.reduceMotion = false }

    function test_5_the_pill_has_a_green_ring_while_the_agent_runs_tests() {
      var s = service()
      var t = s.rhythm({ k: "work", alarm: "" }, { tone: "#123456", job: { testing: { since: 1, expect: 0 } } }, null)
      compare(t.kind, "test")
      compare(String(t.tone), String(Qt.color("#3FB950")))
      compare(s.rhythm({ k: "work", alarm: "" }, { tone: "#123456", job: { testing: null } }, null).kind, "work")
      compare(s.rhythm({ k: "work", alarm: "" }, { tone: "#123456", job: {} }, null).kind, "work")
      compare(s.rhythm({ k: "wait", alarm: "a" }, { job: { kind: "need", testing: { since: 1, expect: 0 } } }, null).kind, "ask", "pitanje je važnije")
      compare(s.rhythm({ k: "wait", alarm: "a" }, { job: { kind: "error", testing: { since: 1, expect: 0 } } }, null).kind, "error")
      compare(s.rhythm({ k: "idle", alarm: "" }, {}, { id: "done:x" }).kind, "done")
      s.destroy()
    }
    function test_5_the_pill_of_a_running_test_has_the_ring_and_nothing_else_new() {
      var s = service()
      s.active = [job(0, { doing: "test", testing: { since: Date.now() - 5000, expect: 40 } })]
      compare(s.face.rhythm, "test")
      compare(s.face.more, 0)
      verify(!s.face.second)
      s.active = [job(0, { doing: "write", agents: { n: 3, done: 1, text: "" } })]
      compare(s.face.rhythm, "work", "podagenti ne mijenjaju pilulu")
      s.destroy()
    }
    function test_5_the_ring_of_the_rhythm_turns_only_while_it_is_seen() {
      var r = createTemporaryObject(rhythmComp, root, { kind: "test", tint: "#3FB950", live: true })
      verify(r.width > 0)
      var ring = findByName(r, "rhythmTest")
      verify(ring.visible)
      verify(ring.live)
      r.live = false
      verify(!ring.live)
      r.kind = "work"
      verify(!ring.visible)
    }
    Component { id: rhythmComp; Rhythm {} }

    function test_6_the_row_of_the_small_list_has_the_count_or_the_ring_in_place_of_steps_and_sign() {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.active = [job(0, { doing: "write", steps: { n: 2, of: 6, text: "x" }, agents: { n: 4, done: 2, text: "" } })]
      // The card of rows is the one the mouse brings (a left click opens drops since 1.115.0).
      s.looking = true
      s.lookJob = { key: "" }
      s.open("list", [], "DP-1")
      wait(300)
      var t = find(isl, "rowAgentsText").filter(function(x) { return x.visible })
      compare(t.length, 1)
      compare(t[0].text, "2/4")
      compare(find(isl, "rowStepsText").filter(function(x) { return x.visible }).length, 0)
      compare(find(isl, "rowSign").filter(function(x) { return x.visible }).length, 0)
      s.active = [job(0, { doing: "write", agents: { n: 1, done: 0, text: "Mjesta u kodu" } })]
      wait(200)
      compare(find(isl, "rowAgentRing").filter(function(x) { return x.visible }).length, 1)
      compare(find(isl, "rowAgentsText").filter(function(x) { return x.visible }).length, 0)
      isl.destroy(); s.destroy()
    }
  }

  // ---- 7: poslovi koji još pomažu, samo u redu kartica velikog pregleda

  TestCase {
    name: "Pomagaci178"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function opened(active, helping) {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.active = active
      s.helping = helping
      s.toggleAll("DP-1")
      wait(1500)
      return { s: s, isl: isl }
    }
    function close(x) { x.isl.destroy(); x.s.destroy() }
    function actCards(x) { return find(x.isl, "actCard") }

    function test_7_a_session_that_answered_while_its_helpers_work_has_a_card_in_the_big_overview() {
      var x = opened([], [job(0, { agents: { n: 3, done: 1, text: "" } })])
      compare(actCards(x).length, 1)
      compare(findByName(actCards(x)[0], "cardAgentsText").text, "1/3")
      close(x)
    }
    function test_7_it_is_not_counted_as_working_anywhere() {
      var x = opened([], [job(0, { agents: { n: 3, done: 1, text: "" } })])
      compare(x.s.busy.length, 0)
      compare(x.s.active.length, 0)
      verify(x.s.face.idle, "pilula je mirna")
      compare(x.s.lines.k, "idle")
      verify(!x.s.listHeld(), "mala kartica ne postoji zbog njih")
      close(x)
    }
    function test_7_the_same_session_never_gives_two_cards() {
      var j = job(0, { agents: { n: 3, done: 1, text: "" } })
      var x = opened([j], [Object.assign({}, j)])
      compare(actCards(x).length, 1)
      close(x)
    }
    function test_7_it_is_one_of_three_cards_and_the_rest_is_plus_n() {
      var x = opened([job(0), job(1), job(2)], [job(3, { agents: { n: 2, done: 0, text: "" } })])
      compare(actCards(x).length, 3, "najviše 3 kartice")
      verify(findByName(x.isl, "actMore") && findByName(x.isl, "actMore").visible, "+N")
      close(x)
      var y = opened([job(0), job(1)], [job(3, { agents: { n: 2, done: 0, text: "" } })])
      compare(actCards(y).length, 3)
      close(y)
    }
    function test_7_it_goes_when_its_helpers_end_and_gives_no_done_card() {
      var x = opened([], [job(0, { agents: { n: 2, done: 1, text: "" } })])
      compare(actCards(x).length, 1)
      x.s.helping = []
      wait(400)
      compare(actCards(x).length, 0)
      compare(x.s.doneToday.length, 0)
      close(x)
    }
    function test_7_watch_py_exit_empties_it() {
      var x = opened([], [job(0, { agents: { n: 2, done: 1, text: "" } })])
      x.s.helping = []
      compare(x.s.helpers.length, 0)
      close(x)
    }
  }

  // ---- B2: podloga rezultata, križić, main nakon spajanja

  function mainRow(n, done, total, over) {
    return Object.assign({ key: "main:damir/otok" + (n === 530 ? "" : n), number: n, repo: "otok", title: "Naslov " + n, url: "https://github.com/damir/otok/pull/" + n,
      done: done, total: total, since: Date.now() - 60000 }, over || {})
  }
  function mainJob(kind, n, over) {
    var bad = kind === "mainfail"
    return Object.assign({ key: kind + ":damir/otok", app: "news", kind: kind, url: "https://github.com/damir/otok/pull/" + n, title: "#" + n + " u mainu",
      text: bad ? "pala: shard 2/4" : "sve prolazi", critical: bad, number: n, repo: "otok", since: Date.now() - 60000, made: Date.now() - 90000 }, over || {})
  }

  TestCase {
    name: "RezultatKartice178"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function test_8_the_wash_of_a_result_lies_under_the_icon_and_the_words() {
      var s = start({ doing: "test" })
      wait(60)
      var c = cards(s.view)[0]
      put(s, 0, { result: { ok: true, text: "1035 prolazi", at: s.t0 } })
      wait(60)
      var wash = findByName(c, "cardResultWash"), icon = findByName(c, "cardIcon"), kids = wash.parent.children
      compare(icon.parent, wash.parent)
      verify(kids.indexOf(wash) >= 0 && kids.indexOf(wash) < kids.indexOf(icon), "podloga je ispod ikone")
      verify(kids.indexOf(wash) < kids.indexOf(findByName(c, "cardTitle").parent), "i ispod teksta")
      verify(kids.indexOf(findByName(c, "cardResultMark")) > kids.indexOf(icon), "znak je iznad")
      gone(s)
    }
    function test_8_a_red_result_has_a_cross_not_an_exclamation_and_only_on_this_card() {
      var s = start({ doing: "test" })
      wait(60)
      var c = cards(s.view)[0]
      put(s, 0, { result: { ok: false, text: "2 padaju", at: s.t0 } })
      wait(60)
      var mark = findByName(c, "cardResultMark")
      compare(mark.kind, "error")
      verify(mark.cross === true, "križić")
      verify(vis(mark, "ringCross"))
      var shown = words(mark)
      compare(shown.indexOf("\u{F05D6}"), -1, "uskličnika nema")
      gone(s)
      var r = Qt.createQmlObject('import QtQuick; import "../src"; Ring { kind: "error"; width: 26 }', root, "ring.qml")
      verify(r.cross === false, "drugdje ostaje uskličnik")
      verify(!vis(r, "ringCross"))
      r.destroy()
    }
    function test_8_a_green_result_keeps_its_check() {
      var s = start({ doing: "test" })
      wait(60)
      var c = cards(s.view)[0]
      put(s, 0, { result: { ok: true, text: "ok", at: s.t0 } })
      wait(60)
      var mark = findByName(c, "cardResultMark")
      compare(mark.kind, "done")
      verify(!vis(mark, "ringCross"))
      gone(s)
    }
  }

  TestCase {
    name: "MainRed178"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function withMain(mains, rows, film) {
      var s = setup({}, rows || [])
      s.otok.now = Date.now()
      if (film) s.otok.setFilm(0, film)
      s.otok.mains = mains
      s.view.live = true
      wait(80)
      return s
    }
    function test_9_collect_puts_the_main_after_the_agents_and_before_the_reminders() {
      var a = AC.collect({ rec: true, music: true, works: [{ id: "x", app: "terminal" }], mains: [{ key: "main:o/r" }], reminders: [{ timer: 7 }] })
      compare(a.map(function(x) { return x.kind }), ["rec", "music", "agent", "main", "reminder"])
      compare(a[3].id, "main:o/r")
      compare(AC.collect({ works: [], reminders: [] }).length, 0)
      compare(AC.collect({ mains: null }).length, 0, "bez popisa nema ni kartice")
    }
    function test_9_the_card_says_the_pr_the_word_checks_the_count_and_a_purple_line() {
      var s = withMain([mainRow(530, 4, 6)])
      var c = cards(s.view)
      compare(c.length, 1)
      compare(c[0].act.kind, "main")
      compare(findByName(c[0], "cardTitle").text, "#530 u mainu")
      compare(findByName(c[0], "cardDatum").text, "provjere")
      compare(findByName(c[0], "cardMainCount").text, "4/6")
      var fill = findByName(c[0], "cardFill")
      verify(fill.visible)
      fuzzyCompare(fill.width / findByName(c[0], "cardTrack").width, 4 / 6, 0.01)
      compare(String(fill.color), String(s.otok.light ? "#6d4ac8" : "#a78bfa"))
      verify(!vis(c[0], "cardLight") && !vis(c[0], "cardStop") && !vis(c[0], "cardDrop") && !vis(c[0], "cardSign"), "ništa se ne vrti i nema gumba")
      gone(s)
    }
    function test_9_the_count_goes_on_while_the_card_stays_the_same() {
      var s = withMain([mainRow(530, 1, 6)])
      var card = cards(s.view)[0]
      s.otok.mains = [mainRow(530, 5, 6)]
      wait(60)
      compare(cards(s.view)[0], card, "ista kartica")
      compare(findByName(card, "cardMainCount").text, "5/6")
      gone(s)
    }
    function test_9_the_card_goes_when_the_tracking_ends() {
      var s = withMain([mainRow(530, 4, 6)])
      s.otok.mains = []
      wait(400)
      compare(cards(s.view).length, 0)
      gone(s)
    }
    function test_9_the_order_is_agents_then_main_then_reminders_three_at_most_and_the_rest_is_plus_n() {
      var s = withMain([mainRow(530, 4, 6)], [claude(0)], [{ timer: 1, label: "Čaj", at: Date.now() + 600000, part: 30 }])
      compare(cards(s.view).map(function(c) { return c.act.kind }), ["agent", "main", "reminder"])
      gone(s)
      var t = withMain([mainRow(530, 4, 6), mainRow(531, 1, 2)], [claude(0), claude(1)], [{ timer: 1, label: "Čaj", at: Date.now() + 600000, part: 30 }])
      compare(cards(t.view).map(function(c) { return c.act.kind }), ["agent", "agent", "main"], "najviše 3")
      verify(vis(t.view, "actMore"))
      compare(findByName(t.view, "actMore").parent.restText.split("\n").length, 2)
      gone(t)
    }
    function test_9_a_click_opens_the_pr() {
      var s = withMain([mainRow(530, 4, 6)])
      var c = cards(s.view)[0]
      mouseClick(findByName(c, "cardOpen"))
      compare(s.otok.openedPrs.length, 1)
      compare(s.otok.openedPrs[0].url, "https://github.com/damir/otok/pull/530")
      gone(s)
    }
    function test_9_strange_data_does_not_break_the_card() {
      var s = withMain([mainRow(530, 9, 3)])
      var card = cards(s.view)[0]
      compare(findByName(card, "cardMainCount").text, "3/3", "gotovih nikad više od svih")
      s.otok.mains = [mainRow(530, -2, 0)]
      wait(60)
      compare(findByName(card, "cardMainCount").text, "0/0")
      fuzzyCompare(findByName(card, "cardFill").width, 0, 0.5)
      s.otok.mains = [{ key: "main:x/y" }]
      wait(60)
      verify(cards(s.view).length <= 1)
      gone(s)
    }
    function test_9_service_keeps_only_well_formed_main_rows_and_the_pill_does_not_change() {
      var s = service()
      s.takeNews({ main: [mainRow(530, 4, 6), null, 5, "x", { key: 3 }, { key: "main:a/b" }, mainRow(531, 1, 2, { key: "main:damir/other" })], prs: [] })
      compare(s.mains.map(function(m) { return m.key }), ["main:damir/otok", "main:damir/other"])
      verify(s.face.idle, "pilula je mirna")
      compare(s.lines.k, "idle")
      verify(!s.listHeld() && !s.shown, "ispod sata ništa ne iskače")
      s.takeNews({ main: "nije popis", prs: [] })
      compare(s.mains.length, 0)
      s.takeNews({ prs: [] })
      compare(s.mains.length, 0, "stari ispis bez ključa")
      s.destroy()
    }
    function test_9_the_main_card_is_in_the_overview_row_of_the_real_service() {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.takeNews({ main: [mainRow(530, 4, 6)], prs: [] })
      s.toggleAll("DP-1")
      wait(1500)
      var c = find(isl, "actCard")
      compare(c.length, 1)
      compare(findByName(c[0], "cardTitle").text, "#530 u mainu")
      isl.destroy(); s.destroy()
    }
  }

  TestCase {
    name: "MainDogadaj178"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function open(events) {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.takeNews({ events: events, prs: [] })
      wait(900)
      return { s: s, isl: isl }
    }
    function close(x) { x.isl.destroy(); x.s.destroy() }
    function rowsOf(x) { return find(x.isl.contentItem || x.isl, "rowTitle").filter(function(t) { return t.visible }) }
    function test_10_the_green_card_says_all_pass_with_a_check() {
      var x = open([{ k: "pr", job: mainJob("mainok", 530) }])
      compare(x.s.shown.k, "pr")
      compare(x.s.hold, 7000)
      var t = rowsOf(x)
      compare(t.length, 1)
      compare(t[0].text, "#530 u mainu")
      compare(find(x.isl.contentItem || x.isl, "rowLine").filter(function(l) { return l.visible })[0].text, "sve prolazi")
      var ring = marks(x, "faceMark")
      compare(ring.length, 1)
      compare(ring[0].kind, "done")
      verify(!x.isl.alarm, "nije crvena")
      close(x)
    }
    function test_10_the_red_card_names_the_check_is_red_and_holds_longer() {
      var x = open([{ k: "pr", job: mainJob("mainfail", 530) }])
      compare(x.s.shown.k, "pr")
      compare(x.s.hold, 10000)
      compare(find(x.isl.contentItem || x.isl, "rowLine").filter(function(l) { return l.visible })[0].text, "pala: shard 2/4")
      compare(marks(x, "faceMark")[0].kind, "error")
      verify(x.isl.alarm, "crvena kartica")
      close(x)
    }
    function test_10_a_failure_leads_when_several_come_at_once() {
      var x = open([{ k: "pr", job: mainJob("mainok", 530) }, { k: "pr", job: mainJob("mainfail", 12, { key: "mainfail:damir/other", repo: "other" }) }])
      compare(x.isl.rows.map(function(r) { return r.kind }), ["mainfail", "mainok"])
      close(x)
    }
    function test_10_do_not_disturb_holds_it_back_and_it_comes_once() {
      var s = service(), isl = island(s); s.hushed = true; s.at = "DP-1"
      s.takeNews({ events: [{ k: "pr", job: mainJob("mainfail", 530) }], prs: [] }); wait(700)
      verify(!s.shown, "utišano: nema kartice")
      s.hushed = false; wait(900)
      verify(s.shown && s.shown.k === "pr" && s.shown.jobs[0].kind === "mainfail")
      s.close(); wait(700)
      verify(!s.shown, "samo jednom")
      isl.destroy(); s.destroy()
    }
    function test_10_a_click_closes_the_card_and_only_safe_addresses_open() {
      var x = open([{ k: "pr", job: mainJob("mainfail", 530) }])
      x.s.openJob(x.s.shown.jobs[0])
      wait(50)
      verify(!x.s.shown)
      verify(x.s.prUrlOk(mainJob("mainok", 530)), "PR")
      verify(x.s.prUrlOk(mainJob("mainfail", 530, { url: "https://github.com/damir/otok/actions/runs/123/job/456" })), "provjera na GitHubu")
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "https://ci.example.com/b/1" })), "provjera drugdje: ne")
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "https://github.com.evil.com/a" })), "ne nalik github.com")
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "https://github.com@evil.com/a" })), "ne korisnik")
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "https://github.com:8443/a" })), "ne port")
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "https://gist.github.com/a" })), "ne poddomena")
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "http://ci.example.com/b/1" })), "ne http")
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "file:///etc/passwd" })))
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "https://x.com/a b" })))
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "" })))
      verify(!x.s.prUrlOk(mainJob("mainfail", 530, { url: "https://github.com/-x" + "a".repeat(600) })), "predugačak")
      verify(!x.s.prUrlOk({ kind: "prnew", url: "https://ci.example.com/b/1" }), "obični PR samo pull adresa")
      close(x)
    }
    function marks(x, name) { return find(x.isl.contentItem || x.isl, name).filter(function(r) { return r.visible }) }
    function test_10_a_green_card_alone_has_a_green_wash_a_check_in_the_tile_and_a_full_line() {
      var x = open([{ k: "pr", job: mainJob("mainok", 530) }])
      var wash = marks(x, "rowResultWash"), line = marks(x, "rowResultLine"), mark = marks(x, "faceMark")
      compare(wash.length, 1); compare(line.length, 1); compare(mark.length, 1)
      compare(mark[0].kind, "done")
      verify(mark[0].cross === true)
      compare(String(mark[0].tint), String(x.s.ink(Qt.color("#3FB950"))))
      compare(String(line[0].color), String(x.s.ink(Qt.color("#3FB950"))))
      compare(marks(x, "rowRing").length, 0, "desno nema ponovljenog znaka")
      verify(wash[0].width > 0 && line[0].height > 0)
      close(x)
    }
    function test_10_a_red_card_alone_has_a_red_wash_a_cross_and_a_red_line() {
      var x = open([{ k: "pr", job: mainJob("mainfail", 530) }])
      var line = marks(x, "rowResultLine"), mark = marks(x, "faceMark")
      compare(marks(x, "rowResultWash").length, 1)
      compare(mark.length, 1)
      compare(mark[0].kind, "error")
      verify(mark[0].cross === true)
      compare(String(mark[0].tint), String(x.s.ink(Commons.Color.urgent)))
      compare(String(line[0].color), String(x.s.ink(Commons.Color.urgent)))
      compare(marks(x, "rowRing").length, 0)
      close(x)
    }
    function test_10_with_other_rows_the_wash_is_not_drawn_and_the_old_look_stays() {
      var x = open([{ k: "pr", job: mainJob("mainok", 530) }, { k: "pr", job: mainJob("mainfail", 12, { key: "mainfail:damir/other", repo: "other" }) }])
      compare(x.isl.rows.length, 2)
      compare(marks(x, "rowResultWash").length, 0)
      compare(marks(x, "rowResultLine").length, 0)
      compare(marks(x, "faceMark").length, 0)
      compare(marks(x, "rowRing").length, 2)
      close(x)
    }
    function test_10_other_pull_request_cards_have_no_wash() {
      var x = open([{ k: "pr", job: { key: "prfail:a", app: "news", kind: "prfail", url: "https://github.com/damir/otok/pull/7", title: "Naslov", text: "pala", critical: true, number: 7, repo: "otok", since: Date.now() } }])
      compare(marks(x, "rowResultWash").length, 0)
      compare(marks(x, "faceMark").length, 0)
      compare(marks(x, "rowRing").length, 1)
      close(x)
    }
    function test_10_a_broken_event_does_not_break_the_card() {
      var x = open([{ k: "pr", job: { key: "mainok:x", kind: "mainok", app: "news" } }])
      verify(x.isl, "ostaje živ")
      x.s.takeNews({ events: [{ k: "pr", job: { key: "mainfail:y", kind: "mainfail", critical: true, url: 5, text: null, title: null } }], prs: [] })
      wait(900)
      verify(x.isl)
      close(x)
    }
    // ---- pregled: što je čekalo (Ne ometaj, zaključan zaslon) pa više nije vijest
    function queued(events) {
      var s = service(), isl = island(s)
      s.hushed = true; s.at = "DP-1"
      s.takeNews({ events: events, prs: [] }); wait(700)
      verify(!s.shown, "utišano: nema kartice")
      s.hushed = false; wait(900)
      return { s: s, isl: isl }
    }
    function test_11_a_green_main_that_waited_over_an_hour_is_no_news_but_a_fresh_one_is() {
      var old = queued([{ k: "pr", job: mainJob("mainok", 530, { made: Date.now() - 2 * 3600000 }) }])
      verify(!old.s.shown, "zeleno koje je čekalo preko sat vremena otpada")
      close(old)
      var fresh = queued([{ k: "pr", job: mainJob("mainok", 530, { made: Date.now() - 50 * 60000 }) }])
      verify(fresh.s.shown && fresh.s.shown.jobs[0].kind === "mainok", "ono od 50 minuta još dolazi")
      close(fresh)
    }
    function test_11_a_red_main_waits_however_long() {
      var x = queued([{ k: "pr", job: mainJob("mainfail", 530, { made: Date.now() - 5 * 3600000 }) }])
      verify(x.s.shown && x.s.shown.jobs[0].kind === "mainfail", "crveno ne nestaje")
      close(x)
    }
    function test_11_a_red_main_gives_way_to_a_newer_green_one_of_the_same_repository_only() {
      var x = queued([{ k: "pr", job: mainJob("mainfail", 529, { made: Date.now() - 3 * 3600000 }) }, { k: "pr", job: mainJob("mainok", 530, { made: Date.now() - 600000 }) }])
      verify(x.s.shown, "dolazi zeleno")
      compare(x.s.shown.jobs.map(function(j) { return j.kind }), ["mainok"], "staro crveno otpada")
      close(x)
      var y = queued([{ k: "pr", job: mainJob("mainfail", 529, { made: Date.now() - 3 * 3600000, key: "mainfail:damir/drugi", repo: "drugi" }) },
                      { k: "pr", job: mainJob("mainok", 530, { made: Date.now() - 600000 }) }])
      compare(y.s.shown.jobs.map(function(j) { return j.kind }).sort(), ["mainfail", "mainok"], "drugi repozitorij ne otpada")
      close(y)
      var z = queued([{ k: "pr", job: mainJob("mainfail", 531, { made: Date.now() - 600000 }) }, { k: "pr", job: mainJob("mainok", 530, { made: Date.now() - 3 * 3600000 }) }])
      verify(!z.s.shown || z.s.shown.jobs.some(function(j) { return j.kind === "mainfail" }), "novije crveno ostaje")
      close(z)
    }
  }
}
