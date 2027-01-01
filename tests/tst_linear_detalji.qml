import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.116.0: what only an open task card shows is built when the card is opened, not for every card of the list. The real Service under the real Overview.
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
  function one(item, name) { var r = find(item, name).filter(function(x) { return x.visible }); return r.length ? r[0] : null }

  readonly property var onlyDetails: ["linearBack", "linearComments", "linearDesc", "linearDescBar", "linearPics", "linearGuard", "linearPicView"]
  readonly property var stateList: [{ id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" }]
  function task(n) {
    return { id: "H-" + n, number: n, title: "Zadatak broj " + n, url: "https://linear.app/horvind/issue/H-" + n + "/zadatak", team: "H", teamId: "T1", state: "started", stateId: "s-prog",
      stateName: "In Progress", priority: 3, updated: 1, pr: null }
  }
  function tasks(n) { var l = []; for (var i = 1; i <= n; i++) l.push(task(i)); return l }
  function pic(n) { return "/tmp/x/.cache/otok/linear/" + ("0000000000000000000000000000000" + n).slice(-32) + ".png" }
  function news(s, list, details) { s.takeNews({ linear: { issues: list, at: Date.now(), why: "", states: { T1: root.stateList }, ops: [], details: details || {} } }) }
  function det(desc, comments, pics) { return { desc: desc, comments: comments, more: false, pics: pics.map(pic), picsAll: pics.length, why: "", busy: false } }

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: true } }

  TestCase {
    name: "LinearDetalji"
    when: windowShown
    function init() { Style.reduceMotion = false; Style.durationScale = 1; mouseMove(root, root.width - 2, root.height - 2) }

    function setup(n) {
      var s = root.service()
      s.listKind = "linear"
      root.news(s, root.tasks(n))
      var v = overviewComp.createObject(root, { otok: s, rows: [] })
      wait(100)
      return { s: s, v: v }
    }
    function gone(x) { x.v.destroy(); x.s.destroy() }
    function detail(x) { return one(x.v, "linearDetail") }
    function noDetails(x, what) { root.onlyDetails.forEach(function(name) { compare(find(x.v, name).length, 0, what + ": " + name) }) }

    function test_01_closed_cards_build_none_of_the_details() {
      var x = setup(0)
      noDetails(x, "bez zadataka")
      root.news(x.s, root.tasks(1)); wait(100)
      verify(one(x.v, "linearBig"))
      noDetails(x, "jedan zadatak")
      root.news(x.s, root.tasks(12)); wait(100)
      verify(find(x.v, "linearCard").length + find(x.v, "underTask").length > 1, "ima malih kartica")
      noDetails(x, "više zadataka")
      gone(x)
    }
    function test_02_the_open_card_has_them_at_once_and_lets_them_go_only_when_it_is_closed() {
      var x = setup(5)
      var h = find(x.v, "prsArea")[0].height
      mouseClick(one(x.v, "linearBig"), 100, 60)
      var d = detail(x)
      verify(d)
      compare(d.height, h, "visina je odmah ona popisa")
      verify(one(d, "linearBack")); verify(one(d, "linearDesc"))
      compare(one(d, "linearDescText").text, "…")
      tryVerify(function() { return !one(detail(x), "linearGuard") }, 2000)
      mouseClick(one(detail(x), "linearBack"))
      var c = one(x.v, "linearClosing")
      verify(c && one(c, "linearDesc"), "sadržaj ostaje dok se zatvara")
      tryVerify(function() { return !one(x.v, "linearClosing") }, 2000)
      noDetails(x, "zatvoreno")
      gone(x)
    }
    function test_03_details_arrive_while_the_card_is_open() {
      var x = setup(5)
      x.s.linearDetailOpen(root.task(1))
      tryVerify(function() { return !!detail(x) && !one(detail(x), "linearGuard") }, 2000)
      var d = detail(x)
      verify(!one(d, "linearComments")); verify(!one(d, "linearPics"))
      root.news(x.s, root.tasks(5), { "H-1": root.det("opis", 1, [1]) }); wait(50)
      compare(one(d, "linearDescText").text, "opis")
      compare(one(d, "linearCommentsN").text, "1")
      compare(find(d, "linearPic").length, 1)
      root.news(x.s, root.tasks(5), { "H-1": root.det("opis", 4, [1, 2, 3, 4, 5]) }); wait(50)
      compare(one(d, "linearCommentsN").text, "4")
      compare(find(d, "linearPic").length, 3)
      mouseClick(one(d, "linearPicsMore"))
      compare(one(d, "linearPicCount").text, "4/5")
      root.news(x.s, root.tasks(5), { "H-1": root.det("", 0, []) }); wait(50)
      verify(!one(d, "linearPicView"), "slika više nema"); verify(!one(d, "linearPics")); verify(!one(d, "linearComments"))
      compare(one(d, "linearDescText").text, "Bez opisa")
      root.news(x.s, root.tasks(5), { "H-1": root.det("opet", 2, [1]) }); wait(50)
      compare(one(d, "linearCommentsN").text, "2"); compare(find(d, "linearPic").length, 1)
      gone(x)
    }
    function test_04_the_open_task_leaves_and_the_list_goes_to_none_one_many_and_back() {
      var x = setup(5)
      x.s.linearDetailOpen(root.task(3))
      tryVerify(function() { return !!detail(x) && !one(detail(x), "linearGuard") }, 2000)
      root.news(x.s, root.tasks(2)); wait(30)
      var c = one(x.v, "linearClosing")
      if (c) verify(one(c, "linearDesc"), "sadržaj ostaje dok blijedi")
      tryVerify(function() { return !one(x.v, "linearClosing") && !detail(x) }, 2000)
      noDetails(x, "zadatak nestao")
      ;[0, 1, 5, 0, 5].forEach(function(n) { root.news(x.s, root.tasks(n)); wait(60); noDetails(x, n + " zadataka") })
      mouseClick(one(x.v, "linearBig"), 100, 60)
      verify(detail(x) && one(detail(x), "linearDesc"), "otvara se i nakon toga")
      gone(x)
    }
  }
}
