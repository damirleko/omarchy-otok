import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.83.0: a click on a task shows its details in place of Linear's list (the big card spread over it, the height of the list): the description,
// how many comments, the pictures and one picture over the card; Linear opens with the round button only. The real Service under the real Overview.
Item {
  id: root
  width: 1000
  height: 900

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}")
      .replace("function linearOpen(task) {", "property var openedIds: []\n  function linearOpen(task) {\n    openedIds = openedIds.concat([task.id])").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
  }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function one(item, name) { var r = find(item, name).filter(function(x) { return x.visible }); return r.length ? r[0] : null }
  function shownAll(item, name) { return find(item, name).filter(function(x) { return x.visible }) }

  readonly property var stateList: [
    { id: "s-back", name: "Backlog", type: "backlog", color: "#bec2c8" }, { id: "s-todo", name: "Todo", type: "unstarted", color: "#e2e2e2" },
    { id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" }, { id: "s-rev", name: "In Review", type: "started", color: "#0f783c" },
    { id: "s-done", name: "Done", type: "completed", color: "#5e6ad2" }]
  function task(n, o) {
    return Object.assign({ id: "H-" + n, number: n, title: "Zadatak broj " + n, url: "https://linear.app/horvind/issue/H-" + n + "/zadatak", team: "H", teamId: "T1", state: "started", stateId: "s-prog",
      stateName: "In Progress", priority: 3, updated: 1, pr: null }, o || {})
  }
  function pic(i) { return "/tmp/x/.cache/otok/linear/" + ("0000000000000000000000000000000" + i).slice(-32) + ".png" }
  function news(s, list, details) {
    s.takeNews({ linear: { issues: list, at: Date.now(), why: "", states: { T1: root.stateList }, ops: [], details: details || {} } })
  }
  function sent(x) { return x.n.writes.filter(function(w) { return w.indexOf("linear ") === 0 }) }

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: true } }
  function setup(list, opts) {
    opts = opts || {}
    var s = service()
    s.listKind = "linear"
    if (opts.rows) s.linearView = "rows"
    news(s, list, opts.details)
    var v = overviewComp.createObject(root, { otok: s, rows: [] })
    var n = s.data.find(function(o) { return o && o.command && String(o.command[o.command.length - 1]).endsWith("news.py") })
    n.running = true
    return { s: s, v: v, n: n }
  }
  function gone(x) { x.v.destroy(); x.s.destroy() }
  readonly property var five: [task(1, { priority: 1 }), task(2), task(3), task(4), task(5)]

  TestCase {
    name: "Detalji183"
    when: windowShown
    function init() { Style.reduceMotion = true }
    function click(item, dx, dy) { mouseClick(item, dx === undefined ? item.width / 2 : dx, dy === undefined ? item.height / 2 : dy); wait(80) }
    function area(x) { return find(x.v, "prsArea")[0] }
    function detail(x) { return one(x.v, "linearDetail") }
    function listFaded(x) { return find(x.v, "prsList")[0].parent.opacity === 0 }

    function test_01_the_big_card_opens_its_details_over_the_list_at_the_same_height_and_back_returns_the_list() {
      var x = setup(root.five)
      wait(100)
      var h = area(x).height
      verify(h > 126, "lista od 5 je viša od najmanje " + h)
      verify(!detail(x))
      click(one(x.v, "linearBig"), 100, 60)
      verify(detail(x), "detalji su otvoreni")
      compare(detail(x).modelData.id, "H-1")
      compare(sent(x), ["linear detail H-1\n"], "news.py se pita jednom, točno ovim retkom")
      compare(area(x).height, h, "visina pregleda ista")
      compare(detail(x).width, area(x).width, "kartica preko cijelog popisa")
      verify(listFaded(x), "popis se ne vidi")
      verify(!one(x.v, "linearBig"), "velika kartica popisa je u detaljima")
      compare(x.s.openedIds.length, 0, "Linear se ne otvara")
      click(one(detail(x), "linearBack"))
      verify(!detail(x))
      verify(!listFaded(x))
      verify(one(x.v, "linearBig"))
      compare(x.s.linearDetailId, "")
      gone(x)
    }
    function test_02_a_small_card_and_a_row_open_their_own_task() {
      var x = setup(root.five)
      wait(100)
      var small = shownAll(x.v, "linearCard")
      verify(small.length >= 2)
      var id = small[1].modelData.id
      verify(id !== "H-1")
      click(small[1])
      compare(detail(x).modelData.id, id)
      gone(x)
      x = setup(root.five, { rows: true })
      wait(100)
      var rows = shownAll(x.v, "linearRow")
      click(rows[2], 120, rows[2].height / 2)
      compare(detail(x).modelData.id, rows[2].modelData.id)
      compare(sent(x), ["linear detail " + rows[2].modelData.id + "\n"])
      gone(x)
    }
    function test_03_the_description_while_read_read_empty_failed_and_long() {
      var x = setup(root.five)
      wait(100)
      click(one(x.v, "linearBig"), 100, 60)
      var d = detail(x)
      compare(one(d, "linearDescText").text, "…", "dok se čita")
      verify(!one(d, "linearComments"), "broja komentara još nema")
      news(x.s, root.five, { "H-1": { desc: "", comments: 0, more: false, pics: [], picsAll: 0, why: "", busy: false } })
      compare(one(d, "linearDescText").text, "Bez opisa")
      news(x.s, root.five, { "H-1": { desc: "", comments: 0, more: false, pics: [], picsAll: 0, why: "network", busy: false } })
      compare(one(d, "linearDescText").text, "Opis se ne da pročitati")
      news(x.s, root.five, { "H-1": { desc: "a < b & c > d <b>x</b>", comments: 2, more: false, pics: [], picsAll: 0, why: "", busy: false } })
      compare(one(d, "linearDescText").text, "a < b & c > d <b>x</b>", "običan tekst, bez oznaka")
      compare(one(d, "linearDescText").textFormat, Text.PlainText)
      verify(!one(d, "linearDescBar"), "kratak opis nema kotačić")
      var long = []
      for (var i = 0; i < 40; i++) long.push("Redak opisa broj " + i)
      news(x.s, root.five, { "H-1": { desc: long.join("\n"), comments: 2, more: false, pics: [], picsAll: 0, why: "", busy: false } })
      wait(50)
      verify(one(d, "linearDescBar"), "dug opis ima kotačić")
      var f = one(d, "linearDesc")
      verify(f.height > 0 && f.y + f.height <= d.height - 40, "opis ne ulazi u donji red")
      gone(x)
    }
    function test_04_how_many_comments() {
      var x = setup(root.five, { details: { "H-1": { desc: "o", comments: 2, more: false, pics: [], picsAll: 0 }, "H-2": { desc: "o", comments: 50, more: true, pics: [], picsAll: 0 },
        "H-3": { desc: "o", comments: 0, more: false, pics: [], picsAll: 0 } } })
      wait(100)
      x.s.linearDetailOpen(root.five[0]); wait(50)
      compare(one(detail(x), "linearCommentsN").text, "2")
      x.s.linearDetailOpen(root.five[1]); wait(50)
      compare(one(detail(x), "linearCommentsN").text, "50+")
      x.s.linearDetailOpen(root.five[2]); wait(50)
      verify(!one(detail(x), "linearComments"), "bez komentara nema znaka")
      gone(x)
    }
    function test_05_three_pictures_then_plus_n_and_one_over_the_card_goes_round() {
      var x = setup(root.five, { details: { "H-1": { desc: "o", comments: 0, more: false, pics: [1, 2, 3, 4, 5].map(pic), picsAll: 5 } } })
      wait(100)
      x.s.linearDetailOpen(root.five[0]); wait(50)
      var d = detail(x)
      compare(shownAll(d, "linearPic").length, 3)
      verify(one(d, "linearPicsMore"))
      verify(!one(d, "linearPicView"))
      click(shownAll(d, "linearPic")[1])
      verify(one(d, "linearPicView"))
      compare(one(d, "linearPicCount").text, "2/5")
      verify(String(one(d, "linearPicImage").source).indexOf(pic(2)) > 0)
      click(one(d, "linearPicNext")); compare(one(d, "linearPicCount").text, "3/5")
      click(one(d, "linearPicBack")); verify(!one(d, "linearPicView"))
      click(one(d, "linearPicsMore")); compare(one(d, "linearPicCount").text, "4/5", "+2 otvara četvrtu")
      click(one(d, "linearPicNext")); click(one(d, "linearPicNext")); compare(one(d, "linearPicCount").text, "1/5", "iza zadnje prva")
      click(one(d, "linearPicPrev")); compare(one(d, "linearPicCount").text, "5/5", "ispred prve zadnja")
      verify(!!detail(x), "preglednik ne zatvara detalje")
      click(one(d, "linearPicPrev")); compare(one(d, "linearPicCount").text, "4/5")
      news(x.s, root.five, { "H-1": { desc: "o", comments: 0, more: false, pics: [1, 2].map(pic), picsAll: 2 } })
      wait(50)
      verify(!one(d, "linearPicView"), "slike koje više nema: natrag na detalje")
      compare(shownAll(d, "linearPic").length, 2)
      gone(x)
    }
    function test_06_only_pictures_from_its_own_folder_and_without_more_than_three_no_plus() {
      var x = setup(root.five, { details: { "H-1": { desc: "o", comments: 0, more: false, picsAll: 4,
        pics: [pic(1), "/tmp/x/.cache/otok/linear/../../../etc/x.png", "/home/damir/slika.png", "https://evil.example/p.png", pic(2)] } } })
      wait(100)
      x.s.linearDetailOpen(root.five[0]); wait(50)
      compare(x.s.linearDetails["H-1"].pics, [pic(1), pic(2)])
      compare(shownAll(detail(x), "linearPic").length, 2)
      verify(!one(detail(x), "linearPicsMore"))
      gone(x)
    }
    function test_07_the_round_button_opens_linear_and_the_state_still_changes_from_the_details() {
      var x = setup(root.five)
      wait(100)
      x.s.linearDetailOpen(root.five[2]); wait(50)
      var d = detail(x)
      click(find(d, "linearOpenButtonMouse")[0], 5, 5)
      compare(x.s.openedIds, ["H-3"])
      x.s.linearDetailOpen(root.five[2]); wait(50)
      d = detail(x)
      var ma = one(d, "linearState").mouseArea
      mouseMove(ma, ma.width / 2, ma.height / 2)
      click(ma)
      var choices = shownAll(x.v, "pickChoice")
      compare(choices.length, 5)
      click(choices[1])
      var w = sent(x).filter(function(l) { return l.indexOf("linear set ") === 0 })
      compare(w.length, 1)
      compare(JSON.parse(w[0].slice(11)).id, "H-3")
      compare(JSON.parse(w[0].slice(11)).to, "s-todo")
      gone(x)
    }
    function test_08_the_details_go_with_the_task_and_with_the_overview() {
      var x = setup(root.five)
      wait(100)
      x.s.linearDetailOpen(root.five[1]); wait(50)
      verify(detail(x))
      news(x.s, root.five.filter(function(t) { return t.id !== "H-2" }))
      wait(50)
      verify(!detail(x), "zadatak je otišao s popisa: popis se vraća")
      verify(!listFaded(x))
      news(x.s, root.five)
      verify(!detail(x), "kad se vrati, detalji se ne otvaraju sami")
      x.s.linearDetailOpen(root.five[0]); wait(50)
      x.s.shown = { k: "all", jobs: [] }
      compare(x.s.linearDetailId, "H-1")
      x.s.shown = null
      compare(x.s.linearDetailId, "", "zatvoren pregled se otvara s popisom")
      x.s.linearDetailOpen({ id: "nonsense" })
      compare(x.s.linearDetailId, "")
      gone(x)
    }
    function test_09_the_bubble_of_the_big_card_stays_inside_it_and_off_the_signs_above() {
      var x = setup([task(1, { title: "Zadatak", stateName: "Todo" }), task(2)])
      wait(100)
      var big = one(x.v, "linearBig")
      mouseMove(big, big.width / 2, big.height / 2 + 3); wait(50)
      mouseMove(big, big.width / 2 + 2, big.height / 2 + 3); wait(600)
      var tip = find(x.v, "rowTip")[0]
      verify(tip.visible && tip.opacity > 0, "oblačić je tu")
      var top = big.mapToItem(x.v, 0, 0).y
      verify(tip.y >= top && tip.y + tip.height <= top + big.height, "unutar kartice: " + tip.y + " " + top)
      var small = shownAll(x.v, "linearCard")[0]
      mouseMove(small, 40, small.height / 2); wait(50)
      mouseMove(small, 42, small.height / 2); wait(600)
      verify(tip.y + tip.height <= small.mapToItem(x.v, 0, 0).y, "mala kartica ga ima iznad, kao prije")
      gone(x)
    }
  }
}
