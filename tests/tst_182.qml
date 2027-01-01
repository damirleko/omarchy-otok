import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.82.0: the state and the importance of a task are changed on the island: the strip of choices, the command that is sent, the pulse until the answer,
// "Vrati" for 6 s, the real value and the reason when it fails. The real Service (its Processes are mocks that keep what is written) under the real Overview.
Item {
  id: root
  width: 1000
  height: 900

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  // The times are shortened (6 s of "Vrati", 20 s without an answer, 6 s of a reason) and the opening of Linear is counted.
  function service(demo) {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}")
      .replace("readonly property int linearUndoMs: 6000", "readonly property int linearUndoMs: 700")
      .replace("readonly property int linearWaitMs: 20000", "readonly property int linearWaitMs: 900")
      .replace("readonly property int linearNoteMs: 6000", "readonly property int linearNoteMs: 700")
      .replace("function linearOpen(task) {", "property var openedIds: []\n  function linearOpen(task) {\n    openedIds = openedIds.concat([task.id])").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = demo === true
    return s
  }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function findByName(item, name) { var r = find(item, name); return r.length ? r[0] : null }
  function visibleOnes(item, name) { return find(item, name).filter(function(x) { return x.visible }) }

  readonly property var stateList: [
    { id: "s-back", name: "Backlog", type: "backlog", color: "#bec2c8" }, { id: "s-todo", name: "Todo", type: "unstarted", color: "#e2e2e2" },
    { id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" }, { id: "s-rev", name: "In Review", type: "started", color: "#0f783c" },
    { id: "s-done", name: "Done", type: "completed", color: "#5e6ad2" }]
  function task(n, o) {
    return Object.assign({ id: "H-" + n, number: n, title: "Zadatak broj " + n, url: "https://linear.app/horvind/issue/H-" + n + "/zadatak", team: "H", teamId: "T1", state: "started", stateId: "s-prog",
      stateName: "In Progress", priority: 3, updated: 1, pr: null }, o || {})
  }
  function news(s, list, ops, states) {
    s.takeNews({ linear: { issues: list, at: Date.now(), why: "", states: states === undefined ? { T1: root.stateList } : states, ops: ops || [] } })
  }
  function op(x, result, which) {
    var w = JSON.parse(sent(x)[which === undefined ? sent(x).length - 1 : which])
    return { op: w.op, id: w.id, field: w.field, to: w.to, seen: w.seen, result: result, at: Date.now() }
  }
  function sent(x) { return x.n.writes.filter(function(w) { return w.indexOf("linear set ") === 0 }).map(function(w) { return w.slice(11).trim() }) }

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: true } }
  function setup(list, opts) {
    opts = opts || {}
    var s = service(opts.demo)
    s.listKind = "linear"
    if (opts.rows) s.linearView = "rows"
    news(s, list, [], opts.states)
    var v = overviewComp.createObject(root, { otok: s, rows: [] })
    var n = s.data.find(function(o) { return o && o.command && String(o.command[o.command.length - 1]).endsWith("news.py") })
    return { s: s, v: v, n: n }
  }
  function gone(x) { x.v.destroy(); x.s.destroy() }

  TestCase {
    name: "Promjene182"
    when: windowShown
    function init() { Style.reduceMotion = false }

    function task1(x) { return findByName(x.v, "linearBig") }
    function sign(x, which) { return visibleOnes(task1(x), which)[0] }
    function click(item) { mouseClick(item, item.width / 2, item.height / 2); wait(80) }
    function strip(x) { return visibleOnes(x.v, "pickStrip")[0] || null }
    function choices(x) { return visibleOnes(x.v, "pickChoice") }
    function choose(x, i) { click(choices(x)[i]) }

    function test_01_a_click_on_the_state_opens_the_strip_of_the_states_of_its_team_with_the_current_one_marked() {
      var x = setup([task(1), task(2)])
      wait(100)
      verify(!strip(x), "zatvoren dok se ne klikne")
      var ma = sign(x, "linearState").mouseArea
      mouseMove(ma, ma.width / 2, ma.height / 2)
      click(ma)
      verify(strip(x), "niz se otvorio")
      wait(600)
      verify(strip(x), "niz ostaje otvoren dok je miš na znaku")
      compare(choices(x).length, 5)
      compare(choices(x).filter(function(c) { return c.current }).length, 1)
      compare(choices(x)[2].current, true, "In Progress je trenutni")
      compare(x.s.openedIds.length, 0, "klik na znak ne otvara Linear")
      gone(x)
    }
    function test_02_a_click_on_the_importance_opens_urgent_high_medium_low_and_none() {
      var x = setup([task(1), task(2)])
      wait(100)
      click(sign(x, "linearPrio").mouseArea)
      compare(choices(x).length, 5)
      compare(choices(x).map(function(c) { return c.value }).join(), "1,2,3,4,0")
      compare(choices(x)[2].current, true, "srednja je trenutna")
      gone(x)
    }
    function test_03_without_the_states_there_is_no_strip_for_the_state_but_the_importance_still_opens() {
      var x = setup([task(1)], { states: {} })
      wait(100)
      click(sign(x, "linearState").mouseArea)
      verify(!strip(x))
      compare(x.s.openedIds.length, 0, "klik na znak bez izbora ne otvara Linear")
      click(sign(x, "linearPrio").mouseArea)
      verify(strip(x))
      gone(x)
    }
    function test_04_a_choice_sends_the_exact_command_shows_the_value_at_once_and_pulses_until_the_answer() {
      var x = setup([task(1), task(2)])
      wait(100)
      click(sign(x, "linearState").mouseArea)
      choose(x, 4)  // Done
      compare(sent(x).length, 1)
      var w = JSON.parse(sent(x)[0])
      compare(w.id, "H-1"); compare(w.field, "state"); compare(w.to, "s-done"); compare(w.seen, "s-prog")
      verify(/^[A-Za-z0-9_-]{1,64}$/.test(w.op), "oznaka " + w.op)
      verify(!strip(x), "niz se zatvorio")
      var st = sign(x, "linearState")
      compare(st.stateType, "completed", "znak se odmah promijenio")
      compare(st.pending, true)
      wait(300)
      verify(st.pulse < 1, "znak pulsira dok ne stigne ishod: " + st.pulse)
      gone(x)
    }
    function test_05_the_importance_is_sent_as_a_number() {
      var x = setup([task(1)])
      wait(100)
      click(sign(x, "linearPrio").mouseArea)
      choose(x, 0)  // Urgent
      var w = JSON.parse(sent(x)[0])
      compare(w.field, "priority"); compare(w.to, 1); compare(w.seen, 3)
      compare(sign(x, "linearPrio").level, 1)
      gone(x)
    }
    function test_06_after_ok_vrati_stays_and_sends_the_values_swapped_with_a_new_mark_then_it_goes() {
      var x = setup([task(1)])
      wait(100)
      click(sign(x, "linearState").mouseArea)
      choose(x, 4)
      var first = JSON.parse(sent(x)[0])
      verify(!findByName(task1(x), "linearUndo").visible, "Vrati još ne stoji dok ishod ne stigne")
      news(x.s, [task(1)], [op(x, "ok")])
      wait(50)
      var u = findByName(task1(x), "linearUndo")
      verify(u.visible, "Vrati stoji nakon ok")
      compare(sign(x, "linearState").pending, false)
      compare(sign(x, "linearState").stateType, "completed", "Done ostaje na mjestu")
      click(u.mouseArea)
      compare(sent(x).length, 2)
      var back = JSON.parse(sent(x)[1])
      compare(back.to, "s-prog"); compare(back.seen, "s-done"); compare(back.field, "state"); compare(back.id, "H-1")
      verify(back.op !== first.op, "nova oznaka")
      compare(sign(x, "linearState").stateType, "started", "povratak se vidi odmah")
      news(x.s, [task(1)], [op(x, "ok")])
      wait(60)
      verify(!findByName(task1(x), "linearUndo").visible, "povratak nema svoj Vrati")
      gone(x)
    }
    function test_07_vrati_goes_after_its_time_and_done_leaves_the_override_to_what_linear_says() {
      var x = setup([task(1)])
      wait(100)
      click(sign(x, "linearState").mouseArea)
      choose(x, 4)
      news(x.s, [task(1, { state: "completed", stateId: "s-done", stateName: "Done" })], [op(x, "ok")])
      wait(50)
      verify(findByName(task1(x), "linearUndo").visible)
      wait(1400)
      verify(!findByName(task1(x), "linearUndo").visible, "Vrati je isteklo")
      compare(sign(x, "linearState").stateType, "completed")
      compare(sent(x).length, 1, "ništa se ne šalje samo od sebe")
      gone(x)
    }
    function test_08_a_failure_gives_the_real_value_back_and_says_why_and_nothing_is_sent_again() {
      var cases = { readonly: "Linear: ključ ne smije mijenjati zadatke", changed: "Linear: netko je u međuvremenu promijenio zadatak", network: "Linear: nema veze" }
      Object.keys(cases).forEach(function(r) {
        var x = setup([task(1)])
        wait(100)
        click(sign(x, "linearState").mouseArea)
        choose(x, 4)
        compare(sign(x, "linearState").stateType, "completed")
        news(x.s, [task(1)], [op(x, r)])
        wait(60)
        compare(sign(x, "linearState").stateType, "started", r + ": znak se vratio")
        compare(sign(x, "linearState").pending, false)
        compare(x.v.tipText, cases[r], r + ": razlog")
        verify(!findByName(task1(x), "linearUndo").visible, r + ": nema Vrati")
        wait(1500)
        compare(sent(x).length, 1, r + ": ništa se ne ponavlja")
        verify(x.v.tipText !== cases[r], r + ": razlog je otišao")
        gone(x)
      })
    }
    function test_09_without_an_answer_the_sign_goes_back_and_says_there_is_no_connection() {
      var x = setup([task(1)])
      wait(100)
      click(sign(x, "linearPrio").mouseArea)
      choose(x, 1)
      compare(sign(x, "linearPrio").level, 2)
      wait(1200)
      compare(sign(x, "linearPrio").level, 3, "stvarna važnost")
      compare(x.v.tipText, "Linear: nema veze")
      gone(x)
    }
    function test_10_a_second_click_and_the_mouse_leaving_close_the_strip_without_sending() {
      var x = setup([task(1)])
      wait(100)
      var st = sign(x, "linearState")
      click(st.mouseArea)
      verify(strip(x))
      click(st.mouseArea)
      verify(!strip(x), "drugi klik zatvara")
      click(st.mouseArea)
      verify(strip(x))
      mouseMove(x.v, 450, 600)
      wait(600)
      verify(!strip(x), "odlazak miša zatvara")
      compare(sent(x).length, 0)
      gone(x)
    }
    function test_11_only_one_strip_is_open_at_a_time() {
      var x = setup([task(1), task(2)])
      wait(100)
      click(sign(x, "linearState").mouseArea)
      click(sign(x, "linearPrio").mouseArea)
      compare(visibleOnes(x.v, "pickStrip").length, 1)
      compare(choices(x).length, 5)
      compare(choices(x)[0].value, 1, "otvorila se hitnost")
      gone(x)
    }
    function test_12_a_click_on_the_rest_of_the_task_opens_its_details_and_the_sign_does_not() {
      var x = setup([task(1), task(2)])
      wait(100)
      click(sign(x, "linearState").mouseArea)
      click(sign(x, "linearState").mouseArea)
      compare(x.s.openedIds.length, 0)
      click(sign(x, "linearState").mouseArea)
      mouseClick(strip(x), 1, strip(x).height / 2)
      wait(80)
      compare(x.s.openedIds.length, 0, "ni prostor između izbora ne otvara Linear")
      compare(sent(x).length, 0)
      click(sign(x, "linearState").mouseArea)
      compare(x.s.linearDetailId, "")
      mouseClick(task1(x), task1(x).width / 2, task1(x).height / 2 - 6)
      wait(80)
      compare(x.s.openedIds.length, 0, "1.83.0: Linear otvara samo okrugla tipka")
      compare(x.s.linearDetailId, "H-1", "klik na zadatak otvara detalje")
      gone(x)
    }
    function test_13_rows_have_the_same_strips() {
      var x = setup([task(1), task(2)], { rows: true })
      wait(100)
      var row = findByName(x.v, "linearRow")
      click(findByName(row, "linearState").mouseArea)
      compare(choices(x).length, 5)
      choose(x, 3)  // In Review
      compare(JSON.parse(sent(x)[0]).to, "s-rev")
      gone(x)
    }
    function test_14_the_demo_sends_nothing() {
      var x = setup([task(1)], { demo: true })
      wait(100)
      click(sign(x, "linearState").mouseArea)
      if (strip(x)) choose(x, 4)
      compare(sent(x).length, 0)
      compare(sign(x, "linearState").stateType, "started")
      gone(x)
    }
    function test_15_the_strip_stays_inside_the_card_and_the_height_of_the_overview_is_the_same() {
      var x = setup([task(1), task(2)])
      wait(100)
      var h = x.v.height
      click(sign(x, "linearState").mouseArea)
      var p = strip(x).mapToItem(task1(x), 0, 0)
      verify(p.x >= 0 && p.y >= 0 && p.x + strip(x).width <= task1(x).width && p.y + strip(x).height <= task1(x).height, "niz stane u karticu " + p.x + "," + p.y)
      compare(x.v.height, h)
      gone(x)
    }
    function test_16_the_open_strip_of_the_big_card_does_not_cover_the_round_button() {
      var x = setup([task(1), task(2)])
      wait(100)
      var b = findByName(task1(x), "linearOpenButton")
      verify(b.visible)
      click(sign(x, "linearState").mouseArea)
      verify(strip(x))
      var s = strip(x).mapToItem(task1(x), 0, 0)
      var r = b.mapToItem(task1(x), 0, 0)
      var apart = s.x + strip(x).width <= r.x || r.x + b.width <= s.x || s.y + strip(x).height <= r.y || r.y + b.height <= s.y
      verify(apart, "niz " + s.x + "," + s.y + "," + strip(x).width + "x" + strip(x).height + " i gumb " + r.x + "," + r.y + "," + b.width + "x" + b.height)
      verify(s.x >= 0 && s.y >= 0 && s.x + strip(x).width <= task1(x).width, "niz ostaje u kartici")
      gone(x)
    }
  }
}
