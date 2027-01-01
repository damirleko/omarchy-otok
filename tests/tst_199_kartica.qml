import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.99.0: the details of a task grow out of the card or the row that was clicked and go back into it; with no such place (the board, a task that is
// gone or scrolled away) they only fade. The real Service under the real Overview.
Item {
  id: root
  width: 1000
  height: 900

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
  }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shownAll(item, name) { return find(item, name).filter(function(x) { return x.visible }) }
  function one(item, name) { var r = shownAll(item, name); return r.length ? r[0] : null }

  readonly property var stateList: [{ id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" }, { id: "s-todo", name: "Todo", type: "unstarted", color: "#e2e2e2" }]
  function task(n) {
    return { id: "H-" + n, number: n, title: "Zadatak broj " + n, url: "https://linear.app/horvind/issue/H-" + n + "/zadatak", team: "H", teamId: "T1", state: "started", stateId: "s-prog",
      stateName: "In Progress", priority: 3, updated: 1, pr: null }
  }
  readonly property var five: [task(1), task(2), task(3), task(4), task(5)]
  readonly property var many: [task(1), task(2), task(3), task(4), task(5), task(6), task(7), task(8), task(9), task(10), task(11), task(12)]
  function news(s, list) {
    var details = {}
    list.forEach(function(t) { details[t.id] = { desc: "Opis zadatka koji je dovoljno dug da se prelomi u dva retka kartice s detaljima, i još malo teksta.", comments: 1, more: false, pics: [], picsAll: 0, why: "", busy: false } })
    s.takeNews({ linear: { issues: list, at: Date.now(), why: "", states: { T1: root.stateList }, ops: [], details: details } })
  }

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: true } }

  TestCase {
    name: "Kartica199"
    when: windowShown
    function init() { Style.reduceMotion = false; Style.durationScale = 1; mouseMove(root, root.width - 2, root.height - 2) }

    function setup(opts) {
      opts = opts || {}
      var s = root.service()
      s.listKind = "linear"
      if (opts.view) s.linearView = opts.view
      root.news(s, opts.list || root.five)
      var v = overviewComp.createObject(root, { otok: s, rows: [] })
      wait(100)
      return { s: s, v: v }
    }
    function gone(x) { x.v.destroy(); x.s.destroy() }
    function area(x) { return find(x.v, "prsArea")[0] }
    function detail(x) { return one(x.v, "linearDetail") }
    function closing(x) { return one(x.v, "linearClosing") }
    function list(x) { return find(x.v, "prsList")[0] }
    function place(x, item) { var p = item.mapToItem(area(x), 0, 0); return { x: p.x, y: p.y, w: item.width, h: item.height } }
    function ground(x, card) { var g = find(card, "cardGround")[0], p = g.mapToItem(area(x), 0, 0); return { x: p.x, y: p.y, w: g.width, h: g.height } }
    function same(a, b, tol, what) {
      ;["x", "y", "w", "h"].forEach(function(k) { verify(Math.abs(a[k] - b[k]) <= tol, what + " " + k + ": " + a[k] + " umjesto " + b[k]) })
    }
    function full(x) { var a = area(x); return { x: 0, y: 0, w: a.width, h: a.height } }
    function settled(x, what) {
      tryVerify(function() { return !!detail(x) && Math.abs(ground(x, detail(x)).h - area(x).height) < 0.1 && Math.abs(ground(x, detail(x)).w - area(x).width) < 0.1 && one(detail(x), "linearDesc").opacity === 1 && detail(x).opacity === 1 }, 2000, what)
      wait(120)
      var d = detail(x)
      same(ground(x, d), full(x), 0.1, what + ": konačno")
      same(place(x, d), full(x), 0.1, what + ": kartica")
      compare(one(d, "linearDesc").opacity, 1, what + ": opis")
      compare(one(d, "linearOpenButton").opacity, 1, what + ": gumb")
      verify(!one(d, "linearGuard"), what + ": ništa ne čuva klik")
      compare(list(x).parent.opacity, 0, what + ": popis se ne vidi")
      compare(shownAll(x.v, "linearBig").length, 0, what + ": velike kartice popisa nema")
      compare(shownAll(x.v, "linearClosing").length, 0, what)
    }
    function listBack(x, what) {
      tryVerify(function() { return !detail(x) && !closing(x) }, 2000, what)
      wait(30)
      compare(list(x).parent.opacity, 1, what + ": popis")
      ;["linearBig", "linearCard", "linearRow"].forEach(function(n) {
        shownAll(x.v, n).forEach(function(c) { compare(c.opacity, 1, what + ": " + n + " " + c.modelData.id) })
      })
      compare(x.s.linearDetailId, "", what)
    }
    // Follows the way back to its last frame, which it gives back; on the way it never leaves the area.
    function followBack(x) {
      var last = null, seen = 0
      while (closing(x)) {
        last = ground(x, closing(x))
        inside(x, last)
        seen++
        wait(8)
      }
      verify(seen > 5, "natrag je put, ne skok: " + seen)
      return last
    }
    function inside(x, b) {
      var a = area(x)
      verify(b.x >= -0.5 && b.y >= -0.5 && b.x + b.w <= a.width + 0.5 && b.y + b.h <= a.height + 0.5, "izvan pregleda: " + [b.x, b.y, b.w, b.h].join(","))
    }
    // Where the way back leads, read from the way itself: the last frame that is seen depends on how busy the computer is.
    function leadsTo(x, to, what) { verify(x.v.growFrom, what + ": ima kamo"); same(x.v.growFrom, to, 1, what + ": kraj puta") }
    function nearer(last, from, to, what) {
      ;["x", "y", "w", "h"].forEach(function(k) { if (Math.abs(from[k] - to[k]) > 2) verify(Math.abs(last[k] - to[k]) < Math.abs(from[k] - to[k]) / 2, what + " " + k + ": " + last[k] + " prema " + to[k]) })
    }

    function thereAndBack(opts, pick, what) {
      var x = setup(opts)
      var origin = pick(x), from = place(x, origin), id = origin.modelData.id
      mouseClick(origin, Math.min(60, origin.width / 2), origin.height / 2)
      var d = detail(x)
      verify(d, what + ": detalji")
      compare(d.modelData.id, id)
      same(ground(x, d), from, 1, what + ": početak")
      compare(one(d, "linearDesc").opacity, 0, what + ": tekst dolazi na kraju")
      var backing = find(x.v, "linearBacking")[0]
      verify(backing.visible && backing.opacity === 1 && backing.color.a === 1, what + ": popis ne prosijava")
      var width = one(d, "linearDescText").width, mid = 0
      // a row is as wide as the list already, the big card as high as it: one of the two is still to grow
      while (ground(x, d).h < area(x).height - 0.1 || ground(x, d).w < area(x).width - 0.1) {
        inside(x, ground(x, d))
        compare(one(d, "linearDescText").width, width, "tekst se ne rasteže")
        compare(d.width, area(x).width)
        mid++
        wait(16)
      }
      verify(mid > 5, what + ": raste, ne skače: " + mid)
      settled(x, what)
      verify(!backing.visible, what + ": na kraju kao prije, bez podloge")
      compare(one(detail(x), "linearDescText").width, width)
      mouseClick(one(detail(x), "linearBack"))
      verify(!detail(x), what + ": zatvoreno odmah")
      leadsTo(x, from, what)
      var last = followBack(x)
      listBack(x, what)
      var back = shownAll(x.v, origin.objectName === "linearBig" || from.w === Style.space(152) ? "linearBig" : opts && opts.view === "rows" ? "linearRow" : "linearCard")
        .filter(function(c) { return c.modelData.id === id })[0]
      verify(back, what + ": element je tu")
      same(place(x, back), from, 0.5, what + ": isto mjesto")
      nearer(last, full(x), from, what + ": natrag")
      gone(x)
    }

    function test_01_from_the_big_card_and_back() {
      thereAndBack({}, function(x) { return one(x.v, "linearBig") }, "velika kartica")
    }
    function test_02_from_a_small_card_and_back() {
      thereAndBack({}, function(x) { return shownAll(x.v, "linearCard")[2] }, "mala kartica")
    }
    function test_03_from_a_row_and_back() {
      thereAndBack({ view: "rows" }, function(x) { return shownAll(x.v, "linearRow")[3] }, "redak")
    }
    function test_04_a_task_that_is_gone_only_fades() {
      var x = setup()
      var c = shownAll(x.v, "linearCard")[1], id = c.modelData.id
      mouseClick(c, 60, c.height / 2)
      settled(x, "otvoreno")
      root.news(x.s, root.five.filter(function(t) { return t.id !== id }))
      var g = closing(x)
      verify(g, "blijedi")
      same(ground(x, g), full(x), 0.1, "ne seli se")
      wait(120)
      verify(g.opacity > 0.01 && g.opacity < 0.99, "na pola: " + g.opacity)
      same(ground(x, g), full(x), 0.1, "ne seli se ni poslije")
      compare(g.modelData.title, "Zadatak broj " + id.slice(2), "još piše što je bilo")
      listBack(x, "nestao")
      gone(x)
    }
    function test_05_an_element_scrolled_out_of_view_only_fades() {
      var x = setup({ list: root.many })
      var c = shownAll(x.v, "linearCard")[0]
      mouseClick(c, 60, c.height / 2)
      settled(x, "otvoreno")
      list(x).contentY = list(x).contentHeight - list(x).height
      verify(list(x).contentY > c.height, "pomaknuto")
      mouseClick(one(detail(x), "linearBack"))
      wait(100)
      var g = closing(x)
      verify(g)
      same(ground(x, g), full(x), 0.1, "ne ide nikamo")
      verify(g.opacity > 0.01 && g.opacity < 0.99, "blijedi: " + g.opacity)
      listBack(x, "odskrolano")
      gone(x)
    }
    function test_06_from_the_board_it_only_fades() {
      var x = setup({ view: "board" })
      var c = shownAll(x.v, "boardCard")[1]
      mouseClick(c, c.width / 2, c.height - 6)
      var d = detail(x)
      verify(d)
      same(ground(x, d), full(x), 0.1, "bez rasta")
      compare(d.opacity, 0)
      wait(100)
      verify(d.opacity > 0.01 && d.opacity < 0.99, "dolazi: " + d.opacity)
      same(ground(x, d), full(x), 0.1, "bez rasta i usput")
      tryVerify(function() { return d.opacity === 1 }, 2000)
      mouseClick(one(d, "linearBack"))
      wait(100)
      var g = closing(x)
      verify(g)
      same(ground(x, g), full(x), 0.1, "bez smanjivanja")
      verify(g.opacity > 0.01 && g.opacity < 0.99, "odlazi: " + g.opacity)
      tryVerify(function() { return !closing(x) }, 2000)
      compare(find(x.v, "linearBoard")[0].opacity, 1)
      gone(x)
    }
    function test_07_reduced_motion_has_the_end_at_once() {
      Style.reduceMotion = true
      var x = setup()
      var c = shownAll(x.v, "linearCard")[1]
      mouseClick(c, 60, c.height / 2)
      var d = detail(x)
      same(ground(x, d), full(x), 0.1, "odmah")
      compare(d.opacity, 1)
      compare(one(d, "linearDesc").opacity, 1)
      compare(list(x).parent.opacity, 0)
      compare(shownAll(x.v, "linearBig").length, 0)
      mouseClick(one(d, "linearBack"))
      verify(!detail(x))
      verify(!closing(x), "bez puta natrag")
      compare(list(x).parent.opacity, 1)
      compare(one(x.v, "linearBig").opacity, 1)
      gone(x)
    }
    function test_08_a_double_click_leaves_nothing_broken() {
      var x = setup()
      ;[function() { return shownAll(x.v, "linearCard")[1] }, function() { return one(x.v, "linearBig") }].forEach(function(pick) {
        var c = pick()
        var p = c.mapToItem(root, c.width / 2, c.height / 2), id = c.modelData.id
        mouseClick(root, p.x, p.y)
        wait(30)
        mouseClick(root, p.x, p.y)
        settled(x, "dvoklik " + id)
        compare(detail(x).modelData.id, id)
        compare(shownAll(x.v, "linearDetail").length, 1)
        mouseClick(one(detail(x), "linearBack"))
        listBack(x, "poslije dvoklika " + id)
      })
      gone(x)
    }
    function test_09_closed_in_the_middle_and_opened_again() {
      var x = setup()
      var c = shownAll(x.v, "linearCard")[1], from = place(x, c)
      mouseClick(c, 60, c.height / 2)
      wait(90)
      var d = detail(x), mid = ground(x, d)
      verify(mid.w > from.w + 1 && mid.w < area(x).width - 1, "usred rasta: " + mid.w)
      mouseClick(one(d, "linearBack"))
      var g = closing(x)
      verify(g, "natrag istim putem")
      same(ground(x, g), mid, 2, "od ondje gdje je bila")
      wait(30)
      x.s.linearDetailOpen(root.five[2])  // the same task again, while it goes back
      settled(x, "opet isti")
      mouseClick(one(detail(x), "linearBack"))
      wait(60)
      x.s.linearDetailOpen(root.five[3])  // another one
      compare(shownAll(x.v, "linearDetail").length, 1)
      compare(shownAll(x.v, "linearClosing").length, 0)
      compare(detail(x).modelData.id, "H-4")
      settled(x, "drugi")
      x.s.linearDetailClose()
      listBack(x, "na kraju")
      var again = shownAll(x.v, "linearCard")[1]
      mouseClick(again, 60, again.height / 2)
      same(ground(x, detail(x)), place(x, again), 1, "sljedeće otvaranje je kao prvo")
      settled(x, "sljedeće")
      gone(x)
    }
    function test_10_another_task_while_the_first_still_grows() {
      var x = setup()
      var c = shownAll(x.v, "linearCard")[1]
      mouseClick(c, 60, c.height / 2)
      wait(60)
      x.s.linearDetailOpen(root.five[4])
      compare(shownAll(x.v, "linearDetail").length, 1)
      compare(detail(x).modelData.id, "H-5")
      compare(list(x).parent.opacity, 0, "popis ne bljesne između dvaju zadataka")
      settled(x, "drugi usred puta")
      mouseClick(one(detail(x), "linearBack"))
      listBack(x, "natrag")
      mouseClick(c, 60, c.height / 2)  // opened from its card, so it goes back there
      settled(x, "s kartice")
      mouseClick(one(detail(x), "linearBack"))
      var other = shownAll(x.v, "linearCard")[3], from = place(x, other)
      // another card while the first one is still on its way back, as soon as that one no longer lies over it
      tryVerify(function() { var g = closing(x); if (!g) return false; var b = ground(x, g); return b.y + b.h < from.y + from.h / 2 }, 1000, "karta se makne s drugoga")
      mouseClick(other, 60, other.height / 2)
      same(ground(x, detail(x)), from, 1, "raste iz drugog")
      compare(shownAll(x.v, "linearClosing").length, 0)
      settled(x, "klik usred povratka")
      gone(x)
    }
    function test_11_the_whole_overview_closed_in_the_middle() {
      var x = setup()
      var c = shownAll(x.v, "linearCard")[1]
      mouseClick(c, 60, c.height / 2)
      wait(60)
      x.v.open = false
      same(ground(x, detail(x)), full(x), 0.1, "ništa na pola")
      x.s.linearDetailClose()
      verify(!closing(x))
      x.v.open = true
      wait(40)
      listBack(x, "opet otvoren")
      mouseClick(c, 60, c.height / 2)
      wait(60)
      mouseClick(one(detail(x), "linearBack"))
      wait(40)
      verify(closing(x))
      x.v.open = false
      verify(!closing(x), "povratak se prekida")
      x.v.open = true
      listBack(x, "poslije prekinutog povratka")
      gone(x)
    }
    function test_12_a_click_on_the_card_on_its_way_back_opens_nothing_under_it() {
      var x = setup({ view: "rows" })
      var row = shownAll(x.v, "linearRow")[3]
      mouseClick(row, 60, row.height / 2)
      settled(x, "otvoreno")
      mouseClick(one(detail(x), "linearBack"))
      wait(30)
      var g = closing(x)
      verify(g)
      var b = ground(x, g)
      mouseClick(area(x), b.x + b.w / 2, b.y + b.h / 2)
      compare(x.s.linearDetailId, "", "ništa se ne otvara kroz karticu")
      listBack(x, "poslije klika")
      mouseClick(row, 60, row.height / 2)
      compare(x.s.linearDetailId, row.modelData.id, "odmah nakon pokreta red opet prima klik")
      settled(x, "opet")
      gone(x)
    }
    function test_13_the_same_after_a_way_cut_short_and_without_motion() {
      var x = setup()
      var c = shownAll(x.v, "linearCard")[1]
      mouseClick(c, 60, c.height / 2)
      wait(90)
      mouseClick(one(detail(x), "linearBack"))  // turned back half way
      wait(30)
      var b = ground(x, closing(x))
      mouseClick(area(x), b.x + b.w / 2, b.y + b.h / 2)
      compare(x.s.linearDetailId, "", "ni usred prekinutog puta")
      listBack(x, "poslije prekida")
      Style.reduceMotion = true
      mouseClick(c, 60, c.height / 2)
      mouseClick(one(detail(x), "linearBack"))
      var other = shownAll(x.v, "linearCard")[2]
      mouseClick(other, 60, other.height / 2)
      compare(x.s.linearDetailId, other.modelData.id, "bez pokreta ništa ne čuva klik")
      gone(x)
    }
  }
}
