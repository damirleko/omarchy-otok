import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Notes.js" as N
import "../src/Limits.js" as L
import "izvor.js" as Izvor

// 1.73.0: limiti i bilješke su widgeti (LimitCard, kartice bilješki), oba područja visoka 126. Overview, LimitCard, Limits.js, mock otoka.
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

  // ---- Limits.js: the pure parts
  TestCase {
    name: "Limiti173Js"
    function near(a, b, eps, what) { verify(Math.abs(a - b) <= (eps || 0.01), (what || "") + ": " + a + " ≠ " + b) }
    function test_span_is_short_and_in_english_letters() {
      compare(L.span(45 * 60 + 20), "45m")
      compare(L.span(3600 + 12 * 60 + 5), "1h 12m")
      compare(L.span(3600), "1h")
      compare(L.span(2 * 86400 + 6 * 3600 + 1800), "2d 6h")
      compare(L.span(86400), "1d")
      compare(L.span(30), "1m", "najmanje minuta, kao renewsIn")
      compare(L.span(8 * 3600 + 45 * 60), "8h 45m")
    }
    function test_elapsed_is_how_much_of_the_period_has_passed() {
      var now = 1000000
      near(L.elapsed({ short: "5h", resetsAt: now + 4500 }, now), 0.75, 0.0001, "5h: 4500 s ostalo od 18000")
      near(L.elapsed({ short: "tj", resetsAt: now + 604800 / 2 }, now), 0.5, 0.0001, "tjedan")
      compare(L.elapsed({ short: "tj", resetsAt: 0 }, now), -1, "bez resetsAt nema crtice")
      compare(L.elapsed({ short: "tj" }, now), -1)
      compare(L.elapsed({ short: "5h", resetsAt: now - 5 }, now), -1, "obnova je prošla")
      near(L.elapsed({ short: "5h", resetsAt: now + 99999 }, now), 0, 0.0001, "dalje od razdoblja ostaje 0")
    }
    function test_the_nearest_limit_is_the_one_with_least_left_and_a_live_one_first() {
      var left = function(l) { return 100 - l.pct }
      var a = { pct: 20, short: "5h", resetsAt: 50 }, b = { pct: 77, short: "tj", resetsAt: 90 }, c = { pct: 77, short: "5h", resetsAt: 60 }
      compare(L.nearest([a, b], left), b)
      compare(L.nearest([a, b, c], left), c, "isti ostatak: prije se obnavlja")
      var stale = { pct: 99, stale: true }, blocked = { pct: 98, blocked: true }
      compare(L.nearest([a, stale, blocked], left), a, "pauzirano i blokirano tek kad drugog nema")
      compare(L.nearest([stale, blocked], left), stale, "oba tiha: manje ostalo")
      compare(L.nearest([], left), null)
    }
  }

  // ---- Limits: the big card, the small cards
  TestCase {
    name: "Limiti173"
    when: windowShown
    function near(a, b, eps, what) { verify(Math.abs(a - b) <= (eps || 0.01), (what || "") + ": " + a + " ≠ " + b) }
    function init() { Style.reduceMotion = false }

    function test_the_active_claude_is_one_big_card_and_the_rest_small_cards_of_38() {
      var s = setup({ limits: day() }, [])
      wait(60)
      var big = bigOf(s.view), minis = minisOf(s.view)
      verify(big, "velika kartica")
      compare(cardsOf(s.view).filter(function(c) { return c.big }).length, 1)
      compare(findByName(big, "cardName").text, "Max", "uz znak Claudea")
      verify(findByName(big, "cardMark").visible)
      compare(big.width, 202)
      compare(big.height, 162)
      compare(minis.map(function(c) { return findByName(c, "miniName").text }), ["Pro", "", ""], "Pro uz znak, Gemini i Google samo znak")
      compare(minis.map(function(c) { return findByName(c, "miniMark").kind }), ["claude", "gemini", "google"])
      compare(minis.map(function(c) { return c.shownTip.split("\n")[0] }), ["Claude Pro", "Gemini", "Google"], "ime je u oblačiću")
      minis.forEach(function(c) { compare(c.height, 50) })
      compare(minis[1].mapToItem(s.view, 0, 0).y - minis[0].mapToItem(s.view, 0, 0).y, 50 + 6)
      var area = findByName(s.view, "limitsArea")
      compare(area.height, 162)
      compare(minis[2].mapToItem(area, 0, 0).y + minis[2].height, 162, "tri male kartice čine područje")
      gone(s)
    }
    function test_a_changed_percent_keeps_the_bars_the_cards_and_their_hover_and_the_fill_animates() {
      var s = setup({ limits: day() }, [])
      wait(450)  // the fill has come to its width
      var big = bigOf(s.view), m = metersOf(big), minis = minisOf(s.view)
      var fill = findByName(m[0], "meterFill"), was = fill.width
      mouseMove(m[0], 10, 10); mouseMove(m[0], 14, 12)
      wait(30)
      verify(m[0].hovered, "miš je na traci 5h")
      var next = day()
      next[0] = five("max", "Claude Max", true, { pct: 25 })
      s.otok.limits = next
      var after = metersOf(bigOf(s.view))
      compare(after.length, 2)
      verify(after[0] === m[0] && after[1] === m[1], "iste trake, nisu izgrađene iznova")
      verify(bigOf(s.view) === big, "ista velika kartica")
      verify(minisOf(s.view).every(function(c, i) { return c === minis[i] }), "iste male kartice")
      verify(findByName(m[0], "meterFill") === fill, "isto punjenje")
      verify(fill.width > was - 4 && fill.width < was + 0.5 && Math.abs(fill.width - was) < 0.5 * was, "širina se još animira: " + fill.width + " od " + was)
      verify(m[0].hovered, "hover ostaje")
      tryVerify(function() { return Math.abs(fill.width - findByName(m[0], "meterFill").parent.width * 0.75) < 1 }, 1500)
      compare(m[0].pctText.replace(/\D/g, ""), "75")
      gone(s)
    }
    function test_a_changed_nearest_limit_of_a_small_card_keeps_the_card() {
      var s = setup({ limits: day() }, [])
      wait(60)
      var minis = minisOf(s.view)
      var gem = findByName(minis[1], "miniName")
      var next = day()
      next[4] = other("Gemini", "5h", 90)
      s.otok.limits = next
      wait(30)
      var after = minisOf(s.view)
      verify(after.every(function(c, i) { return c === minis[i] }), "iste male kartice")
      verify(findByName(after[1], "miniName") === gem)
      compare(after[1].near.short, "5h", "najbliži kraju sada 5h")
      gone(s)
    }
    function test_a_renewal_that_is_past_is_told_as_nothing_and_without_a_moment_as_the_service_says_it() {
      var s = setup({ limits: [five("max", "Claude Max", true, { resetsAt: t0 - 60, resets: "17:00" }), week("max", "Claude Max", true, { resetsAt: t0 - 5, resets: "pon" }),
        other("Gemini", "5h", 20, { resetsAt: t0 - 30, resets: "pon" }), other("Google", "tj", 50, { resetsAt: 0, resets: "uto" })] }, [])
      wait(60)
      var big = bigOf(s.view), m = metersOf(big), minis = minisOf(s.view)
      compare(findByName(m[1], "meterTime").text, "", "tjedan: prošla obnova")
      compare(findByName(m[0], "meterTime").text, "", "5h: prošla obnova")
      compare(m[1].tipText, "")
      compare(m[0].tipText, "")
      compare(findByName(minis[0], "miniTime").text, "", "mala kartica: prošla obnova")
      verify(minis[0].tipText.indexOf("pon") < 0, "oblačić ne kaže sirovo „pon”: " + minis[0].tipText)
      compare(findByName(minis[1], "miniTime").text.replace(/^\S+\s/, ""), "uto", "bez trenutka ostaje riječ servisa")
      verify(minis[1].tipText.indexOf("uto") >= 0)
      gone(s)
    }
    function test_the_bubble_of_a_small_card_has_a_line_for_each_of_its_limits_and_stays_inside() {
      var many = []
      for (var i = 0; i < 7; i++) many.push(other("Zbirni", "tj", 10 + i, { rowLabel: "Lim" + i, resetsAt: t0 + 3600 * (i + 1) }))
      var s = setup({ limits: [five("max", "Claude Max", true), week("max", "Claude Max", true)].concat(many) }, [])
      wait(60)
      var card = minisOf(s.view).filter(function(c) { return findByName(c, "miniName").text === "Zbirni" })[0]
      verify(card, "kartica računa s 7 limita")
      var spot = card.mapToItem(s.view, card.width / 2, card.height / 2)
      mouseMove(s.view, spot.x - 5, spot.y); mouseMove(s.view, spot.x, spot.y); wait(450)
      var tip = findByName(card, "limitCardTip"), label = findByName(tip, "tipText"), p = tip.mapToItem(s.view, 0, 0)
      verify(tip.open && tip.visible, "oblačić je otvoren")
      compare(label.lineCount, 7, "svih 7 limita, svaki u svom retku")
      verify(!label.truncated, "ništa nije odrezano")
      verify(p.y >= 0 && p.y + tip.height <= s.view.height && p.x >= 0 && p.x + tip.width <= s.view.width, "oblačić je u pregledu: " + Math.round(p.y) + " + " + Math.round(tip.height))
      mouseMove(s.view, 5, 5); wait(100)
      gone(s)
    }
    function test_a_limit_that_goes_and_comes_back_keeps_the_other_bar() {
      var s = setup({ limits: day() }, [])
      wait(450)
      var big = bigOf(s.view), m = metersOf(big)
      var weekBar = m[1], weekFill = findByName(weekBar, "meterFill")
      var all = day()
      s.otok.limits = all.filter(function(l) { return !(l.accountId === "max" && l.short === "5h") })  // the 5h is gone
      wait(60)
      var alone = metersOf(big).filter(function(x) { return x.visible })
      compare(alone.length, 1, "ostao je tjedni")
      verify(alone[0] === weekBar && findByName(weekBar, "meterFill") === weekFill, "ista traka tjednog limita")
      s.otok.limits = all  // and back
      wait(60)
      var back = metersOf(big).filter(function(x) { return x.visible })
      compare(back.length, 2)
      verify(back[1] === weekBar, "tjedni je i dalje isti objekt")
      s.otok.limits = all.filter(function(l) { return !(l.accountId === "max" && l.short === "tj") })  // the week is gone, the 5h stays
      wait(60)
      var rest = metersOf(big).filter(function(x) { return x.visible })
      compare(rest.length, 1)
      compare(rest[0].short, "5h")
      verify(rest[0] === m[0], "5h je isti objekt, ne tjedni preimenovan")
      s.otok.limits = day().filter(function(l) { return l.accountId !== "max" })  // no big card at all
      wait(60)
      compare(bigOf(s.view), null)
      gone(s)
    }
    function test_a_new_active_account_becomes_the_big_card() {
      var s = setup({ limits: day() }, [])
      wait(60)
      compare(findByName(bigOf(s.view), "cardName").text, "Max")
      s.otok.limits = day({ maxActive: false })
      wait(60)
      compare(findByName(bigOf(s.view), "cardName").text, "Pro")
      compare(findByName(minisOf(s.view)[0], "miniName").text, "Max")
      gone(s)
    }
    function test_the_big_card_has_5h_then_week_with_short_english_words() {
      var s = setup({ limits: day() }, [])
      wait(60)
      var m = metersOf(bigOf(s.view))
      compare(m.length, 2)
      compare(m[1].short, "tj")
      compare(findByName(m[1], "meterLabel").text, "Week")
      compare(findByName(m[1], "meterTime").text.replace(/^\S+\s/, ""), "2d 6h")
      compare(findByName(m[0], "meterLabel").text, "5h")
      compare(findByName(m[0], "meterTime").text.replace(/^\S+\s/, ""), "1h 12m")
      compare(m[1].pctText.replace(/\D/g, ""), "40", "ostalo: 100 - 60")
      compare(m[0].pctText.replace(/\D/g, ""), "79")
      s.otok.limitsUsed = true
      wait(30)
      compare(m[1].pctText.replace(/\D/g, ""), "60", "potrošeno")
      gone(s)
    }
    function test_the_tick_is_the_part_of_the_period_that_has_passed_and_in_left_mode_the_part_that_is_left() {
      var s = setup({ limits: day(), limitsUsed: true }, [])
      wait(60)
      var m = metersOf(bigOf(s.view))
      var week = 1 - 194430 / 604800, five = 1 - 4350 / 18000
      verify(findByName(m[1], "meterMark").visible)
      near(m[1].mark, week, 0.01, "tjedan, potrošeno")
      near(m[0].mark, five, 0.01, "5h, potrošeno")
      s.otok.limitsUsed = false
      wait(30)
      near(m[1].mark, 1 - week, 0.01, "tjedan, ostalo: preostalo vrijeme")
      near(m[0].mark, 1 - five, 0.01, "5h, ostalo")
      gone(s)
    }
    function test_there_is_no_tick_without_resetsAt_when_used_up_or_when_old() {
      var s = setup({ limits: [five("max", "Claude Max", true, { resetsAt: 0 }), week("max", "Claude Max", true, { stale: true })] }, [])
      wait(60)
      var m = metersOf(bigOf(s.view))
      compare(m[1].mark, -1, "stale")
      compare(m[0].mark, -1, "bez resetsAt")
      verify(!findByName(m[1], "meterMark").visible)
      verify(!findByName(m[0], "meterMark").visible)
      s.otok.limits = [five("max", "Claude Max", true, { pct: 100 }), week("max", "Claude Max", true)]
      wait(60)
      m = metersOf(bigOf(s.view))
      compare(m[0].mark, -1, "potrošen limit nema crtice")
      gone(s)
    }
    function test_fable_shows_only_when_it_is_spent_and_at_the_right_of_the_first_row() {
      var s = setup({ limits: day().concat([fable("max", "Claude Max", true, 0)]) }, [])
      wait(60)
      var f = findByName(bigOf(s.view), "cardFable")
      verify(!f.visible, "0 %: nema ga")
      s.otok.limits = day().concat([fable("max", "Claude Max", true, 12)])
      wait(60)
      f = findByName(bigOf(s.view), "cardFable")
      verify(f.visible)
      verify(f.text.indexOf("Fable") >= 0 && f.text.replace(/\D/g, "") === "88", "ostalo 88: " + f.text)
      var name = findByName(bigOf(s.view), "cardName")
      verify(f.mapToItem(bigOf(s.view), 0, 0).x > name.mapToItem(bigOf(s.view), 0, 0).x + name.width - 1, "desno od imena")
      compare(f.mapToItem(bigOf(s.view), 0, 0).y < 40, true, "u prvom retku")
      gone(s)
    }
    function test_a_limit_below_20_is_yellow_and_below_5_red_and_used_up_is_a_lock_on_a_red_card() {
      var s = setup({ limits: [five("max", "Claude Max", true, { pct: 84 }), week("max", "Claude Max", true, { pct: 96 })] }, [])
      wait(60)
      var m = metersOf(bigOf(s.view))
      compare(String(findByName(m[1], "meterFill").color), String(Commons.Color.urgent), "ostalo 4 %")
      compare(String(findByName(m[0], "meterFill").color), String(Commons.Color.warning), "ostalo 16 %")
      verify(!bigOf(s.view).alarm)
      s.otok.limits = [five("max", "Claude Max", true, { pct: 100 }), week("max", "Claude Max", true)]
      wait(60)
      var big = bigOf(s.view)
      m = metersOf(big)
      verify(findByName(m[0], "meterLock").visible, "lokot")
      verify(!findByName(m[0], "meterPct").visible, "bez postotka")
      verify(big.alarm, "crvena kartica")
      gone(s)
    }
    function test_a_limit_that_will_not_last_shows_the_red_triangle_and_the_forecast_instead_of_the_clock() {
      var s = setup({ limits: [five("max", "Claude Max", true, { pct: 78, forecast: { text: "15:40", tip: "Nestaje oko 15:40 · obnova 17:30" } }), week("max", "Claude Max", true)] }, [])
      wait(60)
      var m = metersOf(bigOf(s.view))
      verify(findByName(m[0], "meterRuns").visible)
      compare(findByName(m[0], "meterTime").text.indexOf("15:40") >= 0, true)
      compare(m[0].tipText, "Nestaje oko 15:40 · obnova 17:30")
      verify(!findByName(m[1], "meterRuns").visible)
      gone(s)
    }
    function test_a_paused_stale_or_blocked_limit_is_grey() {
      var s = setup({ limits: [five("max", "Claude Max", true, { blocked: true, blockedUntil: "Pet" }), week("max", "Claude Max", true, { pct: 100 })] }, [])
      wait(60)
      var big = bigOf(s.view), m = metersOf(big)
      compare(m[0].muted, true)
      compare(m[0].tipText, "Čeka tjedni limit · Pet")
      compare(String(findByName(m[0], "meterFill").color), String(Util.alpha(Commons.Color.popups.text, 0.28)))
      s.otok.limits = [five("max", "Claude Max", true, { stale: true, paused: true }), week("max", "Claude Max", true, { stale: true, paused: true })]
      wait(60)
      big = bigOf(s.view)
      verify(findByName(big, "cardPause").visible, "znak pauze")
      verify(big.muted)
      metersOf(big).forEach(function(x) { compare(x.tipText, "Pauzirano") })
      gone(s)
    }
    function test_a_small_card_shows_the_limit_nearest_to_its_end_and_when_that_renews() {
      var s = setup({ limits: day() }, [])
      wait(60)
      var gem = minisOf(s.view)[1]
      compare(gem.near.short, "tj", "77 % potrošeno je bliže kraju od 20 %")
      compare(findByName(gem, "limitRingPct").text.replace(/\D/g, ""), "23")
      compare(findByName(gem, "miniTime").text.replace(/^\S+\s/, ""), "1d 21h")
      var pro = minisOf(s.view)[0]
      verify(findByName(pro, "limitLock").visible, "Claude Pro 5h je potrošen")
      verify(pro.alarm, "crvena kartica")
      gone(s)
    }
    function test_the_bubble_of_a_small_card_lists_all_the_limits_of_the_account_with_their_renewal() {
      var s = setup({ limits: day() }, [])
      wait(60)
      var gem = minisOf(s.view)[1]
      var lines = gem.tipText.split("\n")
      compare(lines.length, 2)
      verify(lines[0].indexOf("5h") >= 0 && lines[0].indexOf("8h 45m") >= 0, lines[0])
      verify(lines[1].indexOf("Week") >= 0 && lines[1].indexOf("1d 21h") >= 0, lines[1])
      gone(s)
    }
    function test_two_limits_of_one_group_that_would_read_the_same_are_told_apart_in_the_bubble() {
      var g = [other("Claude Google", "tj", 40, { rowLabel: "Claude/GPT" }), other("Claude Google", "tj", 10, { rowLabel: "Gemini Pro" })]
      var s = setup({ limits: day().slice(0, 2).concat(g) }, [])
      wait(60)
      var card = minisOf(s.view).filter(function(c) { return c.group.name === "Google" })[0]
      var lines = card.tipText.split("\n")
      compare(lines.length, 2)
      verify(lines[0].split("  ")[0] !== lines[1].split("  ")[0], "dva reda se ne smiju isto zvati")
      verify(lines[0].indexOf("Claude/GPT") >= 0 && lines[1].indexOf("Gemini Pro") >= 0, lines.join("|"))
      verify(lines[0].indexOf("Week") < 0 && lines[1].indexOf("Week") < 0, "riječ Week ne kaže koji je")
      gone(s)
    }
    function test_an_extra_limit_of_the_active_account_is_in_the_bubble_of_the_big_card() {
      var extra = week("max", "Claude Max", true, { rowLabel: "Sonnet", name: "Claude Max Sonnet", pct: 33 })
      var s = setup({ limits: day().concat([extra]) }, [])
      wait(60)
      var tip = bigOf(s.view).tipText
      verify(tip.indexOf("Sonnet") >= 0, tip)
      compare(metersOf(bigOf(s.view)).length, 2, "dva mjerila, dodatni samo u oblačiću")
      gone(s)
    }
    function test_the_main_week_keeps_its_word_and_bar_whatever_the_order_of_two_weekly_limits() {
      var sonnet = week("max", "Claude Max", true, { rowLabel: "Sonnet", name: "Claude Max Sonnet", pct: 33 })
      var orders = [[five("max", "Claude Max", true), week("max", "Claude Max", true), sonnet],
        [five("max", "Claude Max", true), sonnet, week("max", "Claude Max", true)],
        [sonnet, week("max", "Claude Max", true), five("max", "Claude Max", true)]]
      for (var i = 0; i < orders.length; i++) {
        var s = setup({ limits: orders[i] }, [])
        wait(60)
        var big = bigOf(s.view)
        var m = metersOf(big)
        compare(findByName(m[1], "meterLabel").text, "Week", "poredak " + i)
        compare(m[1].shown, 40, "glavni tjedni limit, poredak " + i + " (ostalo: 100 - 60)")
        verify(big.extraLimits.length === 1 && big.extraLimits[0].rowLabel === "Sonnet", "dodatni ostaje u oblačiću, poredak " + i)
        verify(big.tipText.indexOf("Sonnet") >= 0, big.tipText)
        gone(s)
      }
    }
    function test_the_small_bubble_of_two_weekly_limits_still_gives_two_names() {
      var s = setup({ limits: day().slice(0, 2).concat([other("Claude Google", "tj", 40, { rowLabel: "Claude/GPT" }), other("Claude Google", "tj", 10, { rowLabel: "Gemini Pro" }), other("Gemini", "tj", 5), other("Gemini", "tj", 6)]) }, [])
      wait(60)
      var card = minisOf(s.view).filter(function(c) { return c.group.name === "Gemini" })[0]
      var names = card.tipText.split("\n").map(function(t) { return t.split("  ")[0] })
      compare(names.length, 2)
      verify(names[0] !== names[1], names.join("|"))
      gone(s)
    }
    function test_an_account_with_only_a_5h_has_one_bar_and_the_week_comes_without_rebuilding_it() {
      var s = setup({ limits: [five("max", "Claude Max", true)] }, [])
      wait(60)
      var big = bigOf(s.view)
      var m = metersOf(big)
      var shownBars = m.filter(function(x) { return x.visible })
      compare(shownBars.length, 1)
      compare(shownBars[0].short, "5h")
      compare(big.height, Style.space(162), "velika kartica ostaje iste visine")
      for (var i = 0; i < m.length; i++) verify(findByName(m[i], "limitBeat").beating === false, "nijedan Beat ne kuca, ni skriveni")
      var five5 = shownBars[0]
      s.otok.limits = [five("max", "Claude Max", true), week("max", "Claude Max", true)]
      wait(60)
      var m2 = metersOf(bigOf(s.view))
      compare(m2.filter(function(x) { return x.visible }).length, 2)
      verify(m2.indexOf(five5) >= 0, "traka 5h je isti objekt")
      compare(bigOf(s.view).height, Style.space(162))
      gone(s)
    }
    function test_a_limit_nearly_gone_beats_only_while_the_card_is_on_screen() {
      var s = setup({ limits: [five("max", "Claude Max", true, { pct: 97 }), week("max", "Claude Max", true)] }, [])
      wait(60)
      var big = bigOf(s.view)
      big.onScreen = false
      wait(30)
      var beats = findAllByName(big, "limitBeat")
      compare(beats.length, 2)
      for (var i = 0; i < beats.length; i++) verify(beats[i].beating === false, "ne kuca izvan ekrana " + i)
      big.onScreen = true
      wait(30)
      var visibleBeating = metersOf(big).filter(function(m) { return m.visible && findByName(m, "limitBeat").beating })
      compare(visibleBeating.length, 1, "kuca samo traka s 3 % ostalo")
      compare(visibleBeating[0].short, "5h")
      gone(s)
    }
    // A week that is not the main one (Tj.) always has its own name, also when it has the bar alone.
    function sonnetOnly(extra) { return [five("max", "Claude Max", true)].concat(extra) }
    function sonnet() { return week("max", "Claude Max", true, { rowLabel: "Sonnet", name: "Claude Max Sonnet", pct: 33 }) }
    function checkSonnetBar(limits) {
      var s = setup({ limits: limits }, [])
      wait(60)
      var big = bigOf(s.view)
      var m = metersOf(big).filter(function(x) { return x.short === "tj" })[0]
      compare(findByName(m, "meterLabel").text, "Sonnet")
      verify(big.tipText.indexOf("Week") < 0, big.tipText)
      gone(s)
    }
    function test_without_a_main_week_the_bar_is_named_by_its_own_week_five_then_sonnet() { checkSonnetBar(sonnetOnly([sonnet()])) }
    function test_without_a_main_week_the_bar_is_named_by_its_own_week_sonnet_then_five() { checkSonnetBar([sonnet(), five("max", "Claude Max", true)]) }
    function test_without_a_main_week_a_small_card_names_it_too() {
      var s = setup({ limits: day().slice(0, 2).concat([other("Gemini", "5h", 20), other("Gemini", "tj", 77, { rowLabel: "Sonnet" }), other("Google", "tj", 50)]) }, [])
      wait(60)
      var minis = minisOf(s.view)
      var gem = minis.filter(function(c) { return c.group.name === "Gemini" })[0]
      var goo = minis.filter(function(c) { return c.group.name === "Google" })[0]
      verify(gem.tipText.indexOf("Sonnet") >= 0 && gem.tipText.indexOf("Week") < 0, gem.tipText)
      verify(goo.tipText.indexOf("Week") >= 0, goo.tipText)
      gone(s)
    }
    function test_gemini_and_google_with_the_row_label_tj_still_say_week() {
      var s = setup({ limits: day() }, [])
      wait(60)
      var minis = minisOf(s.view).filter(function(c) { return c.group.name === "Gemini" || c.group.name === "Google" })
      compare(minis.length, 2)
      for (var i = 0; i < minis.length; i++) verify(minis[i].tipText.indexOf("Week") >= 0, minis[i].tipText)
      gone(s)
    }
    // Two weekly limits with the same fields but another key or percent are two limits: the second is told as Week 2.
    function checkTwoWeeks(limits) {
      var s = setup({ limits: limits }, [])
      wait(60)
      var big = bigOf(s.view)
      compare(big.extraLimits.length, 1, "drugi tjedni ostaje u oblačiću")
      verify(big.tipText.indexOf("Week 2") >= 0, big.tipText)
      gone(s)
    }
    function test_two_equal_weeks_with_other_keys_are_two_limits_five_first() {
      checkTwoWeeks([five("max", "Claude Max", true), week("max", "Claude Max", true, { key: "a" }), week("max", "Claude Max", true, { key: "b" })])
    }
    function test_two_equal_weeks_with_other_keys_are_two_limits_weeks_first() {
      checkTwoWeeks([week("max", "Claude Max", true, { key: "a" }), week("max", "Claude Max", true, { key: "b" }), five("max", "Claude Max", true)])
    }
    function test_two_equal_weeks_with_other_percent_and_no_key_are_two_limits() {
      checkTwoWeeks([five("max", "Claude Max", true), week("max", "Claude Max", true, { pct: 60 }), week("max", "Claude Max", true, { pct: 20 })])
    }
    function test_more_than_three_small_cards_put_the_rest_behind_the_open_row() {
      var more = day().concat([other("Codex", "5h", 10), other("Codex", "tj", 20)])
      var s = setup({ limits: more }, [])
      wait(60)
      compare(minisOf(s.view).length, 3)
      var row = findByName(s.view, "moreLimitsRow")
      verify(row.visible, "sklopivi redak")
      compare(findByName(row, "moreLimitsRest") !== null, true)
      verify(!findByName(s.view, "otherLimitsCol").visible)
      mouseClick(row, row.width / 2, row.height / 2)
      wait(60)
      var bars = findAllByName(findByName(s.view, "otherLimitsCol"), "limitBar")
      compare(bars.length, 2, "limiti viška")
      gone(s)
    }
    function test_without_an_active_claude_there_are_only_small_cards_in_two_columns() {
      var s = setup({ limits: [other("Gemini", "5h", 20), other("Gemini", "tj", 77), other("Google", "tj", 50), other("Codex", "5h", 5)] }, [])
      wait(60)
      compare(bigOf(s.view), null)
      var minis = minisOf(s.view)
      compare(minis.length, 3)
      var xs = minis.map(function(c) { return c.mapToItem(s.view, 0, 0).x })
      verify(Math.max.apply(null, xs) > Math.min.apply(null, xs) + 50, "dva stupca: " + xs)
      minis.forEach(function(c) { compare(c.height, 50) })
      compare(findByName(s.view, "limitsArea").height, 162)
      gone(s)
    }
    function test_a_claude_account_that_is_not_active_is_a_small_card_when_there_is_no_active_one() {
      var s = setup({ limits: [five("max", "Claude Max", false), week("max", "Claude Max", false), five("pro", "Claude Pro", false), week("pro", "Claude Pro", false)] }, [])
      wait(60)
      compare(bigOf(s.view), null)
      compare(minisOf(s.view).length, 2)
      gone(s)
    }
  }

  // ---- Zapiši: the notes are cards in an area as high as the limits
  TestCase {
    name: "Biljeske173"
    when: windowShown
    function near(a, b, eps, what) { verify(Math.abs(a - b) <= (eps || 0.01), (what || "") + ": " + a + " ≠ " + b) }
    function init() { Style.reduceMotion = false }

    function rows(view) { return findAllByName(view, "jotRow") }
    function test_the_first_note_is_a_big_card_of_126_the_others_38_and_the_area_is_always_126() {
      ;[[0, 0], [1, 162], [2, 162], [3, 162], [4, 162], [5, 162]].forEach(function(c) {
        var s = setup({ limits: day(), jots: jots(c[0]) }, [])
        wait(40)
        compare(rows(s.view).length, c[0], c[0] + " bilješki")
        rows(s.view).forEach(function(r, i) { compare(r.height, r.big ? c[1] : 36, c[0] + " bilješki: visina") })
        compare(findByName(s.view, "jotArea").height, 162, c[0] + " bilješki: područje")
        gone(s)
      })
    }
    function test_the_window_does_not_change_with_the_number_of_notes() {
      var base = null
      ;[0, 1, 2, 3, 4, 5, 7].forEach(function(n) {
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
    function test_at_most_five_notes_and_the_fourth_and_fifth_come_with_the_wheel() {
      var s = setup({ limits: day(), jots: jots(7) }, [])
      wait(60)
      compare(rows(s.view).length, 5)
      var list = findByName(s.view, "jotList")
      compare(list.most, 0, "sve četiri male su cijele")
      lower(list)
      verify(list.most > 0, "ima što kotačićem")
      compare(list.contentY, 0)
      var spot = list.mapToItem(s.view, list.width / 2, list.height / 2)
      mouseWheel(s.view, spot.x, spot.y, 0, -120)
      verify(list.contentY > 0, "kotačić pomiče bilješke: " + list.contentY)
      for (var i = 0; i < 12; i++) mouseWheel(s.view, spot.x, spot.y, 0, -120)
      near(list.contentY, list.most, 0.5, "do kraja")
      verify(findByName(s.view, "listTrack").visible || findAllByName(list, "listTrack").length > 0, "tanka oznaka")
      compare(snap(s.view).areaJ, 162, "područje ostaje")
      gone(s)
    }
    // Since 1.100.0 the area holds all four small cards, so the list is made lower here for them to scroll: three fit, the fourth does not.
    function lower(list) { list.fixed = 120; wait(40) }
    // The list of the notes scrolled to its end, with the wheel.
    function scrolledNotes(extra, n) {
      var s = setup(Object.assign({ limits: day(), jots: jots(n || 7) }, extra || {}), [])
      wait(60)
      var list = findByName(s.view, "jotList")
      lower(list)
      var spot = list.mapToItem(s.view, list.width / 2, list.height / 2)
      for (var i = 0; i < 12; i++) mouseWheel(s.view, spot.x, spot.y, 0, -120)
      verify(list.contentY > 0 && Math.abs(list.contentY - list.most) < 0.5, "pomaknuto do dna: " + list.contentY)
      return { s: s, list: list }
    }
    function test_a_new_note_brings_the_list_back_to_the_top_so_it_is_seen() {
      var w = scrolledNotes(), s = w.s
      var fresh = { id: "nova", text: "nova bilješka", at: "2025-12-13 22:50" }
      s.otok.jots = [fresh].concat(jots(7))
      wait(60)
      compare(w.list.contentY, 0, "popis je na vrhu")
      var first = rows(s.view).filter(function(r) { return r.note && r.note.id === "nova" })[0]
      verify(first, "nova bilješka je kartica")
      var area = findByName(s.view, "jotArea"), y = first.mapToItem(area, 0, 0).y  // the newest is the big card, beside the list
      verify(y >= -0.5 && y + first.height <= area.height + 0.5, "nova je u vidu: " + y)
      gone(s)
    }
    function test_the_same_notes_read_again_do_not_move_the_scrolled_list() {
      var w = scrolledNotes(), s = w.s
      var was = w.list.contentY
      s.otok.jots = jots(7)
      wait(60)
      near(w.list.contentY, was, 0.5, "isti popis, isti položaj")
      s.otok.jots = jots(7)
      wait(60)
      near(w.list.contentY, was, 0.5, "i drugi put")
      gone(s)
    }
    function test_a_tick_on_a_scrolled_list_shows_the_three_left_and_the_fifth_given_back_does_not_move_them() {
      var w = scrolledNotes(null, 5), s = w.s
      var all = jots(6)
      var was = w.list.contentY
      verify(was > 0, "pomaknuto: " + was)
      s.otok.jots = all.slice(0, 5).filter(function(n) { return n.id !== "n1" })  // the service takes the ticked one off at once
      wait(60)
      // From 1.74.0 the big card takes the first note: after a tick three small cards fit the area and there is nothing to scroll.
      var mid = w.list.contentY
      compare(w.list.most, 0, "tri male stanu")
      compare(mid, 0, "kvačica: popis je na vrhu")
      s.otok.jots = [all[0], all[2], all[3], all[4], all[5]]  // then inbox.py gives five, the sixth at the end
      wait(60)
      verify(w.list.most > 0, "peta bilješka se opet može pomaknuti")
      compare(w.list.contentY, 0, "nova bilješka na kraju ne miče popis")
      gone(s)
    }
    function test_a_small_one_replaced_at_once_by_a_fifth_leaves_the_scrolled_list_where_it_is() {
      var w = scrolledNotes(null, 5), s = w.s
      var all = jots(6), was = w.list.contentY
      verify(was > 0, "pomaknuto: " + was)
      s.otok.jots = [all[0], all[2], all[3], all[4], all[5]]
      wait(60)
      verify(w.list.most > 0, "i dalje ih je pet")
      near(w.list.contentY, was, 0.5, "popis stoji")
      gone(s)
    }
    function test_a_note_at_the_end_does_not_move_the_list_but_one_at_the_top_or_all_new_do() {
      var all = jots(8)
      var w = scrolledNotes(null, 5), s = w.s
      var was = w.list.contentY
      s.otok.jots = all.slice(0, 5).concat([all[5]]).slice(0, 5)
      wait(40)
      near(w.list.contentY, was, 0.5, "isti prvi: stoji")
      s.otok.jots = [all[6], all[7], all[5]]  // none known: a new reading, from the top
      wait(60)
      compare(w.list.contentY, 0, "sve nove: na vrhu")
      gone(s)
      var e = setup({ limits: day(), jots: [] }, [])
      wait(40)
      e.otok.jots = jots(2)
      wait(40)
      compare(findByName(e.view, "jotList").contentY, 0, "iz praznog popisa")
      gone(e)
    }
    function test_the_last_visible_note_is_whole_the_bottom_of_the_notes_does_not_fade() {
      var s = setup({ limits: day(), jots: jots(5) }, [])
      wait(60)
      var list = findByName(s.view, "jotList")
      compare(list.most, 0, "sve su cijele")
      lower(list)
      verify(list.more, "ima još bilješki")
      compare(list.layer.enabled, false, "bez blijeđenja")
      gone(s)
    }
    function test_with_three_or_fewer_notes_there_is_nothing_to_scroll() {
      ;[1, 2, 3].forEach(function(n) {
        var s = setup({ limits: day(), jots: jots(n) }, [])
        wait(40)
        compare(findByName(s.view, "jotList").most, 0, n + " bilješki")
        gone(s)
      })
    }
    function test_the_note_card_has_a_yellow_tone_the_check_ticks_and_the_date_is_on_the_mouse() {
      var s = setup({ limits: day(), jots: jots(2) }, [])
      s.otok.dayStart = new Date(2025, 11, 13).getTime()
      wait(60)
      var r = rows(s.view)[0]
      var tile = findByName(r, "jotTile")
      verify(tile, "kartica")
      compare(String(tile.border.color), String(Util.alpha(Commons.Color.warning, 0.36)))
      compare(findByName(r, "jotWhen").text, "danas 22:40")
      var tick = findByName(r, "jotTick")
      tick.clicked()
      compare(s.otok.ticked, ["n0"])
      gone(s)
    }
    function test_a_long_note_has_the_whole_words_in_one_bubble() {
      var long = "vrlo dugačka bilješka ".repeat(12)
      var s = setup({ limits: day(), jots: [{ id: "a", text: long, at: "2025-12-13 22:40" }] }, [])
      wait(60)
      var r = rows(s.view)[0]
      verify(findByName(r, "jotText").truncated, "skraćena")
      mouseMove(r, 40, 10); mouseMove(r, 43, 11)
      wait(450)
      var tip = findByName(s.view, "jotTip")
      compare(tip.text, long)
      var p = tip.mapToItem(s.view, 0, 0)
      verify(p.y >= 0 && p.y + tip.height <= s.view.height, "oblačić je u kartici")
      gone(s)
    }
    function test_the_field_is_a_row_with_the_pen_26_high_and_nothing_moves_while_typing() {
      var s = setup({ limits: day(), jots: jots(5) }, [])
      wait(60)
      compare(findByName(s.view, "jotField").height, 26)
      var before = snap(s.view), rowsAt = rows(s.view).map(function(r) { return r.mapToItem(s.view, 0, 0).y })
      s.otok.startJot()
      wait(30)
      var input = findByName(s.view, "jotInput")
      input.text = "nova bilješka koja se tipka"
      s.otok.limits = day({ maxActive: false })
      s.otok.openPrs = [{ url: "https://github.com/o/r/pull/1", repo: "r", text: "PR", kind: "pr" }]
      wait(120)
      compare(rows(s.view).map(function(r) { return r.mapToItem(s.view, 0, 0).y }), rowsAt.map(function(y) { return y + (findByName(s.view, "prsPart").visible ? findByName(s.view, "prsPart").height : 0) }), "bilješke stoje")
      var after = snap(s.view)
      compare(after.areaJ, before.areaJ)
      compare(after.areaL, before.areaL)
      compare(after.jotH, before.jotH)
      gone(s)
    }
  }

  // ---- the two areas begin at the same height and are as high
  TestCase {
    name: "Poravnanje173"
    when: windowShown
    function near(a, b, eps, what) { verify(Math.abs(a - b) <= (eps || 0.01), (what || "") + ": " + a + " ≠ " + b) }
    function init() { Style.reduceMotion = false }
    function same(s, what) {
      var sn = snap(s.view)
      near(sn.jotY, sn.limY, 0.5, what + ": počinju u istoj visini")
      near(sn.jotH, sn.limH, 0.5, what + ": jednako visoki")
    }
    function test_zapisi_and_limiti_are_level_and_as_high_with_nothing_above_them() {
      var s = setup({ limits: day(), jots: jots(2) }, [])
      wait(60)
      same(s, "bez ičega")
      gone(s)
    }
    function test_they_are_level_with_music_and_with_many_pull_requests() {
      var s = setup({ limits: day(), jots: jots(3), demoMusic: null, music: player() }, [])
      wait(80)
      same(s, "uz glazbu")
      compare(snap(s.view).areaL, 162)
      var prs = []
      for (var k = 0; k < 9; k++) prs.push({ url: "https://github.com/o/r/pull/" + (k + 1), repo: "r", text: "PR " + k, kind: "pr" })
      s.otok.openPrs = prs
      wait(120)
      same(s, "uz 9 PR-ova")
      compare(snap(s.view).areaJ, 162)
      gone(s)
    }
    function test_more_than_three_small_cards_keep_the_two_parts_level_and_nothing_overlaps() {
      var more = day().concat([other("Codex", "5h", 10), other("Codex", "tj", 20)])
      var s = setup({ limits: more, jots: jots(3) }, [])
      wait(80)
      var row = findByName(s.view, "moreLimitsRow"), area = findByName(s.view, "limitsArea")
      verify(row.visible, "redak „više limita”")
      var sn = snap(s.view)
      near(sn.jotY, sn.limY, 0.5, "sklopljen redak: počinju u istoj visini")
      verify(sn.limH > sn.jotH, "limiti su viši za redak „više limita”")
      compare(sn.areaL, 162)
      compare(sn.areaJ, 162)
      verify(row.mapToItem(s.view, 0, 0).y >= area.mapToItem(s.view, 0, area.height).y - 0.5, "redak je ispod područja kartica")
      mouseClick(row, row.width / 2, row.height / 2)
      wait(80)
      var rest = findByName(s.view, "otherLimitsCol")
      verify(rest.visible)
      var after = snap(s.view)
      near(after.jotY, after.limY, 0.5, "otvoren redak: i dalje počinju u istoj visini")
      verify(rest.mapToItem(s.view, 0, 0).y >= row.mapToItem(s.view, 0, row.height).y - 0.5, "limiti viška su ispod retka")
      verify(after.limY + after.limH <= after.h + 0.5, "limiti ne izlaze iz pregleda")
      verify(after.jotY + after.jotH <= after.h + 0.5, "bilješke ne izlaze iz pregleda")
      compare(findByName(s.view, "jotArea").height, 162)
      gone(s)
    }
    function test_the_pull_requests_and_the_line_of_the_day_keep_their_rows() {
      var prs = []
      for (var k = 0; k < 9; k++) prs.push({ url: "https://github.com/o/r/pull/" + (k + 1), repo: "r", text: "PR " + k, kind: "pr" })
      var s = setup({ limits: day(), jots: jots(3), openPrs: prs }, [])
      wait(120)
      var list = findByName(s.view, "prsList")
      compare(list.height, 4 * (list.firstHeight() - list.gap) + 3 * list.gap, "četiri kartice PR-ova: " + list.height)
      compare(s.view.prShown, 4)
      gone(s)
    }
  }
}
