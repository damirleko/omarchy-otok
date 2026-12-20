import QtQuick
import QtTest
import "../Activities.js" as AC
import "../Timeline.js" as T
import Quickshell
import qs.Commons
import qs.Commons as Commons
import ".."

// 1.70.0: the activities (the recording, the music, the agents that work, the reminders) as cards over both sides of the big
// overview, and both sides as wide. First the pure part (Activities.js, TestCase "Activities170"); then the real
// Overview.qml with a small stand-in for the service ("Cards170", "Locked170", "Look170", "Sides170").
Item {
  id: root
  width: 1000
  height: 800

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
  Component { id: musicComp; Music { width: 400 } }
  Component { id: backdropComp; Rectangle { z: -10; color: Commons.Color.popups.background; anchors.fill: parent } }

  readonly property string existing: Qt.resolvedUrl("../assets/Doktor.png")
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
  function lum(c) {
    var f = function(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
  }
  function contrast(a, b) { var x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05) }
  function over(fg, alpha, bg) { return Qt.rgba(fg.r * alpha + bg.r * (1 - alpha), fg.g * alpha + bg.g * (1 - alpha), fg.b * alpha + bg.b * (1 - alpha), 1) }

  TestCase {
    name: "Activities170"

    function ids(list) { return list.map(function(a) { return a.id }) }
    function works(n, app) { return Array.apply(null, Array(n)).map(function(_, i) { return { id: "a" + i, app: app || "orca" } }) }

    function test_the_order_is_recording_music_agents_reminders() {
      var acts = AC.collect({ rec: true, music: true, works: works(2), reminders: [{ timer: "t1" }, { timer: "t2" }] })
      compare(ids(acts), ["rec", "music", "agent:a0", "agent:a1", "rem:t1", "rem:t2"])
      compare(acts.map(function(a) { return a.kind }), ["rec", "music", "agent", "agent", "reminder", "reminder"])
    }
    function test_nothing_is_no_card() { compare(AC.collect({ rec: false, music: false, works: [], reminders: [] }), []) }
    function test_amps_agents_have_no_card() {
      var acts = AC.collect({ rec: false, music: false, works: [{ id: "x", app: "amp" }, { id: "y", app: "orca" }], reminders: [] })
      compare(ids(acts), ["agent:y"])
    }
    function test_the_key_tells_the_activities_not_what_they_say() {
      compare(AC.key(AC.collect({ music: true, works: works(1), reminders: [] })), "music|agent:a0")
      compare(AC.key(AC.collect({ music: true, works: works(1), reminders: [] })), AC.key(AC.collect({ music: true, works: works(1), reminders: [] })))
      verify(AC.key(AC.collect({ music: true, works: works(2), reminders: [] })) !== AC.key(AC.collect({ music: true, works: works(1), reminders: [] })))
    }
    function test_up_to_three_cards_then_a_plus() {
      compare(AC.split(0), { shown: 0, rest: 0 })
      compare(AC.split(1), { shown: 1, rest: 0 })
      compare(AC.split(3), { shown: 3, rest: 0 })
      compare(AC.split(4), { shown: 3, rest: 1 })
      compare(AC.split(5), { shown: 3, rest: 2 })
    }
    function test_layout_one_is_the_whole_width_two_are_halves_with_the_gap_on_the_line() {
      var one = AC.layout(940, 1, 10, 52)
      compare(one.cards.length, 1)
      compare(one.cards[0].x, 10)
      compare(one.cards[0].width, 920)
      var two = AC.layout(940, 2, 10, 52)
      compare(two.cards[0].width, two.cards[1].width)
      // the middle of the gap between the two is the middle of the row, which is the line between the columns
      compare((two.cards[0].x + two.cards[0].width + two.cards[1].x) / 2, 470)
      compare(two.cards[1].x + two.cards[1].width, 930)
    }
    function test_layout_three_are_thirds_and_more_are_three_and_a_plus() {
      var three = AC.layout(940, 3, 10, 52)
      compare(three.cards.length, 3)
      compare(three.cards[0].width, three.cards[2].width)
      compare(three.cards[2].x + three.cards[2].width, 930)
      verify(three.more === null)
      var five = AC.layout(940, 5, 10, 52)
      compare(five.cards.length, 3)
      compare(five.rest, 2)
      compare(five.more.width, 52)
      compare(five.more.x + five.more.width, 930)
      compare(five.cards[2].x + five.cards[2].width + 10, five.more.x)
      compare(AC.layout(940, 0, 10, 52).cards.length, 0)
    }
    function test_only_the_agents_of_the_first_three_cards_have_a_card() {
      var acts = AC.collect({ rec: true, music: true, works: works(3), reminders: [] })  // rec, music, a0 | a1, a2 wait
      compare(AC.carded(acts), ["a0"])
      compare(AC.carded(AC.collect({ works: works(5), reminders: [] })), ["a0", "a1", "a2"])
    }
    function test_a_song_paused_for_more_than_ten_minutes_is_old() {
      var now = 1000000000
      verify(!AC.pausedOld(now - 9 * 60000, now))
      verify(!AC.pausedOld(now - 10 * 60000, now))
      verify(AC.pausedOld(now - 11 * 60000, now))
      verify(!AC.pausedOld(0, now), "kad se ne zna, nije staro")
    }
  }

  // The cards, drawn: how many, in what order, where; their buttons; the cover; the song paused for long.
  TestCase {
    name: "Cards170"
    when: windowShown

    function test_no_activity_no_row_and_the_columns_start_at_the_top() {
      var s = setup({}, work(0))
      wait(30)
      var strip = findByName(s.view, "strip")
      verify(!strip.visible)
      compare(strip.height, 0)
      compare(s.view.bandH, 0)
      compare(findByName(s.view, "peopleColumn").y, 0)
      compare(findByName(s.view, "factsColumn").y, 0)
      compare(cards(s.view).length, 0)
      gone(s)
    }
    function test_zero_one_two_three_and_five_activities() {
      var counts = []
      ;[0, 1, 2, 3, 5].forEach(function(n) {
        var rem = []
        for (var i = 0; i < n; i++) rem.push(reminder(i))
        var s = setup({}, [])
        s.otok.setFilm(0, rem)
        wait(30)
        var c = cards(s.view), more = findByName(s.view, "actMore")
        counts.push([c.length, more.visible])
        if (n === 1) compare(c[0].width, 920)
        if (n === 2) compare(c[0].width, 455)
        if (n === 3) compare(c[0].width, 300)
        if (n === 5) { compare(c.length, 3); compare(more.width, 52); compare(findByName(more, "actMore") === null, false) }
        gone(s)
      })
      compare(counts, [[0, false], [1, false], [2, false], [3, false], [3, true]])
    }
    function test_the_order_in_the_row() {
      var s = setup({ music: player() }, work(2).concat([{ id: "amp1", kind: "work", jobs: [{ key: "amp1", name: "Amp nit", text: "x", app: "amp", since: Date.now() }] }]))
      s.otok.setFilm(Date.now() - 343000, [reminder(0, "Podsjetnik")])
      wait(30)
      compare(s.view.acts.map(function(a) { return a.id }), ["rec", "music", "agent:a0", "agent:a1", "rem:t0"])
      compare(titles(s.view), ["05:43", "Noćna vožnja, uživo iz studija", "Posao 0"])
      compare(findByName(findByName(s.view, "strip"), "actMore").visible, true)
      gone(s)
    }
    function test_the_edge_between_two_cards_is_on_the_line_between_the_columns() {
      var s = setup({}, work(2))  // 1.77.0: the card of the music is narrower than half, so two cards of agents
      wait(30)
      var c = cards(s.view)
      compare(c.length, 2)
      var strip = findByName(s.view, "strip")
      compare((c[0].x + c[0].width + c[1].x) / 2, findByName(s.view, "peopleColumn").width)
      compare(findByName(s.view, "peopleColumn").width, s.view.leftWidth)
      compare(c[0].width, c[1].width)
      gone(s)
    }
    function test_an_agent_card_says_the_title_of_the_conversation_and_the_name_only_without_one() {
      var rows = work(2)
      rows[1].jobs[0].text = ""
      var s = setup({}, rows)
      wait(30)
      compare(titles(s.view), ["Posao 0", "Agent 1"], "bez naslova ostaje ime agenta")
      var c = cards(s.view)
      verify(!findByName(c[0], "cardDatum").visible && !findByName(c[1], "cardDatum").visible, "nema drugog retka")
      gone(s)
    }
    function test_an_agent_with_a_card_is_not_in_the_line_of_the_day_and_ampts_agent_has_no_card() {
      var amp = { id: "amp1", kind: "work", jobs: [{ key: "amp1", name: "Amp nit", text: "x", app: "amp", since: Date.now() }] }
      var s = setup({ doneToday: [done("gotovo", 1)] }, work(1).concat([amp]))
      wait(30)
      compare(titles(s.view), ["Posao 0"])
      var rows = findAllByName(findByName(s.view, "timelineList"), "workRow")
      compare(rows.length, 1, "u crti dana samo Ampov")
      compare(rows[0].agent.id, "amp1")
      gone(s)
    }
    function test_an_agent_behind_the_plus_stays_in_the_line() {
      var s = setup({}, work(5))
      wait(30)
      compare(titles(s.view), ["Posao 0", "Posao 1", "Posao 2"])
      var rows = findAllByName(findByName(s.view, "timelineList"), "workRow").map(function(r) { return r.agent.id }).sort()
      compare(rows, ["a3", "a4"])
      gone(s)
    }
    function test_the_buttons_of_the_song_and_a_click_on_it_does_nothing() {
      var p = player()
      var s = setup({ music: p }, [])
      wait(30)
      var card = cards(s.view)[0]
      mouseClick(findByName(card, "cardPrev"))
      mouseClick(findByName(card, "cardPlay"))
      mouseClick(findByName(card, "cardNext"))
      compare(p.calls, ["previous", "toggle", "next"])
      mouseClick(card, 150, 20)
      compare(s.otok.openedJobs.length, 0)
      compare(p.calls.length, 3)
      gone(s)
    }
    function test_a_button_the_player_does_not_offer_is_faint_and_does_nothing() {
      var p = player({ canGoPrevious: false })
      var s = setup({ music: p }, [])
      wait(30)
      var prev = findByName(cards(s.view)[0], "cardPrev")
      compare(prev.opacity, 0.35)
      mouseClick(prev)
      compare(p.calls.length, 0)
      gone(s)
    }
    function test_a_paused_song_has_the_sign_to_play() {
      var s = setup({ music: player({ isPlaying: false }) }, [])
      wait(30)
      compare(findByName(cards(s.view)[0], "cardPlay").text, "\u{F040A}")
      s.otok.music.isPlaying = true
      compare(findByName(cards(s.view)[0], "cardPlay").text, "\u{F03E4}")
      gone(s)
    }
    function test_the_end_of_the_recording_and_deleting_a_reminder() {
      var s = setup({}, [])
      s.otok.setFilm(Date.now() - 1000, [reminder(0, "Obriši me")])
      wait(30)
      var c = cards(s.view)
      compare(c.length, 2)
      mouseClick(findByName(c[0], "cardStop"))
      compare(s.otok.stops, 1)
      mouseClick(findByName(c[1], "cardDrop"))
      compare(s.otok.dropped, ["t0"])
      gone(s)
    }
    function test_a_click_on_an_agent_does_what_a_click_on_its_row_did() {
      var s = setup({}, work(1))
      wait(30)
      mouseClick(cards(s.view)[0], 100, 30)
      compare(s.otok.openedJobs.length, 1)
      compare(s.otok.openedJobs[0].key, "a0")
      gone(s)
    }
    function test_a_cover_that_is_not_a_file_is_not_loaded() {
      var p = player({ trackArtUrl: "https://example.org/cover.png" })
      var s = setup({ music: p }, [])
      wait(30)
      var card = cards(s.view)[0]
      compare(String(findByName(card, "cardCover").source), "")
      compare(String(findByName(card, "cardWash").source), "")
      // the small card is of the same rule
      var small = musicComp.createObject(root, { otok: s.otok })
      wait(20)
      compare(String(findByName(small, "musicArt").children[1].source), "")
      p.trackArtUrl = existing
      compare(String(findByName(card, "cardCover").source), existing)
      compare(String(findByName(card, "cardWash").source), existing)
      compare(String(findByName(small, "musicArt").children[1].source), existing)
      small.destroy()
      gone(s)
    }
    function test_without_a_cover_the_color_is_the_theme_s_and_the_line_stays() {
      var s = setup({ music: player() }, [])
      wait(30)
      var card = cards(s.view)[0]
      compare(String(findByName(card, "cardWash").source), "")
      verify(findByName(card, "cardTrack").visible, "crta ostaje")
      compare(String(card.color), String(Util.alpha(Commons.Color.accent, 0.2)))
      verify(findByName(card, "cardCover").status !== Image.Ready)
      gone(s)
    }
    function test_without_a_length_there_is_no_line_and_the_color_stays() {
      var s = setup({ music: player({ lengthSupported: false, trackArtUrl: existing }) }, [])
      wait(30)
      var card = cards(s.view)[0]
      verify(!findByName(card, "cardTrack").visible)
      verify(!findByName(card, "cardFill").visible)
      compare(String(findByName(card, "cardWash").source), existing, "boja omota ostaje")
      // a live stream gives the greatest number there is, and that is no length either
      s.otok.music.lengthSupported = true
      s.otok.music.length = 2562047788 * 3600
      verify(!findByName(card, "cardTrack").visible)
      gone(s)
    }
    function test_a_song_paused_for_nine_minutes_has_a_card_and_for_eleven_has_none() {
      ;[[9, 1], [11, 0]].forEach(function(c) {
        var s = setup({ music: player({ isPlaying: false }), musicPausedAt: Date.now() - c[0] * 60000 }, [])
        wait(30)
        compare(cards(s.view).length, c[1], c[0] + " min")
        gone(s)
      })
      // a song that plays is shown whatever it was; a paused one that plays again comes back
      var s = setup({ music: player({ isPlaying: false }), musicPausedAt: Date.now() - 11 * 60000 }, [])
      wait(30)
      compare(cards(s.view).length, 0)
      s.otok.music.isPlaying = true
      s.otok.musicPausedAt = 0
      wait(30)
      compare(cards(s.view).length, 1)
      gone(s)
    }
    function test_a_title_of_two_lines_has_the_artist_in_the_bubble() {
      var s = setup({ music: player({ trackTitle: "Predivna jesenska večer uz more, velika koncertna izvedba u dvorani" }) }, [])
      s.otok.setFilm(Date.now() - 1000, [reminder(0), reminder(1)])
      wait(30)
      var c = cards(s.view), music = c[1]
      var title = findByName(music, "cardTitle")
      compare(title.lineCount, 2)
      verify(!findByName(music, "cardDatum").visible, "izvođač nije u kartici")
      verify(music.tipText.indexOf("Izvođač · Chrome") >= 0)
      gone(s)
    }
    function test_the_bubbles_say_what_the_card_does_not() {
      var s = setup({ music: player() }, work(1))
      wait(30)
      var c = cards(s.view)
      compare(c[0].tipText, "Noćna vožnja, uživo iz studija\nIzvođač · Chrome\n1:20 / 3:30")
      compare(c[1].tipText, "Agent 0 · 1 min · Zadnja riječ 0", "ime agenta nije na kartici: u oblačiću")
      mouseMove(c[0], 40, 20)
      mouseMove(c[0], 42, 21)
      wait(450)
      var tip = findByName(s.view, "rowTip")
      verify(tip.visible, "oblačić uz kartice je postojeći rowTip")
      compare(tip.text, c[0].tipText)
      var p = tip.mapToItem(s.view, 0, 0)
      verify(p.y >= c[0].mapToItem(s.view, 0, 0).y + c[0].height, "ispod kartice")
      s.otok.music.isPlaying = false
      compare(tip.text, c[0].tipText)
      verify(tip.text.indexOf("pauzirano") > 0)
      mouseMove(s.view, 500, 500)
      wait(250)
      verify(!tip.visible)
      gone(s)
    }
    function test_the_buttons_have_no_bubble_of_their_own_the_overview_says_their_name() {
      var s = setup({}, [])
      s.otok.setFilm(Date.now() - 1000, [reminder(0)])
      wait(30)
      var c = cards(s.view), tip = findByName(s.view, "rowTip")
      var stop = findByName(c[0], "cardStop"), drop = findByName(c[1], "cardDrop")
      compare(stop.Accessible.name, "Zaustavi")
      compare(drop.Accessible.name, "Obriši")
      mouseMove(c[0], 100, 20)
      mouseMove(c[0], 102, 21)
      wait(150)
      compare(tip.text, "", "recording says nothing else")
      mouseMove(stop, 10, 10)
      mouseMove(stop, 12, 11)
      wait(450)
      verify(tip.visible && tip.text === "Zaustavi", "rowTip: " + tip.text)
      verify(!stop.children.some(function(k) { return k.open === true }), "gumb nema svoj oblačić")
      mouseMove(c[0], 100, 20)
      wait(250)
      verify(!tip.visible, "mimo gumba nestaje")
      mouseMove(c[1], 100, 20)
      mouseMove(c[1], 102, 21)
      wait(150)
      verify(tip.text.indexOf("Nazovi servis 0") === 0, "kartica: " + tip.text)
      mouseMove(drop, 10, 10)
      mouseMove(drop, 12, 11)
      wait(200)
      compare(tip.text, "Obriši")
      mouseMove(c[1], 100, 20)
      wait(200)
      verify(tip.text.indexOf("Nazovi servis 0") === 0, "natrag na tekst kartice: " + tip.text)
      mouseMove(s.view, 930, 790)
      wait(250)
      gone(s)
    }
    function test_the_bubble_of_a_reminder_is_the_whole_text_and_what_is_left_without_the_clock() {
      var s = setup({}, [])
      var r = reminder(0, "Nazovi servis zbog gume i provjeri kad stiže paket iz skladišta")
      s.otok.setFilm(0, [r])
      wait(30)
      mouseMove(s.view, 930, 790)  // the mouse of an earlier test is not on the button
      wait(50)
      var c = cards(s.view)[0]
      compare(c.tipText, r.label + "\nza 10 min")
      verify(!/\d\d:\d\d/.test(c.tipText), "sat je već u kartici")
      gone(s)
    }
    function test_the_bubble_of_a_card_may_have_six_lines_the_others_four_and_the_time_of_a_song_stays() {
      var long = "Vrlo dugi naslov pjesme ".repeat(12)
      var s = setup({ music: player({ trackTitle: long }) }, work(5))
      wait(30)
      var c = cards(s.view), tip = findByName(s.view, "rowTip")
      mouseMove(c[0], 40, 20)
      mouseMove(c[0], 42, 21)
      wait(200)
      compare(tip.lines, 6)
      verify(c[0].tipText.indexOf("Izvođač · Chrome") > 0, "izvođač stane")
      verify(/1:20 \/ 3:30$/.test(c[0].tipText), "vrijeme je zadnje: " + c[0].tipText)
      verify(c[0].tipText.length < 200, "dug naslov je skraćen da vrijeme ne ispadne")
      var more = findByName(s.view, "actMore")
      mouseMove(more, 20, 20)
      mouseMove(more, 22, 21)
      wait(200)
      compare(tip.lines, 3, "„+N” ima redak za svakoga tko čeka (1.70.1): glazba i pet agenata, tri iza „+N”")
      mouseMove(s.view, 930, 790)
      wait(250)
      gone(s)
    }
    function test_a_card_that_stays_slides_to_its_new_place_and_the_row_does_not_change_its_height() {
      var s = setup({ music: player() }, [])
      s.otok.setFilm(Date.now() - 1000, [])
      wait(350)
      var strip = findByName(s.view, "strip")
      var c = cards(s.view)
      compare(c[0].width, strip.plan.cards[0].width, "polovica")
      var w0 = c[0].width, h = strip.height, x1 = c[1].x
      s.otok.setFilm(Date.now() - 1000, [reminder(0)])
      wait(80)
      var x1mid = cards(s.view)[1].x
      verify(x1mid < x1 && x1mid > strip.plan.cards[1].x, "i x putuje: " + x1mid + " od " + x1 + " do " + strip.plan.cards[1].x)
      var mid = cards(s.view)[0].width
      var third = strip.plan.cards[0].width
      verify(mid < w0 && mid > third, "još putuje: " + mid + " od " + w0)
      compare(strip.height, h, "visina bez prijelaza")
      wait(350)
      verify(Math.abs(cards(s.view)[0].width - third) < 1, "trećina: " + cards(s.view)[0].width)
      gone(s)
    }
    function test_a_new_card_is_at_its_place_at_once_and_only_fades_in() {
      var s = setup({ music: player() }, [])
      wait(30)
      var c = cards(s.view)[0], strip = findByName(s.view, "strip")
      verify(c.opacity < 1, "još se pojavljuje")
      compare(c.width, strip.plan.cards[0].width, "širina odmah")
      compare(c.x, strip.plan.cards[0].x, "mjesto odmah")
      // still fading in, it does not slide when the row changes: it takes its place at once
      s.otok.setFilm(Date.now() - 1000, [])
      wait(20)
      var old = cards(s.view).filter(function(k) { return k === c })[0]
      verify(old.opacity < 1, "još se pojavljuje")
      compare(old.width, strip.plan.cards[old.x > 0 ? 1 : 0].width, "bez klizanja dok se pojavljuje")
      compare(old.x, strip.plan.cards[1].x, "mjesto odmah")
      gone(s)
    }
    // No two cards lie over each other at any moment, as far as they are seen.
    function overlap(view) {
      var c = cards(view).filter(function(k) { return k.opacity > 0.02 }), worst = 0
      for (var i = 0; i + 1 < c.length; i++) worst = Math.max(worst, c[i].x + c[i].width - c[i + 1].x)
      return worst
    }
    function test_a_card_that_comes_while_the_others_move_does_not_lie_over_them() {
      var s = setup({ music: player() }, [])
      s.otok.setFilm(Date.now() - 1000, [])
      wait(350)
      s.otok.setFilm(Date.now() - 1000, [reminder(0)])
      var worst = -1000
      for (var t = 0; t < 30; t++) {
        wait(16)
        worst = Math.max(worst, overlap(s.view))
      }
      verify(worst <= 1.5, "kartice se preklapaju za " + worst + " px")
      wait(500)
      var c = cards(s.view)
      compare(c.length, 3)
      compare(c[2].opacity, 1, "nova se ipak pokaže")
      verify(overlap(s.view) <= 0.5, "u mirovanju se dodiruju samo: " + overlap(s.view))
      gone(s)
    }
    function test_at_the_opening_all_the_cards_come_at_once() {
      var s = setup({ music: player() }, work(1))
      s.otok.setFilm(Date.now() - 1000, [])
      wait(60)
      var c = cards(s.view)
      compare(c.length, 3)
      verify(c.every(function(k) { return k.opacity > 0 }), "nitko ne čeka: " + c.map(function(k) { return k.opacity }))
      gone(s)
    }
    function test_with_reduced_motion_the_cards_take_their_place_at_once() {
      Style.reduceMotion = true
      var s = setup({ music: player() }, [])
      s.otok.setFilm(Date.now() - 1000, [])
      wait(100)
      s.otok.setFilm(Date.now() - 1000, [reminder(0)])
      wait(30)
      verify(Math.abs(cards(s.view)[0].width - findByName(s.view, "strip").plan.cards[0].width) < 1 && findByName(s.view, "strip").plan.cards[0].width < 320, "odmah: " + cards(s.view)[0].width)
      Style.reduceMotion = false
      gone(s)
    }
    function test_a_song_that_once_plays_is_no_more_old_when_it_is_paused_again() {
      var s = setup({ music: player({ isPlaying: false }), musicPausedAt: Date.now() - 11 * 60000 }, [])
      wait(30)
      compare(cards(s.view).length, 0)
      s.otok.music.isPlaying = true
      wait(30)
      compare(cards(s.view).length, 1)
      s.otok.music.isPlaying = false
      wait(30)
      compare(cards(s.view).length, 1, "pauza ne gasi karticu odmah")
      gone(s)
    }
    function test_the_timer_of_the_song_asks_only_while_the_overview_is_open_and_seen() {
      var p = player()
      var s = setup({ music: p }, [])
      wait(1100)
      verify(p.asked >= 2, "pita dok je otvoren: " + p.asked)
      s.view.live = false
      wait(50)
      var n = p.asked
      wait(1300)
      compare(p.asked, n, "zatvoren pregled ne pita")
      s.view.live = true
      wait(1100)
      verify(p.asked > n, "opet pita")
      s.view.visible = false
      wait(50)
      n = p.asked
      wait(1300)
      compare(p.asked, n, "nevidljiv pregled ne pita")
      gone(s)
    }
    function test_the_plus_says_who_waits() {
      var s = setup({}, work(5))
      wait(30)
      var more = findByName(s.view, "actMore")
      compare(s.view.tipRow, null)
      mouseMove(more, 20, 20)
      mouseMove(more, 22, 21)
      wait(200)
      compare(findByName(s.view, "rowTip").text, "Agent 3: Posao 3\nAgent 4: Posao 4")
      gone(s)
    }
    function test_a_card_is_kept_by_its_activity_when_new_data_comes() {
      var p = player()
      var s = setup({ music: p }, work(1))
      wait(30)
      var before = cards(s.view)
      var hover = before[0]
      mouseMove(hover, 40, 20)
      mouseMove(hover, 42, 21)
      wait(100)
      verify(s.view.tipRow === hover)
      // new data: the title, the position, the text of the agent, a new reminder, a new reading of the rows
      p.trackTitle = "Druga pjesma"
      p.position = 100
      s.view.rows = work(1, "orca", Date.now() - 5 * 60000)
      s.otok.setFilm(0, [reminder(0)])
      wait(60)
      var after = cards(s.view)
      compare(after.length, 3)
      verify(after[0] === before[0] && after[1] === before[1], "isti objekti")
      verify(s.view.tipRow === hover, "oblačić ostaje")
      compare(s.view.tipText, hover.tipText)
      compare(findByName(after[0], "cardTitle").text, "Druga pjesma")
      gone(s)
    }
    function test_a_card_goes_when_its_activity_goes() {
      var s = setup({ music: player() }, work(1))
      wait(30)
      compare(cards(s.view).length, 2)
      s.otok.music = null
      wait(30)
      compare(titles(s.view), ["Posao 0"])
      compare(findByName(s.view, "strip").height, 74)
      s.view.rows = []
      wait(30)
      compare(cards(s.view).length, 0)
      compare(findByName(s.view, "strip").height, 0)
      gone(s)
    }
  }

  // Nothing moves while a note or an answer is typed and while the mouse is on the question of an agent.
  TestCase {
    name: "Locked170"
    when: windowShown

    function snapshot(view) {
      return { n: cards(view).length, xs: cards(view).map(function(c) { return [c.x, c.width] }), h: findByName(view, "strip").height,
        more: findByName(view, "actMore").visible, people: findByName(view, "peopleColumn").y, facts: findByName(view, "factsColumn").y, left: view.leftWidth, right: view.factsWidth }
    }
    function test_while_a_note_is_typed_the_row_neither_comes_nor_goes_nor_changes_widths() {
      var s = setup({ music: player() }, work(1))
      wait(30)
      s.otok.typingKey = "jot"
      var was = snapshot(s.view)
      compare(was.n, 2)
      s.otok.setFilm(Date.now() - 1000, [reminder(0)])  // two more: the row would be four and a plus
      s.view.rows = work(4)
      wait(60)
      compare(snapshot(s.view), was, "ništa se ne mijenja")
      compare(s.view.actsNow.length, 7, "ono što bi bilo")
      s.otok.typingKey = ""
      wait(60)
      var now = snapshot(s.view)
      compare(now.n, 3)
      verify(now.more)
      verify(now.h === was.h)
      gone(s)
    }
    function test_while_the_row_stands_a_card_that_goes_is_not_taken_away_and_the_row_does_not_come_when_there_was_none() {
      var s = setup({}, [])
      wait(30)
      s.otok.typingKey = "jot"
      s.otok.setFilm(Date.now() - 1000, [])
      wait(60)
      compare(cards(s.view).length, 0, "red se ne pojavljuje")
      compare(findByName(s.view, "strip").height, 0)
      s.otok.typingKey = ""
      wait(60)
      compare(cards(s.view).length, 1, "kad se otključa, odjednom")
      gone(s)
    }
    function test_an_activity_that_ends_while_locked_keeps_its_words_and_has_no_button() {
      var s = setup({ music: player() }, work(1))
      s.otok.setFilm(Date.now() - 1000, [reminder(0, "Nazovi servis")])
      wait(30)
      var c = cards(s.view)  // rec, music, agent | reminder
      compare(c.length, 3)
      // what they said last is what stays: the song changes, the clock of the recording runs, the agent says something new
      s.otok.music.trackTitle = "Druga pjesma"
      s.otok.setFilm(Date.now() - 1000, [reminder(0, "Nazovi servis")], "06:01")
      s.view.rows = [{ id: "a0", kind: "work", jobs: [{ key: "a0", name: "Agent 0", text: "Novi posao", app: "orca", since: Date.now() - 60000 }] }]
      wait(30)
      s.otok.typingKey = "jot"
      // the recording is stopped, the song goes, the agent is done
      s.otok.setFilm(0, [reminder(0, "Nazovi servis")])
      s.otok.music = null
      s.view.rows = []
      wait(60)
      var after = cards(s.view)
      compare(after.length, 3, "kartice ostaju")
      verify(after[0] === c[0] && after[1] === c[1] && after[2] === c[2])
      compare(findByName(after[0], "cardTitle").text, "06:01")
      compare(findByName(after[1], "cardTitle").text, "Druga pjesma")
      compare(findByName(after[2], "cardTitle").text, "Novi posao", "naslov razgovora je glavni redak")
      verify(!findByName(after[0], "cardStop").visible, "snimanje je završeno: nema gumba")
      verify(!findByName(after[1], "cardPlay").visible && !findByName(after[1], "cardPrev").visible && !findByName(after[1], "cardNext").visible)
      verify(!findByName(after[2], "cardLight").visible, "agent više ne radi: nema svjetla")
      mouseClick(after[2], 100, 30)
      compare(s.otok.openedJobs.length, 0, "klik na završenog ne radi ništa")
      s.otok.typingKey = ""
      wait(60)
      compare(cards(s.view).length, 1, "pri otključavanju ostaje samo podsjetnik")
      gone(s)
    }
    function test_a_reminder_that_ends_while_locked_has_no_delete() {
      var s = setup({}, [])
      s.otok.setFilm(0, [reminder(0, "Kratko")])
      wait(30)
      s.otok.typingKey = "jot"
      s.otok.setFilm(0, [])
      wait(30)
      var c = cards(s.view)
      compare(c.length, 1)
      compare(findByName(c[0], "cardTitle").text, "Kratko")
      verify(!findByName(c[0], "cardDrop").visible)
      gone(s)
    }
    function test_while_the_mouse_is_on_a_question_the_row_stands_still() {
      var ask = { id: "q1", kind: "need", jobs: [{ key: "q1", name: "Claude", app: "claude", text: "Smijem li?", ask: "Smijem li?", best: -1, since: Date.now() }] }
      var s = setup({ music: player() }, [ask])
      wait(60)
      var tile = findByName(s.view, "peopleColumn")
      compare(cards(s.view).length, 1)
      s.view.askHot("q1", true)  // the mouse on the question (HoverHandler of its row says this)
      verify(s.view.still)
      s.otok.setFilm(Date.now() - 1000, [])
      wait(60)
      compare(cards(s.view).length, 1)
      s.view.askHot("q1", false)
      wait(60)
      compare(cards(s.view).length, 2)
      gone(s)
    }
    function test_the_mouse_on_the_question_is_seen_by_its_row() {
      var ask = { id: "q1", kind: "need", jobs: [{ key: "q1", name: "Claude", app: "claude", text: "Smijem li?", ask: "Smijem li?", best: -1, since: Date.now() }] }
      var s = setup({ music: player() }, [ask])
      wait(60)
      var rows = findAllByName(s.view, "askRow")
      verify(rows.length === 1, "redak pitanja")
      mouseMove(rows[0], 20, 20)
      mouseMove(rows[0], 22, 21)
      wait(60)
      verify(s.view.still, "miš na pitanju zaključava")
      mouseMove(s.view, 500, 600)
      wait(60)
      verify(!s.view.still, "i otključava")
      gone(s)
    }
    function test_a_question_that_goes_from_under_the_mouse_unlocks_the_row() {
      var ask = { id: "q1", kind: "need", jobs: [{ key: "q1", name: "Claude", app: "claude", text: "Smijem li?", ask: "Smijem li?", best: -1, since: Date.now() }] }
      var s = setup({ music: player() }, [ask])
      wait(60)
      var rows = findAllByName(s.view, "askRow")
      mouseMove(rows[0], 20, 20)
      mouseMove(rows[0], 22, 21)
      wait(60)
      verify(s.view.still, "miš na pitanju zaključava")
      s.view.rows = []  // answered elsewhere: the question goes, the mouse does not
      wait(500)
      compare(findAllByName(s.view, "askRow").length, 0, "pitanja više nema")
      compare(Object.keys(s.view.hotAsks).length, 0, "nitko nije pod mišem")
      verify(!s.view.still, "red je otključan")
      s.otok.setFilm(Date.now() - 1000, [])
      wait(60)
      compare(cards(s.view).length, 2, "red se osvježava")
      mouseMove(s.view, 930, 790)
      gone(s)
    }
  }

  // The look: the light, the line, the colors, with the cover and without, dark and light.
  TestCase {
    name: "Look170"
    when: windowShown

    function test_the_light_runs_only_while_the_overview_is_open_and_seen_and_it_is_one_clock() {
      var s = setup({}, work(2))
      wait(30)
      var strip = findByName(s.view, "strip")
      var c = cards(s.view)
      wait(300)
      var a = strip.sweep
      wait(300)
      verify(strip.sweep !== a, "svjetlo putuje")
      compare(c[0].go, c[1].go, "jedan sat za sve kartice")
      s.view.live = false  // closed
      wait(50)
      a = strip.sweep
      wait(300)
      compare(strip.sweep, a, "zatvoren pregled ne troši")
      s.view.live = true
      wait(300)
      a = strip.sweep
      s.view.visible = false
      wait(50)
      a = strip.sweep
      wait(300)
      compare(strip.sweep, a, "nevidljiv pregled ne troši")
      s.view.visible = true
      gone(s)
    }
    function test_with_reduced_motion_the_light_stands_in_the_middle_and_nothing_fades() {
      Style.reduceMotion = true
      var s = setup({}, work(1))
      wait(30)
      var strip = findByName(s.view, "strip")
      var card = cards(s.view)[0]
      var light = findByName(card, "cardLight")
      var edge = findByName(card, "cardEdge")
      var at = light.x
      wait(300)
      compare(light.x, at)
      compare(light.x + light.width / 2, edge.width / 2, "u sredini")
      compare(card.opacity, 1, "bez prijelaza")
      Style.reduceMotion = false
      gone(s)
    }
    function test_cards_fade_in_in_220_ms_unless_motion_is_reduced() {
      var s = setup({}, [])
      s.otok.setFilm(0, [reminder(0)])
      wait(30)
      var c = cards(s.view)[0]
      verify(c.opacity < 1, "još se pojavljuje")
      wait(300)
      compare(c.opacity, 1)
      gone(s)
    }
    function test_the_track_is_full_where_the_end_is_known_and_a_light_where_it_is_not() {
      var s = setup({ music: player() }, work(1))
      s.otok.setFilm(Date.now() - 1000, [reminder(0)])
      wait(30)
      var c = cards(s.view)  // rec, music, agent
      verify(!findByName(c[0], "cardTrack").visible && findByName(c[0], "cardLight").visible, "snimanje: svjetlo")
      verify(findByName(c[1], "cardTrack").visible && !findByName(c[1], "cardLight").visible, "pjesma: crta")
      verify(!findByName(c[2], "cardTrack").visible && findByName(c[2], "cardLight").visible, "agent: svjetlo")
      var fill = findByName(c[1], "cardFill")
      compare(fill.width, findByName(c[1], "cardEdge").width * 80 / 210)
      s.otok.setFilm(0, [reminder(0)])
      s.otok.music = null
      s.view.rows = []
      gone(s)
    }
    function test_an_agent_that_works_for_more_than_thirty_minutes_is_yellow() {
      var s = setup({}, work(1, "orca", Date.now() - 31 * 60000).concat(work(2, "orca", Date.now() - 60000).slice(1).map(function(r) { r.id = "b1"; return r })))
      wait(30)
      var c = cards(s.view)
      compare(String(findByName(c[0], "cardLight").tone), String(Commons.Color.warning))
      compare(String(findByName(c[1], "cardLight").tone), String(Commons.Color.accent))
      gone(s)
    }

    // The words of every card read, and so do the lines, on the covers that are the worst: all white and all black, in both themes.
    function cover(name, color) {
      var r = Qt.createQmlObject('import QtQuick; Rectangle { width: 24; height: 16; color: "' + color + '" }', root, "cover")
      var img = grabImage(r)
      var path = "/tmp/otok-tst170-" + name + ".png"
      img.save(path)
      r.destroy()
      return "file://" + path
    }
    function readable(light, url, paused) {
      var theme = light ? { bg: "#F5F3EC", text: "#1B1D1F", pop: "#F7F5EF" } : { bg: "#08090A", text: "#F1F1EC", pop: "#0F1215" }
      Commons.Color.background = theme.bg; Commons.Color.popups.text = theme.text; Commons.Color.popups.background = theme.pop
      Style.reduceMotion = true  // the light stands in the middle
      var back = backdropComp.createObject(root)
      var rows = work(1)
      rows[0].jobs[0].avatar = "Doktor"  // the face of the agent colors its card too
      var s = setup({ music: player({ trackArtUrl: url, isPlaying: !paused }) }, rows)
      s.otok.setFilm(Date.now() - 1000, [reminder(0)])
      s.view.y = 0
      wait(250)
      var c = cards(s.view), label = (light ? "svijetla" : "tamna") + " " + url.split("-").pop() + (paused ? " pauza" : "")
      var img = grabImage(root)
      c.forEach(function(card, i) {
        var at = card.mapToItem(root, 0, 0)
        var ground = img.pixel(Math.round(at.x + card.width / 2), Math.round(at.y + 4))
        var text = Commons.Color.popups.text
        verify(contrast(text, ground) >= 4.5, label + " kartica " + i + ": naslov " + contrast(text, ground).toFixed(2))
        var words = findByName(card, "cardDatum")
        if (words.visible) {  // the color that is drawn, not what the service would say
          var datum = over(words.color, words.color.a, ground)
          verify(contrast(datum, ground) >= 4.5, label + " kartica " + i + ": podatak " + contrast(datum, ground).toFixed(2))
        }
        var edge = findByName(card, "cardEdge"), e = edge.mapToItem(root, 0, 0)
        var low = img.pixel(Math.round(e.x + edge.width * 0.5), Math.round(e.y - 3))
        var fill = findByName(card, "cardFill")
        if (fill.visible) {
          var on = img.pixel(Math.round(e.x + fill.width * 0.2), Math.round(e.y + 1))
          verify(contrast(on, low) >= 3, label + " kartica " + i + ": crta pjesme " + contrast(on, low).toFixed(2))
        }
        var light1 = findByName(card, "cardLight")
        if (light1.visible) {
          var lx = e.x + light1.x + light1.width / 2
          var lit = img.pixel(Math.round(lx), Math.round(e.y + 1))
          verify(contrast(lit, low) >= 3, label + " kartica " + i + ": svjetlo " + contrast(lit, low).toFixed(2))
        }
        var key = findByName(card, "cardPlay")
        if (key.visible) verify(contrast(over(text, key.opacity, ground), ground) >= 3, label + ": gumbi")
      })
      s.otok.setFilm(0, [])
      gone(s)
      back.destroy()
    }
    function test_text_and_lines_read_on_a_white_and_a_black_cover_in_both_themes() {
      var white = cover("bijela", "#FFFFFF"), black = cover("crna", "#000000")
      try {
        ;[false, true].forEach(function(light) {
          ;[white, black].forEach(function(url) { readable(light, url, false); readable(light, url, true) })
        })
      } finally {
        Commons.Color.background = "#08090A"; Commons.Color.popups.text = "#F1F1EC"; Commons.Color.popups.background = "#0F1215"
        Style.reduceMotion = false
      }
    }
  }

  // Both sides are as wide; the rings; the height of the window; the lines over Zapiši and Limiti.
  TestCase {
    name: "Sides170"
    when: windowShown

    function test_both_columns_are_470_and_a_question_widens_both_alike() {
      var s = setup({ music: player() }, work(1))
      wait(60)
      compare(s.view.leftWidth, 470)
      compare(s.view.factsWidth, 470)
      compare(findByName(s.view, "factsColumn").width, 470)
      compare(s.view.wanted, 940)
      gone(s)
      // a question that needs more
      var ask = { id: "q1", kind: "need", jobs: [{ key: "q1", name: "Claude", app: "claude", text: "Smijem li?", ask: "Smijem li?", best: -1, since: Date.now() }] }
      var s2 = setup({}, [ask])
      var row = findAllByName(s2.view, "askRow")[0]
      wait(60)
      s2.view.leftWidth = 505  // what the measure of a wide question gives; the right side follows at once
      compare(s2.view.factsWidth, 505)
      compare(findByName(s2.view, "factsColumn").width, 505)
      compare(s2.view.wanted, 1010)
      s2.view.leftWidth = 600
      compare(s2.view.factsWidth, 600, "most 520 računa measureLeft, ne svojstvo")
      gone(s2)
    }
    function test_a_wide_question_is_measured_to_520_at_most() {
      var long = "Vrlo dugo pitanje koje traži više širine nego što je ima. ".repeat(6)
      var ask = { id: "q1", kind: "need", jobs: [{ key: "q1", name: "Claude", app: "claude", text: long, ask: long, best: -1, since: Date.now() }] }
      var s = setup({}, [ask])
      wait(80)
      verify(s.view.leftWidth >= 470 && s.view.leftWidth <= 520, "širina " + s.view.leftWidth)
      compare(s.view.factsWidth, s.view.leftWidth)
      gone(s)
    }
    function test_all_eight_limits_fit_without_a_plus_as_the_big_card_and_three_small_ones() {
      var s = setup({ limits: eightRings() }, [])
      wait(60)
      var cards = findAllByName(s.view, "limitCard")
      compare(cards.length, 4)
      compare(cards.filter(function(c) { return c.big }).length, 1)
      verify(!findByName(s.view, "moreLimitsRow").visible, "bez „+N”")
      var area = findByName(s.view, "limitsArea")
      cards.forEach(function(c) {
        var p = c.mapToItem(area, 0, 0)
        verify(p.x >= 0 && p.x + c.width <= area.width && p.y >= 0 && p.y + c.height <= area.height, "kartica " + c.group.name + " je u području")
      })
      gone(s)
    }
    function test_the_left_side_is_measured_again_when_the_font_is_there_once_and_not_under_the_mouse() {
      var ask = { id: "q1", kind: "need", jobs: [{ key: "q1", name: "Claude", app: "claude", text: "Smijem li?", ask: "Smijem li?", best: -1, since: Date.now() }] }
      var s = setup({}, [ask])
      wait(60)
      var family = Style.font.family
      compare(s.view.leftWidth, 470)
      s.view.leftWidth = 505  // what an earlier measure left
      Style.font.family = "DejaVu Serif"
      wait(60)
      compare(s.view.leftWidth, 470, "font stigao, mjera ponovljena")
      s.view.leftWidth = 505
      wait(60)
      compare(s.view.leftWidth, 505, "samo kad font stigne")
      // under the mouse it waits and takes it when that is over
      s.view.askHot("q1", true)
      Style.font.family = family
      wait(60)
      compare(s.view.leftWidth, 505, "miš je na pitanju")
      s.view.askHot("q1", false)
      wait(60)
      compare(s.view.leftWidth, 470, "mjeri kad je miš otišao")
      // and while a note is typed
      s.view.leftWidth = 505
      s.otok.typingKey = "jot"
      Style.font.family = "DejaVu Serif"
      wait(60)
      compare(s.view.leftWidth, 505, "tipka se")
      s.otok.typingKey = ""
      wait(60)
      compare(s.view.leftWidth, 470)
      Style.font.family = family
      gone(s)
    }
    function test_the_names_of_the_cards_fit_again_when_the_font_is_there() {
      var l = function(g, label) { return { provider: "x", accountId: label, account: label, accountFull: label, active: true, group: g, short: "5h", rowLabel: "5 h", pct: 5, stale: false, main: true } }
      var s = setup({ limits: [l("Claude", "Prvi račun s vrlo dugim imenom"), l("Claude", "Drugi račun s vrlo dugim imenom")] }, [])
      wait(60)
      var family = Style.font.family
      Style.font.family = "DejaVu Serif"
      wait(60)
      var big = findAllByName(s.view, "limitCard").filter(function(c) { return c.big })[0]
      var mini = findAllByName(s.view, "limitCard").filter(function(c) { return !c.big })[0]
      var name = findByName(mini, "miniName"), time = findByName(mini, "miniTime")
      verify(name.x + name.width <= time.x, "ime male kartice stane uz font koji je stigao")
      var bigName = findByName(big, "cardName")
      verify(bigName.x + bigName.width <= big.width, "ime velike kartice stane")
      Style.font.family = family
      gone(s)
    }
    function test_the_window_is_22_higher_with_two_cards_than_without_and_the_day_has_four_cards() {
      var jobs = []
      for (var i = 0; i < 14; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var props = { doneToday: jobs, jots: jotList(1), limits: accountList() }
      var s0 = setup(props, [])
      wait(250)
      var h0 = s0.view.implicitHeight
      compare(s0.view.tlRows, 5, "bez kartica: 5 kartica od 38 u 216")
      var s2 = setup(props, work(2))
      wait(250)
      compare(s2.view.tlRows, 4, "ispod kartica: 4 kartice od 36 u 162")
      compare(s2.view.implicitHeight, h0 + 74 - (214 - 162), "područje Danas je 214 → 162 (1.75.0; bilo 8 → 6 redaka od 27)")
      compare(findByName(s2.view, "peopleColumn").y, 74)
      compare(findByName(s2.view, "factsColumn").y, 74, "oba stupca ispod kartica")
      gone(s0); gone(s2)
    }
    function test_with_one_question_under_the_cards_its_right_edge_is_that_of_the_card_above() {
      var ask = { id: "q1", kind: "need", jobs: [{ key: "q1", name: "Claude", app: "claude", text: "Smijem li?", ask: "Smijem li?", best: -1, since: Date.now() }] }
      var s = setup({}, work(2).concat([ask]))  // 1.77.0: the card of the music is narrower than half, so two cards of agents
      wait(80)
      var c = cards(s.view), tile = findByName(s.view, "askTile")
      var t = tile.mapToItem(s.view, 0, 0)
      compare(t.x + tile.width, c[0].x + c[0].width, "isti desni rub")
      compare(t.x, c[0].x, "isti lijevi rub")
      compare(tile.radius, c[0].radius, "isto zaobljenje (16) kao kartica")
      var s0 = setup({}, [ask])
      wait(60)
      compare(findByName(s0.view, "askTile").radius, 18, "bez kartica kao prije")
      gone(s0)
      gone(s)
    }
    function check(otok, rows, label, change) {
      var s = setup(otok, rows)
      wait(250)
      var t = tops(s.view)
      if (s.view.aligned) compare(t.jot, t.lim, label + ": prije promjene")
      change(s)
      wait(300)
      t = tops(s.view)
      if (s.view.aligned) compare(t.jot, t.lim, label + ": nakon promjene")
      verify(findByName(s.view, "jotPart").y >= 0)
      gone(s)
    }
    function test_the_lines_over_zapisi_and_limiti_stay_level_when_an_activity_starts_or_stops() {
      var jobs = []
      for (var i = 0; i < 12; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var base = function() { return { jots: jotList(3), doneToday: jobs, openPrs: prList(8), limits: accountList() } }
      var self = this
      check(base(), [], "snimanje kreće", function(s) { s.otok.setFilm(Date.now() - 1000, []) })
      check(Object.assign(base(), { music: player() }), [], "pjesma staje", function(s) { s.otok.music = null })
      check(base(), [], "agent kreće", function(s) { s.view.rows = work(1) })
      check(base(), work(3), "agenti staju", function(s) { s.view.rows = [] })
      check(base(), [], "pet aktivnosti pa nijedna", function(s) { s.view.rows = work(5); self.wait(150); s.view.rows = [] })
      check(Object.assign(base(), { openPrs: prList(1), jots: jotList(5) }), [], "podsjetnik", function(s) { s.otok.setFilm(0, [reminder(0)]); self.wait(150); s.otok.setFilm(0, []) })
      // the right side lower than the left (a few jobs, many PRs): a gap over Limiti; the left one lower: a gap over Zapiši
      var few = Object.assign(base(), { doneToday: [done("jedan", 1), done("dva", 2)], openPrs: prList(8), jots: jotList(5) })
      check(few, [], "desna niža, kartica dolazi", function(s) { s.otok.setFilm(Date.now() - 1000, []); self.wait(150); s.view.rows = work(2) })
      var shortLeft = Object.assign(base(), { openPrs: prList(0), jots: jotList(0) })
      check(shortLeft, [], "lijeva niža, kartice dolaze i staju", function(s) { s.view.rows = work(2); self.wait(150); s.otok.setFilm(Date.now() - 1000, []); self.wait(150); s.view.rows = [] })
      var s = setup(few, [])
      wait(250)
      verify(s.view.leftGapH > 0 || s.view.rightGapH > 0, "ovdje je praznina da bi crte bile u istoj visini")
      gone(s)
    }
  }

  // The service remembers since when the song is paused, while it runs; the card of the overview is not shown after ten minutes.
  TestCase {
    name: "Service170"
    when: windowShown

    function loadRealService() {
      var xhr = new XMLHttpRequest()
      xhr.open("GET", Qt.resolvedUrl("../Service.qml"), false)
      xhr.send()
      verify(xhr.responseText.indexOf("Island { otok: root }") >= 0, "../Service.qml ne sadrži očekivani Island { otok: root } (pokreni s QML_XHR_ALLOW_FILE_READ=1)")
      return Qt.createQmlObject(xhr.responseText.replace("Island { otok: root }", "Item {}"), root, Qt.resolvedUrl("../Service.qml"))
    }
    function test_the_moment_of_the_pause_is_kept_while_the_island_runs() {
      var svc = loadRealService()
      svc.demo = true
      compare(svc.musicPausedAt, 0, "nema pjesme")
      var p = player({ isPlaying: false })
      var t0 = Date.now()
      svc.demoMusic = p
      verify(svc.musicPausedAt >= t0 && svc.musicPausedAt <= Date.now(), "pauzirana od trenutka kad je viđena")
      var first = svc.musicPausedAt
      wait(30)
      p.position = 5  // another reading of the same pause is not a new pause
      compare(svc.musicPausedAt, first)
      p.trackTitle = "Druga"  // another song in the pause: the ten minutes start again
      var second = svc.musicPausedAt
      verify(second > first, "druga pjesma, nova pauza")
      wait(30)
      svc.demoMusic = player({ isPlaying: false })  // another player, paused too: the same
      verify(svc.musicPausedAt > second, "drugi svirač, nova pauza")
      svc.demoMusic = p
      p.isPlaying = true
      compare(svc.musicPausedAt, 0, "svira: nema pauze")
      wait(30)
      p.isPlaying = false
      verify(svc.musicPausedAt > second, "nova pauza počinje iznova")
      svc.demoMusic = null
      compare(svc.musicPausedAt, 0, "nema pjesme")
      svc.destroy()
    }
  }
}
