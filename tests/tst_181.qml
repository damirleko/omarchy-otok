import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.81.0: izbor prikaza u ikoni (kapsula), Redci za oba popisa, tipka za Linear i razlog zašto Linear nema popisa. Overview i mock otoka.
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
      property string linearWhy: ""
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
    name: "Pogledi181"
    when: windowShown
    function init() { Style.reduceMotion = false; root.liveOn = false }
    function cleanup() { Style.reduceMotion = false }

    function open(props, list) {
      var s = setup(Object.assign({ openPrs: prs(4), linearTasks: list || [], linearAt: Date.now() }, props || {}), [])
      wait(80)
      return s
    }
    function click(item) { mouseClick(item, item.width / 2, item.height / 2); wait(260) }
    function cap(s) { return findByName(s.view, "listCapsule") }
    function opened(s) { return cap(s).visible && cap(s).width > 40 }
    function tab(s) { return findByName(s.view, "linearHeadButton") }
    function head(s) { return findByName(s.view, "prsHeadButton") }
    function pick(s, which) { click(findByName(s.view, "view" + which + "Mouse")) }
    function near(a, b, eps, msg) { verify(Math.abs(a - b) <= eps, (msg || "") + " " + a + " vs " + b) }

    // ---------- the capsule ----------
    function test_01_a_click_on_the_shown_icon_opens_the_capsule_and_one_more_closes_it() {
      var s = open({}, tasks(3))
      verify(!opened(s), "zatvorena")
      click(head(s))
      verify(opened(s), "klik na aktivnu ikonu otvara")
      compare(findByName(s.view, "viewCards").visible, true); compare(findByName(s.view, "viewRows").visible, true)
      compare(findAllByName(s.view, "listHead")[0].views.length, 2, "samo Kartice i Redci, nema Ploče")
      click(head(s))
      verify(!opened(s), "drugi klik zatvara")
      gone(s)
    }
    function test_02_a_click_on_an_icon_that_is_not_shown_shows_its_list_and_does_not_open_the_capsule() {
      var s = open({}, tasks(3))
      click(tab(s))
      compare(s.otok.listKind, "linear"); verify(!opened(s))
      click(head(s))
      compare(s.otok.listKind, "prs"); verify(!opened(s))
      gone(s)
    }
    function test_03_the_capsule_closes_when_the_list_changes_or_the_overview_closes() {
      var s = open({ listKind: "linear" }, tasks(3))
      click(tab(s)); verify(opened(s))
      s.otok.listKind = "prs"; wait(300)
      verify(!opened(s), "popis se promijenio")
      click(head(s)); verify(opened(s))
      root.liveOn = true; s.view.live = true; wait(100)
      s.view.live = false; wait(300)
      verify(!opened(s), "pregled se zatvorio")
      gone(s)
    }
    function test_04_a_view_is_chosen_at_once_the_current_one_is_marked_and_the_capsule_closes() {
      var s = open({ listKind: "linear" }, tasks(3))
      click(tab(s))
      var cards = findByName(s.view, "viewCards"), rows = findByName(s.view, "viewRows")
      compare(cards.current, true); compare(rows.current, false)
      pick(s, "Rows")
      compare(s.otok.linearView, "rows"); compare(s.otok.prsView, "cards", "PR-ovi se ne mijenjaju")
      compare(rows.current, true); compare(cards.current, false)
      verify(!opened(s), "kapsula se zatvara nakon izbora (1.89.0)")
      click(tab(s))
      pick(s, "Cards")
      compare(s.otok.linearView, "cards")
      gone(s)
    }
    function test_05_each_list_remembers_its_own_view() {
      var s = open({ listKind: "prs" }, tasks(3))
      click(head(s)); pick(s, "Rows"); click(head(s))
      compare(s.otok.prsView, "rows"); compare(s.otok.linearView, "cards")
      click(tab(s))
      compare(findAllByName(s.view, "linearRow").length, 0, "Linear je još kartice")
      verify(big(s))
      click(tab(s)); pick(s, "Rows"); click(tab(s))
      compare(findAllByName(s.view, "linearRow").length, 3)
      click(head(s))
      compare(findAllByName(s.view, "prRow").length, 4, "PR-ovi su redci")
      gone(s)
    }
    function big(s) { return findByName(s.view, "linearBig") }
    function test_06_the_name_of_a_view_is_in_the_bubble_and_the_capsule_widens_without_a_motion_when_asked() {
      var s = open({}, tasks(2))
      click(head(s))
      var rows = findByName(s.view, "viewRows")
      compare(rows.Accessible.name, "Redci"); compare(findByName(s.view, "viewCards").Accessible.name, "Kartice")
      mouseMove(findByName(s.view, "viewRowsMouse"), 12, 12); wait(500)
      var shown = []
      function walk(it) { if (it.visible && it.opacity > 0.5 && it.text === "Redci") shown.push(it); (it.children || []).forEach(walk) }
      walk(rows)
      verify(shown.length >= 1, "oblačić kaže Redci")
      click(head(s))
      Style.reduceMotion = true
      mouseClick(head(s), 14, 13)
      compare(findByName(s.view, "listHead").reveal, 1, "uz reduceMotion bez prijelaza")
      gone(s)
    }

    // ---------- the rows ----------
    function test_10_linear_rows_have_urgency_state_identifier_title_and_a_pr_sign() {
      var pr1 = { url: "https://github.com/o/r/pull/1", kind: "open" }
      var s = open({ listKind: "linear", linearView: "rows" }, [task(1, { priority: 1, pr: pr1 }), task(2), task(3, { state: "completed" })])
      var rows = findAllByName(s.view, "linearRow")
      compare(rows.length, 3, "svi su redci, nema velike")
      verify(!big(s))
      rows.forEach(function(r) {
        ;["linearPrio", "linearState", "linearId", "linearTitle"].forEach(function(n) { verify(findByName(r, n), n) })
      })
      compare(findByName(rows[0], "linearId").text, "H-1")
      compare(findByName(rows[0], "linearTitle").text, "Zadatak broj 1")
      verify(findByName(rows[0], "linearPr").visible, "znak PR-a kad ga ima")
      verify(!findByName(rows[1], "linearPr").visible)
      compare(rows[0].height, rows[1].height, "isti redci")
      gone(s)
    }
    function test_11_the_linear_button_of_a_row_shows_on_the_mouse_and_covers_neither_the_title_nor_the_pr_sign() {
      var pr1 = { url: "https://github.com/o/r/pull/1", kind: "open" }
      var s = open({ listKind: "linear", linearView: "rows" }, [task(1, { pr: pr1 }), task(2)])
      var r = findAllByName(s.view, "linearRow")[0], b = findByName(r, "linearRowButton"), title = findByName(r, "linearTitle"), sign = findByName(r, "linearPr")
      compare(b.opacity, 0, "bez miša je skrivena")
      mouseMove(r, 100, r.height / 2); wait(300)
      compare(b.opacity, 1, "na mišu se pokaže")
      var bx = b.mapToItem(r, 0, 0).x, tx = title.mapToItem(r, 0, 0).x, sx = sign.mapToItem(r, 0, 0).x
      verify(tx + title.width <= bx + 0.5, "naslov završava prije tipke " + (tx + title.width) + " / " + bx)
      verify(bx + b.width <= sx + 0.5, "tipka je lijevo od znaka PR-a " + (bx + b.width) + " / " + sx)
      mouseClick(findByName(r, "linearRowButtonMouse"), 5, 5); wait(80)
      compare(s.otok.linearOpened, ["H-1"], "tipka otvara zadatak")
      gone(s)
    }
    function test_12_a_click_on_a_row_opens_the_task_and_a_pr_row_opens_the_pr() {
      var s = open({ listKind: "linear", linearView: "rows" }, tasks(2))
      var r = findAllByName(s.view, "linearRow")
      mouseClick(r[1], 60, r[1].height / 2); wait(120)
      compare(s.otok.linearOpened, ["H-2"])
      gone(s)
      var p = open({ prsView: "rows" }, [])
      var pr = findAllByName(p.view, "prRow")
      compare(pr.length, 4)
      mouseClick(pr[0], 60, pr[0].height / 2); wait(120)
      compare(p.otok.openedPrs.length, 1)
      gone(p)
    }
    function test_13_the_height_of_the_overview_is_the_same_for_both_lists_in_each_view() {
      function frame(props, n) {
        var s = open(Object.assign({ limits: day(), jots: jots(3) }, props), props.listKind === "linear" ? tasks(n) : []), a = findByName(s.view, "prsArea")
        var r = { h: s.view.implicitHeight, area: a.height }
        gone(s); return r
      }
      // As before 1.81.0: a list of rows is as high as its rows, a list of cards at least as high as the big card; what must hold is that
      // the same view of the two lists is the same (the height of a row has its own test, 41).
      ;[1, 4, 30].forEach(function(n) {
        compare(frame({ listKind: "linear", linearView: "rows" }, n), frame({ prsView: "rows", openPrs: prs(n) }, n), "redci " + n)
        compare(frame({ listKind: "linear", linearView: "cards" }, n), frame({ prsView: "cards", openPrs: prs(n) }, n), "kartice " + n)
      })
    }
    function test_14_a_long_list_of_rows_scrolls_by_the_wheel() {
      var s = open({ listKind: "linear", linearView: "rows" }, tasks(30))
      var list = findByName(s.view, "prsList")
      verify(list.contentHeight > list.height, "ima što listati")
      mouseWheel(list, 50, 50, 0, -240); wait(200)
      verify(list.contentY > 0, "kotačić lista")
      gone(s)
    }
    function test_15_pr_rows_keep_the_signs_of_the_small_cards() {
      var s = open({ prsView: "rows", openPrs: [pr(1, { kind: "prwait", done: 2, total: 5, conflict: true, comments: 3 }), pr(2, { kind: "prfail" })] }, [])
      var r = findAllByName(s.view, "prRow")
      compare(r.length, 2)
      verify(findByName(r[0], "prRing").visible, "provjere traju")
      compare(findByName(r[0], "prProgress").text, "2 / 5")
      verify(findByName(r[0], "prConflict").visible)
      verify(findByName(r[1], "prChecks").visible, "provjere pale")
      compare(findByName(r[0], "prNumber").text, "#1")
      verify(findByName(r[0], "prTitle").text.length > 0)
      gone(s)
    }

    // ---------- the size of the rows (1.81.0, dorada) ----------
    // The rows of the list that is shown, whole in the area of the list at its top (`list.height`).
    function wholeRows(s, name) {
      var list = findByName(s.view, "prsList")
      return findAllByName(s.view, name).filter(function(r) {
        var y = r.mapToItem(list, 0, 0).y
        return y >= -0.5 && y + r.height <= list.height + 0.5
      })
    }
    function test_40_seven_whole_rows_stand_in_the_area_of_both_lists() {
      var l = open({ listKind: "linear", linearView: "rows", limits: day(), jots: jots(3) }, tasks(20))
      var lr = wholeRows(l, "linearRow")
      verify(lr.length >= 7, "Linear: cijelih redaka " + lr.length)
      verify(lr[0].height <= Style.space(22), "redak je nizak " + lr[0].height)
      gone(l)
      var p = open({ prsView: "rows", openPrs: prs(20), limits: day(), jots: jots(3) }, [])
      var pr = wholeRows(p, "prRow")
      verify(pr.length >= 7, "PR-ovi: cijelih redaka " + pr.length)
      verify(pr[0].height <= Style.space(22), "redak je nizak " + pr[0].height)
      gone(p)
    }
    function test_41_the_rows_have_their_own_height_and_the_area_of_seven_is_not_higher_than_the_old_one() {
      var s = open({ listKind: "linear", linearView: "rows" }, tasks(12))
      var r = findAllByName(s.view, "linearRow")
      verify(r[0].height < s.view.prCardH / 1.5, "redak nije stara kartica " + r[0].height + " / " + s.view.prCardH)
      verify(7 * r[0].height + 6 * Style.space(2) <= 4 * s.view.prCardH + 3 * Style.space(6) + 0.5, "sedam redaka ne treba više mjesta od četiri stare kartice")
      gone(s)
    }
    function test_42_the_wheel_and_the_click_find_the_right_row_on_a_scrolled_list() {
      var s = open({ listKind: "linear", linearView: "rows" }, tasks(20))
      var list = findByName(s.view, "prsList")
      mouseWheel(list, 50, 30, 0, -100); wait(200)
      verify(list.contentY > 0, "pomaknut")
      var r = wholeRows(s, "linearRow")[2]
      var at = r.mapToItem(list, 0, 0).y + r.height / 2
      mouseClick(list, 80, at); wait(120)
      compare(s.otok.linearOpened, [findByName(r, "linearId").text], "klik otvara redak pod mišem")
      gone(s)
      var p = open({ prsView: "rows", openPrs: prs(20) }, [])
      var pl = findByName(p.view, "prsList")
      mouseWheel(pl, 50, 30, 0, -100); wait(200)
      verify(pl.contentY > 0, "pomaknut")
      var q = wholeRows(p, "prRow")[2]
      mouseClick(pl, 80, q.mapToItem(pl, 0, 0).y + q.height / 2); wait(120)
      compare(p.otok.openedPrs, [q.modelData.url], "klik otvara PR pod mišem")
      gone(p)
    }
    function test_43_a_long_identifier_does_not_touch_the_title_and_a_short_one_leaves_no_big_gap() {
      var long = open({ listKind: "linear", linearView: "rows" }, [task(1, { id: "MUL-1234" }), task(2, { id: "DESIGN-123" }), task(3, { id: "H-1" })])
      var rows = findAllByName(long.view, "linearRow"), x0 = findByName(rows[0], "linearTitle").x
      rows.forEach(function(r) {
        var id = findByName(r, "linearId"), t = findByName(r, "linearTitle")
        verify(id.x + id.contentWidth <= t.x - 4, id.text + " dodiruje naslov " + (id.x + id.contentWidth) + " / " + t.x)
        compare(t.x, x0, "stupac je isti za sve redke")
      })
      gone(long)
      var short = open({ listKind: "linear", linearView: "rows" }, [task(101), task(2)])
      var sr = findAllByName(short.view, "linearRow")
      var sid = findByName(sr[0], "linearId"), st = findByName(sr[0], "linearTitle")
      verify(st.x - (sid.x + sid.contentWidth) <= Style.space(12), "razmak uz kratku oznaku " + (st.x - (sid.x + sid.contentWidth)))
      gone(short)
      var prl = open({ prsView: "rows", openPrs: [pr(12345), pr(7)] }, [])
      var pRows = findAllByName(prl.view, "prRow")
      pRows.forEach(function(r) {
        var n = findByName(r, "prNumber"), t = findByName(r, "prTitle")
        verify(n.x + n.contentWidth <= t.x - 4, n.text + " dodiruje naslov")
      })
      gone(prl)
    }
    function test_44_the_signs_and_the_picture_fit_in_the_low_row() {
      var pr1 = { url: "https://github.com/o/r/pull/1", kind: "open" }
      var s = open({ listKind: "linear", linearView: "rows" }, [task(1, { priority: 1, pr: pr1 })])
      var r = findAllByName(s.view, "linearRow")[0]
      ;["linearPrio", "linearState", "linearId", "linearTitle", "linearPr", "linearRowButton"].forEach(function(n) {
        var it = findByName(r, n), y = it.mapToItem(r, 0, 0).y
        verify(y >= 0 && y + it.height <= r.height + 0.5, n + " stane u redak " + y + " + " + it.height + " / " + r.height)
      })
      gone(s)
      var p = open({ prsView: "rows", openPrs: [pr(1, { kind: "prwait", done: 2, total: 5, conflict: true, comments: 3 }), pr(2, { author: "karlo", kind: "prdone" })] }, [])
      findAllByName(p.view, "prRow").forEach(function(row) {
        ;["prSign", "prNumber", "prTitle", "prTail"].forEach(function(n) {
          var it = findByName(row, n), y = it.mapToItem(row, 0, 0).y
          verify(y >= -0.5 && y + it.height <= row.height + 0.5, n + " stane u redak " + y + " + " + it.height + " / " + row.height)
        })
      })
      gone(p)
    }

    // ---------- the tool and the reason ----------
    function test_20_the_round_button_is_on_the_big_card_and_opens_the_task() {
      var s = open({ listKind: "linear" }, tasks(2))
      verify(findByName(big(s), "linearOpenButton").visible)
      mouseClick(findByName(big(s), "linearOpenButtonMouse"), 5, 5); wait(80)
      compare(s.otok.linearOpened, ["H-1"])
      compare(findAllByName(s.view, "linearGo").length, 0, "Kreni više ne postoji")
      gone(s)
    }
    function test_21_a_key_that_is_missing_or_refused_is_an_orange_dot_a_bubble_and_words_in_the_empty_list() {
      ;[["nokey", "Linear: ključ nije spremljen ili je zaključan"], ["refused", "Linear: ključ je odbijen"]].forEach(function(c) {
        var s = open({ listKind: "linear", linearWhy: c[0] }, [])
        verify(findByName(s.view, "linearDot").visible, c[0] + ": točka")
        compare(tab(s).parent.tipText, c[1])
        compare(findByName(s.view, "emptyWords").text, c[1], "razlog je na mjestu popisa")
        gone(s)
      })
    }
    function test_22_limited_and_network_have_no_dot_and_the_bubble_gives_the_last_list_and_its_time() {
      var at = new Date(2025, 11, 20, 14, 30).getTime()
      ;[["network", "Linear: nema veze, popis od 14:30"], ["limited", "Linear: previše upita, popis od 14:30"]].forEach(function(c) {
        var s = open({ listKind: "linear", linearWhy: c[0], linearAt: at }, tasks(2))
        verify(!findByName(s.view, "linearDot").visible, c[0] + ": bez točke")
        compare(tab(s).parent.tipText, c[1])
        compare(smallsOf(s).length + findAllByName(s.view, "linearBig").length, 2, "zadnji popis ostaje")
        gone(s)
      })
    }
    function smallsOf(s) { return findAllByName(s.view, "linearCard") }
    function test_23_without_a_reason_there_is_no_dot_and_the_empty_list_has_no_words() {
      var s = open({ listKind: "linear" }, [])
      verify(!findByName(s.view, "linearDot").visible)
      compare(findAllByName(s.view, "emptyWords").filter(function(w) { return w.visible && w.text !== "" }).length, 0)
      gone(s)
    }
    function test_24_the_service_keeps_the_reason_and_unknown_ones_are_network() {
      var s = service(false)
      compare(s.linearWhy, "")
      ;["nokey", "refused", "limited", "network"].forEach(function(w) { s.takeNews({ linear: { issues: [], at: 1, why: w } }); compare(s.linearWhy, w) })
      s.takeNews({ linear: { issues: [], at: 2, why: "nesto" } }); compare(s.linearWhy, "network")
      s.takeNews({ linear: { issues: [], at: 3, why: "" } }); compare(s.linearWhy, "")
      s.destroy()
    }

    // ---------- the memory (Service) ----------
    function test_30_the_first_value_of_linear_is_the_old_shared_choice_and_a_new_one_is_kept() {
      var svc = loadRealService(), f = prefsOf(svc)
      f._content = '{"prsView":"rows","todayView":"cards"}'
      f.loaded()
      compare(svc.prsView, "rows"); compare(svc.linearView, "rows", "isto što je bilo zajedničko")
      svc.setView("linear", "cards")
      compare(svc.linearView, "cards"); compare(svc.prsView, "rows")
      compare(JSON.parse(f.text()).linearView, "cards")
      svc.destroy()
      var two = loadRealService(), g = prefsOf(two)
      g._content = '{"prsView":"rows","linearView":"cards"}'
      g.loaded()
      compare(two.linearView, "cards", "spremljeno pobjeđuje"); compare(two.prsView, "rows")
      two.destroy()
    }
    function test_31_an_unknown_value_is_cards() {
      ;['{"linearView":"ploca"}', '{"linearView":3}', '{"prsView":"ploca"}', '{}'].forEach(function(text) {
        var svc = loadRealService(), f = prefsOf(svc)
        f._content = text; f.loaded()
        compare(svc.linearView, "cards", text)
        compare(svc.setView("linear", "ploca"), "cards")
        svc.destroy()
      })
    }
    function test_32_the_board_is_kept_for_linear_only() {
      var svc = loadRealService(), f = prefsOf(svc)
      f._content = '{"linearView":"board","prsView":"board"}'; f.loaded()
      compare(svc.linearView, "board"); compare(svc.prsView, "cards", "PR-ovi nemaju ploču")
      compare(svc.setView("prs", "board"), "cards")
      compare(svc.setView("linear", "rows"), "rows")
      compare(svc.setView("linear", "board"), "board")
      compare(JSON.parse(f.text()).linearView, "board")
      svc.destroy()
      var two = loadRealService(), g = prefsOf(two)
      g._content = '{"prsView":"board"}'; g.loaded()
      compare(two.linearView, "cards", "stari zajednički izbor nikad nije ploča")
      two.destroy()
    }
  }
}
