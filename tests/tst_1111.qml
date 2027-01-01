import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.111.0: the gap over Zapiši holds small cards of the list that is not chosen above (Linear under the PRs, PRs under Linear),
// two by two, without making the overview higher. The real Service under the real Overview; Amp's row of the right side is what
// makes the gap.
Item {
  id: root
  width: 1000
  height: 1100

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shown(item, name) { return find(item, name).filter(function(x) { return x.visible }) }

  function task(n, title) {
    return { id: "H-" + n, number: n, title: title, url: "https://linear.app/horvind/issue/H-" + n + "/zadatak", team: "H", teamId: "T1",
      state: "started", stateId: "s-prog", stateName: "In Progress", priority: 2, updated: Date.now() / 1000 - n, pr: null }
  }
  function pull(n) {
    return { key: "pr:" + n, kind: "prfail", repo: "horvind-admin", text: "Popravak " + n, url: "https://github.com/o/r/pull/" + n, since: Date.now() - n * 1000 }
  }
  function limit(account, short, pct, active) {
    return { provider: "claude", accountId: account, account: account, accountFull: "Claude " + account, plan: "Max 5x", active: active, paused: false, group: "Claude",
      short: short, rowLabel: short === "5h" ? "5 h" : "Tj.", name: "Claude " + short, pct: pct, stale: false, resetsAt: Date.now() / 1000 + 4350, resets: "", fetched: 1, main: true }
  }
  function job(n) { return { id: "chat:" + n, key: "k" + n, at: Date.now() - n * 60000, app: "claude", name: "Claude", text: "Posao " + n, ms: 60000, said: "Gotovo", branch: "", steps: [] } }
  readonly property var ampJob: ({ app: "amp", exec: "runner", chat: "T-1", key: "amp:T-1", name: "Amp", avatar: "", text: "Testovi", since: Date.now() - 60000, where: "x" })
  readonly property var titles: ["Prvi zadatak", "Drugi zadatak", "Treći zadatak", "Četvrti zadatak", "Peti zadatak"]

  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1000, height: 1100 })
  function loadIsland(s) {
    testOtok = s
    var src = Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1000")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
  }
  Component { id: overviewComp; Overview { width: 940; rows: []; fresh: ({}); more: 0; live: true } }

  TestCase {
    name: "Ispod1111"
    when: windowShown

    function init() { mouseMove(root, root.width - 2, root.height - 2) }

    // opts: list ("prs" | "linear"), tasks (number), prs (number), amp (false: no gap).
    function open(opts) {
      opts = opts || {}
      var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
      s.demo = true
      s.listKind = opts.list || "prs"
      s.limits = [limit("max", "5h", 21, true), limit("max", "tj", 40, true), limit("pro", "5h", 30, false), limit("pro", "tj", 10, false)]
      s.done = [job(1), job(2), job(3), job(4)]
      var tasks = root.titles.slice(0, opts.tasks === undefined ? 5 : opts.tasks).map(function(t, i) { return task(100 + i, t) })
      var prs = []
      for (var i = 1; i <= (opts.prs === undefined ? 5 : opts.prs); i++) prs.push(pull(i + (opts.base || 0)))
      if (opts.author) Object.assign(prs[1], { author: opts.author, text: "Vrlo dugačak naslov zahtjeva koji sigurno ide u dva retka kartice i dalje od toga" })
      s.takeNews({ limits: s.limits, open: prs, linear: { issues: tasks, at: Date.now(), why: "", states: { T1: [{ id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" }, { id: "s-done", name: "Done", type: "completed", color: "#5e6ad2" }] }, ops: [] } })
      if (opts.amp !== false) s.active = [root.ampJob]
      if (opts.island) return { s: s }
      var v = overviewComp.createObject(root, { otok: s })
      wait(300)
      return { s: s, v: v }
    }
    function gone(x) { x.v.destroy(); x.s.destroy() }
    // The cards under the list, in the order they are read: by rows, left to right.
    function under(x, name) {
      return shown(x.v, name).map(function(c) { var p = c.mapToItem(x.v, 0, 0); return { card: c, x: p.x, y: p.y } })
        .sort(function(a, b) { return Math.abs(a.y - b.y) > 1 ? a.y - b.y : a.x - b.x }).map(function(o) { return o.card })
    }
    function ids(x) { return under(x, "underTask").map(function(c) { return c.modelData.id }) }
    function numbers(x) { return under(x, "underPr").map(function(c) { return c.number }) }
    function place(x, item) { var p = item.mapToItem(x.v, 0, 0); return { x: p.x, y: p.y, r: p.x + item.width, b: p.y + item.height } }
    function area(x) { return shown(x.v, "underArea")[0] || find(x.v, "underArea")[0] }

    // Four cards, two by two, inside the gap, in the order of the list; the overview is as high as without them.
    function check_grid(x, list) {
      compare(list.length, 4)
      var at = list.map(function(c) { return place(x, c) }), gap = place(x, area(x))
      compare(at[0].y, at[1].y)
      compare(at[2].y, at[3].y)
      compare(at[0].x, at[2].x)
      compare(at[1].x, at[3].x)
      verify(at[1].x > at[0].r, "side by side")
      fuzzyCompare(at[1].x - at[0].r, Style.space(6), 0.5)
      fuzzyCompare(at[2].y - at[0].b, Style.space(6), 0.5)
      list.forEach(function(c) { fuzzyCompare(c.height, Style.space(48), 0.5) })
      at.forEach(function(p) { verify(p.y >= gap.y - 0.5 && p.b <= gap.b + 0.5, "inside the gap " + p.y + ".." + p.b + " in " + gap.y + ".." + gap.b) })
      var list_ = place(x, shown(x.v, "prsArea")[0])
      fuzzyCompare(at[0].x, list_.x, 0.5, "left edge of the list")
      fuzzyCompare(at[1].r, list_.r, 0.5, "right edge of the list")
    }

    function test_01_linear_under_the_prs_without_making_it_higher() {
      var x = open()
      verify(x.v.leftGapH >= Style.space(102), "there is a gap: " + x.v.leftGapH)
      compare(ids(x), ["H-100", "H-101", "H-102", "H-103"])
      compare(shown(x.v, "underPr").length, 0)
      check_grid(x, under(x, "underTask"))
      var bare = open({ tasks: 0 })
      compare(shown(bare.v, "underTask").length, 0)
      compare(x.v.implicitHeight, bare.v.implicitHeight, "as high as without the cards")
      compare(x.v.leftGapH, bare.v.leftGapH)
      gone(bare)
      gone(x)
    }

    function test_02_prs_under_linear_with_the_title_in_two_lines() {
      var x = open({ list: "linear" })
      compare(shown(x.v, "underTask").length, 0)
      compare(numbers(x), ["#1", "#2", "#3", "#4"])
      check_grid(x, under(x, "underPr"))
      var c = under(x, "underPr")[0]
      var title = shown(c, "prTitle")[0], num = shown(c, "prNumber")[0], sign = shown(c, "prSign")[0]
      verify(title && num && sign, "title, number and sign")
      compare(title.maximumLineCount, 2)
      compare(title.wrapMode, Text.Wrap)
      compare(shown(c, "prUnder").length, 0)
      verify(num.y >= sign.y + sign.height - 1, "the number stands under the sign: " + num.y + " " + (sign.y + sign.height))
      verify(num.x + num.width <= title.x, "the number does not reach the title")
      var bare = open({ list: "linear", prs: 0 })
      compare(x.v.implicitHeight, bare.v.implicitHeight, "as high as without the cards")
      gone(bare)
      gone(x)
    }

    function test_03_two_rows_from_102_one_from_48_none_below() {
      var x = open()
      ;[[102, 4], [101, 2], [48, 2], [47, 0], [0, 0], [300, 4]].forEach(function(c) {
        x.v.leftGapH = Style.space(c[0])  // read at once: the next count of the overview puts its own gap back
        compare(shown(x.v, "underTask").length, c[1], "gap " + c[0])
      })
      gone(x)
    }

    function test_04_fewer_than_four_stand_from_the_left() {
      ;[0, 1, 2, 3].forEach(function(n) {
        var x = open({ tasks: n })
        var list = under(x, "underTask")
        compare(list.length, n, n + " tasks")
        compare(shown(x.v, "linearEmpty").length, 0, "no words")
        var full = open()
        list.forEach(function(c, i) {
          var a = place(x, c), b = place(full, under(full, "underTask")[i])
          compare([a.x, a.y, c.width], [b.x, b.y, under(full, "underTask")[i].width], n + " tasks, card " + i)
        })
        gone(full)
        gone(x)
      })
      var y = open({ list: "linear", prs: 1 })
      compare(numbers(y), ["#1"])
      gone(y)
    }

    function test_05_the_view_of_rows_and_the_board_have_none() {
      var x = open()
      x.s.setView("prs", "rows")
      wait(200)
      compare(shown(x.v, "underTask").length, 0, "PRs in rows")
      x.s.setView("prs", "cards")
      wait(200)
      compare(shown(x.v, "underTask").length, 4)
      x.s.setList("linear")
      wait(200)
      compare(shown(x.v, "underPr").length, 4)
      ;["rows", "board"].forEach(function(view) {
        x.s.setView("linear", view)
        wait(200)
        compare(shown(x.v, "underPr").length, 0, view)
      })
      gone(x)
    }

    function test_06_a_click_on_a_task_shows_its_details_above() {
      var x = open()
      var c = under(x, "underTask")[1]
      mouseClick(c, c.width - 20, c.height / 2)
      compare(x.s.listKind, "linear")
      compare(x.s.linearDetailId, "H-101")
      wait(500)
      compare(shown(x.v, "linearDetail").length, 1)
      compare(shown(x.v, "underPr").length, 4, "the PRs are under it now")
      x.s.linearDetailClose()
      wait(500)
      compare(x.s.listKind, "linear", "the list stays")
      gone(x)
    }

    function test_07_a_control_in_the_card_keeps_the_click() {
      var x = open()
      var c = under(x, "underTask")[0]
      mouseClick(shown(c, "linearState")[0])
      wait(50)
      compare(shown(c, "pickStrip").length, 1)
      compare(x.s.listKind, "prs")
      compare(x.s.linearDetailId, "")
      gone(x)
    }

    function test_08_a_pr_opens_and_the_right_click_is_seen() {
      var x = open({ list: "linear" })
      var c = under(x, "underPr")[1]
      mouseClick(c, c.width / 2, c.height / 2, Qt.RightButton)
      verify(x.v.seenHere["https://github.com/o/r/pull/2"], "seen")
      x.s.shown = { k: "all", jobs: [] }
      mouseClick(c, c.width / 2, c.height / 2)
      compare(x.s.shown, null, "opening a PR closes the island")
      compare(x.s.listKind, "linear")
      gone(x)
    }

    function test_09_search_filters_them_too() {
      var x = open()
      x.v.openSearch()
      x.v.query = "drugi"
      wait(100)
      compare(ids(x), ["H-101"])
      x.v.query = ""
      wait(100)
      compare(ids(x).length, 4)
      x.s.setList("linear")
      x.v.query = "popravak 3"
      wait(200)
      compare(numbers(x), ["#3"])
      gone(x)
    }

    function test_10_when_amp_goes_the_cards_go_and_the_overview_shrinks() {
      var x = open()
      var tall = x.v.implicitHeight
      compare(shown(x.v, "underTask").length, 4)
      x.s.active = []
      wait(600)
      compare(shown(x.v, "underTask").length, 0)
      verify(x.v.implicitHeight < tall, x.v.implicitHeight + " < " + tall)
      gone(x)
    }

    function test_11_they_are_there_as_the_overview_comes_onto_the_screen() {
      var x = open({ island: true })
      var isl = loadIsland(x.s)
      x.s.at = "T"
      x.s.shown = { k: "all", jobs: [] }
      wait(100)
      isl.backingWindowVisible = true
      tryVerify(function() { return isl.rowsShown > 0 }, 3000)
      wait(60)
      var list = shown(isl, "underTask")
      compare(list.length, 4, "not later than the rest")
      verify(list[3].opacity < 0.999, "they come in with the others: " + list[3].opacity)
      wait(700)
      compare(list[3].opacity, 1)
      isl.destroy(); x.s.destroy()
    }

    // The first click switches the list and puts other cards under the mouse: the second of a double one must not land on them.
    function test_12_a_double_click_does_not_reach_the_card_that_comes_in_its_place() {
      ;[Qt.LeftButton, Qt.RightButton].forEach(function(button) {
        var x = open()
        x.s.shown = { k: "all", jobs: [] }
        var c = under(x, "underTask")[1], p = c.mapToItem(x.v, c.width - 20, c.height / 2)
        mouseClick(x.v, p.x, p.y)
        wait(120)
        compare(shown(x.v, "underPr").length, 4)
        mouseClick(x.v, p.x, p.y, button)
        verify(x.s.shown !== null, "the island stays open")
        compare(Object.keys(x.v.seenHere).length, 0, "nothing is taken as seen")
        compare(x.s.linearDetailId, "H-101")
        wait(400)
        mouseClick(x.v, p.x, p.y)
        compare(x.s.shown, null, "later the card under the mouse takes the click")
        gone(x)
      })
    }

    function test_13_after_the_button_of_the_prs_the_cards_under_wait_too() {
      var x = open({ list: "linear" })
      var tab = shown(x.v, "prsHeadButton")[0]
      mouseClick(tab)
      compare(x.s.listKind, "prs")
      wait(120)
      var c = under(x, "underTask")[0]
      mouseClick(c, c.width - 20, c.height / 2)
      compare(x.s.listKind, "prs", "not yet")
      wait(400)
      mouseClick(c, c.width - 20, c.height / 2)
      compare(x.s.listKind, "linear")
      gone(x)
    }

    function inside(x, item, card) {
      var a = place(x, item), c = place(x, card)
      return a.x >= c.x && a.r <= c.r && a.y >= c.y && a.b <= c.b
    }
    function apart(x, a, b) { var p = place(x, a), q = place(x, b); return p.r <= q.x || q.r <= p.x || p.b <= q.y || q.b <= p.y }

    function test_14_karlos_picture_stands_on_his_card_under_linear() {
      // Short numbers leave room beside them; a real one (#212) does not, and the picture goes to the corner.
      ;[0, 210].forEach(function(base) {
      var x = open({ list: "linear", author: "karlocicko", base: base })
      x.v.avatarCache = String(Qt.resolvedUrl("../src/assets/Doktor.png")).replace("file://", "")
      tryVerify(function() { return x.v.karloAvatar !== "" }, 3000)
      var list = under(x, "underPr"), c = list[1]
      var face = shown(c, "prFace")
      compare(face.length, 1)
      compare(shown(list[0], "prFace").length, 0, "Damir's own has none")
      verify(inside(x, face[0], c), "inside the card")
      verify(apart(x, face[0], shown(c, "prTitle")[0]), "not over the title")
      verify(apart(x, face[0], shown(c, "prNumber")[0]) || shown(c, "prNumber")[0].contentWidth + shown(c, "prNumber")[0].x <= face[0].x, "not over the number")
      verify(apart(x, face[0], shown(c, "prSign")[0]), "not over the sign")
      compare(c.faceCorner, base > 0)
      gone(x)
      })
    }

    function test_15_without_a_picture_the_bubble_names_the_author() {
      var x = open({ list: "linear", author: "karlocicko" })
      x.v.avatarCache = ""
      var list = under(x, "underPr")
      compare(x.v.karloAvatar, "")
      compare(shown(list[1], "prFace").length, 0)
      verify(list[1].tipWords.indexOf("karlocicko") >= 0, list[1].tipWords)
      verify(list[0].tipWords.indexOf("karlocicko") < 0, list[0].tipWords)
      gone(x)
    }
  }
}
