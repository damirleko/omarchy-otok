import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.84.0: "Ploča", Linear's tasks in a column for each state; a task taken by the mouse to another column is given that state with the same command as the
// strip of 1.82.0 (the pulse, "Vrati", the reason of a failure). The real Service (its Processes are mocks that keep what is written) under the real Overview.
Item {
  id: root
  width: 1000
  height: 900

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}")
      .replace("readonly property int linearUndoMs: 6000", "readonly property int linearUndoMs: 700")
      .replace("readonly property int linearNoteMs: 6000", "readonly property int linearNoteMs: 700").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
  }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shown(item, name) { return find(item, name).filter(function(x) { return x.visible }) }

  readonly property var stateList: [
    { id: "s-back", name: "Backlog", type: "backlog", color: "#bec2c8" }, { id: "s-todo", name: "Todo", type: "unstarted", color: "#e2e2e2" },
    { id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" }, { id: "s-rev", name: "In Review", type: "started", color: "#4cb782" },
    { id: "s-done", name: "Done", type: "completed", color: "#5e6ad2" }]
  // A second team with no "In Review", and the ids of its states its own.
  readonly property var otherList: [{ id: "m-todo", name: "Todo", type: "unstarted", color: "#e2e2e2" }, { id: "m-prog", name: "In Progress", type: "started", color: "#f2c94c" },
    { id: "m-done", name: "Done", type: "completed", color: "#5e6ad2" }]
  function task(n, st, o) {
    var s = root.stateList.find(function(x) { return x.id === st })
    return Object.assign({ id: "H-" + n, number: n, title: "Zadatak broj " + n, url: "https://linear.app/horvind/issue/H-" + n + "/zadatak", team: "H", teamId: "T1",
      state: s.type, stateId: s.id, stateName: s.name, priority: 3, updated: 1, pr: null }, o || {})
  }
  // As Damir's list was on 21.12.: 9 in Todo, 3 in In Review.
  function list12() {
    var out = []
    for (var i = 1; i <= 12; i++) out.push(task(i, i > 9 ? "s-rev" : "s-todo"))
    return out
  }
  function news(s, list, ops) { s.takeNews({ linear: { issues: list, at: Date.now(), why: "", states: { T1: root.stateList, T2: root.otherList }, ops: ops || [] } }) }
  function sent(x) { return x.n.writes.filter(function(w) { return w.indexOf("linear set ") === 0 }).map(function(w) { return JSON.parse(w.slice(11).trim()) }) }
  function op(x, result) { var w = sent(x)[sent(x).length - 1]; return { op: w.op, id: w.id, field: w.field, to: w.to, seen: w.seen, result: result, at: Date.now() } }

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: true } }
  function setup(list, view) {
    var s = service()
    s.listKind = "linear"
    s.linearView = view || "board"
    news(s, list)
    var v = overviewComp.createObject(root, { otok: s, rows: [] })
    var n = s.data.find(function(o) { return o && o.command && String(o.command[o.command.length - 1]).endsWith("news.py") })
    n.running = true
    return { s: s, v: v, n: n }
  }
  function gone(x) { x.v.destroy(); x.s.destroy() }

  TestCase {
    name: "Ploca184"
    when: windowShown
    function init() { Style.reduceMotion = true }
    function board(x) { return shown(x.v, "linearBoard")[0] || null }
    function columns(x) { return find(board(x), "boardColumn").sort(function(a, b) { return a.x - b.x }) }
    function heads(x) { return columns(x).map(function(c) { return c.name + " " + find(c, "boardCount")[0].text }).join(", ") }
    function card(x, id) { return find(board(x), "boardCard").filter(function(c) { return c.ident === id && c.visible })[0] || null }
    function columnOf(x, id) { var c = card(x, id); return c ? columns(x)[c.column].name : "" }
    // Takes the card by its middle and lets it go over the middle of a column (or at a point of the board), in steps as a hand would.
    function drag(x, id, to, dy) {
      var c = card(x, id), b = board(x)
      var p = typeof to === "number" ? Qt.point(columns(x)[to].x + columns(x)[to].width / 2, dy === undefined ? b.height / 2 : dy) : to
      var start = c.mapToItem(b, c.width / 2, c.height / 2)
      mousePress(b, start.x, start.y)
      for (var i = 1; i <= 8; i++) mouseMove(b, start.x + (p.x - start.x) * i / 8, start.y + (p.y - start.y) * i / 8, -1, Qt.LeftButton)
      wait(30)
      var held = b.hand !== null
      mouseRelease(b, p.x, p.y)
      wait(80)
      return held
    }

    function test_01_the_board_has_a_column_for_each_state_from_todo_to_in_review_with_its_count_and_no_done() {
      var x = setup(list12())
      wait(150)
      verify(board(x), "ploča je otvorena")
      compare(heads(x), "Todo 9, In Progress 0, In Review 3")
      compare(find(x.v, "prsList")[0].parent.opacity, 0, "lista kartica je ispod ploče, skrivena")
      compare(shown(x.v, "linearBig").length, 0, "nema velike kartice")
      gone(x)
    }
    function test_02_backlog_has_a_column_only_while_a_task_is_in_it() {
      var x = setup(list12().concat([task(20, "s-back")]))
      wait(150)
      compare(heads(x), "Backlog 1, Todo 9, In Progress 0, In Review 3", "Backlog je prvi, kao u Linearu")
      gone(x)
    }
    function test_03_a_task_taken_to_in_progress_sends_one_change_moves_at_once_and_pulses_until_the_answer() {
      var x = setup(list12())
      wait(150)
      verify(drag(x, "H-2", 1), "kartica je bila u ruci")
      compare(sent(x).length, 1)
      var w = sent(x)[0]
      compare(w.id, "H-2"); compare(w.field, "state"); compare(w.to, "s-prog"); compare(w.seen, "s-todo")
      compare(heads(x), "Todo 8, In Progress 1, In Review 3", "odmah u novom stupcu")
      compare(columnOf(x, "H-2"), "In Progress")
      compare(card(x, "H-2").lv.stateWait, true, "čeka Linear")
      compare(x.s.linearDragging, false, "ruka je prazna")
      gone(x)
    }
    function test_04_after_ok_vrati_takes_it_back_with_the_values_swapped() {
      var x = setup(list12())
      wait(150)
      drag(x, "H-2", 1)
      news(x.s, list12(), [op(x, "ok")])
      wait(80)
      var u = find(card(x, "H-2"), "linearUndo")[0]
      verify(u.visible, "Vrati stoji")
      mouseClick(u, u.width / 2, u.height / 2); wait(80)
      compare(sent(x).length, 2)
      var back = sent(x)[1]
      compare(back.to, "s-todo"); compare(back.seen, "s-prog"); compare(back.id, "H-2")
      compare(columnOf(x, "H-2"), "Todo", "natrag u Todo odmah")
      gone(x)
    }
    function test_05_let_go_on_its_own_column_or_outside_the_board_changes_nothing() {
      var x = setup(list12())
      wait(150)
      verify(drag(x, "H-2", 0, 40), "u ruci")
      var b = board(x)
      verify(drag(x, "H-2", Qt.point(b.width / 2, b.height + 40)), "u ruci")
      verify(drag(x, "H-1", Qt.point(-30, b.height / 2)), "u ruci")
      compare(sent(x).length, 0)
      compare(heads(x), "Todo 9, In Progress 0, In Review 3")
      compare(shown(b, "boardHand").length, 0, "nijedna kartica nije ostala u ruci")
      compare(shown(b, "boardHole").length, 0)
      gone(x)
    }
    function test_06_a_press_moved_less_than_6_px_is_a_click_that_opens_the_details() {
      var x = setup(list12())
      wait(150)
      verify(!drag(x, "H-2", (function() { var c = card(x, "H-2"), p = c.mapToItem(board(x), c.width / 2, c.height / 2); return Qt.point(p.x + 3, p.y + 2) })()), "nije u ruci")
      compare(sent(x).length, 0)
      compare(x.s.linearDetailId, "H-2", "detalji su otvoreni")
      gone(x)
    }
    function test_07_a_failure_puts_it_back_in_its_column_and_says_why() {
      var x = setup(list12())
      wait(150)
      drag(x, "H-2", 2)
      compare(columnOf(x, "H-2"), "In Review")
      mouseMove(board(x), -30, -30)  // the mouse is off the cards, so no card under it says its own words
      news(x.s, list12(), [op(x, "readonly")])
      wait(80)
      compare(columnOf(x, "H-2"), "Todo", "natrag")
      compare(x.v.tipText, "Linear: ključ ne smije mijenjati zadatke")
      wait(50)
      compare(x.v.tipY, card(x, "H-2").mapToItem(x.v, 0, 0).y, "oblačić je nad H-2")
      wait(900)
      compare(sent(x).length, 1, "ništa se ne šalje samo od sebe")
      gone(x)
    }
    function test_08_a_task_of_a_team_without_that_state_cannot_go_there() {
      var other = task(30, "s-todo", { id: "MUL-30", team: "MUL", teamId: "T2", stateId: "m-todo" })
      var x = setup([other].concat(list12()))
      wait(150)
      compare(heads(x), "Todo 10, In Progress 0, In Review 3", "Todo dvaju timova je jedan stupac")
      var b = board(x), c = card(x, "MUL-30")
      var start = c.mapToItem(b, c.width / 2, c.height / 2), at = Qt.point(columns(x)[2].x + 40, b.height / 2)
      mousePress(b, start.x, start.y)
      for (var i = 1; i <= 8; i++) mouseMove(b, start.x + (at.x - start.x) * i / 8, start.y + (at.y - start.y) * i / 8, -1, Qt.LeftButton)
      wait(30)
      compare(columns(x)[2].lit, false, "In Review se ne osvjetljava")
      mouseRelease(b, at.x, at.y); wait(80)
      compare(sent(x).length, 0)
      drag(x, "MUL-30", 1)
      compare(sent(x).length, 1)
      compare(sent(x)[0].to, "m-prog", "status njegova tima")
      gone(x)
    }
    function test_09_a_card_that_waits_for_linear_cannot_be_taken_again() {
      var x = setup(list12())
      wait(150)
      drag(x, "H-2", 1)
      verify(!drag(x, "H-2", 2), "ne ide u ruku")
      compare(sent(x).length, 1)
      gone(x)
    }
    function test_10_the_overview_stays_while_a_card_is_in_the_hand_and_the_target_is_lit() {
      var x = setup(list12())
      wait(150)
      var b = board(x), c = card(x, "H-2"), s = c.mapToItem(b, c.width / 2, c.height / 2), at = Qt.point(columns(x)[1].x + 40, 60)
      mousePress(b, s.x, s.y)
      for (var i = 1; i <= 8; i++) mouseMove(b, s.x + (at.x - s.x) * i / 8, s.y + (at.y - s.y) * i / 8, -1, Qt.LeftButton)
      wait(30)
      compare(x.s.linearDragging, true)
      compare(x.s.held, true, "pregled ostaje i kad miš izađe")
      compare(columns(x)[1].lit, true, "In Progress je osvijetljen")
      compare(columns(x)[0].lit, false)
      compare(shown(b, "boardHole").length, 1, "na mjestu kartice je isprekidani okvir")
      compare(shown(b, "boardHand").length, 1)
      mouseRelease(b, at.x, at.y); wait(80)
      compare(x.s.linearDragging, false)
      compare(x.s.held, false)
      gone(x)
    }
    function test_10b_news_that_moves_the_card_in_the_hand_lets_the_hand_go() {
      var x = setup(list12())
      wait(150)
      var b = board(x), c = card(x, "H-2"), s = c.mapToItem(b, c.width / 2, c.height / 2), at = Qt.point(columns(x)[1].x + 40, 60)
      mousePress(b, s.x, s.y)
      for (var i = 1; i <= 8; i++) mouseMove(b, s.x + (at.x - s.x) * i / 8, s.y + (at.y - s.y) * i / 8, -1, Qt.LeftButton)
      wait(30)
      compare(x.s.linearDragging, true)
      var moved = list12()
      moved[1] = task(2, "s-prog")
      news(x.s, moved)
      wait(80)
      mouseRelease(b, at.x, at.y); wait(80)
      compare(x.s.linearDragging, false, "ruka je prazna")
      compare(x.s.held, false)
      compare(shown(b, "boardHand").length, 0)
      compare(sent(x).length, 0)
      gone(x)
    }
    function test_11_the_board_is_as_high_as_the_cards_were() {
      ;[3, 12, 30].forEach(function(n) {
        var list = []
        for (var i = 1; i <= n; i++) list.push(task(i, "s-todo"))
        var a = setup(list, "cards"); wait(120)
        var h = { all: a.v.implicitHeight, area: find(a.v, "prsArea")[0].height }
        gone(a)
        var b = setup(list); wait(120)
        compare({ all: b.v.implicitHeight, area: find(b.v, "prsArea")[0].height }, h, "visina za " + n)
        compare(board(b).height, h.area)
        gone(b)
      })
    }
    function test_12_the_capsule_of_linear_has_three_views_and_the_prs_two() {
      var x = setup(list12(), "cards")
      wait(150)
      x.v.listPick = true; wait(300)
      compare(shown(x.v, "viewBoard").length, 1, "Ploča je u kapsuli")
      var p = shown(x.v, "viewBoard")[0]
      mouseClick(p, p.width / 2, p.height / 2); wait(150)
      compare(x.s.linearView, "board")
      verify(board(x), "ploča je otvorena")
      x.s.setList("prs"); wait(150)
      x.v.listPick = true; wait(300)
      compare(shown(x.v, "viewBoard").length, 0, "PR-ovi nemaju ploču")
      compare(shown(x.v, "viewCards").length + shown(x.v, "viewRows").length, 2)
      gone(x)
    }
  }
}
