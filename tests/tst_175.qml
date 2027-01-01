import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.75.0: dva prikaza otvorenih PR-ova (velika i male kartice, ili samo male), izbor se pamti. Overview, mock otoka i pravi Service.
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
      property string prsView: "cards"
      property string linearView: "cards"
      property string todayView: "cards"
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
    name: "DvaPrikaza175"
    when: windowShown
    function init() { Style.reduceMotion = false }

    // ---------- the choice is kept (Service) ----------
    function test_01_both_choices_start_as_cards_and_are_independent() {
      var svc = loadRealService()
      compare(svc.prsView, "cards")
      compare(svc.todayView, "cards")
      prefsOf(svc).loaded()
      compare(svc.setView("prs", "rows"), "rows")
      compare(svc.prsView, "rows")
      compare(svc.todayView, "cards", "Danas se ne mijenja")
      compare(svc.toggleTodayView(), "rows")
      compare(svc.setView("prs", "cards"), "cards")
      compare(svc.todayView, "rows", "PR-ovi se ne dira Danas")
      svc.destroy()
    }
    function test_02_the_file_holds_every_field() {
      var svc = loadRealService(), f = prefsOf(svc)
      f.loaded()
      svc.toggleLimitsMode()
      svc.setView("prs", "rows")
      svc.toggleTodayView()
      svc.toggleQuiet()
      compare(JSON.parse(f.text()), { limitsMode: "used", quiet: true, prsView: "rows", linearView: "cards", todayView: "rows" })
      svc.destroy()
    }
    function test_03_a_new_shell_reads_what_was_saved() {
      var svc = loadRealService(), f = prefsOf(svc)
      f._content = '{"limitsMode":"used","quiet":true,"prsView":"rows","todayView":"rows"}'
      f.loaded()
      compare(svc.prsView, "rows"); compare(svc.todayView, "rows"); compare(svc.limitsMode, "used"); verify(svc.hushed)
      svc.destroy()
    }
    function test_04_an_unknown_or_missing_value_is_cards() {
      ;['{"prsView":"vodoravno","todayView":3}', '{"prsView":null}', '{}', 'nije json', '{"limitsMode":"used"}'].forEach(function(text) {
        var svc = loadRealService(), f = prefsOf(svc)
        f._content = text
        f.loaded()
        compare(svc.prsView, "cards", text); compare(svc.todayView, "cards", text)
        svc.destroy()
      })
      var gone = loadRealService()
      prefsOf(gone).loadFailed()
      compare(gone.prsView, "cards"); verify(gone.prefsReady)
      gone.destroy()
    }
    function test_05_a_click_before_the_file_is_read_loses_nothing() {
      var svc = loadRealService(), f = prefsOf(svc)
      verify(!svc.prefsReady)
      svc.setView("prs", "rows")  // cards -> rows, before the saved choice is read
      compare(f.text(), "", "ništa se ne piše prije čitanja: bilo bi pregaženo")
      f._content = '{"limitsMode":"used","quiet":true,"prsView":"cards","todayView":"rows"}'
      f.loaded()
      compare(svc.prsView, "rows", "klik pobjeđuje spremljeno")
      compare(svc.todayView, "rows", "druga strana je čitana")
      compare(svc.limitsMode, "used"); verify(svc.hushed)
      compare(JSON.parse(f.text()), { limitsMode: "used", quiet: true, prsView: "rows", linearView: "cards", todayView: "rows" })
      svc.destroy()
    }
    function test_06_a_click_before_a_missing_file_is_saved_when_it_fails() {
      var svc = loadRealService(), f = prefsOf(svc)
      svc.toggleTodayView()
      f.loadFailed()
      compare(svc.todayView, "rows")
      compare(JSON.parse(f.text()).todayView, "rows")
      svc.destroy()
    }
    function test_07_demo_saves_nothing() {
      var svc = service(true), f = prefsOf(svc)
      svc.setView("prs", "rows")
      compare(f.text(), "")
      svc.destroy()
    }

    // ---------- which PR is the big one ----------
    function big(s) { var b = findAllByName(s.view, "prBig"); return b.length ? b[0] : null }
    function smalls(s) { return findAllByName(s.view, "prCard").concat(findAllByName(s.view, "prRow")) }
    function bigOf(list) { var s = setup({ openPrs: list }, []); wait(40); var b = big(s), n = b ? b.modelData.url.split("/").pop() : ""; gone(s); return n }

    function test_10_big_pr_rule_one_is_Damirs_first_with_failing_checks() {
      compare(bigOf([pr(1, { author: "karlo" }), pr(2), pr(3, { kind: "prfail" }), pr(4, { kind: "prfail" })]), "3")
      compare(bigOf([pr(1, { kind: "prfail", author: "karlo" }), pr(2, { kind: "prdone" }), pr(3, { kind: "prfail", draft: true })]), "3", "nacrt s palim provjerama je i dalje pravilo 1")
    }
    function test_11_big_pr_rule_two_is_Damirs_first_finished_that_is_no_draft() {
      compare(bigOf([pr(1, { kind: "prdone", author: "karlo" }), pr(2, { kind: "prdone", draft: true }), pr(3, { kind: "prwait", author: "karlo" }), pr(4, { kind: "prdone" })]), "4")  // 1.76.0: Damir's own whose checks run now comes before (tst_176)
    }
    function test_12_big_pr_rule_three_is_the_first_whoever_it_is() {
      compare(bigOf([pr(7, { kind: "prwait", author: "karlo" }), pr(8, { kind: "prwait", author: "karlo" })]), "7")  // 1.76.0: only Karlo's, else Damir's waiting one is first
      compare(bigOf([pr(5, { kind: "prfail", author: "karlo" }), pr(6, { kind: "prdone", author: "karlo" })]), "5", "samo Karlovi: nikad crven, prvi je velik")
      var s = setup({ openPrs: [pr(5, { kind: "prfail", author: "karlo" })] }, []); wait(40)
      verify(String(big(s).ink) !== String(Commons.Color.urgent), "Karlov PR nikad nije crven")
      gone(s)
    }
    function test_13_big_ink_is_red_only_for_Damirs_unseen_failure_and_a_right_click_keeps_it_big() {
      var s = setup({ openPrs: [pr(1, { kind: "prfail" }), pr(2)] }, []); wait(40)
      compare(String(big(s).ink), String(Commons.Color.urgent))
      mouseClick(big(s), 20, 20, Qt.RightButton); wait(40)
      compare(s.otok.seenPrs, ["https://github.com/o/r/pull/1"])
      compare(big(s).modelData.url.split("/").pop(), "1", "ostaje velik")
      compare(String(big(s).ink).toLowerCase(), String(s.view.signInk.prs).toLowerCase(), "gubi crvenu")
      gone(s)
    }
    function test_14_no_big_one_in_the_view_of_small_cards() {
      var s = setup({ openPrs: prs(3), prsView: "rows" }, []); wait(40)
      compare(big(s), null)
      compare(smalls(s).length, 3)
      compare(findAllByName(s.view, "prRow").length, 3, "redci, ne male kartice")
      compare(smalls(s)[0].width, findByName(s.view, "prsList").width - 2 * findByName(s.view, "prsList").out, "redci su cijele širine")
      gone(s)
    }

    // ---------- heights, with and without the row of cards on top ----------
    function band(s, on) { s.otok.setFilm(on ? 1 : 0, []); wait(400) }
    function areaOf(s) { return findByName(s.view, "prsArea") }
    function topOf(s, name) { return findByName(s.view, name).mapToItem(s.view, 0, 0).y }
    function cardH(s) { return 36 }

    function test_20_area_and_cards_for_1_2_4_5_and_20_prs_in_both_views_with_and_without_the_band() {
      ;[false, true].forEach(function(withBand) {
        ;["cards", "rows"].forEach(function(mode) {
          ;[1, 2, 4, 5, 20].forEach(function(n) {
            var s = setup({ openPrs: prs(n), prsView: mode, limits: day(), jots: jots(3) }, [])
            band(s, withBand)
            var tag = (withBand ? "traka " : "bez trake ") + mode + " " + n + " PR-ova"
            compare(s.view.prMost, 4, tag + ": najviše kartica")
            // The rows of the view "Redci" are lower and closer than the small cards (1.81.0, seven of them in the area).
            var h = mode === "rows" ? 21 : cardH(s), gap = mode === "rows" ? 2 : 6, list = findByName(s.view, "prsList"), listed = mode === "cards" ? n - 1 : n
            var shown = Math.min(s.view.prShown, listed)
            var stack = shown > 0 ? shown * h + (shown - 1) * gap : 0
            compare(list.height, mode === "cards" ? 162 : stack, tag + ": visina popisa")
            compare(areaOf(s).height, list.height, tag + ": visina područja")
            if (n >= 4 || mode === "cards") compare(findByName(s.view, "prsList").rows, s.view.prShown)
            if (s.view.prShown === s.view.listMost) verify(list.height <= 162, tag + ": najviše " + list.height)
            if (mode === "cards") {
              compare(big(s).height, areaOf(s).height, tag + ": velika je visoka kao područje")
              compare(big(s).width, n === 1 ? areaOf(s).width : 202, tag + ": širina velike")
              if (n >= 3) compare(smalls(s)[0].mapToItem(s.view, 0, 0).x - big(s).mapToItem(s.view, 0, 0).x, 210, tag + ": male su 8 desno od velike")
            } else compare(big(s), null)
            smalls(s).forEach(function(c) { compare(c.height, h, tag + ": visina male") })
            // Zapiši and Limiti begin at the same height whatever is above them.
            verify(Math.abs(topOf(s, "jotPart") - topOf(s, "limitsPart")) <= 1, tag + ": Zapiši " + topOf(s, "jotPart") + ", Limiti " + topOf(s, "limitsPart"))
            gone(s)
          })
        })
      })
    }
    function test_21_the_cards_stand_in_whole_steps_and_the_edge_does_not_fade_while_whole_cards_fit() {
      var s = setup({ openPrs: prs(20), prsView: "rows" }, [])
      band(s, true)
      var list = findByName(s.view, "prsList")
      compare(list.height, 159, "sedam redaka od 21 i šest razmaka od 2")
      verify(list.most > 0)
      verify(!list.layer.enabled, "stanu 7 cijelih redaka: ne blijedi")
      mouseWheel(list, 100, 40, 0, -60); wait(40)
      verify(list.contentY > 0, "kotačić pomiče popis")
      verify(list.layer.enabled, "odrezana kartica na dnu: blijedi")
      verify(findByName(list, "listTrack").visible, "traka kad ima ostatka")
      gone(s)
      var few = setup({ openPrs: prs(3), prsView: "rows" }, [])
      verify(!findByName(few.view, "prsList").layer.enabled)
      verify(!findByName(few.view, "listTrack") || !findByName(few.view, "listTrack").visible)
      gone(few)
    }
    function test_22_the_wheel_moves_the_small_ones_and_never_the_big_one() {
      var s = setup({ openPrs: prs(20) }, [])
      band(s, true)
      var list = findByName(s.view, "prsList"), b = big(s), y0 = b.mapToItem(s.view, 0, 0).y
      mouseWheel(list, 100, 40, 0, -60); wait(40)
      verify(list.contentY > 0)
      var moved = list.contentY
      mouseWheel(b, 60, 40, 0, -60); wait(40)
      compare(list.contentY, moved, "nad velikom se stupac ne pomiče")
      compare(b.mapToItem(s.view, 0, 0).y, y0, "velika stoji")
      gone(s)
    }

    // ---------- the icon is a button ----------
    function headButton(s) { return findByName(s.view, "prsHeadButton") }
    function test_30_the_icon_is_a_button_with_a_bubble_and_a_circle_on_the_mouse() {
      var s = setup({ openPrs: prs(3) }, [])
      wait(40)
      var b = headButton(s), sign = findAllByName(findByName(s.view, "prsPart"), "headSign")[0]
      verify(b !== null)
      compare(b.width, 28); compare(b.height, 28)
      compare(b.Accessible.role, Accessible.Button)
      compare(b.Accessible.name, "Otvoreni PR-ovi · klik bira prikaz")
      var circle = findByName(s.view, "prsHeadCircle")
      compare(circle.width, 28); compare(circle.height, 28)
      near(circle.mapToItem(s.view, 14, 14).x, sign.mapToItem(s.view, sign.contentWidth / 2, 0).x, 1, "krug je na sredini znaka")
      compare(String(circle.color), String(Util.alpha(s.view.signInk.prs, 0.16)), "odabrani popis u mirovanju ima podlogu u boji")
      var x0 = sign.mapToItem(s.view, 0, 0).x
      mouseMove(b, 14, 13); wait(450)
      compare(String(circle.color), String(Util.alpha(s.view.signInk.prs, 0.28)))
      compare(sign.mapToItem(s.view, 0, 0).x, x0, "ikona se ne pomiče")
      var tip = findByName(findByName(s.view, "prsPart"), "headTip")
      compare(tip.opacity, 1); compare(tip.text, "Otvoreni PR-ovi · klik bira prikaz")
      gone(s)
    }
    function near(a, b, eps, what) { verify(Math.abs(a - b) <= eps, what + ": " + a + " ≠ " + b) }
    function pick(s, name) { var b = findByName(s.view, name); mouseClick(b, 13, 13); wait(250) }
    function test_31_a_click_on_a_view_changes_only_its_list_goes_to_the_top_and_closes_the_bubble() {
      var s = setup({ openPrs: prs(20) }, [])
      band(s, true)
      var list = findByName(s.view, "prsList")
      mouseWheel(list, 100, 40, 0, -60); wait(40)
      verify(list.contentY > 0)
      s.view.jobOpen = "neki-posao"
      mouseMove(headButton(s), 14, 13); wait(450)
      mouseClick(headButton(s), 14, 13); wait(250)
      compare(s.otok.prsView, "cards", "klik na ikonu samo otvara kapsulu")
      compare(findByName(findByName(s.view, "prsPart"), "headTip").opacity, 0, "oblačić se zatvorio")
      pick(s, "viewRowsMouse")
      compare(s.otok.prsView, "rows")
      compare(s.otok.todayView, "cards", "Danas se ne mijenja")
      compare(list.contentY, 0, "popis je na vrhu")
      compare(s.view.jobOpen, "neki-posao", "koraci desno se ne diraju s PR-ovima")
      verify(!s.view.listPick, "izbor zatvara kapsulu")
      mouseClick(headButton(s), 14, 13); wait(250)
      pick(s, "viewCardsMouse")
      compare(s.otok.prsView, "cards")
      gone(s)
    }
    function test_32_the_icon_of_today_is_a_button_too_and_pen_and_limits_stay() {
      var s = setup({ openPrs: prs(2), limits: day(), jots: jots(2), doneToday: [{ id: "a", at: Date.now() - 60000, text: "posao", name: "posao", ms: 1000, app: "claude" }] }, [])
      wait(60)
      compare(findAllByName(s.view, "prsHeadButton").length, 1)
      var today = findByName(s.view, "todayHeadButton")
      verify(today !== null && today.enabled, "Danas je gumb")
      compare(today.Accessible.role, Accessible.Button)
      compare(today.Accessible.name, "Danas \u00B7 klik mijenja prikaz")
      verify(findByName(findByName(s.view, "jotPart"), "headSign") !== null, "olovka ostaje znak")
      verify(findByName(findByName(s.view, "limitsPart"), "headSign") !== null, "Limiti ostaju znak")
      compare(findAllByName(s.view, "todayHeadButton").length + findAllByName(s.view, "prsHeadButton").length, 2, "gumbi su samo PR-ovi i Danas")
      gone(s)
    }
    function test_33_the_change_is_only_a_fade() {
      var s = setup({ openPrs: prs(3) }, [])
      wait(40)
      var area = areaOf(s)
      mouseClick(headButton(s), 14, 13); wait(250)
      compare(s.otok.prsView, "cards", "ikona sama ne mijenja prikaz")
      mouseClick(findByName(s.view, "viewRowsMouse"), 13, 13)
      verify(area.opacity < 1 || s.otok.prsView === "rows")
      var seen = false
      for (var i = 0; i < 20; i++) { wait(10); if (area.opacity > 0 && area.opacity < 1) seen = true }
      verify(seen, "prozirnost se mijenja postupno")
      tryCompare(area, "opacity", 1, 600)
      gone(s)
    }

    // ---------- click, right click, bubble ----------
    function test_40_click_opens_and_right_click_marks_seen_on_the_small_and_on_the_big_card() {
      ;["cards", "rows"].forEach(function(mode) {
        var s = setup({ openPrs: [pr(1, { kind: "prfail" }), pr(2), pr(3)], prsView: mode }, [])
        wait(40)
        var cards = smalls(s).concat(big(s) ? [big(s)] : [])
        cards.forEach(function(c) {
          var n = c.modelData.url.split("/").pop()
          mouseClick(c, 30, 14); wait(20)
          verify(s.otok.openedPrs.indexOf(c.modelData.url) >= 0, mode + " klik " + n)
          mouseClick(c, 30, 14, Qt.RightButton); wait(20)
          verify(s.otok.seenPrs.indexOf(c.modelData.url) >= 0, mode + " desni klik " + n)
          verify(s.view.seenHere[c.modelData.url] === true)
        })
        gone(s)
      })
    }
    function test_41_the_bubble_has_the_whole_title_only_when_it_is_cut_then_the_state() {
      var longTitle = "Vrlo dugačak naslov koji se nikako ne može vidjeti u jednom retku male kartice ".repeat(3)
      var s = setup({ openPrs: [pr(1, { text: "Kratko" }), pr(2, { text: longTitle }), pr(3, { text: longTitle, author: "karlocicko", kind: "prfail" })], prsView: "rows" }, [])
      wait(60)
      var cards = smalls(s), tip = findByName(s.view, "rowTip")
      mouseMove(cards[0], 60, 12); mouseMove(cards[0], 64, 12); wait(450)
      compare(tip.opacity, 1)
      compare(tip.text, "horvind-admin\nProvjere su prošle", "Damirov PR: repozitorij, pa stanje (redak ga nema)")
      mouseMove(cards[1], 60, 12); mouseMove(cards[1], 64, 12); wait(450)
      compare(tip.text, longTitle + "\nhorvind-admin\nProvjere su prošle", "cijeli naslov, repozitorij, stanje")
      mouseMove(cards[2], 60, 12); mouseMove(cards[2], 64, 12); wait(450)
      compare(tip.text, longTitle + "\nhorvind-admin · provjere su pale", "Karlov PR: s repozitorijem")
      verify(tip.x >= s.view.pad && tip.x + tip.width <= s.view.width - s.view.pad, "unutar pregleda")
      gone(s)
    }
    function test_42_the_title_of_the_big_card_has_up_to_four_lines_and_a_bubble_when_cut() {
      var longTitle = "Vrlo dugačak naslov koji se ne može vidjeti ".repeat(8)
      var s = setup({ openPrs: [pr(1, { text: longTitle }), pr(2)] }, [])
      wait(60)
      var b = big(s), title = findByName(b, "prTitle")
      verify(title.maximumLineCount <= 4 && title.lineCount <= 4)
      verify(title.truncated)
      mouseMove(b, 60, 40); mouseMove(b, 64, 40); wait(450)
      verify(findByName(s.view, "rowTip").text.indexOf(longTitle) === 0)
      gone(s)
    }
    function test_43_the_colors_of_the_cards_are_from_the_theme_and_there_is_no_hex_in_them() {
      // The whole overview as well: what stands between the components (the columns of the board, Karlo's picture) is theirs too.
      var part = read("Overview.qml") + ["ListCard", "PrRing", "Tag", "PrBase", "PrCard", "PrRow", "Pulse", "PickSign", "UndoButton", "TaskBase", "TaskCard",
                  "LinearButton", "TaskBoard", "BoardCard", "TaskRow"].map(function(name) { return Izvor.component(read, name) }).join("\n")
      compare(part.match(/"#[0-9A-Fa-f]{3,8}"/g), null, "nema upisanih heksova u karticama")
      var s = setup({ openPrs: prs(3) }, [])
      mouseMove(s.view, 890, 5); wait(400)
      var c = smalls(s)[0], g = findByName(c, "cardGround")
      compare(String(g.color), String(Util.alpha(Commons.Color.popups.text, 0.07)))
      compare(String(g.border.color), String(Util.alpha(Commons.Color.popups.text, 0.12)))
      compare(g.radius, 14)
      var bg = findByName(big(s), "cardGround")
      compare(bg.radius, 16)
      compare(String(bg.color), String(Util.alpha(s.view.signInk.prs, 0.11)))
      compare(String(bg.border.color), String(Util.alpha(s.view.signInk.prs, 0.36)))
      mouseMove(c, 40, 10); wait(300)
      compare(String(g.color), String(Util.alpha(Commons.Color.popups.text, 0.12)))
      compare(String(g.border.color), String(Util.alpha(Commons.Color.popups.text, 0.20)))
      gone(s)
    }

    // ---------- nothing moves while a note is typed ----------
    function test_50_typing_moves_nothing_not_even_a_click_on_the_icon_or_new_prs() {
      var s = setup({ openPrs: prs(3), limits: day(), jots: jots(3) }, [])
      band(s, true)
      var jot = topOf(s, "jotPart"), lim = topOf(s, "limitsPart"), part = findByName(s.view, "prsPart").height
      s.otok.startJot(); wait(60)
      s.otok.openPrs = prs(9); wait(150)
      compare(findByName(s.view, "prsPart").height, part, "PR-ovi dolaze dok se tipka")
      compare(topOf(s, "jotPart"), jot); compare(topOf(s, "limitsPart"), lim)
      mouseClick(headButton(s), 14, 13); wait(150)
      compare(findByName(s.view, "prsPart").height, part, "klik na ikonu dok se tipka")
      compare(topOf(s, "jotPart"), jot); compare(topOf(s, "limitsPart"), lim)
      s.otok.typingKey = ""; wait(150)
      verify(Math.abs(topOf(s, "jotPart") - topOf(s, "limitsPart")) <= 1, "poravnanje se vrati")
      gone(s)
    }
    function test_51_the_part_is_hidden_without_prs_and_the_title_is_5_over_the_cards() {
      var s = setup({ openPrs: [] }, [])
      wait(40)
      verify(!findByName(s.view, "prsPart").visible)
      s.otok.openPrs = prs(2); wait(150)
      var head = findAllByName(findByName(s.view, "prsPart"), "headSign")[0].parent
      compare(head.height, 26)
      compare(areaOf(s).mapToItem(s.view, 0, 0).y - (head.mapToItem(s.view, 0, 0).y + head.height), 5, "razmak naslov-popis")
      gone(s)
    }
  }

  // ---------- Danas (1.75.0 B) ----------
  Component { id: fakeNotesComp; QtObject { property var groups: []; property var history: []; property var forgotten: []; property int cleared: 0
    function forget(ids) { forgotten = forgotten.concat([ids]) }
    function clear() { cleared++ } } }
  function ago(min) { return Date.now() - min * 60000 }
  function job(id, min, steps, over) {
    var list = []
    for (var k = 0; k < (steps || 1); k++) list.push({ key: id + "_" + k, at: ago(min) - k * 1000, app: "claude", name: "Claude", text: id + " korak " + k, ms: 60000 })
    return Object.assign({ id: "mark:" + id, key: list[0].key, at: ago(min), app: "claude", name: "Claude", text: "Posao " + id, ms: 60000 * list.length, steps: list }, over || {})
  }
  function jobsN(n, steps) { var out = []; for (var i = 0; i < n; i++) out.push(job("p" + i, 6 * i + 1, i === 0 ? steps : 1)); return out }
  function agents(n) { var out = []; for (var i = 0; i < n; i++) out.push({ id: "w" + i, kind: "work", jobs: [{ key: "w" + i, name: "Agent " + i, text: "Radim " + i, app: "amp", since: Date.now() - 60000 }] }); return out }
  function group(key, n, summary) {
    var notes = []
    for (var i = 0; i < n; i++) notes.push({ id: key + "-" + i, at: ago(2) - i * 1000, summary: summary || "Iva", body: "Bok " + i, app: "Signal" })
    return { key: key, icon: "", notes: notes }
  }
  function stackOf(k, h, most) { var n = 0, t = 0; while (n < k) { var add = (n > 0 ? 6 : 0) + h; if (t + add > most) break; t += add; n++ } return { n: n, h: t } }

  TestCase {
    name: "Danas175"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function tl(s) { return findByName(s.view, "timelineList") }
    function tarea(s) { return findByName(s.view, "todayArea") }
    function dbig(s) { return findByName(s.view, "dayBig") }
    function cardsOf(s) {
      var out = []
      ;["workRow", "doneJob", "noteEntry", "tlPause", "tlMore"].forEach(function(n) { out = out.concat(findAllByName(tl(s), n)) })
      return out.sort(function(a, b) { return a.y - b.y })
    }
    function names(s) { return cardsOf(s).map(function(c) { return c.objectName }) }
    function band(s, on) { s.otok.setFilm(on ? 1 : 0, []); wait(400) }
    function topOf(s, name) { return findByName(s.view, name).mapToItem(s.view, 0, 0).y }
    function near(a, b, eps, what) { verify(Math.abs(a - b) <= eps, what + ": " + a + " ≠ " + b) }
    function todayBtn(s) { return findByName(s.view, "todayHeadButton") }
    function aligned(s, tag) { verify(Math.abs(topOf(s, "jotPart") - topOf(s, "limitsPart")) <= 1, tag + ": Zapiši " + topOf(s, "jotPart") + ", Limiti " + topOf(s, "limitsPart")) }

    function test_01_today_area_and_cards_for_0_1_2_4_5_and_20_in_both_views_with_and_without_the_band() {
      ;[false, true].forEach(function(withBand) {
        ;["cards", "rows"].forEach(function(mode) {
          ;[0, 1, 2, 4, 5, 20].forEach(function(n) {
            var s = setup({ todayView: mode, doneToday: jobsN(n, 1), limits: day(), jots: jots(3) }, [])
            band(s, withBand)
            var tag = (withBand ? "traka " : "bez trake ") + mode + " " + n
            var h = 36, most = 162
            if (n === 0) { verify(!findByName(s.view, "timelinePart").visible, tag + ": bez događaja nema odjeljka"); gone(s); return }
            var col = mode === "cards" ? n - 1 : n, st = stackOf(col, h, most)
            compare(tarea(s).height, mode === "cards" ? 162 : st.h, tag + ": visina područja")
            compare(tl(s).height, mode === "cards" ? 162 : st.h, tag + ": visina popisa")
            if (mode === "cards") {
              compare(dbig(s).height, tarea(s).height, tag + ": velika je visoka kao područje")
              compare(dbig(s).width, n === 1 ? tarea(s).width : 202, tag + ": širina velike")
              if (n > 1) compare(cardsOf(s)[0].mapToItem(s.view, 0, 0).x - dbig(s).mapToItem(s.view, 0, 0).x, 210, tag + ": male su 8 desno od velike")
              compare(cardsOf(s).length, n - 1, tag + ": velika nije u popisu")
            } else { compare(dbig(s), null, tag + ": nema velike"); compare(cardsOf(s).length, n) }
            cardsOf(s).forEach(function(c) { compare(c.height, h, tag + ": visina kartice") })
            aligned(s, tag)
            gone(s)
          })
        })
      })
    }
    function test_02_all_four_pairs_of_views_keep_zapisi_and_limiti_level() {
      ;["cards", "rows"].forEach(function(pv) { ;["cards", "rows"].forEach(function(tv) { ;[3, 5, 12].forEach(function(n) { ;[false, true].forEach(function(withBand) {
        var s = setup({ prsView: pv, todayView: tv, openPrs: prs(n), doneToday: jobsN(n, 1), limits: day(), jots: jots(3) }, [])
        band(s, withBand)
        aligned(s, pv + "/" + tv + " " + n + (withBand ? " traka" : ""))
        gone(s)
      }) }) }) })
    }
    function test_03_the_big_card_is_the_first_agent_else_the_newest_event_and_two_agents_are_big_and_small() {
      var s = setup({ doneToday: jobsN(3, 1) }, agents(2)); wait(60)
      compare(dbig(s).kind, "agent"); compare(dbig(s).work.name, "Agent 0")
      compare(names(s), ["workRow", "doneJob", "doneJob", "doneJob"])
      gone(s)
      var j = setup({ doneToday: jobsN(3, 1) }, []); wait(60)
      compare(dbig(j).kind, "job"); compare(dbig(j).job.text, "Posao p0")
      compare(names(j), ["doneJob", "doneJob"])
      gone(j)
      var one = setup({ doneToday: [] }, agents(1)); wait(60)
      compare(dbig(one).width, tarea(one).width, "sama: cijela širina")
      gone(one)
    }
    function test_04_an_agent_shows_the_word_sada_in_bold_accent_and_a_ring_without_glow() {
      ;["cards", "rows"].forEach(function(mode) {
        var s = setup({ todayView: mode }, agents(2)); wait(60)
        var cards = findAllByName(s.view, "workRow").concat(dbig(s) ? [dbig(s)] : [])
        compare(cards.length, 2)
        cards.forEach(function(c) {
          var clock = findByName(c, "dayClock")
          compare(clock.text, "sada"); verify(clock.font.bold); compare(String(clock.color), String(s.otok.ink(Commons.Color.accent)))
          var ring = findByName(c, "tlRing"); verify(ring.visible); verify(ring.width >= 12, "prsten " + ring.width)
          verify(!findByName(c, "tlGlow") || !findByName(c, "tlGlow").visible, "nema sjaja")
          compare(String(ring.tint), String(s.otok.ink(Commons.Color.accent)))
        })
        gone(s)
      })
      var old = setup({ todayView: "rows" }, [{ id: "w9", kind: "work", jobs: [{ key: "w9", name: "A", text: "dugo", app: "amp", since: Date.now() - 40 * 60000 }] }]); wait(60)
      compare(String(findByName(findByName(old.view, "workRow"), "tlRing").tint), String(Commons.Color.warning), "žuta nakon 30 min")
      gone(old)
    }
    function test_05_plus_n_and_the_pause_are_lines_without_a_card_16_high() {
      var s = setup({ todayView: "rows", doneToday: [job("a", 10, 1), job("b", 20, 1), job("c", 400, 1)] }, agents(1)); s.view.more = 3; wait(60)
      compare(names(s), ["workRow", "tlMore", "doneJob", "doneJob", "tlPause", "doneJob"])
      var c = cardsOf(s)
      compare(c[1].height, 16); compare(c[4].height, 16)
      var h5 = s.view.prCardH
      compare(c[1].y, c[0].y + h5 + 6, "+N je prvi ispod agenata")
      compare(c[4].y, c[3].y + h5 + 6, "stanka stoji među karticama s razmakom 6")
      compare(c[5].y, c[4].y + 16 + 6)
      compare(findByName(c[4], "pauseText").text, "\u{F0594} 6h", "mjesec i sati")
      compare(findByName(c[1], "moreText").text, "+3")
      gone(s)
    }
    function test_06_a_pause_right_after_the_big_card_is_the_first_line_of_the_column() {
      var s = setup({ todayView: "cards", doneToday: [job("a", 10, 1), job("b", 400, 1)] }, []); wait(60)
      compare(dbig(s).job.text, "Posao a")
      compare(names(s), ["tlPause", "doneJob"])
      compare(cardsOf(s)[0].y, 0); compare(cardsOf(s)[1].y, 22)
      compare(tarea(s).height, 162)
      gone(s)
    }
    function test_07_the_open_small_card_grows_inside_the_list_one_is_open_and_a_step_opens_its_chat() {
      ;["cards", "rows"].forEach(function(mode) {
        ;[2, 12].forEach(function(steps) {
          var list = jobsN(8, 1); list[2] = job("tri", 20, steps); list[4] = job("pet", 30, 2)
          var s = setup({ todayView: mode, doneToday: list }, []); wait(60)
          var cards = findAllByName(tl(s), "doneJob"), h = s.view.prCardH
          var row = cards.filter(function(c) { return c.job.text === "Posao tri" })[0]
          verify(!findByName(row, "doneSteps").visible)
          mouseClick(row, 40, 10); wait(40)
          verify(row.open, mode + " otvoreno")
          compare(row.height, h + steps * 21 + 6, mode + " " + steps + " koraka: kartica raste")
          compare(findAllByName(row, "doneStep").length, steps)
          compare(findAllByName(row, "doneStep")[0].height, 21)
          var other = cards.filter(function(c) { return c.job.text === "Posao pet" })[0]
          other.clicked(); wait(40)
          verify(other.open && !row.open, "najviše jedan otvoren")
          other.clicked(); wait(40)
          verify(!other.open)
          row.clicked(); wait(60)
          var step = findAllByName(row, "doneStep")[1]
          mouseClick(step, 60, 10); wait(40)
          compare(s.otok.openedJobs.length, 1, "klik na korak otvara razgovor")
          compare(s.otok.openedJobs[0].text, "tri korak 1")
          verify(row.open, "kartica ostaje otvorena")
          gone(s)
        })
      })
    }
    function test_08_a_job_with_one_step_opens_at_once_and_an_agent_and_a_group_have_their_own_click() {
      var box = fakeNotesComp.createObject(root, { groups: [group("g1", 3)] })
      var s = setup({ todayView: "rows", notes: box, doneToday: [job("a", 10, 1)] }, agents(1)); wait(60)
      var c = cardsOf(s)
      mouseClick(c[0], 60, 10); wait(30)
      compare(s.otok.openedJobs.length, 1, "agent")
      mouseClick(c[1], 60, 10); wait(30)
      compare(s.otok.openedNotes, ["g1"], "skupina otvara najnoviju")
      mouseClick(c[2], 60, 10); wait(30)
      compare(s.otok.openedJobs.length, 2, "posao s jednim korakom")
      verify(!c[2].open)
      gone(s); box.destroy()
    }
    function test_09_a_group_is_one_card_the_cross_shows_on_the_mouse_and_deletes_the_whole_group() {
      ;["rows", "column", "big"].forEach(function(mode) {
        var box = fakeNotesComp.createObject(root, { groups: [group("g1", 3, "Naslov skupine " + "dug ".repeat(12))] })
        // The notification is at 2 min: a job of 1 min is the big card (the group is in the column), one of 10 min is under it.
        var s = setup({ todayView: mode === "rows" ? "rows" : "cards", notes: box, doneToday: [job("a", mode === "big" ? 10 : 1, 1)] }, []); wait(60)
        var card = mode === "big" ? dbig(s) : findByName(s.view, "noteEntry")
        verify(card !== null && card !== undefined, mode)
        compare(card.kind, "note"); compare(card.objectName, mode === "big" ? "dayBig" : "noteEntry")
        compare(findAllByName(s.view, "noteForget").filter(function(c) { return c.visible }).length, 1, "skupina je jedan redak s jednim križićem")
        var cross = findByName(card, "noteForget")
        verify(!cross.enabled && cross.opacity === 0, mode + ": križić se ne vidi bez miša")
        compare(cross.height, 28)
        var words = findByName(card, "entryText"), w0 = words.width
        mouseMove(card, 60, 10); mouseMove(card, 63, 11); wait(300)
        verify(cross.enabled && cross.opacity === 1, mode + ": križić na miš")
        if (mode === "rows") { compare(words.width, w0, "naslov se ne mijenja"); compare(findByName(card, "daySign").opacity, 0, "znak se sakrije") }
        else if (mode === "column") verify(words.width < w0, "naslov se skrati dok je miš na kartici")
        else { compare(words.width, w0); verify(cross.y > card.height / 2, "velika: dolje desno") }
        mouseClick(cross, 12, 12); wait(40)
        compare(box.forgotten, [["g1-0", "g1-1", "g1-2"]], mode + ": briše cijelu skupinu")
        compare(s.otok.openedNotes.length, 0, "križić ne otvara skupinu")
        gone(s); box.destroy()
      })
    }
    function test_10_the_bin_still_clears_only_notifications() {
      var box = fakeNotesComp.createObject(root, { groups: [group("g1", 1)] })
      var s = setup({ notes: box, doneToday: [job("a", 10, 1)] }, []); wait(60)
      verify(findByName(s.view, "clearNotes").visible)
      findByName(s.view, "clearNotes").clicked()
      compare(box.cleared, 1)
      gone(s); box.destroy()
    }
    function test_11_the_big_card_with_steps_has_its_own_wheel_and_the_column_stands() {
      ;[2, 12].forEach(function(steps) {
        var s = setup({ todayView: "cards", doneToday: [job("velik", 5, steps)].concat(jobsN(9, 1).slice(1)) }, []); band(s, true)
        var big = dbig(s), colList = tl(s)
        verify(!findByName(big, "doneSteps").visible)
        mouseClick(big, 60, 30); wait(60)
        verify(big.open, "velika se otvara")
        compare(big.height, tarea(s).height, "velika ne mijenja veličinu")
        verify(tarea(s).height >= 157 || tarea(s).height === 162, "vidi se 5 koraka: " + tarea(s).height)
        var list = findByName(big, "bigSteps")
        verify(list.height >= 5 * 21, "pet koraka: " + list.height)
        compare(findAllByName(list, "doneStep").length, steps)
        if (steps === 12) {
          verify(list.most > 0)
          var y0 = colList.contentY
          mouseWheel(list, 60, 40, 0, -60); wait(40)
          verify(list.contentY > 0, "kotačić pomiče korake")
          compare(colList.contentY, y0, "stupac stoji")
          mouseWheel(colList, 100, 40, 0, -60); wait(40)
          verify(colList.contentY > 0 || colList.most === 0)
          verify(list.contentY > 0, "koraci ostaju")
        }
        list.contentY = 0; wait(20)
        mouseClick(findAllByName(list, "doneStep")[0], 60, 8); wait(40)
        compare(s.otok.openedJobs[0].text, "velik korak 0")
        mouseClick(big, 60, 12); wait(40)
        verify(!big.open, "klik na zaglavlje zatvara")
        gone(s)
      })
    }
    function test_12_a_newer_event_turns_the_open_big_job_into_the_first_small_open_card() {
      var s = setup({ todayView: "cards", doneToday: [job("stari", 5, 4)].concat(jobsN(9, 1).slice(1)) }, []); band(s, true)
      mouseClick(dbig(s), 60, 30); wait(40)
      verify(dbig(s).open)
      tl(s).contentY = 20
      s.otok.doneToday = [job("novi", 1, 1)].concat(s.otok.doneToday); wait(100)
      compare(dbig(s).job.text, "Posao novi")
      var first = cardsOf(s)[0]
      compare(first.job.text, "Posao stari")
      verify(first.open, "ostaje otvoren")
      compare(tl(s).contentY, 0, "stupac ide na vrh")
      verify(!dbig(s).open)
      gone(s)
    }
    function test_13_the_whole_title_is_in_the_bubble_only_when_it_is_cut() {
      var longTitle = "Vrlo dugačak naslov posla koji se ne može vidjeti u jednom retku ".repeat(4)
      var s = setup({ todayView: "rows", doneToday: [job("kratko", 5, 1), job("dugo", 10, 1, { text: longTitle })] }, []); wait(60)
      var c = cardsOf(s), tip = findByName(s.view, "rowTip")
      mouseMove(c[0], 60, 12); mouseMove(c[0], 64, 12); wait(450)
      var hm = function(j) { return Qt.formatTime(new Date(j.at), "HH:mm") + " \u00B7 1 min" }
      compare(tip.opacity, 1); compare(tip.text, hm(c[0].job))
      mouseMove(c[1], 60, 12); mouseMove(c[1], 64, 12); wait(450)
      compare(tip.text, longTitle + "\n" + hm(c[1].job))
      verify(tip.x >= s.view.pad && tip.x + tip.width <= s.view.width - s.view.pad, "unutar pregleda")
      gone(s)
    }
    function test_14_the_icon_changes_only_today_and_goes_to_the_top_and_closes_the_bubble_and_the_open_job() {
      var s = setup({ openPrs: prs(3), doneToday: jobsN(12, 3) }, []); band(s, true)
      var list = tl(s)
      mouseWheel(list, 100, 40, 0, -60); wait(40)
      verify(list.contentY > 0)
      s.view.jobOpen = "mark:p0"
      mouseMove(todayBtn(s), 14, 13); wait(450)
      compare(findByName(findByName(s.view, "timelinePart"), "headTip").opacity, 1)
      mouseClick(todayBtn(s), 14, 13); wait(250)
      compare(s.otok.todayView, "rows"); compare(s.otok.prsView, "cards", "PR-ovi se ne mijenjaju")
      compare(list.contentY, 0); compare(s.view.jobOpen, "")
      compare(findByName(findByName(s.view, "timelinePart"), "headTip").opacity, 0)
      mouseClick(headButton(s), 14, 13); wait(250)
      mouseClick(findByName(s.view, "viewRowsMouse"), 13, 13); wait(250)
      compare(s.otok.prsView, "rows"); compare(s.otok.todayView, "rows", "Danas se ne mijenja s PR-ovima")
      mouseClick(todayBtn(s), 14, 13); wait(250)
      compare(s.otok.todayView, "cards")
      gone(s)
    }
    function test_15_the_height_follows_the_content_but_never_passes_the_most() {
      var s = setup({ todayView: "rows", doneToday: jobsN(1, 1), limits: day(), jots: jots(2) }, []); band(s, true)
      compare(tarea(s).height, 36)
      s.otok.doneToday = jobsN(3, 1); wait(100)
      compare(tarea(s).height, 3 * 36 + 2 * 6)
      s.otok.doneToday = jobsN(30, 1); wait(100)
      compare(tarea(s).height, 162)
      s.otok.todayView = "cards"; wait(200)
      compare(tarea(s).height, 162)
      gone(s)
    }
    function test_16_typing_in_the_view_of_cards_moves_neither_a_new_pr_nor_a_new_event() {
      ;["cards", "rows"].forEach(function(mode) {
        var s = setup({ prsView: mode, todayView: mode, openPrs: prs(3), doneToday: jobsN(2, 1), limits: day(), jots: jots(3) }, [])
        band(s, true)
        var field = findByName(s.view, "jotInput"), at = field.mapToItem(s.view, 0, 0).y
        var jot = topOf(s, "jotPart"), lim = topOf(s, "limitsPart"), tlh = findByName(s.view, "timelinePart").height, ph = findByName(s.view, "prsPart").height
        s.otok.startJot(); wait(60)
        field.forceActiveFocus()
        s.otok.openPrs = prs(9); wait(150)
        s.otok.doneToday = jobsN(9, 1); wait(150)
        s.view.rows = agents(2); wait(150)
        compare(field.mapToItem(s.view, 0, 0).y, at, mode + ": polje stoji")
        compare(topOf(s, "jotPart"), jot); compare(topOf(s, "limitsPart"), lim)
        compare(findByName(s.view, "timelinePart").height, tlh, mode + ": visina Danas se ne mijenja")
        compare(findByName(s.view, "prsPart").height, ph)
        s.otok.typingKey = ""; wait(200)
        aligned(s, mode + " nakon tipkanja")
        gone(s)
      })
    }
    function test_17_the_part_with_a_frozen_height_still_shows_the_first_event_that_comes_while_typing() {
      var s = setup({ todayView: "cards", openPrs: prs(3), doneToday: [], limits: day(), jots: jots(3) }, []); wait(60)
      verify(!findByName(s.view, "timelinePart").visible)
      var jot = topOf(s, "jotPart")
      s.otok.startJot(); wait(60)
      s.otok.doneToday = jobsN(3, 1); wait(150)
      compare(topOf(s, "jotPart"), jot, "Zapiši stoji")
      s.otok.typingKey = ""; wait(200)
      verify(findByName(s.view, "timelinePart").visible)
      aligned(s, "nakon tipkanja")
      gone(s)
    }
    function test_19_the_measures_of_the_cards_follow_the_sketch() {
      var s = setup({ todayView: "cards", doneToday: jobsN(4, 3) }, []); band(s, true)
      var big = dbig(s), small = cardsOf(s)[0]
      var pic = findByName(big, "entryIcon"), title = findByName(big, "entryText")
      compare(pic.x, 12); compare(pic.y, 11); compare(pic.width, 36)
      compare(title.x, 12); compare(title.y, 57); compare(title.width, 202 - 24)
      verify(title.font.bold)
      var count = findByName(big, "dayCount")
      compare(count.visible, true); compare(count.y, 11 + (36 - 16) / 2); compare(count.x + count.width, 202 - 12)
      var sp = findByName(small, "entryIcon"), st = findByName(small, "entryText")
      compare(sp.x, 10); compare(sp.width, 22); compare(st.x, 41)
      verify(!st.font.bold)
      compare(findByName(small, "daySign").x, 41, "znak stanja ispod naslova")
      verify(findByName(small, "daySign").y > st.y + st.height - 1, "znak je ispod naslova")
      gone(s)
      var r = setup({ todayView: "rows", doneToday: jobsN(2, 3) }, []); band(r, true)
      var w = cardsOf(r)[0], wp = findByName(w, "entryIcon"), wt = findByName(w, "entryText")
      compare(wp.x, 11); compare(wp.width, 22); compare(wt.x, 42)
      compare(w.width, 430)
      verify(!findByName(w, "dayClock").visible, "redak ne piše sat (1.93.0)")
      var ws = findByName(w, "daySign")
      near(ws.x + ws.width, 430 - 11, 0.5, "znak stanja je 11 od desnog ruba")
      verify(findByName(w, "dayCount").x + findByName(w, "dayCount").width <= ws.x, "broj koraka je ispred znaka")
      gone(r)
    }
    function test_18_the_cards_of_the_day_use_only_the_colors_of_the_theme() {
      var part = ["DayCard", "TodayRow"].map(function(name) { return Izvor.component(read, name) }).join("\n")
      compare(part.match(/"#[0-9A-Fa-f]{3,8}"/g), null)
      var s = setup({ todayView: "cards", doneToday: jobsN(3, 1) }, []); wait(60)
      mouseMove(s.view, 890, 5); wait(400)
      var big = dbig(s), g = findByName(big, "cardGround")
      compare(String(g.color), String(Util.alpha(s.view.signInk.done, 0.11)))
      compare(String(g.border.color), String(Util.alpha(s.view.signInk.done, 0.36)))
      compare(g.radius, 16)
      var small = findByName(cardsOf(s)[0], "cardGround")
      compare(String(small.color), String(Util.alpha(Commons.Color.popups.text, 0.07)))
      compare(small.radius, 14)
      gone(s)
    }
    function headButton(s) { return findByName(s.view, "prsHeadButton") }
  }

  // ---------- the fixes after the review of the look (1.75.0) ----------
  TestCase {
    name: "Popravci175"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function tl(s) { return findByName(s.view, "timelineList") }
    function tarea(s) { return findByName(s.view, "todayArea") }
    function dbig(s) { return findByName(s.view, "dayBig") }
    function band(s, on) { s.otok.setFilm(on ? 1 : 0, []); wait(400) }
    function near(a, b, eps, what) { verify(Math.abs(a - b) <= eps, what + ": " + a + " ≠ " + b) }
    function dayCards(s) {
      var out = []
      ;["workRow", "doneJob", "noteEntry"].forEach(function(n) { out = out.concat(findAllByName(tl(s), n)) })
      return out
    }

    function test_60_a_picture_that_is_missing_has_the_ground_of_a_face_and_the_glyph_in_the_middle() {
      var s = setup({ todayView: "cards", doneToday: jobsN(3, 1) }, []); wait(60)
      var cards = [dbig(s)].concat(dayCards(s).filter(function(c) { return c !== dbig(s) }))
      verify(cards.length >= 2)
      cards.forEach(function(c) {
        var pic = findByName(c, "entryIcon"), big = c.big
        verify(!pic.pictured, "slika se ne učita")
        var ground = findByName(pic, "entryIconGround")
        verify(ground !== null && ground.visible, "podloga kutije")
        compare(String(ground.color), String(Util.alpha(Commons.Color.popups.text, 0.10)))
        compare(ground.radius, pic.radius)
        compare(pic.width, big ? 36 : 22)
        var glyph = findByName(pic, "entryGlyph")
        verify(glyph !== null && glyph.visible)
        compare(glyph.font.pixelSize, big ? 20 : 13)
        near(glyph.mapToItem(pic, glyph.width / 2, 0).x, pic.width / 2, 0.6, "znak u sredini")
      })
      // A picture that is given but does not load looks the same.
      var pic0 = findByName(dbig(s), "entryIcon")
      pic0.source = "file:///nema/slike.png"; wait(60)
      verify(!pic0.pictured); verify(findByName(pic0, "entryIconGround").visible)
      gone(s)
    }
    function test_61_the_sign_of_the_state_in_the_big_pr_starts_at_the_title_and_the_small_one_stays_centered() {
      var s = setup({ prsView: "cards", openPrs: prs(3) }, []); wait(60)
      var big = findByName(s.view, "prBig"), sign = findByName(big, "prSign")
      compare(sign.horizontalAlignment, Text.AlignLeft); compare(sign.x, 12)
      compare(sign.x, findByName(big, "prTitle").x, "znak počinje ondje gdje naslov")
      var small = findAllByName(s.view, "prCard")[0]
      compare(findByName(small, "prSign").horizontalAlignment, Text.AlignHCenter); compare(findByName(small, "prSign").x, 10)
      gone(s)
    }
    function test_62_the_circle_and_the_place_to_click_are_on_the_seen_middle_of_the_sign() {
      var s = setup({ openPrs: prs(3), doneToday: jobsN(3, 1) }, []); wait(60)
      ;[["prsPart", "prsHeadButton"], ["timelinePart", "todayHeadButton"]].forEach(function(p) {
        var part = findByName(s.view, p[0]), sign = findAllByName(part, "headSign")[0], circle = findByName(part, "prsHeadCircle"), btn = findByName(part, p[1])
        sign.color = "black"; wait(30)
        var gi = grabImage(root), at = sign.mapToItem(root, 0, 0), lo = -1, hi = -1
        for (var cx = 0; cx < 22; cx++) for (var cy = 0; cy < 24; cy++) if (gi.pixel(Math.round(at.x) + cx, Math.round(at.y) + cy).r < 0.6) { if (lo < 0) lo = cx; hi = cx; break }
        var middle = sign.x + (lo + hi + 1) / 2  // the columns that have ink in them: the middle that is seen
        near(circle.x + circle.width / 2, middle, 0.5, p[0] + ": krug")
        near(btn.x + btn.width / 2, middle, 0.5, p[0] + ": mjesto za klik")
      })
      gone(s)
    }
    function test_63_the_bubble_of_the_cross_is_over_the_next_card() {
      var box = fakeNotesComp.createObject(root, { groups: [group("g1", 2, "Naslov"), group("g2", 1, "Drugi")] })
      var s = setup({ todayView: "rows", notes: box }, []); wait(60)
      var cards = findAllByName(s.view, "noteEntry")
      verify(cards.length >= 1)
      var card = cards[0], cross = findByName(card, "noteForget")
      compare(card.z, 0)
      mouseMove(card, 60, 10); mouseMove(card, 63, 11); wait(100)
      var c = cross.mapToItem(card, cross.width / 2, cross.height / 2)
      mouseMove(card, c.x, c.y); mouseMove(card, c.x + 1, c.y); wait(300)
      verify(cross.hovered, "miš je na križiću")
      verify(card.z > 0, "kartica je iznad sljedeće: " + card.z)
      mouseMove(s.view, 5, 5); wait(300)
      compare(card.z, 0)
      gone(s); box.destroy()
    }
    function test_64_the_steps_of_the_big_card_stand_in_whole_steps_so_the_fifth_does_not_fade() {
      ;[[true, 105], [false, 105]].forEach(function(c) {
        var s = setup({ todayView: "cards", doneToday: jobsN(12, 8) }, []); band(s, c[0])
        s.view.jobOpen = "mark:p0"; wait(150)
        var steps = findByName(dbig(s), "bigSteps")
        compare(tarea(s).height, 162)
        compare(steps.height, c[1], (c[0] ? "traka" : "bez trake") + ": visina koraka")
        compare(steps.height % 21, 0)
        gone(s)
      })
    }
    function test_65_the_list_of_the_day_with_cards_behind_a_pause_is_as_high_as_it_gets() {
      var cases = [[[1, 10, 20, 400], "3 + stanka + 1"], [[1, 10, 20, 30, 400], "4 + stanka + 1"], [[1, 400, 800, 1100], "dvije stanke"], [[1, 10, 20], "sve stane"]]
      ;[false, true].forEach(function(withBand) {
        ;["rows", "cards"].forEach(function(mode) {
          cases.forEach(function(cs) {
            var jobs = cs[0].map(function(m, i) { return job("p" + i, m, 1) })
            if (mode === "cards") jobs.unshift(job("big", 0.5, 1))
            var s = setup({ todayView: mode, prsView: mode, openPrs: prs(20), doneToday: jobs, limits: day(), jots: jots(3) }, [])
            band(s, withBand)
            var tag = (withBand ? "traka " : "bez trake ") + mode + " " + cs[1]
            var most = 162  // the area, as that of the PRs at the left
            if (s.view.tlCounted > s.view.tlRows) compare(tarea(s).height, most, tag + ": ima još kartica, visina je najveća")
            else verify(tarea(s).height <= most + 2, tag + ": sve stane")
            if (cs[1] === "sve stane") {
              if (mode === "cards") compare(tarea(s).height, most, tag + ": kartice: područje je uvijek cijelo")
              else verify(tarea(s).height < most - 1, tag + ": redci: kad sve stane, visina se smanjuje")
            }
            if (mode === "cards") {
              compare(dbig(s).height, tarea(s).height, tag + ": velika Danas")
              if (s.view.tlCounted > s.view.tlRows) compare(findByName(s.view, "prBig").height, dbig(s).height, tag + ": velike kartice lijevo i desno iste visine")
            }
            verify(Math.abs(findByName(s.view, "jotPart").mapToItem(s.view, 0, 0).y - findByName(s.view, "limitsPart").mapToItem(s.view, 0, 0).y) <= 1, tag + ": Zapiši i Limiti")
            gone(s)
          })
        })
      })
    }
    function test_66_the_number_of_a_pr_row_is_body_small_and_the_title_starts_after_four_digits() {
      var s = setup({ prsView: "rows", openPrs: [pr(1000), pr(7, { author: "karlocicko" })] }, []); wait(60)
      var rows = findAllByName(s.view, "prRow")
      compare(rows.length, 2)
      var at = []
      rows.forEach(function(c) {
        var num = findByName(c, "prNumber"), title = findByName(c, "prTitle"), tail = findByName(c, "prTail")
        compare(num.font.pixelSize, Style.font.bodySmall)
        near(num.x, 30, 0.5, "broj počinje isto u svakom retku")
        verify(num.x + num.implicitWidth + 8 <= title.x + 0.5, "naslov je desno od broja, " + (num.x + num.implicitWidth) + " / " + title.x)
        verify(title.x + title.width + (tail.width > 0 ? 8 : 0) <= c.width - 9 - tail.width + 0.5, "naslov ne ulazi u znakove desno")
        at.push(title.x)
      })
      compare(at[0], at[1], "naslovi počinju na istoj crti")
      gone(s)
    }
    function test_67_the_card_stays_lit_while_the_mouse_is_on_the_cross() {
      var box = fakeNotesComp.createObject(root, { groups: [group("g1", 2, "Naslov")] })
      var s = setup({ todayView: "rows", notes: box }, []); wait(60)
      var card = findByName(s.view, "noteEntry"), cross = findByName(card, "noteForget")
      mouseMove(card, 60, 10); mouseMove(card, 63, 11); wait(100)
      var c = cross.mapToItem(card, cross.width / 2, cross.height / 2)
      mouseMove(card, c.x, c.y); mouseMove(card, c.x + 1, c.y); wait(400)
      verify(cross.hovered)
      compare(card.on, true, "kartica je istaknuta")
      compare(String(findByName(card, "cardGround").color), String(Util.alpha(Commons.Color.popups.text, 0.12)))
      mouseMove(s.view, 5, 5); wait(400)
      compare(card.on, false)
      gone(s); box.destroy()
    }
    function test_68_the_word_sada_and_the_ring_use_the_ink_of_the_theme() {
      var was = Commons.Color.background
      Commons.Color.background = "#F5F5F0"
      var s = setup({ todayView: "rows" }, agents(1)); wait(60)
      verify(s.otok.light)
      var card = findByName(s.view, "workRow")
      compare(String(findByName(card, "dayClock").color), String(s.otok.ink(Commons.Color.accent)), "riječ „sada”")
      compare(String(findByName(card, "tlRing").tint), String(s.otok.ink(Commons.Color.accent)), "prsten")
      gone(s)
      Commons.Color.background = was
    }
  }
}
