import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.80.0: popis zadataka iz Lineara u pregledu: prebacivanje popisa, velika i male kartice, Kreni, tuđi tekst, ista visina. Overview i mock otoka.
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
      property string listKind: "prs"
      property var linearTasks: []
      property double linearAt: 0
      property var linearOpened: []
      function setList(k) { listKind = k === "linear" ? "linear" : "prs"; return listKind }
      function linearOpen(t) { linearOpened = linearOpened.concat([t.id]) }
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
  // A task as news.py gives it.
  function task(n, o) {
    return Object.assign({ id: "H-" + n, number: n, title: "Zadatak broj " + n, url: "https://linear.app/horvind/issue/H-" + n + "/zadatak", team: "H", state: "started", stateName: "In Progress",
      priority: 3, updated: 1, pr: null }, o || {})
  }
  function tasks(n) { var out = []; for (var i = 1; i <= n; i++) out.push(task(i)); return out }

  TestCase {
    name: "Linear180"
    when: windowShown
    function init() { Style.reduceMotion = false; root.liveOn = false }
    function cleanup() { Style.reduceMotion = false }

    function big(s) { return findByName(s.view, "linearBig") }
    function smalls(s) { return findAllByName(s.view, "linearCard") }
    function prBig(s) { return findByName(s.view, "prBig") }
    function prSmalls(s) { return findAllByName(s.view, "prCard") }
    function open(props, list) {
      var s = setup(Object.assign({ openPrs: prs(4), linearTasks: list || [], linearAt: Date.now() }, props || {}), [])
      wait(80)
      return s
    }
    function click(item) { mouseClick(item, item.width / 2, item.height / 2); wait(120) }

    function test_01_a_click_on_the_sign_changes_the_list_and_the_shown_sign_changes_the_view() {
      var s = open({ prsView: "cards" }, tasks(4))
      verify(prBig(s) && !big(s), "popis PR-ova je zadani")
      var tab = findByName(s.view, "linearHeadButton"), head = findByName(s.view, "prsHeadButton")
      click(tab)
      compare(s.otok.listKind, "linear", "klik na neaktivan znak mijenja popis")
      verify(big(s) && !prBig(s), "velika kartica je zadatak")
      compare(prSmalls(s).length, 0)
      compare(smalls(s).length, 3, "ostali su male")
      click(tab)
      compare(s.otok.listKind, "linear", "klik na aktivan znak ne mijenja popis")
      compare(s.otok.linearView, "cards", "nego otvara izbor prikaza")
      verify(findByName(s.view, "listCapsule").width > 40, "kapsula je otvorena")
      click(findByName(s.view, "viewRowsMouse"))
      compare(s.otok.linearView, "rows", "izbor mijenja prikaz Lineara")
      compare(s.otok.prsView, "cards", "PR-ovi imaju svoj prikaz")
      compare(findAllByName(s.view, "linearRow").length, 4, "sve su redci")
      verify(!big(s), "nema velike kartice")
      verify(findByName(s.view, "listCapsule").width < 40, "kapsula se zatvorila nakon izbora (1.89.0)")
      click(tab)
      click(findByName(s.view, "viewCardsMouse"))
      compare(s.otok.linearView, "cards")
      verify(big(s))
      click(head)
      compare(s.otok.listKind, "prs", "klik na znak PR-ova vraća popis")
      verify(prBig(s) && !big(s))
      gone(s)
    }

    function test_02_the_big_card_is_the_first_task_without_a_pr() {
      var list = [task(1, { pr: { url: "https://github.com/o/r/pull/1", kind: "open" } }), task(2, { pr: { url: "https://github.com/o/r/pull/2", kind: "merged" } }), task(3), task(4)]
      var s = open({ listKind: "linear" }, list)
      compare(big(s).ident, "H-3")
      compare(smalls(s).map(function(c) { return c.ident }), ["H-1", "H-2", "H-4"], "ostali ostaju u svom redu")
      s.otok.linearTasks = [task(3, { pr: { url: "https://github.com/o/r/pull/3", kind: "open" } }), task(4, { priority: 1 })]; wait(150)
      compare(big(s).ident, "H-4", "kad prvi dobije PR, velika je sljedeća")
      gone(s)
    }

    function test_03_every_task_with_a_pr_leaves_only_small_cards() {
      var p = { url: "https://github.com/o/r/pull/1", kind: "open" }
      var s = open({ listKind: "linear" }, [task(1, { pr: p }), task(2, { pr: p })])
      verify(!big(s)); compare(smalls(s).length, 2)
      gone(s)
    }

    function test_04_no_tasks_is_an_empty_list_without_a_card() {
      var s = open({ listKind: "linear", openPrs: [] }, [])
      verify(!big(s)); compare(smalls(s).length, 0)
      verify(!findByName(s.view, "prsPart").visible, "bez ičega nema ni dijela")
      s.otok.linearTasks = tasks(2); wait(150)
      verify(findByName(s.view, "prsPart").visible, "zadaci ga pokažu")
      gone(s)
    }

    function test_05_the_pr_list_is_the_same_whatever_the_tasks_are() {
      var s = open({}, tasks(3))
      compare(prSmalls(s).length, 3); verify(prBig(s))
      gone(s)
    }

    function test_06_the_big_card_has_a_round_button_that_opens_the_task_for_every_team() {
      var s = open({ listKind: "linear" }, [task(1), task(2)])
      var b = findByName(big(s), "linearOpenButton")
      verify(b.visible, "H ima tipku")
      mouseClick(findByName(big(s), "linearOpenButtonMouse"), 5, 5); wait(80)
      compare(s.otok.linearOpened, ["H-1"], "tipka otvara zadatak")
      s.otok.linearTasks = [task(6, { id: "DES-6", team: "DES" })]; wait(150)
      verify(findByName(big(s), "linearOpenButton").visible, "i drugi timovi imaju tipku")
      gone(s)
    }

    function test_07_a_click_on_a_card_opens_the_task() {
      var s = open({ listKind: "linear" }, tasks(3))
      click(smalls(s)[0])
      compare(s.otok.linearOpened, ["H-2"])
      click(big(s))
      compare(s.otok.linearOpened, ["H-2", "H-1"])
      gone(s)
    }

    function test_08_a_title_with_markup_is_plain_text() {
      var t = "<b>podebljano</b> <img src=x> & <a href='x'>veza</a>"
      var s = open({ listKind: "linear" }, [task(1, { title: t }), task(2, { title: t })])
      compare(findByName(big(s), "linearTitle").text, t)
      compare(findByName(big(s), "linearTitle").textFormat, Text.PlainText)
      compare(findByName(smalls(s)[0], "linearTitle").textFormat, Text.PlainText)
      gone(s)
    }

    function test_09_the_whole_title_is_in_the_bubble_only_when_it_is_cut() {
      var long = "Vrlo dugačak naslov zadatka koji ne stane u malu karticu ni u dva retka, jer ima jako puno riječi i još k tome ".repeat(3)
      var s = open({ listKind: "linear" }, [task(1), task(2, { title: "Kratko" }), task(3, { title: long })])
      var c = smalls(s)
      compare(c[0].cut, false); verify(c[0].tipWords.indexOf("Kratko") < 0)
      compare(c[1].cut, true); verify(c[1].tipWords.indexOf(long) === 0, "cijeli naslov u oblačiću")
      gone(s)
    }

    function test_10_an_unknown_importance_and_state_stay_on_the_card() {
      var s = open({ listKind: "linear" }, [task(1), task(2, { priority: 9, state: "nesto" }), task(3, { priority: -2, state: "" })])
      compare(smalls(s).map(function(c) { return c.prio }), [4, 0], "izvan 0 do 4 stisne se")
      gone(s)
    }

    function test_11_a_small_card_has_the_importance_as_an_edge_the_whole_identifier_and_a_title_of_two_lines() {
      var long = "Potro\u0161eni boxevi: nedostaje 214 komada Maje Ga\u0161pari\u0107 na boxu 578 ".repeat(3)
      var s = open({ listKind: "linear" }, [task(1), task(102, { priority: 2, title: long })])
      var c = smalls(s)[0]
      compare(big(s).width, 152, "velika je u\u017ea")
      compare(findByName(c, "linearNum").text, "H-102")
      var edge = findByName(findByName(c, "linearPrio"), "linearEdge")
      verify(edge.visible && edge.width === 3 && edge.mapToItem(c, 0, 0).x === 0, "rub uz lijevu stranicu")
      var t = findByName(c, "linearTitle")
      compare(t.lineCount, 2); compare(c.cut, true)
      verify(t.y >= 0 && t.y + t.height <= c.height, "oba retka stanu u karticu: " + t.height + " u " + c.height)
      gone(s)
    }

    function copyOf(list) { return JSON.parse(JSON.stringify(list)) }
    function test_12_the_same_tasks_again_or_one_changed_do_not_scroll_the_list_to_the_top_nor_make_the_cards_anew() {
      var s = open({ listKind: "linear" }, tasks(50)), list = findByName(s.view, "prsList")
      verify(list.most > 100, "50 zadataka se pomiču")
      list.contentY = 220; wait(60)
      compare(list.contentY, 220)
      var cards = smalls(s), second = cards[20], title20 = second.ident
      verify(cards.length >= 40)
      // every news brings a new array with the same tasks (and a new time of the reading)
      s.otok.linearTasks = copyOf(tasks(50)); s.otok.linearAt = Date.now() + 120000; wait(150)
      compare(list.contentY, 220, "popis ostaje gdje je")
      verify(smalls(s)[20] === second, "kartice nisu stvorene ponovno")
      // one task changes
      var next = copyOf(tasks(50)); var at = Number(title20.split("-")[1]) - 1; next[at].title = "Promijenjen naslov"; next[at].state = "unstarted"; next[3].priority = 1
      s.otok.linearTasks = next; wait(150)
      compare(list.contentY, 220, "i uz jednu promjenu ostaje")
      verify(smalls(s)[20] === second, "ista kartica, novi podaci")
      compare(findByName(smalls(s)[20], "linearTitle").text, "Promijenjen naslov")
      compare(smalls(s)[20].ident, title20)
      gone(s)
    }
    function test_12b_the_service_does_not_make_a_new_list_of_the_same_tasks() {
      var s = service(false)
      var one = [task(1), task(2)]
      s.takeNews({ linear: { issues: one, at: 1000 } })
      var held = s.linearTasks
      s.takeNews({ linear: { issues: copyOf(one), at: 121000 } })
      verify(s.linearTasks === held, "isti sadržaj, isti niz")
      compare(s.linearAt, 121000, "vrijeme čitanja se osvježi")
      var changed = copyOf(one); changed[1].title = "Drugi"
      s.takeNews({ linear: { issues: changed, at: 241000 } })
      verify(s.linearTasks !== held)
      compare(s.linearTasks[1].title, "Drugi")
      s.destroy()
    }
    function test_12c_the_empty_linear_list_with_prs_leaves_a_quiet_sign_not_a_hole() {
      var s = open({ listKind: "linear" }, [])
      var sign = findByName(s.view, "linearEmpty")
      verify(sign && sign.visible, "znak praznog popisa")
      verify(!big(s)); compare(smalls(s).length, 0)
      compare(findAllByName(s.view, "linearEmptyText").length, 0, "bez teksta")
      s.otok.linearAt = 0
      compare(sign.tipText, "Linear još nije pročitan", "nikad pročitan nije isto što i prazan")
      s.otok.linearAt = Date.now()
      compare(sign.tipText.indexOf("Nema zadataka u Linearu"), 0)
      s.otok.linearTasks = tasks(2); wait(150)
      verify(!findByName(s.view, "linearEmpty") || !findByName(s.view, "linearEmpty").visible, "nestaje čim ima zadataka")
      var p = open({ listKind: "prs" }, [])
      verify(!findByName(p.view, "linearEmpty") || !findByName(p.view, "linearEmpty").visible, "u PR prikazu ga nema")
      gone(p); gone(s)
    }

    function test_12d_the_empty_pr_list_with_tasks_leaves_the_same_quiet_sign_with_the_pr_mark() {
      var s = open({ listKind: "prs", openPrs: [] }, tasks(2))
      var sign = findByName(s.view, "prsEmpty")
      verify(sign && sign.visible, "znak praznog PR popisa")
      verify(findByName(s.view, "prsPart").visible, "dio je vidljiv zbog znaka Lineara")
      compare(sign.tipText, "Nema otvorenih PR-ova")
      compare(findAllByName(s.view, "prsEmptyText").length, 0, "bez teksta")
      verify(!findByName(s.view, "linearEmpty") || !findByName(s.view, "linearEmpty").visible, "znak Lineara se ne miješa")
      var ls = open({ listKind: "linear" }, []), lin = findByName(ls.view, "linearEmpty")
      compare(lin.tipText.indexOf("Nema zadataka u Linearu"), 0)
      verify(lin.objectName !== sign.objectName)
      s.otok.openPrs = prs(2); wait(150)
      verify(!findByName(s.view, "prsEmpty") || !findByName(s.view, "prsEmpty").visible, "nestaje čim ima PR-ova")
      var n = open({ listKind: "prs", openPrs: [] }, [])
      verify(!findByName(n.view, "prsPart").visible, "bez PR-ova i bez zadataka dio ostaje skriven")
      verify(!findByName(n.view, "prsEmpty") || !findByName(n.view, "prsEmpty").visible)
      gone(n); gone(ls); gone(s)
    }

    function test_11_the_overview_is_as_high_with_either_list() {
      function frame(props, n) {
        var s = open(Object.assign({ limits: day(), jots: jots(3) }, props), props.listKind === "linear" ? tasks(n) : []), a = findByName(s.view, "prsArea")
        var r = { h: s.view.implicitHeight, area: a.height }
        gone(s); return r
      }
      ;["cards", "rows"].forEach(function(mode) {
        ;[1, 4, 30].forEach(function(n) {
          compare(frame({ linearView: mode, listKind: "linear" }, n), frame({ prsView: mode, openPrs: prs(n) }, n), mode + ": " + n + " zadataka kao PR-ova")
        })
      })
    }
  }
}
