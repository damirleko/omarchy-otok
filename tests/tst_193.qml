import QtQuick
import QtTest
import Quickshell
import "../src"
import "izvor.js" as Izvor

// 1.93.0: a row of the day has the sign of its state at its end and writes no time; the time of a job and of a notification is in
// the bubble on the mouse.
// Uses the real Service.qml and Overview.qml.
Item {
  id: root
  width: 1050
  height: 950

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function one(item, name) { var r = find(item, name); return r.length ? r[0] : null }

  readonly property string longTitle: "Vrlo dugačak naslov koji se sigurno ne može vidjeti u jednom retku ".repeat(3).trim()

  Component { id: overviewComp; Overview { width: 940; rows: []; fresh: ({}); more: 0; live: true } }
  Component {
    id: fakeNote
    QtObject {
      property bool tracked: false
      property string appName: "Signal"
      property string appIcon: ""
      property string desktopEntry: ""
      property string image: ""
      property string summary: "Iva"
      property string body: "Bok"
      property int urgency: 1
      property var actions: []
      property var hints: ({})
      property bool resident: false
      property int expireTimeout: -1
      function dismiss() {}
      function expire() {}
    }
  }

  function at(h, m) { var d = new Date(); d.setHours(h, m, 0, 0); return d.getTime() }
  function job(id, text, steps) {
    var t = at(9, 50), list = []
    for (var k = 0; k < (steps || 1); k++) list.push({ key: id + k, at: t - k * 1000, app: "claude", name: "Claude", text: text, ms: 60000, branch: "damir/h-103-brisanje-paleta" })
    return { id: "chat:" + id, key: list[0].key, at: t, app: "claude", name: "Claude", text: text, ms: 60000 * list.length, said: "Gotovo", branch: list[0].branch, steps: list }
  }
  readonly property var agentRows: [{ id: "a1", kind: "work", jobs: [{ key: "amp:T-1", name: "Amp", app: "amp", avatar: "", text: "Sređujem palete", said: "Zadnja riječ", since: Date.now() - 90000 }] }]

  function setup(opts) {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    s.todayView = opts.view || "rows"
    s.listKind = "prs"
    s.done = opts.done || []
    ;(opts.notes || []).forEach(function(n) { s.notes.receive(fakeNote.createObject(root, n)) })
    s.takeNews({ open: [], linear: { issues: [{ id: "H-103", number: 103, title: "Brisanje praznih paleta", url: "https://linear.app/h/issue/H-103/x", team: "H", teamId: "T1",
      state: "started", stateId: "s", stateName: "In Progress", priority: 2, updated: Date.now() / 1000, pr: null, branchName: "damir/h-103-brisanje-paleta" }],
      at: Date.now(), why: "", states: {}, ops: [] } })
    var v = overviewComp.createObject(root, { otok: s, rows: opts.rows || [] })
    return { s: s, v: v }
  }
  function gone(x) { x.v.destroy(); x.s.destroy() }

  TestCase {
    name: "Dogadaji193"
    when: windowShown

    function cards(x, name) { return find(one(x.v, "timelineList"), name) }
    function card(x, name) { var r = cards(x, name); compare(r.length, 1, name); return r[0] }
    // What stands in a row, left to right: nothing lies over what follows it, and all of it is inside the card.
    function apart(c, names) {
      var last = null
      names.forEach(function(n) {
        var it = one(c, n)
        verify(it !== null && it.visible, n + " se vidi")
        if (last) verify(last.x + last.width <= it.x + 0.01, last.objectName + " " + (last.x + last.width) + " prelazi preko " + n + " " + it.x)
        last = it
      })
      verify(last.x + last.width <= c.width + 0.01, last.objectName + " unutar kartice")
    }
    function places(c) { return ["entryText", "daySign", "dayTaskChip", "dayCount"].map(function(n) { var it = one(c, n); return it ? it.x + "/" + it.width : "" }) }

    function test_a_job_row_writes_no_time_and_says_it_in_the_bubble() {
      var x = setup({ done: [job("a", "Kratak posao")] })
      wait(100)
      var c = card(x, "doneJob")
      verify(!one(c, "dayClock").visible, "redak ne piše vrijeme")
      compare(c.tipText, "09:50 · 1 min · Gotovo")
      compare(c.Accessible.name, "Kratak posao, 09:50")
      gone(x)
    }

    function test_a_cut_title_comes_first_in_its_own_line() {
      var x = setup({ done: [job("a", root.longTitle)] })
      wait(100)
      var c = card(x, "doneJob")
      verify(c.cut, "naslov je odrezan")
      compare(c.tipWords, root.longTitle + "\n09:50 · 1 min · Gotovo")
      gone(x)
    }

    function test_a_notification_says_its_time_also_without_other_words() {
      var cases = [{ n: {}, said: "Bok" }, { n: { body: "" }, said: "Signal" }, { n: { body: "", appName: "" }, said: "" }]
      cases.forEach(function(k) {
        var x = setup({ notes: [k.n] })
        wait(100)
        var c = card(x, "noteEntry"), hm = Qt.formatTime(new Date(c.newest.at), "HH:mm")
        verify(!one(c, "dayClock").visible)
        compare(c.tipText, k.said ? hm + " · " + k.said : hm)
        compare(c.Accessible.name, "Iva, " + hm)
        x.s.notes.clear()
        gone(x)
      })
    }

    function test_a_working_agent_says_how_long_and_no_time() {
      var x = setup({ rows: root.agentRows })
      wait(100)
      var c = card(x, "workRow")
      verify(!one(c, "dayClock").visible, "ni riječi „sada“")
      compare(c.tipText, x.s.duration(c.ran) + " · Zadnja riječ")
      gone(x)
    }

    function test_the_view_of_cards_keeps_its_time_and_its_bubble() {
      var x = setup({ view: "cards", done: [job("a", "Kratak posao")] })
      wait(100)
      var c = one(x.v, "dayBig")
      verify(one(c, "dayClock").visible)
      compare(one(c, "dayClock").text, "09:50")
      compare(c.tipText, "1 min · Gotovo")
      gone(x)
    }

    function test_nothing_in_a_row_lies_over_another_or_moves_on_the_mouse() {
      var x = setup({ done: [job("a", root.longTitle, 3)], notes: [{ summary: 'Claude is waiting for you in "' + root.longTitle.slice(0, 120) + '"' }] })
      wait(150)
      var work = card(x, "doneJob"), note = card(x, "noteEntry")
      apart(work, ["entryIcon", "entryText", "dayCount", "dayTaskChip", "daySign"])
      apart(note, ["entryIcon", "entryText", "askMark"])
      ;[work, note].forEach(function(c) {
        var before = places(c)
        mouseMove(c, 60, 10); mouseMove(c, 64, 12); wait(300)
        compare(places(c), before)
      })
      x.s.notes.clear()
      gone(x)
    }

    function test_each_state_has_one_sign() {
      var x = setup({ rows: root.agentRows, done: [job("a", "Kratak posao")], notes: [{}, { summary: 'Claude is waiting for you in "Pitanje"', appName: "Claude" }] })
      wait(150)
      function signs(c) { return ["tlRing", "tlCheck", "tlBell", "askMark"].filter(function(n) { return one(c, n).visible }).join() }
      compare(signs(card(x, "workRow")), "tlRing")
      compare(signs(card(x, "doneJob")), "tlCheck")
      var notes = cards(x, "noteEntry")
      compare(notes.length, 2)
      compare(notes.map(signs).sort().join(";"), "askMark;tlBell", "pitanje nema i zvonce")
      x.s.notes.clear()
      gone(x)
    }

    function test_the_cross_takes_the_place_of_the_bell_and_of_the_question() {
      var cases = [{ n: {}, mark: "daySign" }, { n: { summary: 'Claude is waiting for you in "Pitanje"', appName: "Claude" }, mark: "askMark" }]
      cases.forEach(function(k) {
        var x = setup({ notes: [k.n] })
        mouseMove(x.v, 1, 1); wait(100)  // the mouse of the case before is off the row
        var c = card(x, "noteEntry"), mark = one(c, k.mark), cross = one(c, "noteForget"), title = one(c, "entryText")
        compare(mark.opacity, 1); compare(cross.opacity, 0)
        var before = [title.x, title.width]
        mouseMove(c, 60, 10); mouseMove(c, 64, 12); wait(300)
        compare(mark.opacity, 0, k.mark + " nestane"); compare(cross.opacity, 1)
        fuzzyCompare(cross.x + cross.width / 2, mark.x + mark.width / 2, 0.5, "križić je na mjestu znaka")
        compare([title.x, title.width], before, "naslov se ne miče")
        x.s.notes.clear()
        gone(x)
      })
    }
  }
}
