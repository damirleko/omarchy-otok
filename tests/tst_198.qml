import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.98.0: as the overview opens its cards come in from the top (fade, 16 px up into place) and the bars of the limits fill.
// The real Service under the real Island (stripped of WlrLayershell/BackgroundEffect) and the real Overview.
Item {
  id: root
  width: 1100
  height: 950

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shown(item, name) { return find(item, name).filter(function(x) { return x.visible }) }

  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1100, height: 950 })
  function loadIsland(s) {
    testOtok = s
    var src = Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1100")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
  }

  function task(n, title) {
    return { id: "H-" + n, number: n, title: title, url: "https://linear.app/horvind/issue/H-" + n + "/zadatak", team: "H", teamId: "T1",
      state: "started", stateId: "s-prog", stateName: "In Progress", priority: 2, updated: Date.now() / 1000 - n, pr: null }
  }
  function pull(n) {
    return { key: "pr:" + n, kind: "prdone", repo: "horvind-admin", text: "Popravak " + n, url: "https://github.com/o/r/pull/" + n, since: Date.now() - n * 1000 }
  }
  function news(s, titles) {
    s.takeNews({ limits: s.limits, open: [1, 2, 3, 4].map(pull), linear: { issues: titles.map(function(t, i) { return task(100 + i, t) }), at: Date.now(), why: "",
      states: { T1: [{ id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" }] }, ops: [] } })
  }
  function limit(account, short, pct, active) {
    return { provider: "claude", accountId: account, account: account, accountFull: "Claude " + account, plan: "Max 5x", active: active, paused: false, group: "Claude",
      short: short, rowLabel: short === "5h" ? "5 h" : "Tj.", name: "Claude " + short, pct: pct, stale: false, resetsAt: Date.now() / 1000 + 4350, resets: "", fetched: 1, main: true }
  }
  function limits(five) { return [limit("max", "5h", five, true), limit("max", "tj", 40, true), limit("pro", "5h", 30, false), limit("pro", "tj", 10, false)] }
  function job(n) { return { id: "chat:" + n, key: "k" + n, at: Date.now() - n * 60000, app: "claude", name: "Claude", text: "Posao " + n, ms: 60000, said: "Gotovo", branch: "", steps: [] } }
  readonly property var titles: ["Prvi zadatak", "Drugi zadatak", "Treći zadatak", "Četvrti zadatak"]
  readonly property var cardNames: ["linearBig", "linearCard", "linearRow", "underTask", "underPr", "boardCard", "prBig", "prCard", "dayBig", "doneJob", "limitCard", "shotCard"]

  TestCase {
    name: "Ulazak198"
    when: windowShown

    function init() { Style.reduceMotion = false; mouseMove(root, root.width - 2, root.height - 2) }

    // The island with the overview asked for but not on the screen yet (its window is not there).
    function setup(opts) {
      opts = opts || {}
      var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
      s.demo = true
      s.listKind = opts.list || "linear"
      s.limits = limits(21)
      s.done = [job(1), job(2), job(3), job(4)]
      var pictures = [{ path: "/nowhere/a.png", at: 1 }, { path: "/nowhere/b.png", at: 2 }]
      if (opts.shots) { s.jotViewTouched = true; s.jotView = "shots" }
      news(s, root.titles)
      var isl = loadIsland(s)
      s.at = "T"
      s.shown = { k: "all", jobs: [] }
      wait(100)
      if (opts.shots) { wait(200); s.shots = pictures; wait(50) }  // after the watch of the folder has read (nothing, in a demo)
      return { s: s, isl: isl }
    }
    // On the screen: returns when the words of the card begin to come in.
    function reveal(x) {
      x.isl.backingWindowVisible = true
      tryVerify(function() { return x.isl.rowsShown > 0 }, 3000)
    }
    function open(opts) { var x = setup(opts); reveal(x); return x }
    function gone(x) { x.isl.destroy(); x.s.destroy() }

    function cards(x) {
      var out = []
      root.cardNames.forEach(function(n) { out = out.concat(shown(x.isl, n)) })
      return out
    }
    // How far from its place in the layout it is drawn, down being positive.
    function off(c) { return c.mapToItem(c.parent, 0, 0).y - c.y }
    function full(c) { return c.opacity > 0.999 && Math.abs(off(c)) < 0.01 }
    function allFull(x, what) {
      var list = cards(x)
      verify(list.length > 6, "there are cards: " + list.length)
      list.forEach(function(c) { verify(full(c), what + ": " + c.objectName + " opacity " + c.opacity + ", off " + off(c)) })
    }
    function partial(x) { return cards(x).filter(function(c) { return !full(c) }) }
    // The bars of the big card of the limits, as a part of their width: [5h, week].
    function bars(x) { return shown(x.isl, "meterFill").filter(function(f) { return f.parent.visible && f.parent.width > 0 }).map(function(f) { return f.width / f.parent.width }) }
    function checkBars(x, five, week, what) {
      var b = bars(x)
      compare(b.length, 2, what)
      fuzzyCompare(b[0], five, 0.01, what)
      fuzzyCompare(b[1], week, 0.01, what)
    }
    function low(list) { return list.reduce(function(a, c) { return !a || c.mapToItem(null, 0, 0).y > a.mapToItem(null, 0, 0).y ? c : a }, null) }

    function test_01_cards_come_in_from_the_top_and_the_bars_fill() {
      var x = open()
      wait(90)
      var small = shown(x.isl, "linearCard")
      verify(small.length >= 3, "small cards of Linear: " + small.length)
      var top = small[0], bottom = low(small)
      verify(bottom.opacity < 0.9, "the lowest is still coming: " + bottom.opacity)
      verify(off(bottom) > 1 && off(bottom) <= Style.space(16), "from 16 px below its place: " + off(bottom))
      verify(top.opacity > bottom.opacity, "the upper one is ahead: " + top.opacity + " " + bottom.opacity)
      shown(x.isl, "limitCard").forEach(function(c) { verify(c.opacity < 0.9, "limit card: " + c.opacity); compare(off(c), 0) })
      bars(x).forEach(function(b) { compare(b, 0, "the bars have not started") })
      wait(260)  // about 350 ms: the bars are on their way
      bars(x).forEach(function(b, i) { verify(b > 0.1 && b < [0.79, 0.6][i] - 0.005, "bar " + i + " filling: " + b) })
      wait(300)  // about 650 ms: all over, and the bars do not trail behind
      allFull(x, "after the motion")
      checkBars(x, 0.79, 0.6, "after the motion")
      gone(x)
    }
    function test_02_it_waits_until_the_overview_is_on_the_screen() {
      var x = setup()
      wait(800)
      reveal(x)
      wait(90)
      verify(partial(x).length > 3, "it still comes in: " + partial(x).length)
      wait(600)
      allFull(x, "after the motion")
      gone(x)
    }
    function test_03_every_opening_repeats_it() {
      var x = open()
      wait(700)
      allFull(x, "first")
      x.s.shown = null
      tryVerify(function() { return !x.isl.up }, 3000)
      x.s.shown = { k: "all", jobs: [] }
      tryVerify(function() { return x.isl.rowsShown > 0 }, 3000)
      wait(60)
      verify(partial(x).length > 3, "again: " + partial(x).length)
      wait(600)
      allFull(x, "second")
      gone(x)
    }
    function test_04_reduced_motion_has_none() {
      Style.reduceMotion = true
      var x = open()
      wait(20)
      allFull(x, "at once")
      checkBars(x, 0.79, 0.6, "at once")
      gone(x)
    }
    function test_05_a_click_works_while_the_cards_come_in() {
      var x = open()
      wait(60)
      var c = low(shown(x.isl, "linearCard"))
      verify(!full(c), "still coming")
      mouseClick(c, c.width / 2, c.height / 2)
      compare(shown(x.isl, "linearDetail").length, 1)
      gone(x)
    }
    function test_06_news_and_another_view_do_not_play_it_and_a_new_card_is_simply_there() {
      var x = open()
      wait(60)
      news(x.s, root.titles.concat(["Novi usred pokreta"]))
      x.s.done = [job(5)].concat(x.s.done)
      wait(20)
      var born = shown(x.isl, "doneJob").concat(shown(x.isl, "dayBig")).filter(function(c) { return c.Accessible.name === "Posao 5" })
      compare(born.length, 1)
      verify(full(born[0]), "a card born during the motion is full: " + born[0].opacity + " " + off(born[0]))
      wait(650)
      allFull(x, "after the motion")
      news(x.s, ["Sasvim drugi"].concat(root.titles))
      wait(30)
      allFull(x, "after news")
      x.s.setView("linear", "rows")
      wait(60)
      verify(shown(x.isl, "linearRow").length > 0, "rows")
      allFull(x, "rows")
      x.s.setView("linear", "board")
      wait(60)
      verify(shown(x.isl, "boardCard").length > 0, "board")
      allFull(x, "board")
      x.s.setView("limits", "rows")
      wait(60)
      allFull(x, "limits in rows")
      x.s.setView("limits", "cards")
      wait(60)
      allFull(x, "limit cards made anew")
      wait(340)  // the bars of a card that is made glide to their width, as before
      checkBars(x, 0.79, 0.6, "made anew")
      gone(x)
    }
    function test_07_closed_in_the_middle_and_opened_again_nothing_stays_half_way() {
      var x = open()
      wait(60)
      x.s.shown = null
      wait(30)
      verify(x.isl.up, "still on its way out")
      x.s.shown = { k: "all", jobs: [] }
      wait(900)
      allFull(x, "after reopening at once")
      checkBars(x, 0.79, 0.6, "after reopening at once")
      x.s.shown = null
      tryVerify(function() { return !x.isl.up }, 3000)
      x.s.shown = { k: "all", jobs: [] }
      tryVerify(function() { return x.isl.rowsShown > 0 }, 3000)
      wait(60)
      x.s.shown = null
      tryVerify(function() { return !x.isl.up }, 3000)
      x.s.shown = { k: "all", jobs: [] }
      wait(900)
      allFull(x, "after closing in the middle")
      gone(x)
    }
    function test_08_a_later_percent_still_glides() {
      var x = open()
      wait(700)
      x.s.limits = limits(71)
      wait(100)
      var b = bars(x)[1]
      verify(b < 0.78 && b > 0.30, "on the way from 79 to 29 percent: " + b)
      wait(300)
      checkBars(x, 0.29, 0.6, "there")
      gone(x)
    }
    function test_10_from_a_card_to_the_overview_it_comes_in_too() {
      var x = open()
      x.s.shown = { k: "list", jobs: [] }
      wait(700)
      compare(shown(x.isl, "linearCard").length, 0, "the card, not the overview")
      x.s.shown = { k: "all", jobs: [] }
      tryVerify(function() { return x.isl.rowsShown > 0 }, 3000)
      wait(60)
      verify(partial(x).length > 3, "it comes in: " + partial(x).length)
      wait(600)
      allFull(x, "after the motion")
      gone(x)
    }
    function test_09_pull_requests_and_pictures_come_in_too() {
      var x = open({ list: "prs", shots: true })
      wait(60)
      var pr = shown(x.isl, "prCard"), pics = shown(x.isl, "shotCard")
      verify(pr.length >= 2, "pr cards: " + pr.length)
      compare(pics.length, 2)
      var lowPr = low(pr)
      verify(lowPr.opacity < 1 && off(lowPr) > 1, "pr card: " + lowPr.opacity + " " + off(lowPr))
      pics.forEach(function(p) { verify(p.opacity < 1 && off(p) > 1, "picture: " + p.opacity + " " + off(p)) })
      wait(650)
      allFull(x, "after the motion")
      gone(x)
    }
  }
}
