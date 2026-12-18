import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import ".."
import "../Notes.js" as N

// 1.70.1: popravci. Pravi Service, Island, BarWidget, Live i NoteCard; svaki test je jedna greška iz 1.70.0.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  property var fakeBar: null

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../" + f), false); x.send(); return x.responseText }
  // demo: no processes of its own; without it the service starts the watchers (mocks here) and asks inbox.py.
  function service(demo) {
    // Besides: the runs of inbox.py are kept in `ran`, for a test to end them.
    var src = read("Service.qml").replace("Island { otok: root }", "Item {}").replace("property int inboxCalls: 0", "property int inboxCalls: 0; property var ran: []")
      .replace(".concat(args); p.running = true }", ".concat(args); p.running = true; root.ran = root.ran.concat([p]) }")
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../Service.qml"))
    s.demo = demo !== false
    return s
  }
  function island(svc) {
    testOtok = svc
    return Qt.createQmlObject(read("Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen"), root, Qt.resolvedUrl("../Island.qml"))
  }
  function bar(svc) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var src = read("BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "DP-1"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw")
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../BarWidget.qml"))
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
  Component { id: limitsComp; LimitsRow { width: 400 } }
  Component { id: liveComp2; Live { demo: true; script: "x" } }
  Component { id: liveComp; Live { script: "live.py" } }

  TestCase {
    name: "Popravci1701"
    when: windowShown
    function init() { Style.reduceMotion = false }

    // 1: a second click on "Dalje" right behind the first one answers a question that has moved on.
    function test_01_a_double_click_on_next_does_not_send_the_answers_unseen() {
      var s = service(), q = function(t) { return { ask: t, options: ["X", "Y", "Z"], notes: ["", "", ""], best: -1, multi: true } }
      var j = need("m", 0, { qs: [q("Prvo?"), q("Drugo?")] })
      setWait(s, [j]); j = s.wait[0]; s.at = "DP-1"; s.queue([{ k: "alert", job: j }]); wait(700)
      var isl = island(s); wait(1500)
      s.choose(j, "X"); s.forward(j); s.choose(j, "Y"); wait(500)
      var next = function() { return find(isl.contentItem || isl, "forward").filter(function(c) { return c.visible })[0] }
      next().clicked()  // to the review
      next().clicked()  // the same place, a moment later
      verify(!s.replies[j.key], "poslano bez pregleda")
      wait(450)
      next().clicked()  // a click that is meant
      compare(s.replies[j.key], "sending")
      isl.destroy(); s.destroy()
    }

    // 3: a note that inbox.py could not write comes back into the field, but not over what was typed meanwhile.
    function ready(v) { tryVerify(function() { return v.settled }, 3000, "visine nisu izbrojene"); return v }  // the note is offered once the heights are counted
    function addRun(s) { return s.ran.filter(function(p) { return p.command[3] === "add" })[0] }
    function test_03_a_note_that_could_not_be_saved_comes_back_into_the_field() {
      var s = service(false), v = ready(createTemporaryObject(overviewComp, root, { otok: s }))
      var field = find(v, "jotInput")[0]
      s.startJot(); field.text = "kupiti mlijeko"
      v.keep(field.text)
      compare(field.text, "")
      var run = addRun(s)
      verify(run, "inbox.py add nije pokrenut")
      run.exited(1, 0)
      compare(field.text, "kupiti mlijeko")
      compare(s.typingKey, "jot")
      s.destroy()
    }
    function test_03_what_was_typed_after_it_is_not_written_over() {
      var s = service(false), v = ready(createTemporaryObject(overviewComp, root, { otok: s }))
      var field = find(v, "jotInput")[0]
      s.startJot(); field.text = "prva"
      v.keep(field.text)
      var run = addRun(s)
      field.text = "druga, već tipkana"
      run.exited(1, 0)
      compare(field.text, "druga, već tipkana")
      s.destroy()
    }
    function test_03_a_note_that_was_saved_does_not_come_back() {
      var s = service(false), v = ready(createTemporaryObject(overviewComp, root, { otok: s }))
      var field = find(v, "jotInput")[0]
      s.startJot(); field.text = "spremljeno"
      v.keep(field.text)
      addRun(s).exited(0, 0)
      compare(field.text, "")
      s.destroy()
    }

    // 3, again: the words come once, none is lost, and a closed overview keeps them for the next time.
    function test_03_the_words_that_came_back_do_not_come_again_at_the_next_opening() {
      var s = service(false), v = ready(createTemporaryObject(overviewComp, root, { otok: s }))
      var field = find(v, "jotInput")[0]
      s.startJot(); field.text = "jednom"
      v.keep(field.text)
      addRun(s).exited(1, 0)
      compare(field.text, "jednom")
      v.keep(field.text)  // kept again, and this time it was saved
      addRun2(s, 1).exited(0, 0)
      v.destroy(); wait(50)
      s.stopTyping()
      var v2 = createTemporaryObject(overviewComp, root, { otok: s }); ready(v2)
      compare(find(v2, "jotInput")[0].text, "", "ne vraća se opet")
      compare(s.typingKey, "", "ne uzima tipkovnicu")
      s.destroy()
    }
    function addRun2(s, n) { return s.ran.filter(function(p) { return p.command[3] === "add" })[n] }
    function test_03_two_notes_that_failed_one_after_the_other_both_come_back() {
      var s = service(false), v = ready(createTemporaryObject(overviewComp, root, { otok: s }))
      var field = find(v, "jotInput")[0]
      s.startJot(); field.text = "prva"; v.keep(field.text)
      field.text = "druga"; v.keep(field.text)
      addRun2(s, 0).exited(1, 0)
      compare(field.text, "prva")
      addRun2(s, 1).exited(1, 0)  // the field is taken by the first: the second waits
      compare(field.text, "prva")
      v.keep(field.text)
      compare(field.text, "druga", "druga je na redu čim je polje prazno")
      s.destroy()
    }
    function test_03_a_third_failure_and_a_closed_overview_lose_nothing() {
      var s = service(false), v = ready(createTemporaryObject(overviewComp, root, { otok: s }))
      var field = find(v, "jotInput")[0]
      s.startJot(); field.text = "a"; v.keep(field.text)
      field.text = "b"; v.keep(field.text)
      field.text = "c"; v.keep(field.text)
      v.destroy(); wait(50); s.stopTyping()  // the overview is closed while they are written
      for (var i = 0; i < 3; i++) addRun2(s, i).exited(1, 0)
      var v2 = createTemporaryObject(overviewComp, root, { otok: s }); ready(v2)
      var f2 = find(v2, "jotInput")[0]
      compare(f2.text, "a")
      v2.keep(f2.text); compare(f2.text, "b")
      v2.keep(f2.text); compare(f2.text, "c")
      s.destroy()
    }

    // 3, the queue: the words stay in it until Damir sends them again or empties the field himself.
    function failOnce(s, v, words) {
      var field = find(v, "jotInput")[0]
      s.startJot(); field.text = words; v.keep(words)
      s.ran.filter(function(p) { return p.command[3] === "add" }).pop().exited(1, 0)
      return field
    }
    function test_03_time_running_out_and_closing_do_not_take_the_words() {
      var s = service(false), v = ready(createTemporaryObject(overviewComp, root, { otok: s }))
      var field = failOnce(s, v, "ne smije nestati")
      compare(field.text, "ne smije nestati")
      s.giveUp()  // 30 s without a key
      compare(field.text, "")
      compare(s.typingKey, "")
      v.destroy(); wait(50)
      var v2 = createTemporaryObject(overviewComp, root, { otok: s }); ready(v2)
      compare(find(v2, "jotInput")[0].text, "ne smije nestati", "pri ponovnom otvaranju")
      compare(s.typingKey, "jot")
      s.destroy()
    }
    function test_03_the_words_go_when_damir_empties_the_field_himself() {
      var s = service(false), v = ready(createTemporaryObject(overviewComp, root, { otok: s }))
      var field = failOnce(s, v, "ne treba više")
      field.text = ""
      compare(s.jotLost.length, 0)
      field.text = "novo"; field.text = ""
      s.giveUp()
      var v2 = createTemporaryObject(overviewComp, root, { otok: s }); ready(v2)
      compare(find(v2, "jotInput")[0].text, "")
      s.destroy()
    }
    function test_03_a_note_that_fails_again_goes_back_and_two_of_one_text_are_two() {
      var s = service(false), v = ready(createTemporaryObject(overviewComp, root, { otok: s }))
      var field = find(v, "jotInput")[0]
      s.startJot(); field.text = "isto"; v.keep("isto"); field.text = "isto"; v.keep("isto")
      var adds = function() { return s.ran.filter(function(p) { return p.command[3] === "add" }) }
      adds()[0].exited(1, 0); adds()[1].exited(1, 0)
      compare(s.jotLost.length, 2)
      compare(field.text, "isto")
      v.keep(field.text)  // the first again
      compare(field.text, "isto", "druga je na redu")
      adds()[2].exited(1, 0)  // it fails again: it goes back, none is lost
      compare(s.jotLost.length, 2)
      v.keep(field.text); compare(field.text, "isto", "ponovo prva")
      v.keep(field.text); compare(field.text, "")
      s.destroy()
    }
    function test_03_a_closed_overview_does_not_offer_and_does_not_take_the_keyboard() {
      var s = service(false), v = createTemporaryObject(overviewComp, root, { otok: s, open: false }); ready(v)
      s.jotLost = ["čeka"]
      compare(find(v, "jotInput")[0].text, "")
      compare(s.typingKey, "")
      v.open = true
      compare(find(v, "jotInput")[0].text, "čeka")
      compare(s.typingKey, "jot")
      s.destroy()
    }
    function test_03_the_save_that_fails_while_the_overview_closes_is_offered_at_the_next_opening() {
      var s = service(false)
      s.at = "DP-1"; s.toggleAll("DP-1")
      var isl = island(s); wait(1500)
      var v = find(isl.contentItem || isl, "jotInput")[0]
      verify(v, "pregled nije otvoren")
      isl.out = true  // the window is not visible offscreen, so the shape would never open; closing then takes its time
      s.startJot(); v.text = "u zatvaranju"
      var view = v.parent
      while (view && view.keep === undefined) view = view.parent
      view.keep(v.text)
      s.leaveField("")  // Esc in the empty field closes the island
      verify(!s.shown, "zatvoren")
      verify(find(isl.contentItem || isl, "jotInput").length > 0, "pregled je još nacrtan dok se zatvara")
      s.ran.filter(function(p) { return p.command[3] === "add" }).pop().exited(1, 0)
      compare(s.typingKey, "", "ne otvara tipkanje na zatvorenom otoku")
      compare(s.jotLost.length, 1)
      wait(1500)
      s.toggleAll("DP-1"); wait(1500)
      var v2 = find(isl.contentItem || isl, "jotInput")[0]
      compare(v2.text, "u zatvaranju")
      compare(s.typingKey, "jot")
      isl.destroy(); s.destroy()
    }

    // 1, the second button: the one that stays in view under a long question.
    function test_01_the_button_that_stays_in_view_takes_no_second_click_either() {
      var s = service(), q = function(t) { return { ask: t, options: ["X", "Y", "Z"], notes: ["", "", ""], best: -1, multi: true } }
      var lines = []; for (var i = 0; i < 60; i++) lines.push("Redak dugog pitanja " + i)
      var j = need("m", 0, { qs: [q(lines.join("\n")), q("Drugo?")], ask: lines.join("\n") })
      setWait(s, [j]); j = s.wait[0]; s.at = "DP-1"; s.queue([{ k: "alert", job: j }]); wait(700)
      testScreen = { name: "DP-1", width: 1920, height: 420 }  // a low screen: the question is longer than the card may be
      var isl = island(s); wait(1500)
      s.choose(j, "X"); wait(300)
      var b = find(isl.contentItem || isl, "stuckForward")[0]
      verify(b, "gumb je u Island.qml")
      verify(b.visible, "gumb ispod dugog pitanja je vidljiv")
      s.forward(j); wait(450); s.choose(j, "Y"); wait(450)
      b.clicked()  // to the review
      verify(!s.replies[j.key])
      b.clicked()  // a moment later: not meant
      verify(!s.replies[j.key], "poslano bez pregleda")
      isl.destroy(); s.destroy()
      testScreen = { name: "DP-1", width: 1920, height: 1080 }
    }

    // 4: a right click on the red dot opens the overview; with the mouse gone from it the overview must be let go.
    function test_04_the_overview_opened_on_the_red_dot_goes_when_the_mouse_leaves_it() {
      var s = service()
      s.active = [{ key: "w1", kind: "work", app: "terminal", name: "Claude", text: "radi", since: Date.now(), pids: [] }]
      s.watchHealth = { amp: Date.now() - 300000 }; s.blindNow = Date.now()
      verify(s.blind.length > 0)
      var b = bar(s); wait(800)
      var x = b.mapToItem(root, b.width - 16, 0).x
      mouseMove(root, x, 600); mouseMove(root, x, 13); wait(50)
      verify(b.onBlind, "miš je na točki")
      mouseClick(root, x, 13, Qt.RightButton); wait(50)
      compare(s.shown && s.shown.k, "all")
      verify(s.onMini)
      mouseMove(root, x, 300); mouseMove(root, x + 200, 600); wait(50)
      verify(!s.onMini, "pregled ne smatra da je miš još na pilulici")
      b.destroy(); s.destroy()
    }

    // 5: the card of a question Damir had already seen (and answered) in the overview.
    function test_05_no_card_for_a_question_that_was_already_answered() {
      var s = service(), old = need("staro", 30), n = need("novo", 0)
      setWait(s, [old]); s.toggleAll(""); s.hovered = true
      setWait(s, [old, n]); s.queue([{ k: "alert", job: n }]); wait(600)
      compare(s.shown.k, "all")
      setWait(s, [old])  // answered in the overview
      s.hovered = false; s.close(); wait(300)
      verify(!s.shown, "kartica za već viđeno pitanje")
      s.destroy()
    }

    // 6: what came while it was quiet is the newest of each limit and each pull request, not every one of them.
    function test_06_after_quiet_a_limit_and_a_pull_request_come_once_and_as_they_are_now() {
      var s = service(), isl = island(s); s.hushed = true; s.at = "DP-1"
      var lim = function(p) { return { key: "claude:5h", kind: "limit", app: "news", group: "Claude", short: "5h", pct: p, title: "Claude 5 h: " + p, text: "", critical: p >= 95 } }
      s.takeNews({ events: [{ k: "limit", job: lim(81) }], limits: [], prs: [] }); wait(500)
      s.takeNews({ events: [{ k: "limit", job: lim(96) }], limits: [], prs: [] }); wait(500)
      s.hushed = false; wait(600)
      var titles = function() { return s.shown ? s.shown.jobs.map(function(j) { return j.title }) : [] }
      compare(titles(), ["Claude 5 h: 96"])
      s.close(); wait(100); s.hushed = true
      var pr = function(k) { return { key: "pr:u7", kind: k, app: "news", url: "https://github.com/a/b/pull/7", title: "PR #7 " + (k === "prfail" ? "pao" : "spojen"), text: "x" } }
      s.takeNews({ events: [{ k: "pr", job: pr("prfail") }], prs: [pr("prfail")] }); wait(500)
      s.takeNews({ events: [{ k: "pr", job: pr("prdone") }], prs: [] }); wait(500)
      s.hushed = false; wait(600)
      compare(titles(), ["PR #7 spojen"])
      isl.destroy(); s.destroy()
    }

    // 7: a new question opens its answers although the card before it had its own open.
    function test_07_the_answers_of_the_earlier_question_do_not_keep_the_new_one_closed() {
      var s = service(), a = need("A", 5), b = need("B", 0)
      setWait(s, [a]); s.queue([{ k: "alert", job: a }]); wait(600)
      compare(s.replyKey, "A")
      s.notes.receive(signal())
      s.since = Date.now() - 31000; s.hold = 30000; s.pump()
      compare(s.shown.k, "note")
      setWait(s, [a, b]); s.queue([{ k: "alert", job: b }]); wait(600)
      s.since = Date.now() - 9000; s.hold = 8000; s.pump(); wait(50)
      compare(s.shown.k, "alert")
      compare(s.shown.jobs[0].key, "B")
      compare(s.replyKey, "B")
      s.destroy()
    }

    // 8: a notification withdrawn by its sender while its card is on.
    function test_08_a_withdrawn_notification_does_not_flash_a_card_without_a_time() {
      var s = service(), isl = island(s); s.at = "DP-1"
      var n = s.notes.receive(signal())
      s.at = "DP-1"; wait(900); isl.drawn = true; isl.out = true; wait(1500)
      var texts = function() { return find(isl.contentItem || isl, "noteFrom").map(function(x) { return x.text }).join() + " / " + find(isl.contentItem || isl, "noteTitle").map(function(x) { return x.text }).join() }
      verify(texts().indexOf("Marko") >= 0, texts())
      s.noteGone(n.id)
      verify(texts().indexOf("NaN") < 0, texts())
      verify(texts().indexOf("Obavijest") < 0, texts())
      isl.destroy(); s.destroy()
    }

    // 8, again: an urgent one that is withdrawn, or forgotten, does not come back to the island.
    function urgent() { return { appName: "Signal", summary: "Hitno", body: "Odmah", urgency: 2, hints: {}, actions: [], dismiss: function() {} } }
    function test_08_a_withdrawn_urgent_notification_does_not_come_back() {
      var s = service(); s.at = "DP-1"
      var n = s.notes.receive(urgent()); wait(300)
      verify(s.shown, "hitna kartica je na otoku")
      s.noteGone(n.id); wait(800)
      verify(!s.shown, "povučena ne smije natrag")
      s.destroy()
    }
    function test_08_a_forgotten_urgent_notification_does_not_come_back() {
      var s = service(); s.at = "DP-1"
      var n = s.notes.receive(urgent()); wait(300)
      verify(s.shown, "hitna kartica je na otoku")
      s.noteForgot([n.id]); wait(800)
      verify(!s.shown, "obrisana iz povijesti ne smije natrag")
      s.destroy()
    }

    // 21: a notification's card stays until its time is up, also with the mouse on the pill; the list does not open over it.
    function test_21_the_mouse_on_the_pill_does_not_take_the_card_of_a_notification() {
      var s = service()
      s.active = [{ key: "w1", kind: "work", app: "terminal", name: "Claude", text: "radi", since: Date.now(), pids: [] }]
      s.notes.receive({ appName: "Omarchy", summary: "Snimka", body: "", urgency: 1, hints: {}, actions: [], dismiss: function() {} }); wait(100)
      compare(s.shown.k, "note")
      s.look(s.face.line, "")
      compare(s.shown.k, "note", "kartica ostaje")
      verify(!s.looking, "popis se ne otvara")
      s.since = Date.now() - 60000; s.pump()
      compare(s.shown && s.shown.k, "note", "dok miš miruje na piluli, ne istječe")
      s.unlook()
      compare(s.shown.k, "note")
      tryVerify(function() { return !s.shown }, 2500, "sekundu nakon odlaska miša kartica ode")
      s.destroy()
    }

    // 21, two screens: the card of a notification stays on its screen when the mouse passes the pill of another one.
    function test_21_the_pill_of_another_screen_does_not_take_the_card_either() {
      var s = service()
      s.active = [{ key: "w1", kind: "work", app: "terminal", name: "Claude", text: "radi", since: Date.now(), pids: [] }]
      s.at = "DP-1"
      s.notes.receive({ appName: "Omarchy", summary: "Snimka", body: "", urgency: 1, hints: {}, actions: [], dismiss: function() {} }); wait(100)
      compare(s.shown.k, "note")
      compare(s.at, "DP-1")
      s.look(s.face.line, "DP-2")
      compare(s.shown && s.shown.k, "note", "kartica ostaje")
      compare(s.at, "DP-1", "ostaje na svom zaslonu")
      verify(!s.looking, "popis se ne otvara")
      verify(!s.onMini, "pilula drugog zaslona ne zaustavlja istek")
      s.since = Date.now() - 60000; s.pump()
      verify(!s.shown, "kad joj istekne vrijeme, kartica ode")
      s.look(s.face.line, "DP-2")
      verify(s.looking && s.shown && s.shown.k === "list", "nakon isteka popis se otvara kao prije")
      compare(s.at, "DP-2")
      s.destroy()
    }

    // 9: "sada" of an urgent card, which stays, must not stay "sada".
    function test_09_the_time_on_a_card_that_stays_goes_on() {
      var s = service(), n = Object.assign({ id: "u1", app: "Disk", summary: "Pun", body: "x", actions: [], urgency: 2, at: Date.now() - 58000, group: "disk", icon: "" })
      var card = createTemporaryObject(cardComp, root, { otok: s, group: N.join(null, n) })
      var from = function() { return find(card, "noteFrom")[0].text }
      compare(from(), "Disk · sada")
      wait(2200)
      var clock = null
      for (var i = 0; i < card.resources.length; i++) if (card.resources[i].objectName === "noteClock") clock = card.resources[i]
      verify(clock, "kartica nema sat koji ide dalje")
      clock.triggered()
      verify(from().indexOf("sada") < 0, from())
      s.destroy()
    }

    // 16: a question without a recommendation marks no answer (best is not told, it is not 0).
    function test_16_a_question_with_no_recommendation_marks_no_answer() {
      var s = service(), j = Object.assign(need("amp:T1:1", 0), { app: "amp", name: "Amp", ask: "Kako dalje?", to: "T1", options: ["Prvi", "Drugi"] })
      delete j.best
      var r = createTemporaryObject(rowComp, root, { otok: s, jobs: [j] })
      s.replyKey = j.key
      tryVerify(function() { return find(r, "answer").length === 2 }, 3000)
      compare(find(r, "answer").map(function(a) { return a.best }), [false, false])
      r.destroy(); s.destroy()
    }

    // 17: after the sleep the island holds the old wall time of a reminder: it asks again.
    function test_17_the_reminders_are_read_again_when_the_screen_wakes() {
      var live = createTemporaryObject(liveComp, root), p = null
      for (var i = 0; i < live.data.length; i++) { var d = live.data[i]; if (d.command !== undefined && (!d.command.length || d.command.indexOf("use") < 0)) p = d }
      verify(p)
      wait(400); p.running = false
      live.take({ rec: 0, reminders: [{ timer: "omarchy-reminder-30m-1.timer", label: "x", at: Date.now() - 35 * 60000, total: 1800000 }] })
      live.awake = false; live.awake = true
      wait(800)
      verify(p.running, "podsjetnici se ne čitaju ponovno")
    }
  }

  TestCase {
    name: "Pregled1701"
    when: windowShown
    function init() { Style.reduceMotion = false }

    // 10: with two questions the third agent has its row, and the row "+N" takes no place of a job in the line of the day.
    function test_10_with_two_questions_three_agents_are_not_cut_to_two() {
      var act = function(k) { return { key: k, kind: "work", app: "terminal", name: "Agent " + k, avatar: "", text: "radi", since: Date.now() - 60000, pids: [] } }
      var s = service(), isl = island(s)
      s.active = [act("w1"), act("w2"), act("w3")]
      setWait(s, [need("q1", 3), need("q2", 2)])
      s.at = "DP-1"; s.shown = { k: "all", jobs: [] }
      wait(300)
      var ids = isl.rows.map(function(r) { return r.id })
      compare(isl.rows.filter(function(r) { return r.kind === "work" }).length, 3, JSON.stringify(ids))
      compare(isl.more, 0)
      isl.destroy(); s.destroy()
    }
    function test_10_the_row_plus_n_of_the_line_of_the_day_leaves_all_its_rows_in_view() {
      var jobs = []
      for (var i = 0; i < 10; i++) jobs.push(done("g" + i, i * 0.2))
      var otok = mockOtokComp.createObject(root, { doneToday: jobs })
      var view = overviewMore.createObject(root, { otok: otok })
      wait(150)
      var list = findByName(view, "timelineList"), rows = findAllByName(list, "doneJob").sort(function(a, b) { return a.y - b.y })
      verify(rows.length >= view.tlRows)
      var last = rows[view.tlRows - 1], p = last.mapToItem(list, 0, 0)
      verify(p.y + last.height <= list.height + 1, "zadnji od " + view.tlRows + " redaka: " + (p.y + last.height) + " od " + list.height)
      view.destroy(); otok.destroy()
    }

    // 11: the tip of the last ring of the limits is inside the overview, and of the small card too.
    function test_11_the_tip_of_the_last_ring_stays_inside_the_overview() {
      var s = setup({ limits: eightRings() }, []); wait(60)
      var rings = findAllByName(s.view, "limitRing"), last = rings[rings.length - 1]
      var spot = last.mapToItem(s.view, last.width / 2, last.size / 2)
      mouseMove(s.view, spot.x - 5, spot.y); mouseMove(s.view, spot.x, spot.y); wait(200)
      var tip = findByName(last, "limitRingTip"), p = tip.mapToItem(s.view, 0, 0)
      verify(tip.open, "miš je na prstenu")
      verify(p.x >= 0 && p.x + tip.width <= s.view.width, "oblačić " + Math.round(p.x) + " do " + Math.round(p.x + tip.width) + " od " + s.view.width)
      mouseMove(s.view, 5, 790); wait(100)
      gone(s)
    }

    function test_11_the_tip_of_the_first_and_the_last_ring_of_the_small_card_stay_inside_it() {
      var otok = mockOtokComp.createObject(root, { limits: eightRings().slice(0, 5) })
      var card = limitsComp.createObject(root, { otok: otok })
      wait(60)
      var rings = findAllByName(card, "limitRing")
      ;[rings[0], rings[rings.length - 1]].forEach(function(r) {
        var spot = r.mapToItem(card, r.width / 2, r.size / 2)
        mouseMove(card, spot.x - 5, spot.y); mouseMove(card, spot.x, spot.y); wait(150)
        var tip = findByName(r, "limitRingTip"), p = tip.mapToItem(card, 0, 0)
        verify(tip.open, "miš je na prstenu")
        verify(p.x >= 0 && p.x + tip.width <= card.width, Math.round(p.x) + " do " + Math.round(p.x + tip.width) + " od " + card.width)
        mouseMove(card, 5, 700); wait(100)
      })
      card.destroy(); otok.destroy()
    }

    // 12: the bubble of "+N" has a line for each of those that wait.
    function test_12_the_bubble_of_plus_n_has_as_many_lines_as_there_are_who_wait() {
      var s = setup({ music: player() }, work(7))
      wait(30)
      var more = findByName(s.view, "actMore"), tip = findByName(s.view, "rowTip")
      mouseMove(more, 20, 20); mouseMove(more, 22, 21); wait(200)
      compare(tip.text.split("\n").length, 5)
      compare(tip.lines, 5)
      verify(tip.height >= 5 * tip.children[0].lineHeight, "visina")
      mouseMove(s.view, 930, 790); wait(250)
      gone(s)
    }

    // 12, again: a long name is cut, the time of a reminder is not.
    function test_12_a_long_reminder_keeps_its_time_in_the_bubble() {
      var s = setup({}, [])
      var list = []
      for (var i = 0; i < 6; i++) list.push(reminder(i, "Nazovi servis zbog gume na automobilu broj " + i))
      s.otok.setFilm(0, list)
      wait(50)
      var more = findByName(s.view, "actMore"), tip = findByName(s.view, "rowTip")
      mouseMove(more, 20, 20); mouseMove(more, 22, 21); wait(200)
      var lines = tip.text.split("\n")
      verify(lines.length > 0 && lines[0] !== "", "oblačić je otvoren")
      for (var k = 0; k < lines.length; k++) verify(/, \d\d:\d\d$/.test(lines[k]), "sat je odrezan: " + lines[k])
      mouseMove(s.view, 930, 790); wait(250)
      gone(s)
    }

    // 12, the width: every name is one line, nothing is cut by the bubble, and the time stays whole (also in wide capitals).
    function tipOf(s, n) {
      var more = findByName(s.view, "actMore"), tip = findByName(s.view, "rowTip")
      mouseMove(more, 20, 20); mouseMove(more, 22, 21); wait(200)
      var label = tip.children[0], r = { lines: tip.text.split("\n"), truncated: label.truncated, count: label.lineCount }
      mouseMove(s.view, 930, 790); wait(250)
      return r
    }
    function test_12_every_name_in_the_bubble_is_one_line_and_none_is_cut() {
      var names = ["Nazovi servis zbog gume na automobilu broj ", "NAZOVI SERVIS ZBOG PONUDE ZA HALE I KROV ", "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW", "kratko "]
      names.forEach(function(base) {
        var s = setup({}, []), list = []
        for (var i = 0; i < 6; i++) list.push(reminder(i, base + i))
        s.otok.setFilm(0, list)
        wait(50)
        var r = tipOf(s, 3)
        compare(r.lines.length, 3, base)
        compare(r.count, 3, "redaka u oblačiću (" + base + ")")
        verify(!r.truncated, "oblačić odrezan: " + base)
        for (var k = 0; k < r.lines.length; k++) verify(/, \d\d:\d\d$/.test(r.lines[k]), "sat je odrezan: " + r.lines[k])
        gone(s)
      })
    }
    function test_12_long_names_of_agents_and_songs_are_one_line_too() {
      var rows = work(6, "orca"), s
      rows.forEach(function(r) { r.jobs[0].name = "VELIKI AGENT S DUGIM IMENOM WWWW"; r.jobs[0].text = "Posao s vrlo dugim opisom koji ne stane " + r.id })
      s = setup({ music: player({ trackTitle: "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW" }) }, rows)
      wait(30)
      var r = tipOf(s, 0)
      verify(r.lines.length > 0)
      compare(r.count, r.lines.length)
      verify(!r.truncated, "oblačić odrezan")
      gone(s)
    }

    // 12, a cut never stands in the middle of a character made of two halves (an emoji).
    function test_12_a_cut_does_not_split_an_emoji() {
      var lone = /[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(^|[^\uD800-\uDBFF])[\uDC00-\uDFFF]/
      for (var k = 0; k < 4; k++) {
        var s = setup({}, [])
        s.view.width = 900
        var names = ["a", "b", "c", "x".repeat(k) + "\u{1F600}".repeat(40), "kratko"]
        s.otok.setFilm(0, names.map(function(n, i) { var r = reminder(i, "x"); r.label = n; return r }))
        wait(60)
        var r = tipOf(s, 2)
        verify(!lone.test(r.lines.join("\n")), "pola znaka: " + JSON.stringify(r.lines))
        compare(r.count, r.lines.length)
        verify(!r.truncated, "oblačić odrezan")
        gone(s)
      }
    }

    // 3, the layout: a note that came back does not start the typing before the heights are counted.
    function test_03_the_note_that_comes_back_does_not_change_where_the_parts_begin() {
      [1, 5, 9].forEach(function(n) {
        var seen = []
        ;[false, true].forEach(function(lost) {
          var s = service(false); s.at = "DP-1"; s.openPrs = prList(n); s.limits = eightRings(); s.jots = jotList(3)
          if (lost) s.jotLost = ["nespremljeno"]
          s.toggleAll("DP-1"); var i = island(s); s.hovered = true; wait(900)
          var f = find(i.contentItem || i, "jotInput")[0], v = f
          while (v && v.keep === undefined) v = v.parent
          if (lost) { compare(f.text, "nespremljeno", "bilješka se nudi pri otvaranju"); compare(s.typingKey, "jot") }
          var a = tops(v)
          if (lost) { s.giveUp(); wait(300) }
          var b = tops(v)
          seen.push([a.jot, a.lim, b.jot, b.lim])
          i.destroy(); s.destroy(); wait(50)
        })
        compare(seen[1][0], seen[0][0], n + " PR: Zapiši počinje kao bez bilješke")
        compare(seen[1][1], seen[0][1], n + " PR: Limiti počinju kao bez bilješke")
        compare(seen[1][2], seen[1][0], n + " PR: nema skoka kad tipkanje prestane (Zapiši)")
        compare(seen[1][3], seen[1][1], n + " PR: nema skoka kad tipkanje prestane (Limiti)")
      })
    }

    // 3, the keyboard of a question: SUPER + P with a question that has offered answers leaves the keys to it.
    function test_03_the_keyboard_of_a_question_is_not_taken_by_a_note_that_came_back() {
      var s = service(false); s.at = "DP-1"; s.jotLost = ["čeka"]; setWait(s, [need("q", 0)])
      var isl = island(s); s.toggleKeys(); wait(1500)
      verify(s.keys, "tipkovnica je otvorena"); compare(s.replyKey, "q")
      compare(s.typingKey, "", "bilješka ne uzima tipkovnicu pitanju")
      compare(find(isl.contentItem || isl, "jotInput")[0].text, "")
      compare(s.jotLost.length, 1, "bilješka čeka")
      s.replyAt = 0; s.pick(1)
      compare(s.replies["q"], "sending", "broj bira odgovor")
      s.close(); setWait(s, []); s.replyKey = ""; wait(100)
      s.toggleAll("DP-1"); wait(1500)
      compare(find(isl.contentItem || isl, "jotInput")[0].text, "čeka", "pitanje je gotovo: ponuda")
      compare(s.typingKey, "jot")
      isl.destroy(); s.destroy()
    }

    // 13: a recording that ends while a note is typed does not show a nonsense time.
    function test_13_a_recording_that_ends_while_typing_keeps_its_last_time() {
      var f = createTemporaryObject(liveComp2, root)
      f.all = { rec: Date.now() - 65000, reminders: [], use: { apps: [], watch: false } }
      f.now = Date.now()
      var s = setup({}, [])
      s.otok.film = f
      wait(50)
      var before = titles(s.view)
      compare(before.length, 1)
      verify(/^01:0\d$/.test(before[0]), before[0])
      s.otok.typingKey = "jot"
      f.take({ rec: 0 })
      wait(50)
      compare(titles(s.view), before)
      gone(s)
    }
  }
}
