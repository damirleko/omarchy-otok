import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.107.0: the big overview stays calm when something arrives. A question of an agent lies over both sides (the sides stay
// level and the overview 940 wide), the row of cards stands still under the mouse, the top slides to its new height (the
// window with it), and the bubble of the big card of the limits lies beside the gauge, not on it.
Item {
  id: root
  width: 1000
  height: 900

  function findByName(item, name) {
    if (!item) return null
    if (item.objectName === name) return item
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) {
      var found = findByName(kids[i], name)
      if (found) return found
    }
    return null
  }
  function findAllByName(item, name, out) {
    out = out || []
    if (!item) return out
    if (item.objectName === name) out.push(item)
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) findAllByName(kids[i], name, out)
    return out
  }

  // The player of the system, as Quickshell's: the picture, the length and the place are the player's; the buttons are logged.
  Component {
    id: playerComp
    QtObject {
      property string trackTitle: "Noćna vožnja, uživo iz studija"
      property string trackArtist: "Izvođač"
      property string identity: "Chrome"
      property string trackArtUrl: ""
      property bool isPlaying: true
      property bool lengthSupported: true
      property bool positionSupported: true
      property real length: 210
      property real position: 80
      property bool canGoPrevious: true
      property bool canTogglePlaying: true
      property bool canGoNext: true
      property var calls: []
      property int asked: 0  // how many times the card asked where it is
      onPositionChanged: asked++
      function previous() { calls = calls.concat(["previous"]) }
      function togglePlaying() { calls = calls.concat(["toggle"]) }
      function next() { calls = calls.concat(["next"]) }
    }
  }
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
      property string todayView: "rows"  // these tests look at the small cards of the whole width (1.75.0: the view of cards has its own tests in tst_175)
      property var jots: []
      property bool hovered: false
      property var mains: []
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
      function stopFilm() { stops++; setFilm(0, film.reminders) }
      function dropReminder(r) { dropped = dropped.concat([r.timer]); setFilm(film.rec, film.reminders.filter(function(x) { return x.timer !== r.timer })) }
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
      function limitLeft(l) { return 100 }
      function limitShown(l) { return l.pct || 0 }
      function brief(j) { return "" }
      function renewsIn(l) { return "" }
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
  Component { id: overviewComp; Overview { width: 940; rows: []; fresh: ({}); more: 0; live: true } }
  Component { id: backdropComp; Rectangle { z: -10; color: Commons.Color.popups.background; anchors.fill: parent } }

  readonly property string existing: Qt.resolvedUrl("../src/assets/Doktor.png")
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
  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1920, height: 1080 })
  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    return s
  }
  function loadIsland(s) {
    testOtok = s
    var src = Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
  }

  function ask(id, words) {
    words = words || "Smijem li?"
    return { id: id, kind: "need", jobs: [{ key: id, name: "Claude", app: "claude", text: words, ask: words, best: -1, since: Date.now() }] }
  }
  function full() {
    var jobs = []
    for (var i = 0; i < 12; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
    return { jots: jotList(3), doneToday: jobs, openPrs: prList(8), limits: accountList() }
  }
  function ys(view) { return [findByName(view, "peopleColumn").y, findByName(view, "factsColumn").y] }
  function dayRows(view) { return findAllByName(findByName(view, "timelineList"), "workRow").map(function(r) { return r.agent.id }) }
  function acts(view) { return view.acts.map(function(a) { return a.id }) }

  TestCase {
    name: "Pitanje1107"
    when: windowShown
    function init() { Style.reduceMotion = false }

    // The sides are as level with a question as without one: the question takes no side of its own.
    function test_the_sides_stay_level_with_one_and_two_questions() {
      var s0 = setup(full(), [])
      wait(250)
      var want = [s0.view.leftGapH, s0.view.rightGapH]
      gone(s0)
      ;[[ask("q1")], [ask("q1"), ask("q2", "Koju temu uzimamo?")]].forEach(function(rows) {
        var s = setup(full(), rows)
        wait(300)
        var t = tops(s.view)
        compare(t.jot, t.lim, rows.length + " pitanja: donji dijelovi u istoj visini")
        compare([s.view.leftGapH, s.view.rightGapH], want, rows.length + " pitanja: isti razmaci kao bez pitanja")
        gone(s)
      })
    }
    function test_the_sides_stay_level_after_a_question_comes_and_goes() {
      var s = setup(full(), [])
      wait(850)
      var was = [s.view.leftGapH, s.view.rightGapH]
      s.view.rows = [ask("q1")]
      wait(500)
      var t = tops(s.view)
      compare(t.jot, t.lim, "s pitanjem")
      s.view.rows = []
      wait(500)
      t = tops(s.view)
      compare(t.jot, t.lim, "nakon pitanja")
      compare([s.view.leftGapH, s.view.rightGapH], was)
      gone(s)
    }
    function test_a_question_lies_over_both_sides_under_the_cards() {
      var s = setup({}, work(2).concat([ask("q1"), ask("q2")]))
      wait(120)
      var strip = findByName(s.view, "strip"), tiles = findAllByName(s.view, "askTile")
      compare(tiles.length, 2)
      var a = tiles[0].mapToItem(s.view, 0, 0), b = tiles[1].mapToItem(s.view, 0, 0)
      compare(a.x, 10)
      compare(tiles[0].width, s.view.width - 20, "preko cijele širine")
      verify(a.y >= strip.height, "ispod trake")
      verify(b.y >= a.y + tiles[0].height, "drugo ispod prvoga")
      verify(findByName(s.view, "peopleColumn").mapToItem(s.view, 0, 0).y >= b.y + tiles[1].height, "stupci ispod pitanja")
      compare(findByName(s.view, "factsColumn").y, findByName(s.view, "peopleColumn").y)
      gone(s)
      var s0 = setup({}, [ask("q1")])
      wait(120)
      var t = findByName(s0.view, "askTile").mapToItem(s0.view, 0, 0)
      compare([t.x, t.y], [10, 8], "bez trake na vrhu")
      gone(s0)
    }
    function test_a_long_question_does_not_widen_the_overview() {
      var long = "Vrlo dugo pitanje koje traži više širine nego što je ima. ".repeat(6)
      var s = setup({}, [ask("q1", long)])
      wait(120)
      compare(s.view.wanted, 940)
      compare(s.view.factsWidth, 470)
      gone(s)
    }
  }

  TestCase {
    name: "Mirno1107"
    when: windowShown
    function init() { Style.reduceMotion = false }

    function test_an_agent_that_starts_under_the_mouse_moves_nothing() {
      var s = setup({ doneToday: [done("gotovo", 1)], music: player() }, [])
      wait(850)
      s.otok.hovered = true
      var was = { acts: acts(s.view), ys: ys(s.view), day: dayRows(s.view), h: s.view.implicitHeight }
      s.view.rows = work(1)
      s.otok.setFilm(Date.now() - 1000, [reminder(0)])
      s.otok.mains = [{ key: "main:1", number: 1, done: 1, total: 2 }]
      wait(400)
      compare({ acts: acts(s.view), ys: ys(s.view), day: dayRows(s.view), h: s.view.implicitHeight }, was)
      s.otok.hovered = false
      compare(acts(s.view), ["rec", "music", "agent:a0", "main:1", "rem:t0"], "čim miš ode")
      wait(500)
      compare(dayRows(s.view), [], "agent s karticom nije u danu")
      gone(s)
    }
    function test_what_ends_under_the_mouse_keeps_its_card() {
      var s = setup({ music: player() }, work(1))
      wait(850)
      s.otok.hovered = true
      var was = { acts: acts(s.view), ys: ys(s.view), titles: titles(s.view) }
      s.otok.music = null
      s.view.rows = []
      wait(400)
      compare({ acts: acts(s.view), ys: ys(s.view), titles: titles(s.view) }, was)
      s.otok.hovered = false
      wait(400)
      compare(cards(s.view).length, 0)
      gone(s)
    }
    function test_a_question_comes_in_at_once_under_the_mouse() {
      var s = setup({ music: player() }, [])
      wait(100)
      s.otok.hovered = true
      s.view.rows = [ask("q1")]
      wait(100)
      compare(findAllByName(s.view, "askRow").length, 1)
      gone(s)
    }
    function test_an_agent_behind_the_plus_stays_in_the_day_under_the_mouse() {
      var s = setup({}, work(5))
      wait(100)
      s.otok.hovered = true
      wait(100)
      compare(dayRows(s.view), ["a3", "a4"], "iza „+N” kao i dosad")
      s.view.rows = work(6)
      wait(100)
      compare(dayRows(s.view), ["a3", "a4", "a5"], "za novoga ionako nema mjesta na traci: u danu je")
      s.otok.hovered = false
      wait(100)
      compare(dayRows(s.view), ["a3", "a4", "a5"])
      gone(s)
    }
  }

  TestCase {
    name: "Dorada1107"
    when: windowShown
    function init() { Style.reduceMotion = false }

    // The overview opened from a card under the mouse: what is there at the opening is on the row.
    function test_opened_from_a_card_under_the_mouse_the_agents_are_on_the_row() {
      var s = service(), isl = loadIsland(s)
      isl.backingWindowVisible = true
      s.active = [{ key: "w1", app: "claude", name: "Claude", avatar: "", text: "Posao", said: "", since: Date.now(), pids: [] }]
      s.at = "T"
      s.shown = { k: "list", jobs: [] }
      wait(600)
      s.hovered = true
      s.toggleAll("", false)
      wait(600)
      var people = findByName(isl.contentItem, "peopleColumn") || findByName(isl, "peopleColumn")
      verify(people, "pregled je otvoren")
      var view = people.parent
      compare(view.works.length, 1, "agent je u redovima")
      compare(view.acts.map(function(a) { return a.kind }), ["agent"])
      isl.destroy(); s.destroy()
    }
    // What Damir takes away with a click in the overview goes at once; the other cards stand still.
    function test_what_is_removed_by_hand_goes_at_once_and_the_rest_stands_still() {
      var s = setup({}, [])
      s.otok.setFilm(Date.now() - 1000, [reminder(0), reminder(1)])
      wait(850)
      s.otok.hovered = true
      compare(acts(s.view), ["rec", "rem:t0", "rem:t1"])
      s.view.rows = work(1)  // comes under the mouse: it waits
      wait(300)
      var drop = findByName(cards(s.view)[1], "cardDrop")
      mouseClick(drop)
      wait(60)
      compare(s.otok.dropped, ["t0"])
      compare(acts(s.view), ["rec", "rem:t1"], "obrisani ode odmah, agent i dalje čeka")
      wait(300)
      mouseClick(findByName(cards(s.view)[0], "cardStop"))
      wait(60)
      compare(acts(s.view), ["rem:t1"], "zaustavljeno snimanje ode odmah")
      s.otok.setFilm(0, [])  // the other one runs out by itself
      wait(60)
      compare(acts(s.view), ["rem:t1"], "istekli ostaje dok je miš tu")
      s.otok.hovered = false
      compare(acts(s.view), ["agent:a0"])
      gone(s)
    }
    function test_an_agent_that_comes_while_a_note_is_typed_is_in_the_day() {
      var s = setup({}, [])
      wait(100)
      s.otok.typingKey = "jot"
      s.view.rows = work(1)
      wait(100)
      compare(dayRows(s.view), ["a0"], "miš nije na pregledu: kao i prije")
      s.otok.hovered = true  // the mouse comes back while the note is still there: the row stays
      wait(100)
      compare(dayRows(s.view), ["a0"], "miš se vratio dok se tipka")
      gone(s)
    }
    // While the top slides down the cards of the row are not drawn over the columns under them.
    function test_the_cards_do_not_lie_over_the_columns_while_the_top_slides() {
      var s = setup({}, [])
      wait(850)
      s.otok.music = player()
      s.view.rows = work(1)
      wait(30)
      var people = findByName(s.view, "peopleColumn"), c = cards(s.view)[0]
      var bottom = c.mapToItem(s.view, 0, c.height).y
      for (var p = c.parent; p && p !== s.view; p = p.parent) if (p.clip) bottom = Math.min(bottom, p.mapToItem(s.view, 0, p.height).y)
      verify(people.y < 110, "još klizi: " + people.y)
      verify(bottom <= people.y + 0.5, "kartica do " + bottom + ", stupci od " + people.y)
      wait(400)
      compare(c.mapToItem(s.view, 0, c.height).y, people.y)
      gone(s)
    }
  }

  TestCase {
    name: "Klizanje1107"
    when: windowShown
    function init() { Style.reduceMotion = false }
    function cleanup() { Style.reduceMotion = false }

    function test_the_top_slides_to_its_new_height() {
      var s = setup({ music: player() }, [])
      wait(850)
      var from = s.view.bandH, h = s.view.implicitHeight
      s.view.rows = work(1).concat([ask("q1")])
      wait(60)
      var mid = s.view.bandH
      wait(500)
      var to = s.view.bandH
      verify(to > from + 100, "vrh je viši: " + from + " -> " + to)
      verify(mid > from && mid < to, "između: " + from + " < " + mid + " < " + to)
      compare(findByName(s.view, "peopleColumn").y, to)
      s.view.rows = []
      wait(60)
      verify(s.view.bandH > from && s.view.bandH < to, "i natrag klizi: " + s.view.bandH)
      wait(500)
      compare(s.view.bandH, from)
      compare(s.view.implicitHeight, h)
      gone(s)
    }
    function test_no_slide_with_reduced_motion() {
      Style.reduceMotion = true
      var s = setup({}, [])
      wait(850)
      s.view.rows = work(1)
      wait(40)
      compare(findByName(s.view, "peopleColumn").y, 74)
      gone(s)
    }
    function test_no_slide_at_the_opening() {
      var s = setup({ music: player() }, work(1))
      wait(40)
      var y = findByName(s.view, "peopleColumn").y
      wait(400)
      compare(findByName(s.view, "peopleColumn").y, y)
      gone(s)
    }
    // The window goes with the top: its lower edge never cuts into the content, neither as it grows nor as it shrinks.
    function test_the_window_of_the_island_never_cuts_the_bottom() {
      var s = service(), isl = loadIsland(s)
      isl.backingWindowVisible = true
      s.at = "T"
      s.shown = { k: "all", jobs: [] }
      wait(1500)
      var pill = findByName(isl.contentItem, "islandPill") || findByName(isl, "islandPill"), view = findByName(isl.contentItem, "peopleColumn") || findByName(isl, "peopleColumn")
      verify(pill && view, "prozor i pregled")
      view = view.parent
      var short_ = [], seen = 0
      function watch() {
        for (var i = 0; i < 40; i++) {
          wait(10)
          seen = Math.max(seen, view.bandH)
          if (pill.height < view.implicitHeight - 0.5) short_.push(Math.round(view.implicitHeight - pill.height))
        }
      }
      verify(isl.drawn, "prozor je nacrtan pa se pomiče s oprugom")
      var from = view.implicitHeight
      s.mains = [{ key: "main:1", number: 1, repo: "r", title: "t", url: "", done: 1, total: 2, since: Date.now() }]
      watch()
      verify(seen > 0 && view.implicitHeight > from, "kartica je stigla")
      s.mains = []
      watch()
      compare(short_, [], "rub je rezao sadržaj (px po mjerenju)")
      isl.destroy(); s.destroy()
    }
  }

  TestCase {
    name: "Oblacic1107"
    when: windowShown
    function test_the_bubble_of_the_big_card_stands_beside_the_gauge() {
      var list = accountList()
      list.forEach(function(l) { if (l.accountId === "a") { l.account = l.accountFull = "Claude Max · Max 5x · aktivan" } })
      var s = setup({ limits: list }, [])
      wait(120)
      var big = findAllByName(s.view, "limitCard").filter(function(c) { return c.big })[0]
      var gauge = findByName(s.view, "limitsHeadButton"), swap = findByName(s.view, "limitsModeToggle")
      mouseMove(big, 40, 12); mouseMove(big, 42, 14)
      var tip = findByName(big, "limitCardTip")
      tryVerify(function() { return tip.visible })
      var box = function(i) { var p = i.mapToItem(s.view, 0, 0); return { x: p.x, y: p.y, r: p.x + i.width, b: p.y + i.height } }
      var t = box(tip)
      ;[["brzinomjer", box(gauge)], ["prekidač", box(swap)]].forEach(function(pair) {
        var o = pair[1]
        verify(t.x >= o.r || t.r <= o.x || t.y >= o.b || t.b <= o.y, "oblačić prekriva " + pair[0] + ": " + JSON.stringify(t) + " " + JSON.stringify(o))
      })
      var g = box(gauge), mid = (t.y + t.b) / 2
      verify(t.x >= g.r && mid > g.y && mid < g.b, "desno od ikone, u njezinoj visini: " + JSON.stringify(t) + " " + JSON.stringify(g))
      mouseMove(s.view, 2, 2)
      gone(s)
    }
  }
}
