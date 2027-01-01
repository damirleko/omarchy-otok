import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.127.0: the card the mouse on the small island opens takes the look chosen in the settings, also while it is open and
// somebody works. The real Service and Island.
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
  function jobs(n) { var l = []; for (var i = 1; i <= n; i++) l.push(job(i)); return l }

  readonly property var looks: ["lines", "orbits", "climb"]
  readonly property var files: ({ lines: "Lines", orbits: "Orbits", climb: "Climb" })

  TestCase {
    name: "Zamjena1125"
    when: windowShown

    function init() { failOnWarning(/TypeError|ReferenceError|Binding loop/) }
    function open(list, prs, over) {
      var svc = loadRealService()
      svc.active = list
      svc.prs = prs || []
      if (over) over(svc)
      svc.look(list.length ? svc.person(list[0]) : { job: svc.prs[0] }, "T")
      verify(!!svc.shown, "the card is open")
      svc.at = "T"
      var island = loadIsland(svc)
      island.height = 1080
      tryVerify(function() { return island.up }, 2000)
      island.out = true  // the mock window never says it is on screen
      wait(800)  // it has settled, so a click counts
      return { svc: svc, island: island }
    }
    function done(o) { mouseMove(root, root.width - 5, root.height - 5); o.island.destroy(); o.svc.destroy() }
    function view(o) { return findByName(o.island, "runLines") }
    function isLook(o, name) { return String(view(o)).indexOf(root.files[name] + "_QMLTYPE") === 0 }
    function lines(o) { return all(o.island, "runLine") }
    function ids(o) { return lines(o).map(function(l) { return l.itemId }).sort() }
    function choose(o, name) { o.svc.setCardLook(name); wait(800) }
    function centre(item) { return item.mapToItem(root, item.width / 2, item.height / 2) }
    function click(o, p) { o.svc.opened = []; mouseMove(root, p.x, p.y); mouseClick(root, p.x, p.y); return o.svc.opened }
    function name(l) { var n = findByName(l, "runName"); return n.mapToItem(root, Math.min(20, n.width / 2), n.height / 2) }

    function test_01_every_value_loads_its_look_and_an_unknown_one_lines() {
      var o = open(jobs(2))
      verify(isLook(o, "lines"), String(view(o)))
      ;["orbits", "climb", "lines"].forEach(function(n) {
        choose(o, n)
        compare(all(o.island, "runLines").length, 1, "one look at a time, " + n)
        verify(isLook(o, n), n + ": " + view(o))
        compare(view(o).parent.height, view(o).height, "the card takes its height, " + n)
        compare(findByName(o.island, "islandPill").width, 540)
      })
      ;["neon", "pulse", ""].forEach(function(bad) {
        choose(o, "orbits")
        o.svc.cardLook = bad  // past the setter, which would clean it
        wait(100)
        verify(isLook(o, "lines"), bad + ": " + view(o))
      })
      done(o)
    }
    function test_02_the_card_opens_in_the_chosen_look() {
      root.looks.forEach(function(n) {
        var o = open(jobs(2), [], function(s) { s.setCardLook(n) })
        verify(isLook(o, n), n + ": " + view(o))
        done(o)
      })
    }
    function test_03_another_look_while_open_keeps_nothing_of_the_old_one() {
      var o = open(jobs(3))
      var was = view(o)
      mouseMove(root, name(lines(o)[0]).x, name(lines(o)[0]).y)
      tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000)
      verify(was.picked !== "")
      root.looks.concat(root.looks).forEach(function(n) {
        mouseMove(root, root.width - 5, root.height - 5)
        choose(o, n)
        compare(view(o).picked, "", "the mouse is away: nothing is held, " + n)
        compare(findByName(o.island, "runTip"), null, n)
        compare(ids(o), ["cc:1", "cc:2", "cc:3"])
        compare(view(o).parent.height, view(o).height, n)
      })
      done(o)
    }
    function test_04_the_same_jobs_and_the_same_keys_of_a_click_in_every_look() {
      var o = open([job(1, { branch: "damir/x7", repo: "damir/otok" }), job(2)], [pr(7), pr(8, { kind: "prfail" })])
      root.looks.forEach(function(n) {
        choose(o, n)
        compare(ids(o), ["cc:1", "cc:2", "pr:u8"], n)
        lines(o).forEach(function(l) {
          compare(click(o, name(l)), [l.itemId], n + " " + l.itemId)
          mouseMove(root, root.width - 5, root.height - 5); wait(250)
        })
        var flags = []
        lines(o).forEach(function(l) { var f = findByName(l, "runPr"); if (f) flags.push({ id: l.itemId, item: f }) })
        var own = flags.find(function(f) { return f.id === "cc:1" })
        verify(!!own, "the pull request of the job, " + n)
        compare(click(o, centre(own.item)), ["pr:u7"], n)
        mouseMove(root, root.width - 5, root.height - 5); wait(250)
      })
      done(o)
    }
    function test_05_jobs_come_and_go_in_every_look() {
      var o = open(jobs(1))
      var more = function() { var m = findByName(o.island, "runMore"); return m ? m.text : "" }
      root.looks.forEach(function(n) {
        o.svc.active = jobs(1)
        choose(o, n)
        ;[1, 5, 6, 0, 2, 1].forEach(function(count) {
          o.svc.active = jobs(count)
          tryVerify(function() {
            return lines(o).length === Math.min(4, count) && more() === (count > 4 ? "+" + (count - 4) : "")
          }, 1500, n + " " + count)
          if (count) verify(isLook(o, n), n + " " + count + ": " + view(o))
        })
      })
      done(o)
    }
    function test_06_no_click_right_after_another_look() {
      var o = open(jobs(3))
      root.looks.slice(1).concat(["lines"]).forEach(function(n) {
        o.svc.setCardLook(n)
        wait(60)
        compare(click(o, name(lines(o)[0])), [], n)
        mouseMove(root, root.width - 5, root.height - 5); wait(800)
        var l = lines(o)[0]
        compare(click(o, name(l)), [l.itemId], n)
        mouseMove(root, root.width - 5, root.height - 5); wait(250)
      })
      done(o)
    }
    function test_07_a_permission_or_question_keeps_its_place_in_every_look() {
      var ask = { key: "cc:s:5:i1", kind: "need", app: "claude", name: "Claude", avatar: "", text: "Bash", ask: "Smijem?", since: Date.now(), pids: [], tx: "",
        to: "ask:i1", options: ["Dozvoli", "Odbij"], answers: true,
        perm: { kind: "bash", text: "rm -rf x", rows: ["rm -rf x"], lines: "", fits: true, why: "", limit: 8, long: "x", id: "i1" } }
      var svc = loadRealService(); svc.rawWait = [ask]; svc.applyWait(); svc.active = [job(1)]
      svc.look(svc.person(svc.wait[0]), "T"); svc.at = "T"
      var island = loadIsland(svc); island.height = 1080
      tryVerify(function() { return island.up }, 2000); island.out = true; wait(900)
      var o = { svc: svc, island: island }
      var allow = findByName(island, "permAllow"), at = centre(allow)
      root.looks.slice(1).concat(["lines"]).forEach(function(n) {
        svc.movedAt = 0
        choose(o, n)
        verify(isLook(o, n), n)
        compare(findByName(island, "islandPill").width, 400, n)
        compare(centre(findByName(island, "permAllow")), at, n)
        compare(svc.movedAt, 0, "the buttons did not move, " + n)
      })
      o.svc.setCardLook("climb")
      wait(60)
      mouseClick(root, at.x, at.y)
      verify(Object.keys(svc.picks).length > 0, "Allow works at once")
      done(o)
    }
  }
}
