import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// 1.72.0: žuta brojka, T3 Code, limiti van s lijevog klika, lijevi klik s napretkom. Pravi Service, Island, IslandRow, Overview, ActivityCard.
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
      property string todayView: "rows"  // these tests look at the small cards of the whole width (1.75.0: the view of cards has its own tests in tst_175)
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
  function cards(view) { return findAllByName(findByName(view, "strip"), "actCard").sort(function(a, b) { return a.x - b.x }) }
  function words(item, out) {
    out = out || []
    if (!item) return out
    if (item.visible !== false && typeof item.text === "string" && item.text !== "") out.push(item.text)
    var k = item.children || []
    for (var i = 0; i < k.length; i++) words(k[i], out)
    return out
  }
  // A Claude that works: `over` is what watch.py adds (doing, steps, load).
  function claude(i, over) {
    return { id: "c" + i, kind: "work", jobs: [Object.assign({ key: "cc:" + i, name: "Claude", app: "terminal", avatar: "", text: "otok 1.72.0 puna sesija " + i, said: "Zadnja riječ", since: Date.now() - 120000 }, over || {})] }
  }
  function job(i, over) { return claude(i, over).jobs[0] }
  function eightRings() {
    var out = [], lim = function(g, id, name, sh, label, main) { out.push({ provider: main ? "claude" : g.toLowerCase(), accountId: id, account: name, accountFull: name, active: true, group: g, short: sh, rowLabel: label, pct: 20, stale: false, main: main }) }
    lim("Claude", "max", "Claude Max", "5h", "5 h", true); lim("Claude", "max", "Claude Max", "7d", "Tj.", true); lim("Claude Fable", "max", "Claude Max", "7d", "Fable", true)
    lim("Gemini", "", "", "5h", "5 h", false); lim("Gemini", "", "", "7d", "Tj.", false); lim("Google", "", "", "7d", "Tj.", false)
    return out
  }
  readonly property string thread: "66666666-7777-8888-9999-aaaaaaaaaaaa/11111111-2222-3333-4444-555555555555"
  // The open island with the list, on the real service: `act` are the jobs that work.
  function listed(act, props) {
    var s = service(), isl = island(s)
    s.at = "DP-1"
    Object.keys(props || {}).forEach(function(k) { s[k] = props[k] })
    s.active = act
    s.toggleList("DP-1", false)
    return { s: s, isl: isl }
  }
  // The card with rows stays for the mouse on the small island (a left click opens drops since 1.115.0).
  function looked(act, props) {
    var x = listed(act, props)
    x.s.looking = true
    x.s.lookJob = { key: "" }
    x.s.open("list", [], "DP-1")
    return x
  }
  Component { id: rowComp; IslandRow { width: 500; kind: "need"; overview: true; live: true } }
  function unlist(x) { x.isl.destroy(); x.s.destroy() }

  // ---- 1: the yellow number

  TestCase {
    name: "Broj172"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function load(c) { return findByName(c, "cardLoad") }

    // 1: from 80 % the number is before the steps, yellow; it goes past 100.
    function test_1_the_card_has_a_yellow_number_before_the_steps() {
      var s = setup({}, [claude(0, { load: 82, doing: "write", steps: { n: 3, of: 6, text: "x" } }), claude(1, { load: 104, doing: "run" })])
      wait(60)
      var cs = cards(s.view)
      verify(load(cs[0]).visible)
      compare(load(cs[0]).text, "82 %")
      compare(String(load(cs[0]).color), String(s.otok.ink(Commons.Color.warning)), "žuta, kao dugo radi")
      var steps = findByName(cs[0], "cardStepsText")
      verify(load(cs[0]).mapToItem(cs[0], 0, 0).x < steps.mapToItem(cs[0], 0, 0).x, "brojka je ispred koraka")
      compare(load(cs[1]).text, "104 %", "preko granice raste i ostaje žuta")
      compare(String(load(cs[1]).color), String(s.otok.ink(Commons.Color.warning)))
      gone(s)
    }
    function test_1_without_the_number_the_card_is_as_it_was() {
      var s = setup({}, [claude(0, { doing: "write", steps: { n: 3, of: 6, text: "x" } }), claude(1, { load: 0 }), claude(2, { load: 79 })])
      wait(60)
      cards(s.view).forEach(function(c, i) { verify(!load(c).visible, "kartica " + i + " bez brojke") })
      gone(s)
    }
    function test_1_the_number_changes_the_text_not_the_card_nor_its_places() {
      var rows = [claude(0, { load: 85, doing: "read" }), claude(1, { doing: "run" })]
      var s = setup({}, rows)
      wait(60)
      var before = cards(s.view), places = before.map(function(c) { return [c.x, c.y, c.width, c.height].join() }), title = findByName(before[0], "cardTitle")
      s.view.fresh = { c0: { id: "c0", kind: "work", jobs: [Object.assign({}, rows[0].jobs[0], { load: 104 })] } }
      wait(60)
      var after = cards(s.view)
      compare(after[0], before[0])
      compare(findByName(after[0], "cardTitle"), title)
      compare(load(after[0]).text, "104 %")
      compare([after[0].x, after[0].y, after[0].width, after[0].height].join(), places[0])
      var x0 = findByName(after[0], "cardSign").mapToItem(after[0], 0, 0).x
      s.view.fresh = { c0: { id: "c0", kind: "work", jobs: [Object.assign({}, rows[0].jobs[0], { load: 100 })] } }
      wait(60)
      compare(findByName(after[0], "cardSign").mapToItem(after[0], 0, 0).x, x0, "znak ne skače kad brojka ima manje znamenki")
      gone(s)
    }
    function test_1_the_steps_with_one_more_digit_and_a_number_over_100_move_nothing() {
      var base = { load: 99, doing: "run", steps: { n: 9, of: 12, text: "x" } }
      var s = setup({}, [claude(0, base)])
      wait(60)
      var c = cards(s.view)[0], title = findByName(c, "cardTitle")
      var at = function() { return [findByName(c, "cardSign").mapToItem(c, 0, 0).x, findByName(c, "cardStepsText").mapToItem(c, 0, 0).x + findByName(c, "cardStepsText").width, load(c).mapToItem(c, 0, 0).x, title.width, title.height].join() }
      var first = at()
      for (var i = 0; i < 3; i++) {
        var next = [{ load: 104, steps: { n: 10, of: 12, text: "x" } }, { load: 100, steps: { n: 12, of: 12, text: "x" } }, { load: 99, steps: { n: 9, of: 12, text: "x" } }][i]
        s.view.fresh = { c0: { id: "c0", kind: "work", jobs: [Object.assign({}, base, { key: "cc:0", name: "Claude", app: "terminal", text: "otok 1.72.0 puna sesija 0", said: "x", since: Date.now() - 120000 }, next)] } }
        wait(60)
        compare(at(), first, "korak " + next.steps.n + " / 12, " + next.load + " %")
      }
      gone(s)
    }
    function test_1_the_number_and_the_steps_stand_on_one_baseline_on_the_card_and_in_the_row() {
      var s = setup({}, [claude(0, { load: 82, doing: "write", steps: { n: 3, of: 6, text: "x" } })])
      wait(60)
      var c = cards(s.view)[0]
      var base = function(root, item) { return item.mapToItem(root, 0, item.baselineOffset).y }
      compare(base(c, load(c)), base(c, findByName(c, "cardStepsText")), "kartica: " + base(c, load(c)) + " / " + base(c, findByName(c, "cardStepsText")))
      gone(s)
      var x = looked([job(0, { load: 82, doing: "write", steps: { n: 3, of: 6, text: "x" } })])
      wait(80)
      var l = findByName(x.isl, "rowLoad"), t = findByName(x.isl, "rowStepsText")
      verify(l && t && l.visible && t.visible)
      compare(base(x.isl, l), base(x.isl, t), "redak: " + base(x.isl, l) + " / " + base(x.isl, t))
      unlist(x)
    }
    function test_1_the_bubble_of_the_card_tells_the_number_too() {
      var s = setup({}, [claude(0, { load: 91, doing: "test", steps: { n: 3, of: 6, text: "Pokrenuti testove" } })])
      wait(60)
      var c = cards(s.view)[0]
      verify(c.tipText.indexOf("Razgovor je pun 91 %") >= 0, c.tipText)
      gone(s)
    }
  }

  // ---- 2: T3 Code

  TestCase {
    name: "T3Code172"
    when: windowShown
    function init() { Style.reduceMotion = false }

    function test_2_t3_is_claude_in_the_pill_and_t3_everywhere_else() {
      var s = service()
      var t3 = job(0, { app: "t3", chat: root.thread, pids: [] }), term = job(1, { app: "terminal" }), desk = job(2, { app: "claude" })
      ;[t3, term, desk].forEach(function(j) {
        compare(s.appIcon(j), s.claudeIcon, "Claudeov znak, ne T3: " + j.app)
        compare(s.tool(j), "claude", "jedan alat: " + j.app)
      })
      compare(s.appBadge(t3), s.t3Icon)
      compare(s.appBadge(term), "")
      compare(s.appBadge(desk), "")
      compare(s.openLabel(t3, false), "Otvori T3 Code")
      compare(s.openLabel(term, false), "Otvori Claude")
      compare(s.openLabel(desk, false), "Otvori Claude")
      compare(s.openLabel(t3, true), "Otvori PR")
      compare(s.target(t3), ["t3", "", root.thread, "", ""])
      verify(s.t3Icon.indexOf("t3code") >= 0, s.t3Icon)
      s.destroy()
    }
    function test_2_the_pill_has_one_claude_sign_for_claude_and_t3_together() {
      var s = service()
      s.active = [job(0, { app: "t3", chat: root.thread }), job(1, { app: "claude" })]
      wait(30)
      compare(s.lines.list.length, 2)
      compare(s.lines.list[0].sign, "claude")
      compare(s.lines.list[0].appIcon, s.claudeIcon)
      verify(!s.face.second, "T3 nije drugi alat")
      compare(s.toolFaces(s.active).length, 1)
      s.destroy()
    }
    function test_2_an_icon_of_t3_while_it_is_open_or_a_thread_works() {
      var s = service()
      s.demo = false
      s.installedTools = { claude: true, t3: true }
      s.demoTools = null
      compare(s.activeTools.indexOf("t3"), -1, "nitko ne radi u njemu")
      s.active = [job(0, { app: "t3", chat: root.thread })]
      compare(s.activeTools, ["t3"], "Claude Desktop nije otvoren, pa ni njegove ikone")
      s.installedTools = { claude: true, t3: false }
      compare(s.activeTools, [], "neinstaliran se ne pokazuje")
      s.installedTools = { claude: true, t3: true }
      s.active = [job(0, { app: "claude" })]
      compare(s.activeTools, ["claude-new", "claude"], "Claude Desktop ne otvara T3")
      Quickshell.execLog = []
      s.demo = false
      s.quick("t3")
      compare(Quickshell.execLog.length, 1)
      verify(String(Quickshell.execLog[0]).indexOf("t3-window.sh") > 0 && String(Quickshell.execLog[0]).indexOf("focus") > 0, String(Quickshell.execLog[0]))
      s.destroy()
    }
    function test_2_a_click_goes_to_the_thread_through_open_sh() {
      var s = service()
      s.demo = false
      Quickshell.execLog = []
      s.openJob(job(0, { app: "t3", chat: root.thread }))
      compare(Quickshell.execLog.length, 1)
      var run = String(Quickshell.execLog[0])
      verify(run.indexOf("open.sh") > 0 && run.indexOf("t3,," + root.thread) > 0, run)
      s.destroy()
    }
    function test_2_t3_in_front_is_the_same_as_claude_desktop_in_front() {
      var s = service()
      var t3 = job(0, { app: "t3" }), desk = job(1, { app: "claude" }), term = job(2, { app: "terminal", pids: [4] }), orca = job(3, { app: "orca" })
      compare(s.frontOf("com.t3tools.T3Code"), "t3")
      compare(s.frontOf("com.anthropic.Claude"), "claude")
      compare(s.frontOf("orca"), "orca")
      compare(s.frontOf("foot"), "other")
      verify(!s.awayFrom("t3", 0, t3), "T3 sprijeda: tko radi u njemu nije daleko")
      verify(s.awayFrom("t3", 0, desk) && s.awayFrom("t3", 0, term) && s.awayFrom("t3", 0, orca))
      verify(s.awayFrom("claude", 0, t3) && !s.awayFrom("claude", 0, desk))
      verify(s.awayFrom("other", 0, t3))
      verify(!s.awayFrom("other", 4, term) && s.awayFrom("claude", 4, term), "terminal kao do sada")
      s.destroy()
    }
    function test_2_the_face_of_a_t3_job_has_a_small_t3_in_the_corner_of_the_claude_one() {
      var s = setup({}, [claude(0, { app: "t3", chat: root.thread, doing: "write" }), claude(1, { app: "terminal" })])
      s.otok.t3Icon = "file:///usr/share/icons/hicolor/256x256/apps/t3code.png"
      wait(80)
      var cs = cards(s.view)
      var badge = findByName(cs[0], "cardBadge"), other = findByName(cs[1], "cardBadge")
      verify(badge && badge.visible, "oznaka T3")
      verify(!other || !other.visible, "terminal je bez oznake")
      var face = findByName(cs[0], "cardIcon")
      verify(badge.x + badge.width >= face.width - 1 && badge.y + badge.height >= face.height - 1, "u donjem desnom kutu")
      verify(badge.width < face.width / 2 && badge.width > face.width / 4, "mala: " + badge.width)
      gone(s)
    }
    function test_2_the_big_overview_has_the_small_t3_on_the_rows_of_the_day_and_of_what_is_done() {
      var at = Date.now() - 3600000
      var doneJob = function(id, app) { return { id: "mark:" + id, key: id, at: at, app: app, name: "Claude", text: id, ms: 30000, steps: [{ key: id, at: at, app: app, name: "Claude", text: id, ms: 30000 }] } }
      var rows = []
      for (var i = 0; i < 5; i++) rows.push(claude(i, { app: i === 4 ? "terminal" : "t3" }))
      var s = setup({ t3Icon: "file:///usr/share/icons/hicolor/256x256/apps/t3code.png", doneToday: [doneJob("gotov-t3", "t3"), doneJob("gotov-term", "terminal")] }, rows)
      wait(80)
      var line = findByName(s.view, "timelineList")
      var corners = findAllByName(line, "entryCorner").filter(function(c) { return c.visible })
      var texts = {}
      findAllByName(line, "entryCorner").forEach(function(c) { var e = c; while (e && e.words === undefined) e = e.parent; texts[e.words] = c.visible })
      compare(corners.length, 2, "oznaka na retku agenta u crti dana i na gotovom T3 poslu: " + corners.length + " " + JSON.stringify(texts))
      Object.keys(texts).forEach(function(t) { compare(texts[t], t.indexOf("term") < 0 && t.indexOf("puna sesija 4") < 0, "samo T3: " + t) })
      var c = corners[0], face = c.parent
      verify(c.x + c.width >= face.width - 1 && c.y + c.height >= face.height - 1, "u donjem desnom kutu lica")
      verify(c.width < face.width * 0.7 && c.width > face.width * 0.3)
      gone(s)
    }
  }

  TestCase {
    name: "Gumbi172"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function test_5_the_buttons_of_all_questions_in_the_overview_are_as_wide_as_the_longest_label() {
      var otok = mockOtokComp.createObject(root, {})
      var widths = ["terminal", "t3", "amp"].map(function(app) {
        var r = rowComp.createObject(root, { otok: otok, jobs: [{ key: "k-" + app, name: "Claude", app: app, text: "Pitanje", ask: "Što dalje?", since: Date.now() }] })
        wait(30)
        var w = findByName(r, "rowMain").width
        r.destroy()
        return w
      })
      compare(widths[0], widths[1], "Claude i T3 Code: " + widths)
      compare(widths[1], widths[2], "i Amp: " + widths)
      otok.destroy()
    }
  }

  // ---- 3: the limits are not in the list

  TestCase {
    name: "Limiti172"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function listed(act, props) { var x = root.listed(act, props); wait(300); return x }

    function test_3_the_drops_have_no_limits() {
      var x = listed([job(0)], { limits: eightRings() })
      compare(x.s.shown.k, "list")
      compare(find(x.isl, "limitRing").length, 0, "nema prstenova")
      compare(find(x.isl, "drop-work").length, 1)
      unlist(x)
    }
    function test_3_limits_alone_are_no_list() {
      var s = service()
      s.limits = eightRings()
      verify(!s.listHeld())
      s.prs = []
      s.active = [job(0)]
      verify(s.listHeld())
      s.active = []
      s.demoMusic = player()
      verify(s.listable(), "glazba je za popis")
      s.demoMusic = null
      s.prs = [{ url: "https://github.com/o/r/pull/1", repo: "r", text: "PR", kind: "pr" }]
      verify(!s.listHeld(), "PR-ovi nisu kapljica (1.115.0)")
      s.destroy()
    }
    function test_3_the_music_stays_when_it_plays_and_there_are_no_limits_under_it() {
      var x = listed([job(0)], { limits: eightRings(), demoMusic: player() })
      var art = find(x.isl, "dropArt").filter(function(a) { return a.visible })
      compare(art.length, 1, "glazba u popisu")
      compare(find(x.isl, "limitRing").length, 0)
      unlist(x)
      x = listed([], { limits: eightRings(), demoMusic: player() })
      compare(x.s.shown.k, "list", "samo glazba je popis")
      compare(find(x.isl, "dropArt").filter(function(a) { return a.visible }).length, 1)
      unlist(x)
    }
    function paused(min, props) {
      var p = player({ isPlaying: false })
      return Object.assign({ demoMusic: p }, props || {})
    }
    function test_3_a_song_paused_for_more_than_10_minutes_is_no_list_and_a_click_opens_the_overview() {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.demoMusic = player({ isPlaying: false })
      s.musicPausedAt = Date.now() - 11 * 60000
      s.toggleList("DP-1", false)
      compare(s.shown.k, "all", "pauzirana 11 min: veliki pregled")
      s.close(); wait(50)
      s.musicPausedAt = Date.now() - 9 * 60000
      s.toggleList("DP-1", false)
      compare(s.shown.k, "list", "pauzirana 9 min: popis")
      s.close(); wait(50)
      s.demoMusic = player({ isPlaying: true })
      s.toggleList("DP-1", false)
      compare(s.shown.k, "list", "svira: popis")
      isl.destroy(); s.destroy()
    }
    function test_3_an_old_pause_with_a_working_agent_lists_the_agent_without_the_song() {
      var x = listed([job(0)], { demoMusic: player({ isPlaying: false }) })
      x.s.close(); wait(50)
      x.s.musicPausedAt = Date.now() - 11 * 60000
      x.s.toggleList("DP-1", false)
      wait(100)
      compare(x.s.shown.k, "list")
      compare(find(x.isl, "dropArt").filter(function(a) { return a.visible }).length, 0, "bez stare pjesme")
      unlist(x)
    }
    function songs(x) { return find(x.isl, "dropArt").filter(function(a) { return a.visible }).length }
    function test_3_an_open_list_keeps_its_song_when_the_pause_gets_old_under_the_mouse() {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.demoMusic = player({ isPlaying: false })
      s.musicPausedAt = Date.now() - 9 * 60000
      s.active = [job(0)]
      s.toggleList("DP-1", false)
      wait(300)
      var x = { s: s, isl: isl }
      compare(s.shown.k, "list")
      compare(songs(x), 1, "pauza od 9 min: pjesma je u popisu")
      s.musicPausedAt = Date.now() - 11 * 60000  // the pause gets old while the list is open
      s.active = [job(0, { key: "other" })]  // the list is made anew
      wait(300)
      compare(s.shown && s.shown.k, "list", "popis ne skače")
      verify(!s.musicListed(), "pauza je sada stara")
      compare(songs(x), 1, "pjesma ostaje dok je popis otvoren")
      unlist(x)
    }
    function test_3_a_song_started_again_under_an_open_list_without_the_song_shows_up() {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.demoMusic = player({ isPlaying: false })
      s.musicPausedAt = Date.now() - 11 * 60000
      s.active = [job(0)]
      s.toggleList("DP-1", false)
      wait(300)
      var x = { s: s, isl: isl }
      compare(s.shown.k, "list")
      compare(songs(x), 0, "stara pauza: bez pjesme")
      s.demoMusic.isPlaying = true
      wait(300)
      compare(songs(x), 1, "pjesma je ponovno pokrenuta: vidi se")
      unlist(x)
    }
    function openedWith(min, playing) {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.demoMusic = player({ isPlaying: playing === true })
      if (playing !== true) s.musicPausedAt = Date.now() - min * 60000
      s.active = [job(0)]
      s.toggleList("DP-1", false)
      wait(300)
      return { s: s, isl: isl }
    }
    function end(x) { x.s.take({ active: [], wait: [], done: [] }); wait(400) }
    function test_3_a_list_of_an_old_pause_and_one_job_closes_when_the_job_ends() {
      var x = openedWith(11)
      compare(x.s.shown.k, "list")
      compare(songs(x), 0)
      end(x)
      compare(x.s.shown, null, "nema poslova, a pjesma nije bila u popisu: zatvara se")
      unlist(x)
    }
    function test_3_a_list_of_a_young_pause_and_one_job_stays_with_the_song_when_the_job_ends() {
      var x = openedWith(9)
      end(x)
      compare(x.s.shown && x.s.shown.k, "list")
      compare(songs(x), 1)
      unlist(x)
    }
    function test_3_a_live_card_with_only_an_old_song_is_closed_by_the_click() {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.demoMusic = player({ isPlaying: false })
      s.musicPausedAt = Date.now() - 11 * 60000
      s.open("live", [job(0)], "DP-1")
      wait(100)
      compare(s.shown.k, "live")
      s.toggleList("DP-1", false)
      compare(s.shown, null, "samo stara pjesma: klik zatvara, ne otvara popis")
      isl.destroy(); s.destroy()
    }
    function test_3_a_song_started_and_paused_under_an_open_list_stays_when_the_job_ends() {
      var x = openedWith(11)
      x.s.demoMusic.isPlaying = true
      wait(100)
      x.s.demoMusic.isPlaying = false
      wait(100)
      end(x)
      compare(x.s.shown && x.s.shown.k, "list", "pjesma je krenula dok je popis otvoren")
      compare(songs(x), 1)
      unlist(x)
    }
    function test_3_an_open_list_closes_when_the_song_goes_and_no_job_is_left() {
      var x = openedWith(9)
      end(x)
      compare(x.s.shown && x.s.shown.k, "list", "pjesma još drži popis")
      x.s.demoMusic = null
      wait(400)
      compare(x.s.shown, null, "pjesme nema, poslova nema")
      unlist(x)
    }
    function test_3_the_overview_keeps_its_rings() {
      var s = setup({ limits: eightRings() }, [])
      wait(60)
      var minis = findAllByName(s.view, "limitCard").filter(function(c) { return !c.big }).length
      verify(minis >= 2, "male kartice velikog pregleda ostaju")
      compare(findAllByName(s.view, "limitRing").length, minis, "svaka mala kartica ima svoj prsten (1.73.0)")
      gone(s)
    }
  }

  // ---- 4: left click: the progress in the row, and an empty one is the overview

  TestCase {
    name: "Klik172"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function listed(act, props) { var x = root.looked(act, props); wait(300); return x }
    function visibleIn(isl, name) { return find(isl, name).filter(function(t) { return t.visible }) }

    function test_4_the_working_claude_has_the_number_the_steps_and_the_sign_in_the_place_of_the_time() {
      var x = listed([job(0, { load: 85, doing: "write", steps: { n: 3, of: 6, text: "Pokrenuti testove" } })])
      compare(visibleIn(x.isl, "rowLoad").length, 1)
      compare(visibleIn(x.isl, "rowLoad")[0].text, "85%")
      compare(String(visibleIn(x.isl, "rowLoad")[0].color), String(x.s.ink(Commons.Color.warning)))
      compare(visibleIn(x.isl, "rowStepsText")[0].text, "3 / 6")
      compare(visibleIn(x.isl, "rowSign")[0].text, "\u{F03EB}")
      compare(visibleIn(x.isl, "rowAction").length, 0, "vrijeme nije na mjestu znaka")
      unlist(x)
    }
    function test_4_the_color_and_the_glyph_are_the_ones_of_the_card() {
      var x = listed([job(0, { doing: "test", steps: { n: 2, of: 4, text: "x" } })])
      var c = setup({}, [claude(0, { doing: "test", steps: { n: 2, of: 4, text: "x" } })])
      wait(60)
      var card = cards(c.view)[0]
      compare(visibleIn(x.isl, "rowSign")[0].text, findByName(card, "cardSign").text)
      compare(String(visibleIn(x.isl, "rowSign")[0].color), String(x.s.ink(Qt.color("#3FB950"))))
      compare(visibleIn(x.isl, "rowStepsText")[0].font.bold, findByName(card, "cardStepsText").font.bold)
      gone(c); unlist(x)
    }
    function test_4_without_steps_sign_and_number_the_time_stays() {
      var x = listed([job(0), job(1, { app: "claude", doing: "" })])
      compare(visibleIn(x.isl, "rowLoad").length + visibleIn(x.isl, "rowStepsText").length + visibleIn(x.isl, "rowSign").length, 0)
      var times = visibleIn(x.isl, "rowAction").map(function(t) { return t.text })
      compare(times.length, 2)
      times.forEach(function(t) { verify(/ min$| s$/.test(t), t) })
      unlist(x)
    }
    function test_4_a_row_with_only_a_sign_or_only_a_number_has_no_time() {
      var x = listed([job(0, { doing: "run" }), job(1, { load: 90 })])
      compare(visibleIn(x.isl, "rowAction").length, 0)
      compare(visibleIn(x.isl, "rowSign").length, 1)
      compare(visibleIn(x.isl, "rowLoad").length, 1)
      unlist(x)
    }
    function test_4_other_agents_keep_their_time() {
      var x = listed([job(0, { app: "orca", doing: "write", load: 90, steps: { n: 1, of: 2, text: "x" } }), job(1, { app: "amp", doing: "write" })])
      compare(visibleIn(x.isl, "rowSign").length + visibleIn(x.isl, "rowLoad").length, 0)
      compare(visibleIn(x.isl, "rowAction").length, 2)
      unlist(x)
    }
    function test_4_the_time_is_in_the_bubble_under_the_mouse() {
      var x = listed([job(0, { load: 85, doing: "write", steps: { n: 3, of: 6, text: "Pokrenuti testove" } })])
      var row = find(x.isl, "workRow")[0] || null
      var tip = visibleIn(x.isl, "rowDoing")[0]
      verify(tip, "skupina znakova")
      var text = tip.tipText
      verify(text.indexOf("Korak 3 od 6: Pokrenuti testove") >= 0, text)
      verify(text.indexOf("Razgovor je pun 85") >= 0, text)
      verify(/\d+ min|\d+ s/.test(text), "vrijeme: " + text)
      unlist(x)
    }
    function test_4_a_long_title_is_cut_the_card_stays_400_and_a_new_sign_moves_nothing() {
      var long = "vrlo dugačak naslov razgovora koji ne stane ni u jedan redak ".repeat(3)
      var x = listed([job(0, { text: long, load: 85, doing: "read", steps: { n: 3, of: 6, text: "x" } })])
      var pill = find(x.isl, "islandPill")[0], title = visibleIn(x.isl, "rowTitle")[0], ends = visibleIn(x.isl, "rowDoing")[0]
      compare(pill.rowsWidth, Style.space(400))
      var tx = title.mapToItem(x.isl, title.width, 0).x, ex = ends.mapToItem(x.isl, 0, 0).x
      verify(tx <= ex + 0.5, "naslov ne ide pod znak: " + tx + " / " + ex)
      var h = title.height, ew = ends.width, ey = ends.y, ex0 = ex
      x.s.active = [job(0, { text: long, load: 85, doing: "test", steps: { n: 3, of: 6, text: "x" } })]
      wait(120)
      title = visibleIn(x.isl, "rowTitle")[0]; ends = visibleIn(x.isl, "rowDoing")[0]
      compare(title.height, h)
      compare(ends.width, ew)
      compare(ends.mapToItem(x.isl, 0, 0).x, ex0, "znak se promijenio, ništa se nije pomaklo")
      compare(visibleIn(x.isl, "rowSign")[0].text, "\u{F0093}")
      unlist(x)
    }

    // The empty click.
    function test_4_a_click_with_nothing_to_list_opens_the_overview_and_the_next_closes_it() {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.limits = eightRings()
      verify(!s.listHeld())
      s.toggleList("DP-1", true); wait(200)
      compare(s.shown && s.shown.k, "all")
      s.toggleList("DP-1", true); wait(200)
      compare(s.shown, null, "drugi klik zatvara")
      s.toggleList("DP-1", true); wait(200)
      compare(s.shown && s.shown.k, "all", "i treći otvara")
      isl.destroy(); s.destroy()
    }
    function test_4_a_click_with_something_to_list_opens_the_list_as_before() {
      var x = root.listed([job(0)])
      compare(x.s.shown.k, "list")
      x.s.toggleList("DP-1", false); wait(100)
      compare(x.s.shown, null, "drugi klik zatvara popis")
      unlist(x)
    }
    function test_4_a_list_that_empties_itself_closes_and_does_not_jump_to_the_overview() {
      var x = listed([job(0)])
      compare(x.s.shown.k, "list")
      x.s.take({ active: [], wait: [], done: [] }); wait(300)
      compare(x.s.shown, null)
      unlist(x)
    }
    function test_4_the_right_click_is_as_it_was() {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.toggleAll("DP-1", true); wait(200)
      compare(s.shown && s.shown.k, "all")
      s.toggleAll("DP-1", true); wait(200)
      compare(s.shown, null)
      isl.destroy(); s.destroy()
    }
    function test_4_while_typing_or_covered_a_click_does_nothing() {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.typingKey = "jot"
      s.toggleList("DP-1", true); wait(100)
      compare(s.shown, null)
      isl.destroy(); s.destroy()
    }
  }
}
