import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.127.0: nothing of a look is cut off or lies over something else, on the card of 540 and of 400 (under a permission). The
// real Service and Island.
Item {
  id: root
  width: 1920
  height: 1080

  function findByName(item, name) { var l = all(item, name); return l.length ? l[0] : null }
  function all(item, name, out) {
    var found = out || []
    if (!item) return found
    if (item.objectName === name && item.visible) found.push(item)
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) all(kids[i], name, found)
    return found
  }
  function read(file) {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../src/" + file), false)
    xhr.send()
    return xhr.responseText
  }
  function loadRealService() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}")
      .replace("function openJob(job) {", "property var opened: []\n  function openJob(job) { opened = opened.concat([job.key]); return;").text
    var svc = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    svc.demo = true  // never a real notification or window
    return svc
  }
  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1920, height: 1080 })
  function loadIsland(svc) {
    testOtok = svc
    var src = Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
  }

  function job(n, over) {
    return Object.assign({ key: "cc:" + n, app: "terminal", name: "Claude", avatar: "", text: "posao " + n, since: Date.now() - 60000 * n, said: "",
      steps: { n: 1, of: 3, text: "korak " + n }, doing: "", agents: null, testing: null, branch: "", repo: "", pids: [], tx: "" }, over || {})
  }
  function pr(n, over) {
    return Object.assign({ key: "pr:u" + n, app: "news", kind: "prwait", url: "https://github.com/damir/otok/pull/" + n, title: "PR #" + n,
      text: "Gumb " + n, branch: "damir/x" + n, since: Date.now() - 1000 }, over || {})
  }
  function jobs(n, over) { var l = []; for (var i = 1; i <= n; i++) l.push(job(i, over)); return l }
  function perm() {
    return { key: "cc:s:5:i1", kind: "need", app: "claude", name: "Claude", avatar: "", text: "Bash", ask: "Smijem?", since: Date.now(), pids: [], tx: "",
      to: "ask:i1", options: ["Dozvoli", "Odbij"], answers: true,
      perm: { kind: "bash", text: "rm -rf x", rows: ["rm -rf x"], lines: "", fits: true, why: "", limit: 8, long: "x", id: "i1" } }
  }
  function box(item) { var p = item.mapToItem(root, 0, 0); return { l: p.x, t: p.y, r: p.x + item.width, b: p.y + item.height } }
  function over(a, b) { return a.l < b.r - 0.5 && b.l < a.r - 0.5 && a.t < b.b - 0.5 && b.t < a.b - 0.5 }
  // The words as they are painted, not the box they may stand in.
  function ink(t) {
    var b = box(t), w = Math.min(t.paintedWidth, t.width)
    var l = t.horizontalAlignment === Text.AlignHCenter ? b.l + (t.width - w) / 2 : b.l
    return { l: l, t: b.t + (t.height - t.paintedHeight) / 2, r: l + w, b: b.t + (t.height + t.paintedHeight) / 2 }
  }

  TestCase {
    name: "Raspored1125"
    when: windowShown

    function init() { failOnWarning(/TypeError|ReferenceError|Binding loop/) }
    function open(look, list, narrow) {
      var svc = loadRealService()
      svc.setCardLook(look)
      svc.active = list
      if (narrow) { svc.rawWait = [root.perm()]; svc.applyWait() }
      svc.look(svc.person(narrow ? svc.wait[0] : list[0]), "T")
      svc.at = "T"
      var island = loadIsland(svc)
      island.height = 1080
      tryVerify(function() { return island.up }, 2000)
      island.out = true
      wait(900)
      compare(findByName(island, "islandPill").width, narrow ? 400 : 540)
      return { svc: svc, island: island }
    }
    function done(o) { mouseMove(root, root.width - 5, root.height - 5); o.island.destroy(); o.svc.destroy() }
    function lines(o) { return all(o.island, "runLine") }
    function shown(item, name) { return all(item, name).filter(function(i) { for (var p = i; p; p = p.parent) if (p.opacity === 0) return false; return true }) }
    // Nothing of one thing lies over another thing of it.
    function apart(line, say) {
      var parts = []
      ;["runName", "runLabel", "runTime", "runLoad"].forEach(function(n) {
        shown(line, n).forEach(function(t) { if (t.text !== "") parts.push({ name: n, at: ink(t) }) })
      })
      ;["runPin", "runOpen"].forEach(function(n) { shown(line, n).forEach(function(i) { parts.push({ name: n, at: box(i) }) }) })
      var train = findByName(line, "runTrain")
      if (train) { var c = train.mapToItem(root, 0, 0); parts.push({ name: "runTrain", at: { l: c.x - 15, t: c.y - 15, r: c.x + 15, b: c.y + 15 } }) }
      for (var i = 0; i < parts.length; i++)
        for (var j = i + 1; j < parts.length; j++)
          verify(!root.over(parts[i].at, parts[j].at), say + ": " + parts[i].name + " over " + parts[j].name + " " + JSON.stringify([parts[i].at, parts[j].at]))
    }

    function test_01_uspon_cuts_no_time_data() {
      return [{ tag: "540, minutes", narrow: false, ago: 12 }, { tag: "400, minutes", narrow: true, ago: 12 },
        { tag: "540, hours", narrow: false, ago: 72 }, { tag: "400, hours", narrow: true, ago: 72 }]
    }
    function test_01_uspon_cuts_no_time(d) {
      var o = open("climb", jobs(4, { load: 91, since: Date.now() - d.ago * 60000, steps: { n: 3, of: 6, text: "korak" } }), d.narrow)
      compare(lines(o).length, 4)
      lines(o).forEach(function(l) {
        var t = findByName(l, "runTime")
        verify(!t.truncated, t.text + " in " + t.width)
        verify(t.text.indexOf("min") > 0, t.text)
        verify(findByName(l, "runLoad").text === "91 %")
        apart(l, "at rest")
      })
      lines(o).forEach(function(l) {
        var p = findByName(l, "runName").mapToItem(root, 10, 5)
        mouseMove(root, p.x, p.y); mouseMove(root, p.x + 1, p.y)
        tryVerify(function() { return shown(l, "runOpen").length === 1 && shown(l, "runOpen")[0].opacity === 1 }, 1000)
        wait(200)
        verify(!findByName(l, "runTime").truncated)
        apart(l, "under the mouse")
      })
      done(o)
    }

    function test_02_orbite_the_name_of_the_sun_stands_data() {
      return [{ tag: "540", narrow: false }, { tag: "400", narrow: true }]
    }
    function test_02_orbite_the_name_of_the_sun_stands(d) {
      var o = open("orbits", [job(1, { topic: "otok 1.127.0 orbite", steps: { n: 3, of: 6, text: "x" }, since: Date.now() - 72 * 60000, load: 85,
        testing: { since: Date.now() - 20000, expect: 60 } })], d.narrow)
      var sun = lines(o)[0], name = findByName(sun, "runName"), facts = findByName(sun, "runTime")
      verify(!!name, "the name is there")
      compare(name.text, "otok 1.127.0 orbite")
      verify(!name.truncated, "whole: " + name.width)
      verify(facts.text.charAt(0) !== "·", facts.text)
      verify(facts.text.indexOf("3/6") >= 0 && facts.text.indexOf("1 h 12 min") >= 0, facts.text)
      verify(!facts.truncated, facts.text)
      var card = box(findByName(o.island, "runLines"))
      ;[name, facts, findByName(sun, "runLoad")].forEach(function(t) { var a = ink(t); verify(a.l >= card.l && a.r <= card.r, t.text) })
      apart(sun, "sun")
      done(o)
    }

    function test_03_orbite_names_take_the_room_there_is_data() {
      return [{ tag: "540", narrow: false }, { tag: "400", narrow: true }]
    }
    function test_03_orbite_names_take_the_room_there_is(d) {
      var names = ["otok 1.123.0 kraći popup", "LHub 0.4.0 tipke", "otok 1.123.0 kraći popup", "LHub 0.4.0 tipke"]
      var o = open("orbits", [1, 2, 3, 4].map(function(i) { return job(i, { topic: names[i - 1] }) }), d.narrow)
      var words = []
      lines(o).forEach(function(l) {
        var n = findByName(l, "runName")
        verify(!n.truncated, n.text + " in " + n.width + ", " + l.itemId)
        shown(l, "runName").concat(shown(l, "runTime"), shown(l, "runLabel")).forEach(function(t) { words.push({ id: l.itemId, text: t.text, at: ink(t) }) })
      })
      var card = box(findByName(o.island, "runLines"))
      words.forEach(function(a) {
        verify(a.at.l >= card.l && a.at.r <= card.r && a.at.b <= card.b, "in the card: " + a.text)
        words.forEach(function(b) { if (a.id !== b.id) verify(!root.over(a.at, b.at), a.text + " over " + b.text) })
      })
      // A click on the far end of a name opens its job.
      lines(o).forEach(function(l) {
        var a = ink(findByName(l, "runName"))
        o.svc.opened = []
        mouseMove(root, a.l + 2, (a.t + a.b) / 2); mouseClick(root, a.l + 2, (a.t + a.b) / 2)
        compare(o.svc.opened, [l.itemId])
        mouseMove(root, root.width - 5, root.height - 5); wait(250)
      })
      done(o)
    }

    function test_04_uspon_the_night_fills_the_card_to_its_edge() {
      var o = open("climb", jobs(2), false)
      var pill = findByName(o.island, "islandPill"), night = findByName(o.island, "runNight")
      tryVerify(function() { var a = night.mapToItem(pill, 0, 0); return Math.abs(a.y - 1) < 0.5 && Math.abs(a.y + night.height - (pill.height - 1)) < 0.5 }, 2000,
        night.mapToItem(pill, 0, 0).y + " " + night.height + " " + pill.height)
      compare(night.mapToItem(pill, 0, 0).x, 1)
      compare(night.width, pill.width - 2)
      o.svc.rawWait = [root.perm()]; o.svc.applyWait()
      tryVerify(function() { return !!findByName(o.island, "rowTitle") && Math.abs(pill.width - 400) < 1 }, 2000)
      wait(900)
      var row = box(findByName(o.island, "rowTitle")), top = night.mapToItem(root, 0, 0).y
      verify(top >= row.b, "under the permission: " + top + " " + row.b)
      var a = night.mapToItem(pill, 0, 0)
      verify(Math.abs(a.y + night.height - (pill.height - 1)) < 0.5, "to the bottom edge: " + (a.y + night.height) + " " + pill.height)
      done(o)
    }

    function test_05_uspon_the_sign_of_amp_stays_in_its_ring() {
      var o = open("climb", [job(1), job(2, { app: "amp", name: "Amp", topic: "h-102", steps: null })], false)
      var l = lines(o).find(function(l) { return l.itemId === "cc:2" })
      var train = findByName(l, "runTrain"), at = train.mapToItem(root, 0, 0), name = findByName(l, "runName")
      verify(ink(name).l >= at.x + 22, "the name keeps clear of the ring and its glow: " + (ink(name).l - at.x))
      var face = findByName(train, "runFace")
      compare(face.color.a, 0, "the face paints nothing over the ring")
      done(o)
    }

    // The bubble of a job, and of its pull request, never lies over the name or the buttons of that job.
    function test_06_uspon_the_bubble_keeps_clear_of_the_job_data() {
      var l = []
      for (var n = 1; n <= 4; n++) [false, true].forEach(function(narrow) {
        [1, 3].forEach(function(step) { l.push({ tag: (narrow ? 400 : 540) + ", " + n + " jobs, step " + step, narrow: narrow, n: n, step: step }) })
      })
      return l
    }
    function test_06_uspon_the_bubble_keeps_clear_of_the_job(d) {
      var long_ = "otok 1.127.0 oblačić uspona s jako dugim nazivom posla koji ide u više redaka"
      var list = [], prs = []
      for (var i = 1; i <= d.n; i++) {
        list.push(job(i, { topic: long_, steps: { n: d.step, of: 3, text: long_ }, said: long_, load: 91, doing: "write",
          agents: { n: 2, done: 1, text: "" }, branch: "damir/x" + i, repo: "damir/otok" }))
        prs.push(pr(i, { text: long_ }))
      }
      var o = open("climb", list, d.narrow)
      o.svc.prs = prs
      o.svc.openPrs = prs.map(function(p) { return { url: p.url, done: 3, total: 5 } })
      wait(900)
      compare(lines(o).length, d.n)
      var card = findByName(o.island, "runLines")
      lines(o).forEach(function(line) {
        [false, true].forEach(function(onPr) {
          var say = line.itemId + (onPr ? " PR" : " job")
          var words = findByName(line, onPr ? "runPrText" : "runName"), a = ink(words)
          verify(!!words, say)
          mouseMove(root, a.l + 2, (a.t + a.b) / 2); mouseMove(root, a.l + 3, (a.t + a.b) / 2)
          tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000, say)
          wait(250)
          compare(card.picked, onPr ? line.pr.key : line.itemId, say)
          var tip = box(findByName(o.island, "runTip")), all_ = box(card)
          verify(tip.l >= all_.l && tip.r <= all_.r && tip.t >= all_.t && tip.b <= all_.b, say + ": in the card " + JSON.stringify([tip, all_]))
          var keep = [{ name: "runName", at: ink(findByName(line, "runName")) }]
          ;(onPr ? ["runPin", "runOpen", "runPrOpen"] : ["runPin", "runOpen"]).forEach(function(n) {
            compare(shown(line, n).length, 1, say + " " + n)
            keep.push({ name: n, at: box(shown(line, n)[0]) })
          })
          keep.forEach(function(k) { verify(!root.over(tip, k.at), say + ": the bubble over " + k.name + " " + JSON.stringify([tip, k.at])) })
          apart(line, say)
          mouseMove(root, root.width - 5, root.height - 5)
          tryVerify(function() { return card.picked === "" }, 1000)
        })
      })
      done(o)
    }
  }
}
