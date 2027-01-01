import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.96.0: a small card of Linear's writes the whole identifier (H-102); the sign of the pull request stands beside the state, and the titles of all
// small cards start at one x, which moves only for an identifier that needs the room. The real Service under the real Overview.
Item {
  id: root
  width: 1000
  height: 900

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = false
    return s
  }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function one(item, name) { return find(item, name).filter(function(x) { return x.visible })[0] || null }
  function task(id, o) {
    var n = Number(id.split("-")[1])
    return Object.assign({ id: id, number: n, title: "Potrošeni boxevi: nedostaje 214 komada na boxu 578", url: "https://linear.app/horvind/issue/" + id + "/zadatak", team: id.split("-")[0], teamId: "T1",
      state: "started", stateId: "s-prog", stateName: "In Progress", priority: 2, updated: 1, pr: null }, o || {})
  }
  readonly property var pull: ({ url: "https://github.com/o/r/pull/1", kind: "open" })

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: true } }

  TestCase {
    name: "Oznaka196"
    when: windowShown

    // The big card is the first task without a pull request; the tasks with one are only small cards.
    function open(ids) {
      var s = service()
      s.listKind = "linear"
      var list = [task("H-1")].concat(ids.map(function(id) { return task(id, { pr: root.pull }) }))
      s.takeNews({ linear: { issues: list, at: Date.now(), why: "", states: { T1: [{ id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" }] }, ops: [] } })
      var v = overviewComp.createObject(root, { otok: s, rows: [] })
      wait(100)
      return { s: s, v: v, cards: find(v, "linearCard") }
    }
    function gone(x) { x.v.destroy(); x.s.destroy() }
    function box(item, card) { var p = item.mapToItem(card, 0, 0); return { x: p.x, y: p.y, r: p.x + item.width, b: p.y + item.height } }
    function apart(card) {
      var names = ["linearNum", "linearPr", "linearState", "linearTitle"]
      var boxes = names.map(function(n) { var i = one(card, n); verify(i, n); var b = box(i, card); verify(b.x >= 0 && b.y >= 0 && b.r <= card.width && b.b <= card.height, n + " inside the card: " + JSON.stringify(b)); return b })
      for (var a = 0; a < boxes.length; a++) for (var c = a + 1; c < boxes.length; c++) {
        var p = boxes[a], q = boxes[c]
        verify(p.r <= q.x || q.r <= p.x || p.b <= q.y || q.b <= p.y, names[a] + " and " + names[c] + ": " + JSON.stringify(p) + " " + JSON.stringify(q))
      }
    }

    function test_the_whole_identifier_and_the_title_stays_where_it_was() {
      var x = open(["H-102"]), c = x.cards[0]
      compare(one(c, "linearNum").text, "H-102")
      apart(c)
      var t = one(c, "linearTitle")
      compare(t.x, Style.space(50))
      compare(t.width, c.width - Style.space(50) - Style.space(8))
      gone(x)
    }
    function test_the_sign_of_the_pull_request_is_beside_the_state_and_a_click_on_the_state_still_opens_the_strip() {
      var x = open(["H-102"]), c = x.cards[0]
      var pr = box(one(c, "linearPr"), c), st = one(c, "linearState"), sb = box(st, c)
      compare(pr.x, Style.space(28))
      fuzzyCompare((pr.y + pr.b) / 2, (sb.y + sb.b) / 2, 0.5)
      verify(pr.x >= box(st.mouseArea, c).r, "outside the area of the state's click")
      mouseClick(st.mouseArea, st.mouseArea.width / 2, st.mouseArea.height / 2); wait(80)
      verify(one(c, "pickStrip"), "the strip of states opens")
      gone(x)
    }
    function test_a_long_identifier_moves_every_title_and_covers_nothing() {
      var x = open(["DESIGN-123", "H-102"])
      compare(x.cards.length >= 2, true)
      compare(one(x.cards[0], "linearNum").text, "DESIGN-123")
      apart(x.cards[0]); apart(x.cards[1])
      var at = one(x.cards[0], "linearTitle").x
      verify(at > Style.space(50), "the title makes room: " + at)
      compare(one(x.cards[1], "linearTitle").x, at, "one x for all the titles")
      gone(x)
    }
  }
}
