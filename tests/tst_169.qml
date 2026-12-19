import QtQuick
import QtTest
import "../Timeline.js" as T
import Quickshell
import qs.Commons
import qs.Commons as Commons
import ".."
import "../Notes.js" as N

// 1.69.0: the line of the day in the big overview. Here the pure part (Timeline.js): how jobs and notifications are
// merged, where a pause is, how many rows show (TestCase "Timeline169"). The drawn part is the second TestCase ("Overview169"): the
// real Overview with a small stand-in for the service, as tst_obavijesti.qml does.
Item {
  id: root
  width: 960
  height: 700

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
  // Kao Quickshellov Notification: signal closed, signali promjena polja, dismiss() i tracked.
  Component {
    id: fakeComp
    QtObject {
      property bool tracked: false
      property string appName: "Signal"
      property string appIcon: ""
      property string desktopEntry: ""
      property string image: ""
      property string summary: "Marko"
      property string body: "Stižem za 10 min"
      property int urgency: 1
      property var actions: []
      property var hints: ({})
      property bool resident: false
      property int dismissed: 0
      property int expired: 0
      property real expireTimeout: 0
      signal closed(int reason)
      function dismiss() { dismissed++; closed(1) }
      function expire() { expired++; closed(0) }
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
      property var jots: []
      property string typingKey: ""
      property int longMs: 30 * 60000
      property var openedJobs: []
      function openJob(j) { openedJobs = openedJobs.concat([j]) }
      function forgotten() {}
      property var activeTools: []
      property var wait: []
      property var music: null
      property var clock: null
      property var film: ({ some: false, rec: 0, recTime: "", reminders: [] })
      property bool hushed: false
      property color waitColor: "#FF5A1F"
      property color filledInk: "#0F1215"
      property color capsule: "#000000"
      property color cardGround: "#C70F1215"
      property bool limitsUsed: false
      function startJot() { typingKey = "jot" }
      property var notes: null
      property bool hideEchoes: false
      property bool orcaUp: false
      property var claudeNames: []
      function isEcho(n) { return N.echoes(n, orcaUp, claudeNames) }
      property var opened: []
      property var acted: []
      property var closed: []
      function dim(p) { return Util.alpha(Commons.Color.popups.text, p) }
      function ink(c) { return c }
      function isMainLimit(l) { return l.main === true }
      property double dayStart: 0
      property var ticked: []
      function tick(n) { ticked = ticked.concat([n.id]) }
      function percent(n) { return n + " %" }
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
      function toggleAll(s, t) {}
      function settleAll() {}
      function noteOpen(g) { opened = opened.concat([g.key]) }
      function noteMain(g) { if (!g.sum) noteOpen(g) }
      function noteAct(g, a) { acted = acted.concat([a]) }
      function noteClose(g) { closed = closed.concat([g.key]) }
    }
  }
  Component { id: notesComp; Notes {} }
  Component { id: ringComp; LimitRing { otok: mockOtokComp.createObject(root, {}); modelData: ({ pct: 40 }); caption: "5 h"; marks: true } }
  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: false } }

  TestCase {
    name: "Timeline169"
    readonly property double h: 3600000
    readonly property double t0: 1765642800000  // some day, 20:20

    function job(id, hoursAgo) { return { id: id, at: t0 - hoursAgo * h, text: id } }
    function group(key, hoursAgo, count) {
      var notes = []
      for (var i = 0; i < count; i++) notes.push({ id: key + i, at: t0 - hoursAgo * h - i * 60000, app: key, summary: "s" + i })
      return { key: key, at: notes[0].at, notes: notes }
    }
    function ids(list) { return list.map(function(e) { return e.id }) }

    function test_merge_puts_jobs_and_notifications_newest_first() {
      var ev = T.merge([job("a", 5), job("b", 1), job("c", 9)], [group("n1", 3, 1), group("n2", 0.5, 1)])
      compare(ids(ev), ["note:n2", "b", "note:n1", "a", "c"])
      compare(ev[0].kind, "note")
      compare(ev[1].kind, "job")
    }

    function test_a_group_of_notifications_is_one_event_at_its_newest() {
      var ev = T.merge([job("a", 5)], [group("sig", 2, 7)])
      compare(ev.length, 2)
      compare(ev[0].id, "note:sig")
      compare(ev[0].at, t0 - 2 * h)
      compare(ev[0].group.notes.length, 7)
    }

    function test_nothing_gives_an_empty_line() {
      compare(T.merge([], []).length, 0)
      compare(T.merge(null, undefined).length, 0)
      compare(T.build([], [], 0).length, 0)
      compare(T.build(["x"], [], 0).length, 1)
    }

    function test_pause_is_three_hours_or_more_between_two_neighbours() {
      var at = function(id, ago) { return { kind: "job", id: id, at: t0 - ago * h } }
      var out = T.withPauses([at("a", 0), at("b", 2.99), at("c", 5.98), at("d", 8.97)])
      compare(ids(out), ["a", "b", "c", "d"])  // 2.99 h each: no pause
      out = T.withPauses([at("a", 0), at("b", 3)])
      compare(ids(out), ["a", "pause:b", "b"])
      compare(out[1].kind, "pause")
      compare(out[1].text, "3 h mirno")
    }

    function test_pause_is_measured_between_the_events_not_to_now() {
      // The newest event is 20 h old, the next 21 h: no pause, however long it is quiet until now.
      var out = T.withPauses([{ kind: "job", id: "a", at: t0 - 20 * h }, { kind: "job", id: "b", at: t0 - 21 * h }])
      compare(ids(out), ["a", "b"])
    }

    function test_pause_words_are_rounded_to_hours() {
      compare(T.hoursText(10 * h), "10 h mirno")
      compare(T.hoursText(10.4 * h), "10 h mirno")
      compare(T.hoursText(10.6 * h), "11 h mirno")
      compare(T.hoursText(3 * h), "3 h mirno")
    }

    function test_eight_rows_with_the_agents_in_them_and_at_least_five_events() {
      compare(T.rowLimit(0, 20), 8)
      compare(T.rowLimit(1, 20), 8)
      compare(T.rowLimit(3, 20), 8)
      compare(T.rowLimit(4, 20), 9)   // 4 agents + 5 events
      compare(T.rowLimit(6, 20), 11)
      compare(T.rowLimit(0, 6), 6)    // fewer than 8 in all: all of them
      compare(T.rowLimit(2, 3), 5)
      compare(T.rowLimit(0, 0), 0)
      compare(T.rowLimit(3, 0), 3)
      compare(T.rowLimit(5, 2), 7)
    }

    function test_build_has_agents_first_then_events_and_no_pause_after_the_agents() {
      var ev = T.merge([job("old", 30)], [])
      var out = T.build(["x", "y"], ev, 0)
      compare(ids(out), ["agent:x", "agent:y", "old"])
      compare(out[0].kind, "agent")
      compare(out[2].kind, "job")
    }

    function test_build_puts_the_hidden_count_after_the_agents() {
      var out = T.build(["x"], T.merge([job("a", 1)], []), 3)
      compare(out.map(function(i) { return i.kind }), ["agent", "more", "job"])
      compare(out[1].n, 3)
      out = T.build(["x"], T.merge([job("a", 1)], []), 0)
      compare(out.map(function(i) { return i.kind }), ["agent", "job"])
    }

    function test_build_pauses_do_not_count_as_rows() {
      var ev = T.merge([job("a", 1), job("b", 9), job("c", 10)], [])
      var out = T.build([], ev, 0)
      compare(out.map(function(i) { return i.kind }), ["job", "pause", "job", "job"])
      compare(out.filter(function(i) { return i.kind !== "pause" }).length, 3)
    }

    function test_the_key_changes_only_when_the_line_does() {
      var a = T.build(["x"], T.merge([job("a", 1)], [group("n", 2, 3)]), 0)
      var b = T.build(["x"], T.merge([job("a", 1)], [group("n", 2, 3)]), 0)
      compare(T.key(a), T.key(b))
      var c = T.build(["x"], T.merge([job("a", 1)], [group("n", 2, 4)]), 0)
      verify(T.key(a) !== T.key(c))  // the count in the bubble changed
      var back = JSON.parse(T.key(a))
      compare(back.map(function(i) { return i.kind }), ["agent", "job", "note"])
      compare(back[0].agent, "x")
      compare(back[2].count, 3)
    }
  }

  function fake(props) { return fakeComp.createObject(root, props || {}) }
  function work(n) {
    var list = []
    for (var i = 0; i < n; i++) list.push({ id: "w" + i, kind: "work", jobs: [{ key: "w" + i, name: "Agent " + i, text: "Posao " + i, app: "amp", since: Date.now() - 60000 }] })
    return list
  }
  // A job done `hoursAgo` ago, with `steps` steps (1 = no steps to open).
  function done(id, hoursAgo, steps) {
    var at = Date.now() - hoursAgo * 3600000, list = []
    for (var k = 0; k < (steps || 1); k++) list.push({ key: id + "_" + k, at: at - k * 60000, app: "orca", name: "Doktor", text: id + " korak " + k, ms: 30000 })
    return { id: "mark:" + id, key: list[0].key, at: at, app: "orca", name: "Doktor", text: id, ms: 30000 * list.length, steps: list }
  }
  function kinds(view) {
    var list = findByName(view, "timelineList")
    var rows = ["workRow", "doneJob", "noteEntry", "tlPause", "tlMore"].reduce(function(all, n) { return all.concat(findAllByName(list, n)) }, [])
    rows.sort(function(a, b) { return a.y - b.y })
    return rows.map(function(r) { return r.objectName })
  }

  TestCase {
    name: "Overview169"
    when: windowShown

    function test_order_agents_then_events_newest_first() {
      var box = notesComp.createObject(root, { demo: true })
      box.receive(fake({ summary: "Iva" }))
      var otok = mockOtokComp.createObject(root, { notes: box, doneToday: [done("stariji", 2), done("noviji", 1)] })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(2) })
      wait(20)
      compare(kinds(view), ["workRow", "workRow", "noteEntry", "doneJob", "doneJob"])
      var jobs = findAllByName(view, "doneJob")
      compare(jobs[0].job.text, "noviji")
      view.destroy(); otok.destroy(); box.destroy()
    }

    function test_a_group_of_notifications_is_one_row_and_the_count_is_in_the_bubble() {
      var box = notesComp.createObject(root, { demo: true })
      for (var i = 0; i < 5; i++) box.receive(fake({ summary: "Ana", body: "Opet " + i }))
      var otok = mockOtokComp.createObject(root, { notes: box })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      var rows = findAllByName(view, "noteEntry")
      compare(rows.length, 1)
      compare(findAllByName(view, "noteEdge").length, 0, "nema hrpe")
      compare(rows[0].tipText.split(" · ").pop(), N.notices(5))
      view.destroy(); otok.destroy(); box.destroy()
    }

    function test_the_echo_filter_stays() {
      var box = notesComp.createObject(root, { demo: true })
      box.receive(fake({ appName: "Orca", summary: "Doktor - Claude finished" }))
      box.receive(fake({ appName: "Signal", summary: "Marko" }))
      var otok = mockOtokComp.createObject(root, { notes: box, orcaUp: true, hideEchoes: true })
      var view = overviewComp.createObject(root, { otok: otok })
      compare(findAllByName(view, "noteEntry").length, 1, "odjek Orce se ne vidi")
      view.destroy(); otok.destroy(); box.destroy()
    }

    function test_a_pause_of_three_hours_is_a_lower_row_that_is_not_counted() {
      var otok = mockOtokComp.createObject(root, { doneToday: [done("a", 1), done("b", 2), done("c", 9), done("d", 10)] })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      compare(kinds(view), ["doneJob", "doneJob", "tlPause", "doneJob", "doneJob"])
      var pause = findByName(view, "tlPause")
      compare(pause.modelData.text, "7 h mirno")
      var job = findByName(view, "doneJob")
      verify(pause.height < job.height, "niži redak")
      var list = findByName(view, "timelineList")
      compare(list.rows, 4, "pauza se ne broji")
      view.destroy(); otok.destroy()
    }

    function test_two_hours_and_fifty_nine_minutes_is_no_pause() {
      var otok = mockOtokComp.createObject(root, { doneToday: [{ id: "mark:x", key: "x", at: Date.now() - 1000, app: "orca", name: "D", text: "x", ms: 1 },
        { id: "mark:y", key: "y", at: Date.now() - 1000 - 179 * 60000, app: "orca", name: "D", text: "y", ms: 1 }] })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      compare(kinds(view), ["doneJob", "doneJob"])
      view.destroy(); otok.destroy()
    }

    function test_eight_rows_with_the_agents_but_at_least_five_events() {
      var jobs = []
      for (var i = 0; i < 12; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var otok = mockOtokComp.createObject(root, { doneToday: jobs })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(1) })
      wait(20)
      var list = findByName(view, "timelineList")
      compare(view.tlRows, 8, "jedan agent: 8 redaka")
      var sum = 0, rows = findAllByName(list, "workRow").concat(findAllByName(list, "doneJob")).sort(function(a, b) { return a.y - b.y })
      for (var k = 0; k < 8; k++) sum += rows[k].height
      compare(list.height, sum)
      verify(list.contentHeight > list.height, "ostalo se skrola")
      view.rows = work(6)
      wait(20)
      compare(view.tlRows, 11, "šest agenata: i dalje 5 događaja")
      view.rows = work(2)
      wait(20)
      compare(view.tlRows, 8)
      view.destroy(); otok.destroy()
    }

    function test_fewer_events_than_that_show_only_those() {
      var otok = mockOtokComp.createObject(root, { doneToday: [done("a", 1), done("b", 1.5)] })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(1) })
      wait(20)
      var list = findByName(view, "timelineList")
      compare(view.tlRows, 3)
      compare(list.contentHeight, list.height, "nema skrolanja")
      verify(!list.clip)
      view.destroy(); otok.destroy()
    }

    function test_a_job_opens_its_steps_in_place_and_the_height_stays() {
      var jobs = []
      for (var i = 0; i < 10; i++) jobs.push(done("p" + i, 0.1 + i * 0.2, i === 3 ? 6 : 1))
      var otok = mockOtokComp.createObject(root, { doneToday: jobs })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      var list = findByName(view, "timelineList"), closed = list.height
      var row = findAllByName(list, "doneJob")[3]
      verify(!findByName(row, "doneSteps").visible)
      mouseClick(row, row.width / 2, row.baseHeight / 2)
      verify(row.open)
      verify(findByName(row, "doneSteps").visible)
      compare(list.height, closed, "visina se ne mijenja")
      mouseClick(row, row.width / 2, row.baseHeight / 2)
      verify(!row.open)
      view.destroy(); otok.destroy()
    }

    function test_the_cross_slot_is_always_reserved_and_the_words_do_not_move() {
      var box = notesComp.createObject(root, { demo: true })
      box.receive(fake({ summary: "Vrlo dugi naslov obavijesti ".repeat(6) }))
      var otok = mockOtokComp.createObject(root, { notes: box })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      var row = findByName(view, "noteEntry"), words = findByName(row, "entryText"), cross = findByName(row, "noteForget")
      var before = words.width
      verify(!cross.enabled && cross.opacity === 0, "× se ne vidi dok nema miša")
      mouseMove(row, 100, 10); mouseMove(row, 103, 11)
      wait(250)
      verify(cross.enabled && cross.opacity === 1)
      compare(words.width, before, "riječi se ne miču kad × dođe")
      verify(words.x + words.width <= cross.x, "× ima svoje mjesto")
      view.destroy(); otok.destroy(); box.destroy()
    }

    function test_the_bin_deletes_only_notifications_and_is_there_only_with_notifications() {
      var box = notesComp.createObject(root, { demo: true })
      var otok = mockOtokComp.createObject(root, { notes: box, doneToday: [done("a", 1), done("b", 2)] })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      verify(!findByName(view, "clearNotes").visible, "bez obavijesti nema kante")
      box.receive(fake({ summary: "Iva" }))
      wait(20)
      verify(findByName(view, "clearNotes").visible)
      findByName(view, "clearNotes").clicked()
      compare(box.history.length, 0)
      compare(otok.doneToday.length, 2, "poslovi ostaju")
      wait(20)
      compare(kinds(view), ["doneJob", "doneJob"])
      view.destroy(); otok.destroy(); box.destroy()
    }

    function test_an_empty_line_is_not_shown() {
      var otok = mockOtokComp.createObject(root)
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      verify(!findByName(view, "timelinePart").visible)
      view.rows = work(1)
      wait(20)
      verify(findByName(view, "timelinePart").visible)
      view.destroy(); otok.destroy()
    }

    function test_the_count_on_the_left_is_fixed_while_the_field_of_a_note_is_used() {
      var jots = []
      for (var i = 0; i < 5; i++) jots.push({ id: "n" + i, text: "bilješka " + i, at: "2025-12-13 22:40" })
      var otok = mockOtokComp.createObject(root, { jots: jots })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(3) })
      wait(50)
      var prs = []
      for (var k = 0; k < 9; k++) prs.push({ url: "https://github.com/o/r/pull/" + (k + 1), repo: "r", text: "PR " + k, kind: "pr" })
      otok.typingKey = "jot"  // Damir is typing into the field
      otok.openPrs = prs
      wait(50)
      compare(view.prShown, 5, "PR-ovi dolaze dok se tipka: ništa se ne pomiče")
      var field = findByName(view, "jotInput"), at = field.mapToItem(view, 0, 0).y
      otok.openPrs = prs.slice(0, 7)
      wait(50)
      compare(field.mapToItem(view, 0, 0).y, at, "polje za bilješku stoji")
      view.destroy(); otok.destroy()
    }

    function test_the_notifications_never_make_the_part_wider_than_the_column() {
      var box = notesComp.createObject(root, { demo: true })
      box.receive(fake({ summary: "x".repeat(300) }))
      var otok = mockOtokComp.createObject(root, { notes: box })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      verify(view.factsWidth <= view.leftMost)
      var row = findByName(view, "noteEntry")
      verify(findByName(row, "entryText").width > 0)
      view.destroy(); otok.destroy(); box.destroy()
    }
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

  // First round of the review (1.69.0).
  TestCase {
    name: "Review169"
    when: windowShown

    // 1. The PRs come after it opens: the count is the same as when they were there at the start.
    function test_prs_that_come_after_opening_are_counted_as_if_they_were_there() {
      var jobs = []
      for (var i = 0; i < 8; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var late = mockOtokComp.createObject(root, { jots: jotList(5), doneToday: jobs })
      var a = overviewComp.createObject(root, { otok: late, rows: work(2) })
      wait(60)
      late.openPrs = prList(12)
      wait(150)
      var early = mockOtokComp.createObject(root, { jots: jotList(5), doneToday: jobs, openPrs: prList(12) })
      var b = overviewComp.createObject(root, { otok: early, rows: work(2) })
      wait(150)
      compare(a.prShown, b.prShown, "PR-ovi nakon otvaranja")
      compare(a.notesShown, b.notesShown)
      verify(a.prShown >= a.prMost)
      a.destroy(); b.destroy(); late.destroy(); early.destroy()
    }

    // 2. While he types the field stays where it is, whatever happens to the PRs.
    function test_the_field_of_a_note_does_not_move_when_the_number_of_prs_changes() {
      var otok = mockOtokComp.createObject(root, { jots: jotList(3), doneToday: [done("a", 1), done("b", 2)] })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(1) })
      wait(60)
      otok.typingKey = "jot"
      var field = findByName(view, "jotInput"), at = field.mapToItem(view, 0, 0).y
      var counts = [3, 9, 2, 0, 12, 1]
      for (var k = 0; k < counts.length; k++) {
        otok.openPrs = prList(counts[k])
        wait(80)
        compare(field.mapToItem(view, 0, 0).y, at, "polje stoji uz " + counts[k] + " PR-ova")
      }
      // Typing is over: the part takes its height.
      otok.typingKey = ""
      wait(80)
      verify(field.mapToItem(view, 0, 0).y > at, "visina PR dijela se uskladi nakon tipkanja")
      view.destroy(); otok.destroy()
    }

    // 2b. The PRs come while he types, after the count settled without them: counted once when he is done.
    function test_prs_that_come_while_a_note_is_typed_are_counted_after_it() {
      var jobs = []
      for (var i = 0; i < 8; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var late = mockOtokComp.createObject(root, { jots: jotList(5), doneToday: jobs })
      var a = overviewComp.createObject(root, { otok: late, rows: work(2) })
      wait(100)
      verify(a.settled && !a.prsCounted, "ustalilo se bez PR-ova")
      late.typingKey = "jot"
      late.openPrs = prList(12)
      wait(100)
      compare(a.prShown, a.prMost, "dok se tipka ništa se ne pomiče")
      late.typingKey = ""
      wait(150)
      var early = mockOtokComp.createObject(root, { jots: jotList(5), doneToday: jobs, openPrs: prList(12) })
      var b = overviewComp.createObject(root, { otok: early, rows: work(2) })
      wait(150)
      compare(a.prShown, b.prShown, "PR-ovi uračunati nakon tipkanja")
      compare(a.notesShown, b.notesShown)
      verify(a.prsCounted)
      a.destroy(); b.destroy(); late.destroy(); early.destroy()
    }

    // 3. Rows are the same objects by id.
    function test_one_more_in_a_group_keeps_every_row_and_its_bubble() {
      var box = notesComp.createObject(root, { demo: true })
      box.receive(fake({ summary: "Iva", body: "prva" }))
      var jobs = [done("a", 1), done("b", 2), done("c", 3), done("d", 4)]
      var otok = mockOtokComp.createObject(root, { notes: box, doneToday: jobs })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(30)
      var before = findAllByName(view, "doneJob").concat(findAllByName(view, "noteEntry"))
      var row = findAllByName(view, "doneJob")[2]
      mouseMove(row, 100, 10); mouseMove(row, 103, 11)
      wait(250)
      verify(view.tipRow !== null, "oblačić je otvoren")
      var tipOf = view.tipRow
      box.receive(fake({ summary: "Iva", body: "druga" }))
      wait(60)
      var after = findAllByName(view, "doneJob").concat(findAllByName(view, "noteEntry"))
      compare(after.length, before.length)
      for (var i = 0; i < before.length; i++) verify(after[i] === before[i], "isti redak " + i)
      verify(view.tipRow === tipOf, "oblačić ostaje")
      verify(view.tipRow !== null)
      view.destroy(); otok.destroy(); box.destroy()
    }

    function test_a_new_event_does_not_move_what_is_seen_when_the_list_is_scrolled() {
      var jobs = []
      for (var i = 0; i < 14; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var box = notesComp.createObject(root, { demo: true })
      var otok = mockOtokComp.createObject(root, { notes: box, doneToday: jobs })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(30)
      var list = findByName(view, "timelineList")
      list.contentY = 80
      var rows = findAllByName(list, "doneJob")
      var seen = rows[5], at = seen.mapToItem(list, 0, 0).y
      box.receive(fake({ summary: "Nova" }))
      wait(60)
      verify(findAllByName(list, "noteEntry").length === 1)
      verify(findAllByName(list, "doneJob")[5] === seen, "isti redak")
      compare(seen.mapToItem(list, 0, 0).y, at, "vidljivi redak stoji")
      verify(list.contentY > 80, "popis je skrolan za visinu novog retka")
      // At the top (no scroll) the new event comes in at the top as before.
      list.contentY = 0
      var first = findAllByName(list, "doneJob")[0], y0 = first.mapToItem(list, 0, 0).y
      box.receive(fake({ summary: "Još jedna", appName: "Druga" }))
      wait(60)
      verify(first.mapToItem(list, 0, 0).y > y0, "novi redak ulazi gore")
      compare(list.contentY, 0)
      view.destroy(); otok.destroy(); box.destroy()
    }
  }

  // Where the ink is: the first and the last row of the pixels that differ from `bg` in a box of an image.
  function inkRows(img, x0, y0, x1, y1, bg) {
    var top = 1e9, bottom = -1
    for (var y = Math.round(y0); y < Math.round(y1); y++) for (var x = Math.round(x0); x < Math.round(x1); x++) {
      var c = img.pixel(x, y)
      if (Math.abs(c.r - bg.r) + Math.abs(c.g - bg.g) + Math.abs(c.b - bg.b) > 0.25) { top = Math.min(top, y); bottom = Math.max(bottom, y) }
    }
    return { top: top, bottom: bottom, mid: (top + bottom + 1) / 2 }
  }

  // Second part of the first round: the look (points 4 to 8).
  TestCase {
    name: "Look169"
    when: windowShown

    // 4. An open job lists all its steps (the newest is a click away, the title is not always its words).
    function test_an_open_job_lists_all_its_steps() {
      var otok = mockOtokComp.createObject(root, { doneToday: [done("a", 1, 6), done("b", 2, 2), done("c", 3, 1)] })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(30)
      var rows = findAllByName(view, "doneJob")
      var steps = function(r) { return findAllByName(findByName(r, "doneSteps"), "entryText").map(function(t) { return t.text }) }
      mouseClick(rows[0], rows[0].width / 2, rows[0].baseHeight / 2)
      compare(steps(rows[0]), ["a korak 0", "a korak 1", "a korak 2", "a korak 3", "a korak 4", "a korak 5"])
      wait(30)
      var first = findAllByName(findByName(rows[0], "doneSteps"), "entryText")[0].parent
      mouseClick(first, first.width / 2, first.height / 2)
      compare(otok.openedJobs.length, 1)
      compare(otok.openedJobs[0].key, "a_0", "najnoviji korak se može otvoriti")
      mouseClick(rows[0], rows[0].width / 2, rows[0].baseHeight / 2)
      verify(!rows[0].open, "klik na naslov zatvara")
      wait(30)
      mouseClick(rows[1], rows[1].width / 2, rows[1].baseHeight / 2)
      wait(30)
      verify(rows[1].open)
      compare(steps(rows[1]), ["b korak 0", "b korak 1"])
      view.destroy(); otok.destroy()
    }

    // 2nd round, point 2: without PRs the count settles too and does not jump when agents come and go.
    function test_the_count_settles_without_prs_and_stays_while_agents_come_and_go() {
      var jobs = []
      for (var i = 0; i < 8; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var otok = mockOtokComp.createObject(root, { jots: jotList(5), doneToday: jobs })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(0) })
      wait(150)
      verify(view.settled, "ustaljeno i bez PR-ova")
      var rowsShown = view.tlRows, notes = view.notesShown
      var seen = [notes]
      for (var k = 0; k < 4; k++) {
        view.rows = work(k % 2 ? 0 : 3)
        wait(120)
        seen.push(view.notesShown)
      }
      seen.forEach(function(n) { compare(n, notes, "broj bilješki ne skače") })
      // PRs that come later are counted once, if nothing is typed.
      otok.openPrs = prList(9)
      wait(150)
      var prs = view.prShown
      verify(prs >= view.prMost)
      view.rows = work(3)
      wait(120)
      compare(view.prShown, prs)
      view.destroy(); otok.destroy()
    }

    // 5. The dot, the icon, the ring and the percent are on the line of the words.
    function test_the_marks_of_a_row_are_on_the_line_of_the_words() {
      var bgr = Qt.createQmlObject('import QtQuick; Rectangle { z: -5; color: "#101418"; anchors.fill: parent }', root, "bg")
      var otok = mockOtokComp.createObject(root, { doneToday: [done("a", 1), done("b", 2)] })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(1) })
      wait(100)
      var img = grabImage(root), bg = img.pixel(3, 3)
      var rows = findAllByName(view, "workRow").concat(findAllByName(view, "doneJob"))
      var centers = []
      rows.forEach(function(r) {
        var p = r.mapToItem(root, 0, 0)
        var dot = findByName(r, "tlDot"), icon = findByName(r, "entryIcon")
        var dc = dot.mapToItem(root, 0, dot.height / 2).y, ic = icon.mapToItem(root, 0, icon.height / 2).y
        // The time: digits (the word "sada" of the agent has its own letters, so the row of the jobs is the measure).
        if (r.objectName === "doneJob") {
          var ink = inkRows(img, p.x + 2, p.y, p.x + 38, p.y + r.baseHeight, bg)
          verify(Math.abs(dc - ink.mid) <= 1, "točka " + dc + " sat " + ink.mid)
          verify(Math.abs(ic - ink.mid) <= 1, "ikona " + ic + " sat " + ink.mid)
        }
        centers.push([dc - p.y, ic - p.y])
        var ring = findByName(r, "tlRing")
        if (ring.visible) compare(ring.mapToItem(root, 0, ring.height / 2).y, dc, "prsten je na crti točke")
      })
      centers.forEach(function(c) { compare(c[0], centers[0][0], "isto u svakom retku"); verify(Math.abs(c[0] - c[1]) <= 0.5) })
      bgr.destroy(); view.destroy(); otok.destroy()
    }

    function test_the_percent_stands_in_the_middle_of_the_ring_and_the_small_card_is_as_it_was() {
      var bgr = Qt.createQmlObject('import QtQuick; Rectangle { z: -5; color: "#101418"; anchors.fill: parent }', root, "bg")
      var plain = ringComp.createObject(root, { x: 20, y: 20 })
      var optical = ringComp.createObject(root, { x: 120, y: 20, optical: true })
      wait(50)
      compare(findByName(plain, "limitRingPct").anchors.verticalCenterOffset, 0, "mala kartica: bez pomaka")
      var img = grabImage(root), bg = img.pixel(3, 3)
      var ring = findByName(optical, "limitRingPct"), gauge = ring.parent
      var g = gauge.mapToItem(root, 0, 0), cx = g.x + gauge.width / 2, cy = g.y + gauge.height / 2
      var around = img.pixel(Math.round(cx), Math.round(cy - 12))  // the face of the ring
      var ink = inkRows(img, cx - 9, cy - 8, cx + 9, cy + 8, around)
      verify(Math.abs(ink.mid - cy) <= 1, "znamenke " + ink.mid + " središte " + cy)
      var pg = findByName(plain, "limitRingPct").parent.mapToItem(root, 0, 0)
      var pc = pg.y + gauge.height / 2
      var was = inkRows(img, pg.x + gauge.width / 2 - 9, pc - 8, pg.x + gauge.width / 2 + 9, pc + 8, img.pixel(Math.round(pg.x + gauge.width / 2), Math.round(pc - 12)))
      verify(Math.abs(was.mid - pc) > 1, "kartica ostaje kakva je bila (znamenke više od 1 px iznad sredine)")
      // The overview asks for it, the small card does not.
      var accounts = [{ provider: "claude", accountId: "a", account: "a", active: true, group: "Claude", short: "5h", rowLabel: "5 h", pct: 10, stale: false, main: true }]
      var otok = mockOtokComp.createObject(root, { limits: accounts })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(50)
      var rings = findAllByName(view, "limitRing")
      compare(rings.length, 1)
      verify(rings.every(function(r) { return r.optical }), "veliki pregled")
      view.destroy(); otok.destroy()
      bgr.destroy(); plain.destroy(); optical.destroy()
    }

    // 6. A row that lacks a few pixels is let in; with all of them in view nothing fades.
    function test_a_pr_row_that_lacks_a_few_pixels_fits() {
      var otok = mockOtokComp.createObject(root, {})
      var view = overviewComp.createObject(root, { otok: otok })
      var each = 27
      compare(view.fitRows(3 * each, each, 5), 3)
      compare(view.fitRows(3 * each - 6, each, 5), 3, "fali do 6 px: stane")
      compare(view.fitRows(3 * each - 7, each, 5), 2, "fali više: ne stane")
      compare(view.fitRows(10 * each, each, 3), 3, "ne više od onih koje postoje")
      compare(view.fitRows(-40, each, 5), 0)
      compare(view.fitRows(100, 0, 5), 0)
      view.destroy(); otok.destroy()
    }

    function test_with_all_the_prs_in_view_the_list_does_not_fade() {
      var jobs = []
      for (var i = 0; i < 12; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var accounts = []
      ;["a", "b", "c", "d"].forEach(function(id) {
        ;["5h", "tj", "ft"].forEach(function(sh) { accounts.push({ provider: "claude", accountId: id, account: id, active: true, group: "Claude", short: sh, rowLabel: sh, pct: 10, stale: false, main: true }) })
      })
      var amp = function(n, exec) { return { key: "amp:t" + n, app: "amp", chat: "t" + n, exec: exec, name: "Amp", avatar: "", text: "x", since: 1765642000000 } }
      var otok = mockOtokComp.createObject(root, { doneToday: jobs, jots: jotList(5), openPrs: prList(8), limits: accounts,
        ampOrbs: [amp(1, "orb")], ampRunner: [amp(2, "runner"), amp(3, "runner")] })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(3) })
      wait(200)
      var list = findByName(view, "prsList")
      compare(view.prShown, 8, "8 od 8")
      compare(list.most, 0)
      verify(!list.more && !list.clip && !list.layer.enabled, "nema izblijedjelog retka")
      view.destroy(); otok.destroy()
    }

    // 7. A note: one line, the check without a circle, the date in the row (1.71.0; till then in a bubble).
    function test_a_note_is_one_line_with_a_bare_check_and_the_date_in_the_row() {
      var jots = [{ id: "a", text: "kratko", at: "2025-12-13 22:40" }, { id: "b", text: "vrlo dugačka bilješka ".repeat(12), at: "2025-12-12 18:10" }]
      var otok = mockOtokComp.createObject(root, { jots: jots })
      otok.dayStart = new Date(2025, 11, 13).getTime()
      var view = overviewComp.createObject(root, { otok: otok })
      wait(50)
      var rows = findAllByName(view, "jotRow")
      compare(rows.length, 2)
      rows.forEach(function(r) {
        compare(findByName(r, "jotText").lineCount, 1, "jedan redak")
        verify(r.height <= Style.space(30))
        verify(!findAllByName(r, "entryText").length)
      })
      var tick = findByName(rows[0], "jotTick")
      compare(tick.color.a, 0, "kvačica bez kruga")
      compare(tick.border.width, 0)
      verify(tick.width >= Style.space(24) && tick.height >= Style.space(24), "područje klika")
      var tip = findByName(view, "jotTip")
      verify(!tip.visible)
      mouseMove(rows[0], 40, 10); mouseMove(rows[0], 43, 11)
      wait(450)
      verify(!tip.visible, "kratka bilješka nema oblačić, datum je u retku (1.71.0)")
      compare(findByName(rows[0], "jotWhen").text, "danas 22:40")
      mouseMove(view, view.width - 2, view.height - 2)
      var long = findByName(view, "jotTip")
      mouseMove(rows[1], 40, 10); mouseMove(rows[1], 43, 11)
      wait(450)
      verify(long.visible && long.text.indexOf("vrlo dugačka") === 0 && long.text.indexOf("jučer") < 0, "dugu bilješku oblačić kaže cijelu, bez datuma")
      compare(findByName(rows[1], "jotWhen").text, "jučer 18:10")
      tick.clicked()
      compare(otok.ticked.length, 1)
      view.destroy(); otok.destroy()
    }

    // 8. The sign of the line is the color of the words; every picture on the line has one box and one corner.
    function test_the_sign_of_the_line_is_the_color_of_the_text_and_the_faces_are_like_the_icons() {
      var avatars = [{ key: "w0", avatar: "Doktor", app: "amp", name: "Doktor", text: "Posao", since: Date.now() - 60000 },
        { key: "w1", avatar: "Cistac", app: "amp", worker: true, name: "Čistač", text: "Posao", since: Date.now() - 60000 },
        { key: "w2", name: "Claude", app: "amp", text: "Posao", since: Date.now() - 60000 }]
      var rows = avatars.map(function(j, i) { return { id: "w" + i, kind: "work", jobs: [j] } })
      var light = false
      for (var round = 0; round < 2; round++) {
        if (light) { Commons.Color.background = "#F5F3EC"; Commons.Color.popups.text = "#1B1D1F" }
        var otok = mockOtokComp.createObject(root, { doneToday: [done("a", 1)] })
        var view = overviewComp.createObject(root, { otok: otok, rows: rows })
        wait(60)
        compare(String(findByName(findByName(view, "timelinePart"), "headSign").color), String(Commons.Color.popups.text), "znak crte je boje teksta")
        var clips = findAllByName(findByName(view, "timelineList"), "entryIconClip")
        var shown = clips.filter(function(c) { return c.visible })
        verify(shown.length >= 2, "lica botova su nacrtana")
        clips.forEach(function(c) {
          compare(c.width, Style.space(20))
          compare(c.height, Style.space(20))
          compare(c.radius, Style.space(5), "isti kutovi")
        })
        view.destroy(); otok.destroy()
        light = true
      }
      Commons.Color.background = "#08090A"; Commons.Color.popups.text = "#F1F1EC"
    }
  }

  // 1.69.1: more PR rows than five only as many as fit without the left column being taller than the right one, whatever
  // order the music, the limits, the jobs and the PRs come in (before, while and after it opens).
  property var player: ({ trackTitle: "Pjesma", trackArtist: "Izvođač", identity: "Chrome", trackArtUrl: "", isPlaying: true,
    canGoPrevious: true, canTogglePlaying: true, canGoNext: true, previous: function() {}, togglePlaying: function() {}, next: function() {} })
  function accountList() {
    var out = []
    ;["a", "b"].forEach(function(id) {
      ;["5h", "tj"].forEach(function(sh) { out.push({ provider: "claude", accountId: id, account: id, active: true, group: "Claude", short: sh, rowLabel: sh, pct: 10, stale: false, main: true }) })
    })
    return out
  }
  function tops(view) {
    var jot = findByName(view, "jotPart"), lim = findByName(view, "limitsPart")
    return { left: jot.y - view.leftGapH, right: lim.y - view.rightGapH, jot: jot.y, lim: lim.y }
  }

  TestCase {
    name: "Sitnice1691"
    when: windowShown

    // The count is not final: what comes after the PRs were counted (the music above them) is counted again, so the left
    // column is never taller than the right one because of the rows past the fifth.
    function check(arrive, label) {
      var jobs = []
      for (var i = 0; i < 12; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var amp = function(n, exec) { return { key: "amp:t" + n, app: "amp", chat: "t" + n, exec: exec, name: "Amp", avatar: "", text: "x", since: 1765642000000 } }
      var otok = mockOtokComp.createObject(root, { jots: jotList(5), doneToday: jobs, ampOrbs: [amp(1, "orb")], ampRunner: [amp(2, "runner")] })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(3) })
      wait(60)
      arrive(otok)
      wait(300)
      var t = tops(view)
      if (view.aligned) compare(t.jot, t.lim, label + ": donji dijelovi nisu u istoj ravnini")
      // Without the limits the bottom parts are not aligned and the lower part of the right side is no place to measure: then the columns.
      var left = view.aligned ? t.left : findByName(view, "peopleColumn").implicitHeight, right = view.aligned ? t.right : findByName(view, "factsColumn").implicitHeight
      if (view.prShown > view.prMost)
        verify(left <= right + view.prSlack, label + ": lijevo je više za " + (left - right) + " px, a redaka je " + view.prShown)
      view.destroy(); otok.destroy()
    }
    function test_the_music_that_comes_after_the_prs_does_not_leave_the_left_side_taller() {
      var self = this
      check(function(o) { o.openPrs = prList(12); self.wait(150); o.music = player }, "glazba nakon PR-ova")
    }
    // 1.69.1, point 3: Zapiši and Limiti begin at the same height, with or without music, with 1 and 8 PRs, a short and a
    // long line of the day, with Amp and with 5 notes; the window is never taller than the higher of the two sides.
    function aligned(music, prs, jobsN, withAmp, jots, label) {
      var jobs = []
      for (var i = 0; i < jobsN; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var amp = function(n, exec) { return { key: "amp:t" + n, app: "amp", chat: "t" + n, exec: exec, name: "Amp", avatar: "", text: "x", since: 1765642000000 } }
      var otok = mockOtokComp.createObject(root, { jots: jotList(jots), doneToday: jobs, openPrs: prList(prs), limits: accountList(),
        music: music ? player : null, ampOrbs: withAmp ? [amp(1, "orb")] : [], ampRunner: withAmp ? [amp(2, "runner")] : [] })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(2) })
      wait(250)
      var t = tops(view)
      compare(t.jot, t.lim, label + ": donji dijelovi nisu u istoj ravnini")
      var people = findByName(view, "peopleColumn"), facts = findByName(view, "factsColumn")
      var top = Math.max(t.left, t.right)
      verify(people.implicitHeight <= top + Math.max(findByName(view, "jotPart").implicitHeight, findByName(view, "limitsPart").implicitHeight) + 1, label + ": lijevo je više")
      view.destroy(); otok.destroy()
    }
    function test_the_bottom_parts_begin_at_the_same_height() {
      var cases = [[false, 1, 3, false, 2], [true, 1, 3, false, 2], [false, 8, 3, false, 2], [true, 8, 3, false, 2],
        [true, 8, 14, false, 2], [false, 8, 14, true, 5], [true, 12, 14, true, 5], [true, 0, 0, false, 0], [false, 8, 1, true, 5]]
      cases.forEach(function(c) { aligned(c[0], c[1], c[2], c[3], c[4], JSON.stringify(c)) })
    }
    function test_the_field_does_not_move_while_a_note_is_typed_and_the_gaps_stay() {
      var jobs = []
      for (var i = 0; i < 10; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var otok = mockOtokComp.createObject(root, { jots: jotList(2), doneToday: jobs, openPrs: prList(8), limits: accountList(), music: player })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(2) })
      wait(250)
      otok.typingKey = "jot"
      var field = findByName(view, "jotInput"), at = field.mapToItem(view, 0, 0).y
      var seq = [function() { view.rows = work(5) }, function() { otok.openPrs = prList(2) },
        function() { otok.openPrs = prList(12) }, function() { view.rows = work(0) }]
      seq.forEach(function(f) { f(); wait(100); compare(field.mapToItem(view, 0, 0).y, at, "polje stoji") })
      view.destroy(); otok.destroy()
    }
    function test_without_limits_the_layout_is_as_before_and_a_tall_ask_cuts_nothing() {
      var otok = mockOtokComp.createObject(root, { jots: jotList(3), openPrs: prList(8), music: player })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(1) })
      wait(250)
      compare(view.leftGapH, 0)
      compare(view.rightGapH, 0)
      verify(!view.aligned)
      view.destroy(); otok.destroy()
    }
    // 1.69.1, point 2: the words under a ring are short ("Claude/GPT" was cut to "Claude/…"); the name of the group stays,
    // the whole name of the limit is in the tip; two limits of one group differ; the small card is as it was.
    function test_a_ring_has_a_short_caption_and_the_whole_name_is_in_the_tip() {
      var lim = function(group, short, row, name, main) { return { provider: main ? "claude" : "agy", accountId: "a", account: "a", active: true, group: group, short: short, rowLabel: row, name: name, pct: 20, stale: false, main: main } }
      var one = [lim("Claude", "5h", "5 h", "Claude 5 sati", true), lim("Claude", "tj", "Tj.", "Claude tjedni", true), lim("Claude Fable", "tj", "Fable", "Claude Fable tjedni", true),
        lim("Claude Google", "tj", "Claude/GPT", "Claude Google tjedni", false)]
      var otok = mockOtokComp.createObject(root, { limits: one })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(60)
      var rings = findAllByName(view, "limitRing")
      compare(rings.map(function(r) { return r.caption }), ["5 h", "Tj.", "Fable", "Tj."])
      compare(rings[3].fullName, "Claude Google tjedni")
      verify(rings[3].tipFull.indexOf("Claude Google tjedni") === 0, "puni naziv u oblačiću")
      compare(rings[0].fullName, "", "kratka oznaka je cijela: nema što dodati")
      compare(findAllByName(view, "accountName").map(function(n) { return n.text }).slice(-1)[0], "Google")
      view.destroy(); otok.destroy()
      // Two limits of one group that would read the same.
      var two = one.slice(0, 2).concat([lim("Claude Google", "tj", "Claude/GPT", "Claude Google tjedni", false), lim("Claude Google", "tj", "Gemini Pro", "Gemini Pro tjedni", false)])
      otok = mockOtokComp.createObject(root, { limits: two })
      view = overviewComp.createObject(root, { otok: otok })
      wait(60)
      rings = findAllByName(view, "limitRing")
      var caps = rings.map(function(r) { return r.caption })
      compare(caps.slice(2), ["Claude", "Gemini"])
      verify(caps.every(function(c) { return c.length <= 6 }))
      view.destroy(); otok.destroy()
      // The same first word: told apart by the number.
      var three = [lim("Claude", "5h", "5 h", "x", true), lim("Claude Google", "tj", "Claude/GPT", "a", false), lim("Claude Google", "tj", "Claude/Opus", "b", false)]
      otok = mockOtokComp.createObject(root, { limits: three })
      view = overviewComp.createObject(root, { otok: otok })
      wait(60)
      caps = findAllByName(view, "limitRing").map(function(r) { return r.caption })
      verify(caps[1] !== caps[2], "dva limita iste skupine se razlikuju: " + caps)
      view.destroy(); otok.destroy()
    }
    function tallRight(extra) {
      var jobs = []
      for (var i = 0; i < 14; i++) jobs.push(done("p" + i, 0.1 + i * 0.2))
      var amp = function(n, exec) { return { key: "amp:t" + n, app: "amp", chat: "t" + n, exec: exec, name: "Amp", avatar: "", text: "x", since: 1765642000000 } }
      return Object.assign({ jots: jotList(5), doneToday: jobs, ampOrbs: [amp(1, "orb")], ampRunner: [amp(2, "runner")] }, extra || {})
    }

    // Review, point 1: the limits go away while it is open: the gap goes, the window is as without them.
    function test_the_gap_goes_when_the_limits_go_and_comes_when_they_come() {
      var otok = mockOtokComp.createObject(root, tallRight({ openPrs: prList(1), limits: accountList() }))
      var view = overviewComp.createObject(root, { otok: otok, rows: work(2) })
      wait(250)
      var t = tops(view)
      compare(t.jot, t.lim)
      otok.limits = []
      wait(250)
      verify(!view.aligned)
      compare(view.leftGapH, 0, "stari razmak ode")
      compare(view.rightGapH, 0)
      var bare = mockOtokComp.createObject(root, tallRight({ openPrs: prList(1) }))
      var fresh = overviewComp.createObject(root, { otok: bare, rows: work(2) })
      wait(250)
      compare(view.implicitHeight, fresh.implicitHeight, "prozor kao bez limita")
      otok.limits = accountList()
      wait(250)
      t = tops(view)
      verify(view.aligned)
      compare(t.jot, t.lim, "limiti se vrate: crte su opet u istoj ravnini")
      fresh.destroy(); bare.destroy(); view.destroy(); otok.destroy()
    }

    // Point 2: what comes while a note is typed is aligned when he is done; while he types nothing moves.
    function test_the_lines_are_aligned_when_the_typing_is_over() {
      var otok = mockOtokComp.createObject(root, { jots: jotList(3), doneToday: [done("a", 1), done("b", 2)], openPrs: prList(3), limits: accountList() })
      var view = overviewComp.createObject(root, { otok: otok, rows: work(1) })
      wait(250)
      var t = tops(view)
      compare(t.jot, t.lim)
      otok.typingKey = "jot"
      var field = findByName(view, "jotInput"), at = field.mapToItem(view, 0, 0).y
      otok.openPrs = prList(2)
      wait(150)
      compare(field.mapToItem(view, 0, 0).y, at, "dok se tipka polje stoji")
      otok.typingKey = ""
      wait(300)
      t = tops(view)
      compare(t.jot, t.lim, "nakon tipkanja crte su u istoj ravnini")
      // The music comes while he types: aligned when he is done.
      otok.typingKey = "jot"
      otok.music = player
      wait(150)
      otok.typingKey = ""
      wait(300)
      t = tops(view)
      compare(t.jot, t.lim, "glazba za vrijeme tipkanja: crte se poravnaju na kraju")
      view.destroy(); otok.destroy()
    }

    // Point 3: fewer PRs for a moment (and fewer jobs, notes) is no reason to keep fewer rows for good.
    function test_a_short_dip_of_the_data_does_not_take_rows_for_good() {
      var otok = mockOtokComp.createObject(root, tallRight({ openPrs: prList(12), limits: accountList() }))
      var view = overviewComp.createObject(root, { otok: otok, rows: work(2) })
      wait(300)
      var prs = view.prShown, line = view.tlExtra, notes = view.notesShown, gap = view.leftGapH
      verify(prs > view.prMost, "ima viška: " + prs)
      var jobs = otok.doneToday, jots = otok.jots
      otok.openPrs = prList(2); otok.doneToday = jobs.slice(0, 3); otok.jots = jots.slice(0, 1)
      wait(300)
      otok.openPrs = prList(12); otok.doneToday = jobs; otok.jots = jots
      wait(300)
      compare(view.prShown, prs, "PR-ovi se vrate")
      compare(view.tlExtra, line, "crta dana se vrati")
      compare(view.notesShown, notes, "bilješke se vrate")
      verify(Math.abs(view.leftGapH - gap) < 1.5, "razmak " + view.leftGapH + " umjesto " + gap)
      var t = tops(view)
      compare(t.jot, t.lim)
      view.destroy(); otok.destroy()
    }

    // Point 4: the left side really is the higher one: music, 12 PRs, few jobs, no Amp. Five rows, not more.
    function test_when_the_left_side_is_higher_there_are_five_rows() {
      ;[true, false].forEach(function(lim) {
        var otok = mockOtokComp.createObject(root, { jots: jotList(3), doneToday: [done("a", 1), done("b", 2)], openPrs: prList(12), music: player, limits: lim ? accountList() : [] })
        var view = overviewComp.createObject(root, { otok: otok, rows: work(1) })
        wait(300)
        compare(view.prShown, view.prMost, "limiti " + lim)
        if (lim) { var t = tops(view); compare(t.jot, t.lim) }
        view.destroy(); otok.destroy()
      })
    }

    // Point 4b: the room comes back after it settled (the music goes): no row is added to what was counted.
    function test_the_room_that_comes_after_the_count_adds_no_rows() {
      var otok = mockOtokComp.createObject(root, tallRight({ openPrs: prList(12), limits: accountList(), music: player }))
      var view = overviewComp.createObject(root, { otok: otok, rows: work(2) })
      wait(300)
      var prs = view.prShown, line = view.tlExtra
      otok.music = null
      view.rows = work(0)
      wait(300)
      verify(view.prShown <= prs, "bez novih redaka: " + view.prShown + " > " + prs)
      verify(view.tlExtra <= line)
      view.destroy(); otok.destroy()
    }

    // Point 5: while the question of an agent comes in (the rows move for a moment) the rows and the gaps do not flicker.
    function test_a_question_that_comes_in_does_not_flicker_the_count() {
      var otok = mockOtokComp.createObject(root, tallRight({ openPrs: prList(12), limits: accountList() }))
      var view = overviewComp.createObject(root, { otok: otok, rows: work(2) })
      wait(300)
      var seen = [view.prShown]
      view.rows = work(2).concat([{ id: "q1", kind: "need", jobs: [{ key: "q1", name: "Claude", app: "claude", text: "Smijem li?", since: Date.now() }] }])
      for (var i = 0; i < 30; i++) { wait(16); if (seen[seen.length - 1] !== view.prShown) seen.push(view.prShown) }
      wait(300)
      if (seen[seen.length - 1] !== view.prShown) seen.push(view.prShown)
      verify(seen.length <= 2, "PR redaka mijenja više puta: " + seen)
      var t = tops(view)
      compare(t.jot, t.lim)
      view.destroy(); otok.destroy()
    }
    function test_the_music_before_the_prs() {
      check(function(o) { o.music = player; o.openPrs = prList(12) }, "glazba prije PR-ova")
    }
    function test_the_limits_and_the_music_after_the_prs() {
      var self = this
      check(function(o) { o.openPrs = prList(12); self.wait(150); o.limits = accountList(); self.wait(100); o.music = player }, "limiti pa glazba")
    }
    function test_the_music_goes_away_and_comes_back() {
      var self = this
      check(function(o) { o.music = player; o.openPrs = prList(12); self.wait(150); o.music = null; self.wait(150); o.music = player }, "glazba ode i vrati se")
    }
  }
}
