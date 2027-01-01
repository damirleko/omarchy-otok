import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.125.0: Uspon, izgled kartice na prelazak mišem. Pravi Service i Island, u kojem Loader umjesto Lines.qml uzme Climb.qml.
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
    svc.demo = true  // nikad prava obavijest ni otvaranje prozora
    return svc
  }
  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1920, height: 1080 })
  function loadIsland(svc) {
    testOtok = svc
    var src = Izvor.strict(read("Island.qml"), "Island.qml").replace("sourceComponent: Lines {", "sourceComponent: Climb {").text
    src = src.replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
    src = Izvor.strict(src, "Island.qml").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
  }

  function job(n, over) {
    return Object.assign({ key: "cc:" + n, app: "terminal", name: "Claude", avatar: "", text: "posao " + n, since: Date.now() - 60000 * n, said: "",
      steps: null, doing: "", agents: null, testing: null, branch: "", repo: "", pids: [], tx: "" }, over || {})
  }
  function climber(n, over) { return job(n, Object.assign({ steps: { n: 2, of: 5, text: "Skratiti popup agenta" }, doing: "write" }, over || {})) }
  function pr(n, over) {
    return Object.assign({ key: "pr:u" + n, app: "news", kind: "prwait", url: "https://github.com/damir/otok/pull/" + n, title: "PR #" + n,
      text: "Gumb " + n, branch: "damir/x" + n, since: Date.now() - 1000 }, over || {})
  }
  readonly property var checks: [{ url: "https://github.com/damir/otok/pull/117", done: 3, total: 5 }]
  readonly property var tune: ({ trackTitle: "Noćna vožnja s vrlo dugim nazivom koji ne stane ni u pola kartice od 540", trackArtist: "Mirna Luka", trackArtUrl: "", isPlaying: true })
  // The five things of the sketch: a job on a mountain with its pull request, a testing one, one that walks and a pull request of its own.
  function five() {
    return { jobs: [climber(12, { text: "otok popup", branch: "damir/x117", repo: "damir/otok", agents: { n: 2, done: 1, text: "" } }),
      job(7, { text: "lhub", testing: { since: Date.now() - 400000, expect: 600 } }), job(4, { text: "h-102", app: "amp" })], prs: [pr(117), pr(5, { kind: "prfail" })] }
  }

  TestCase {
    name: "Uspon1125"
    when: windowShown

    function open(jobs, prs, over) {
      var svc = loadRealService()
      svc.active = jobs
      svc.prs = prs || []
      if (over) over(svc)
      var line = jobs.length ? svc.person(jobs[0]) : { job: svc.prs[0] }
      svc.look(line, "T")
      verify(!!svc.shown, "kartica je otvorena")
      svc.at = "T"
      var island = loadIsland(svc)
      island.height = 1080
      tryVerify(function() { return island.up }, 2000)
      island.out = true  // the mock window never says it is on screen
      wait(800)  // it has settled, so a click counts
      return { svc: svc, island: island }
    }
    function done(o) { mouseMove(root, root.width - 5, root.height - 5); o.island.destroy(); o.svc.destroy() }
    function box(o) { return findByName(o.island, "runLines") }
    function spots(o) { return all(o.island, "runLine") }
    function spotOf(o, id) { return spots(o).find(function(s) { return s.itemId === id }) }
    // A place of the thing that only it owns: its own words.
    function at(item) { var n = findByName(item, "runName"); return n.mapToItem(root, Math.min(20, n.width / 2), n.height / 2) }
    function click(p) { mouseMove(root, p.x, p.y); mouseClick(root, p.x, p.y) }
    function settle(o) { mouseMove(root, root.width - 5, root.height - 5); wait(900) }

    // Nothing written overlaps anything else written, and all of it is inside the card.
    function texts(item, out) {
      var found = out || []
      if (!item || !item.visible || item.opacity === 0 || item.objectName === "runTip") return found
      if (item.text !== undefined && item.font !== undefined && item.text !== "" && item.width > 0) found.push(item)
      var kids = item.children || []
      for (var i = 0; i < kids.length; i++) texts(kids[i], found)
      return found
    }
    function checkLayout(o, say) {
      var b = box(o), list = texts(b).map(function(t) {
        var p = t.mapToItem(b, 0, 0), w = Math.min(t.width, t.implicitWidth)
        return { x: p.x, y: p.y, w: w, h: t.height, text: t.text }
      })
      list.forEach(function(a, i) {
        verify(a.x >= 0 && a.y >= 0 && a.x + a.w <= b.width + 0.5 && a.y + a.h <= b.height + 0.5, say + " izvan kartice: " + a.text + " " + JSON.stringify(a))
        list.slice(i + 1).forEach(function(c) {
          verify(a.x + a.w <= c.x + 0.5 || c.x + c.w <= a.x + 0.5 || a.y + a.h <= c.y + 0.5 || c.y + c.h <= a.y + 0.5, say + " preklapa: " + a.text + " / " + c.text)
        })
      })
    }

    function init() { failOnWarning(/(MiniFace|Climb)\.qml.*(TypeError|ReferenceError|Binding loop)/) }

    function test_01_one_job_climbs_with_camps_and_words() {
      var o = open([climber(1, { text: "otok popup" })])
      compare(findByName(o.island, "islandPill").width, 540)
      compare(all(o.island, "runStation").length, 5)
      compare(all(o.island, "runStation").filter(function(s) { return s.passed }).length, 1)
      compare(findByName(o.island, "runName").text, "otok popup")
      verify(findByName(o.island, "runLabel").text.indexOf("Skratiti popup agenta") > 0)
      compare(findByName(o.island, "runTime").text, "2/5 · 1 min")
      verify(!!findByName(o.island, "runTrain"))
      compare(findByName(o.island, "runPrText"), null)
      checkLayout(o, "jedan")
      done(o)
    }
    function test_02_none_one_many_and_back_while_open() {
      var o = open([climber(1)])
      ;[2, 5, 6, 2, 1].forEach(function(n) {
        var l = []
        for (var i = 1; i <= n; i++) l.push(i % 2 ? climber(i) : job(i))
        o.svc.active = l
        var more = function() { var m = findByName(o.island, "runMore"); return m ? m.text : "" }
        tryVerify(function() { return spots(o).length === Math.min(4, n) && more() === (n > 4 ? "+" + (n - 4) : "") }, 1500, "stvari za " + n)
        wait(50)
        checkLayout(o, "od " + n)
      })
      o.svc.active = []
      o.svc.closeEmpty()  // as the reading of watch.py does
      tryVerify(function() { return !o.svc.shown }, 1500, "bez posla se zatvara")
      done(o)
    }
    function test_03_without_steps_it_walks_and_tests_without_estimate_show_no_progress() {
      var o = open([job(1), job(2, { testing: { since: Date.now() - 5000, expect: 0 } })])
      compare(all(o.island, "runStation").length, 0)
      compare(findByName(o.island, "runLabel"), null)
      spots(o).forEach(function(s) { verify(!s.mount); compare(s.progress, 0) })
      compare(findByName(spotOf(o, "cc:2"), "runTime").text, "testovi · 2 min")
      compare(findByName(spotOf(o, "cc:1"), "runTime").text, "1 min")
      checkLayout(o, "hodaju")
      done(o)
    }
    function test_04_tests_with_an_estimate_climb_by_percent_under_100() {
      var o = open([job(1, { testing: { since: Date.now() - 3600000, expect: 10 } })])
      var s = spots(o)[0]
      verify(s.mount)
      verify(s.progress > 0.9 && s.progress < 1, "" + s.progress)
      verify(/testovi 9\d %$/.test(findByName(o.island, "runLabel").text))
      compare(all(o.island, "runStation").length, 0)
      done(o)
    }
    function test_05_a_step_arrives_and_finishes_under_the_mouse_and_the_click_waits() {
      var o = open([job(1), job(2)])
      var p = at(spotOf(o, "cc:1"))
      mouseMove(root, p.x, p.y); wait(100)
      var before = o.island.linesMovedAt
      o.svc.active = [climber(1), job(2)]; wait(120)
      verify(o.island.linesMovedAt > before, "pomak je zabilježen")
      o.svc.opened = []
      mouseClick(root, p.x, p.y)
      compare(o.svc.opened, [], "odmah nakon pomaka nema klika")
      settle(o)
      click(at(spotOf(o, "cc:1")))
      compare(o.svc.opened, ["cc:1"])
      o.svc.active = [climber(1, { steps: { n: 5, of: 5, text: "Zadnji" } }), job(2)]
      tryVerify(function() { return findByName(o.island, "runTime").text.indexOf("5/5") === 0 }, 1500)
      o.svc.active = [job(2)]; wait(120)
      o.svc.opened = []
      click(at(spots(o)[0]))
      compare(o.svc.opened, [])
      settle(o)
      click(at(spots(o)[0]))
      compare(o.svc.opened, ["cc:2"])
      done(o)
    }
    function test_06_every_job_and_pull_request_opens_itself() {
      var f = five()
      var o = open(f.jobs, f.prs, function(s) { s.openPrs = root.checks })
      compare(spots(o).length, 4)
      compare(all(o.island, "runDot").length, 5)
      spots(o).forEach(function(s) {
        o.svc.opened = []
        click(at(s))
        compare(o.svc.opened, [s.itemId], "posao " + s.itemId)
        settle(o)
      })
      var mine = spotOf(o, "cc:12")
      var flag = findByName(mine, "runPr"), c = flag.mapToItem(root, flag.width / 2, flag.height / 2)
      o.svc.opened = []
      click(c)
      compare(o.svc.opened, ["pr:u117"], "zastava posla")
      settle(o)
      var t = findByName(mine, "runPrText")
      o.svc.opened = []
      click(t.mapToItem(root, t.width / 2, t.height / 2))
      compare(o.svc.opened, ["pr:u117"], "natpis PR-a")
      done(o)
    }
    function test_07_the_bubble_waits_dims_the_others_and_takes_no_click_over_a_neighbour() {
      var jobs = [climber(1, { text: "a" }), climber(2, { text: "b" }), job(3, { text: "c", said: "Gotovo, sve prolazi." })]
      var o = open(jobs)
      var b = box(o), covered = 0
      spots(o).map(function(s) { return s.itemId }).forEach(function(id) {
        var p = at(spotOf(o, id))
        mouseMove(root, p.x, p.y); mouseMove(root, p.x + 1, p.y)
        compare(b.picked, id)
        compare(findByName(o.island, "runTip"), null, "tek nakon 0,3 s")
        tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000)
        tryVerify(function() { return spots(o).every(function(s) { return s.itemId === id ? s.opacity === 1 : s.opacity < 0.5 }) }, 1000)
        var tip = findByName(o.island, "runTip"), r = tip.mapToItem(root, 0, 0)
        var tipAt = tip.mapToItem(b, 0, 0)
        verify(tipAt.x >= 0 && tipAt.y >= 0 && tipAt.x + tip.width <= b.width && tipAt.y + tip.height <= b.height + 0.5, "oblačić u kartici")
        // Over every neighbour under the bubble: the click goes to what is there, not to the bubble.
        spots(o).filter(function(s) { return s.itemId !== id }).forEach(function(other) {
          var q = at(other)
          if (q.x < r.x || q.x > r.x + tip.width || q.y < r.y || q.y > r.y + tip.height) return
          covered++
          o.svc.opened = []
          click(q)
          compare(o.svc.opened, [other.itemId], "ispod oblačića od " + id)
        })
        settle(o)
      })
      verify(covered > 0, "oblačić je barem jednom pokrio susjeda")
      done(o)
    }
    function test_08_long_names_stay_in_the_card_at_every_count_and_width() {
      var long_ = "otok 1.123.0 kraći popup s jako dugim nazivom koji nikako ne stane u jedan redak na kartici"
      var long2 = { n: 2, of: 5, text: long_ }
      ;[1, 2, 4].forEach(function(n) {
        var jobs = []
        for (var i = 1; i <= n; i++) jobs.push(climber(i, { text: long_, steps: long2, load: 95, agents: { n: 4, done: 2, text: "" }, branch: "damir/x" + i, repo: "damir/otok" }))
        var o = open(jobs, jobs.map(function(j, i) { return pr(i + 1) }), function(s) { s.openPrs = [{ url: pr(1).url, done: 8, total: 8 }]; s.demoMusic = root.tune })
        checkLayout(o, n + " planina")
        hoverAll(o, n + " planina pod mišem")
        done(o)
      })
      var walkers = [1, 2, 3, 4].map(function(i) { return job(i, { text: long_, load: 95, branch: "damir/x" + i, repo: "damir/otok" }) })
      var o = open(walkers, walkers.map(function(j, i) { return pr(i + 1) }), function(s) { s.demoMusic = root.tune })
      checkLayout(o, "hodači")
      hoverAll(o, "hodači pod mišem")
      done(o)
      var q = { key: "cc:q", kind: "need", app: "terminal", name: "Claude", avatar: "", text: "Nastavljam?", ask: "Nastavljam?", said: "", since: Date.now(), pids: [], tx: "" }
      var f = five()
      o = open(f.jobs, f.prs, function(s) { s.rawWait = [q]; s.applyWait(); s.openPrs = root.checks })
      compare(box(o).width, 400)
      checkLayout(o, "uska 400")
      done(o)
    }
    function hoverAll(o, say) {
      spots(o).forEach(function(s) {
        var p = at(s)
        mouseMove(root, p.x, p.y); mouseMove(root, p.x + 1, p.y)
        wait(200)
        checkLayout(o, say + " " + s.itemId)
        settle(o)
      })
    }
    function test_09_nothing_moves_when_the_card_is_not_live() {
      var f = five()
      var o = open(f.jobs, f.prs)
      var b = box(o)
      verify(b.moving)
      o.island.out = false
      verify(!b.moving)
      var was = b.phase
      wait(250)
      compare(b.phase, was)
      Style.reduceMotion = true
      o.island.out = true
      verify(!b.moving)
      Style.reduceMotion = false
      done(o)
    }
    function test_10_a_song_that_begins_moves_nothing() {
      var o = open([climber(1), job(2)])
      var places = function() { return spots(o).map(function(s) { var p = at(s); return p.x + ":" + p.y }).join() }
      var was = places()
      o.svc.demoMusic = root.tune
      tryVerify(function() { return !!findByName(o.island, "runSong") }, 1000)
      wait(300)
      compare(places(), was)
      o.svc.demoMusic = null
      tryVerify(function() { return !findByName(o.island, "runSong") }, 1000)
      compare(places(), was)
      done(o)
    }
    function test_11_the_pin_holds_and_does_not_open() {
      var o = open([climber(1), climber(2)])
      var s = spotOf(o, "cc:2"), pin = findByName(s, "runPin"), p = at(s)
      compare(pin.opacity, 0)
      mouseMove(root, p.x, p.y); mouseMove(root, p.x + 1, p.y)
      tryVerify(function() { return pin.opacity === 1 }, 1000)
      click(pin.mapToItem(root, pin.width / 2, pin.height / 2))
      compare(o.svc.pinKey, "cc:2")
      compare(o.svc.opened, [])
      done(o)
    }
  }
}
