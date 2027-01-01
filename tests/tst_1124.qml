import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Running.js" as R
import "../src/Lines.js" as L
import "../src/CardLook.js" as C
import "izvor.js" as Izvor

// 1.124.0: Linije, kartica na prelazak mišem dok agent radi. Čisti model, pa pravi Service, Island i Lines.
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
    var src = Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
  }

  function job(n, over) {
    return Object.assign({ key: "cc:" + n, app: "terminal", name: "Claude", avatar: "", text: "posao " + n, since: Date.now() - 60000 * n, said: "",
      steps: null, doing: "", agents: null, testing: null, branch: "", repo: "", pids: [], tx: "" }, over || {})
  }
  function pr(n, over) {
    return Object.assign({ key: "pr:u" + n, app: "news", kind: "prwait", url: "https://github.com/damir/otok/pull/" + n, title: "PR #" + n,
      text: "Gumb " + n, branch: "damir/x" + n, since: Date.now() - 1000 }, over || {})
  }
  function workRows(n) {
    var out = []
    for (var i = 1; i <= n; i++) out.push({ kind: "work", jobs: [job(i)] })
    return out
  }

  TestCase {
    name: "Model1124"
    function test_0_to_many_jobs() {
      ;[0, 1, 2, 5, 6, 2, 0].forEach(function(n) {
        var m = R.model(workRows(n), [], null)
        compare(m.items.length, Math.min(4, n))
        compare(m.hidden, Math.max(0, n - 4))
      })
    }
    function test_pull_request_only_by_branch_and_repository() {
      var rows = function(j) { return [{ kind: "work", jobs: [j] }, { kind: "prwait", jobs: [pr(7)] }] }
      var link = function(over) { var m = R.model(rows(job(1, over)), [], null); return [m.items.length, !!m.items[0].pr] }
      compare(link({ branch: "damir/x7", repo: "damir/otok" }), [1, true])
      compare(link({ branch: "damir/x7", repo: "Damir/Otok" }), [1, true])
      compare(link({ branch: "damir/x7", repo: "karlo/otok" }), [2, false], "druga repo, ista grana")
      compare(link({ branch: "damir/drugo", repo: "damir/otok" }), [2, false])
      compare(link({ branch: "damir/x7" }), [2, false], "repozitorij nije poznat")
      compare(link({}), [2, false])
      var own = R.model(rows(job(1)), [], null).items[1]
      compare(own.job, null)
      compare(own.pr.number, "7")
    }
    function test_the_default_branch_links_nothing() {
      ;["main", "master"].forEach(function(b) {
        var m = R.model([{ kind: "work", jobs: [job(1, { branch: b, repo: "damir/otok" })] }, { kind: "prwait", jobs: [pr(7, { branch: b })] }], [], null)
        compare(m.items.length, 2, b)
        compare(m.items[0].pr, null, b)
      })
    }
    function test_without_a_known_end_the_train_does_not_pretend_to_be_nearly_there() {
      var flow = L.layout(R.model(workRows(1), [], null).items[0], 0, 500, null)
      compare(flow.train, 250)
      var items = R.model([{ kind: "work", jobs: [job(1, { testing: { since: 0, expect: 0 } })] }], [], null).items
      var test = L.layout(items[0], 0, 500, null)
      compare(test.train, test.tunnel[0], "na ulazu u tunel")
    }
    function test_checks_of_the_open_list_and_failed_first() {
      var rows = workRows(5).concat([{ kind: "prfail", jobs: [pr(3, { kind: "prfail" })] }])
      var m = R.model(rows, [{ url: pr(3).url, done: 3, total: 5 }], null)
      compare(m.items[0].pr.number, "3", "pali PR nije skriven")
      compare([m.items[0].pr.check, m.items[0].pr.done, m.items[0].pr.total], ["fail", 3, 5])
      compare(m.hidden, 2)
    }
    function test_the_one_under_the_mouse_is_first() {
      var rows = workRows(6)
      rows.unshift(Object.assign({ big: true }, rows.splice(5, 1)[0]))
      compare(R.model(rows, [], null).items[0].id, "cc:6")
    }
    function test_without_steps_no_stations_and_no_percent() {
      var l = L.layout(R.model(workRows(1), [], null).items[0], 0, 500, null)
      compare(l.mode, "flow")
      compare(l.stations.length, 0)
      compare(l.tunnel, null)
    }
    function test_steps_and_too_many_of_them() {
      var item = function(n, of) { return R.model([{ kind: "work", jobs: [job(1, { steps: { n: n, of: of, text: "t" } })] }], [], null).items[0] }
      var l = L.layout(item(2, 5), 0, 600, null)
      compare(l.mode, "steps")
      compare(l.stations.length, 5)
      compare(l.train, 200)
      var many = L.layout(item(13, 40), 0, 410, null)
      compare(many.mode, "bar")
      compare(many.stations.length, 0)
      compare(many.train, 130)
    }
    function test_testing_percent_never_reaches_the_end() {
      compare(R.testPercent({ since: 0, expect: 0 }, 1000000), null)
      var p = R.testPercent({ since: 0, expect: 10 }, 1000000000)
      verify(p < 100 && p >= 90, "" + p)
      compare(R.testPercent(null, 5), null)
    }
    function test_a_line_keeps_its_color() {
      var items = R.model(workRows(3), [], null).items
      var first = C.paint({}, items)
      var second = C.paint(first, items.slice(1))
      compare(second[items[1].id], first[items[1].id])
      compare(second[items[2].id], first[items[2].id])
      verify(first[items[0].id] !== first[items[1].id])
    }
  }

  TestCase {
    name: "Linije1124"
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
    function lines(o) { return all(o.island, "runLine").sort(function(a, b) { return a.mapToItem(o.island, 0, 0).y - b.mapToItem(o.island, 0, 0).y }) }
    function ids(o) { return lines(o).map(function(l) { return l.itemId }) }
    function hover(item) { mouseMove(item, 40, 10); mouseMove(item, 42, 10) }

    function init() { failOnWarning(/MiniFace\.qml.*TypeError/) }
    function test_01_one_job_is_a_line_on_a_wide_card() {
      var o = open([job(1, { text: "otok popup", steps: { n: 2, of: 5, text: "Skratiti popup agenta" }, doing: "write" })])
      compare(findByName(o.island, "islandPill").width, 540)
      compare(lines(o).length, 1)
      compare(all(o.island, "runStation").length, 5)
      compare(findByName(o.island, "runName").text, "otok popup")
      compare(findByName(o.island, "runLabel").text, "Skratiti popup agenta · 2/5")
      compare(findByName(o.island, "rowTitle"), null, "nema starog retka posla")
      done(o)
    }
    function test_02_jobs_come_and_go_while_open() {
      var o = open([job(1)])
      ;[2, 5, 6, 2, 1].forEach(function(n) {
        var l = []
        for (var i = 1; i <= n; i++) l.push(job(i))
        o.svc.active = l
        var more = function() { var m = findByName(o.island, "runMore"); return m ? m.text : "" }
        tryVerify(function() { return lines(o).length === Math.min(4, n) && more() === (n > 4 ? "+" + (n - 4) : "") }, 1500, "linija za " + n)
      })
      o.svc.active = []
      o.svc.closeEmpty()  // as the reading of watch.py does
      tryVerify(function() { return !o.svc.shown }, 1500, "bez posla se zatvara")
      done(o)
    }
    function test_03_a_step_arrives_and_finishes_while_open() {
      var o = open([job(1)])
      compare(all(o.island, "runStation").length, 0)
      compare(findByName(o.island, "runLabel"), null, "bez koraka nema natpisa ni postotka")
      o.svc.active = [job(1, { steps: { n: 1, of: 3, text: "Prvi" } })]
      tryVerify(function() { return all(o.island, "runStation").length === 3 }, 1500)
      o.svc.active = [job(1, { steps: { n: 3, of: 3, text: "Treći" } })]
      tryVerify(function() { return findByName(o.island, "runLabel").text === "Treći · 3/3" }, 1500)
      o.svc.active = [job(1)]
      tryVerify(function() { return all(o.island, "runStation").length === 0 }, 1500)
      done(o)
    }
    function test_04_testing_has_a_tunnel_and_a_percent_under_100() {
      var o = open([job(1, { testing: { since: Date.now() - 3600000, expect: 10 } })])
      verify(!!findByName(o.island, "runTunnel"))
      var words = findByName(o.island, "runLabel").text
      verify(/^testovi 9\d %$/.test(words), words)
      done(o)
    }
    function test_05_the_mouse_dims_the_others_and_shows_the_full_name() {
      var long_ = "otok 1.123.0 kraći popup s jako dugim nazivom koji nikako ne stane u jedan redak na kartici od 540"
      var o = open([job(1, { text: long_, steps: { n: 2, of: 5, text: "Skratiti" }, doing: "write" }), job(2)])
      var name = findByName(o.island, "runName")
      verify(name.truncated)
      compare(findByName(o.island, "runTip"), null)
      hover(lines(o)[0])
      tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000)
      compare(findByName(o.island, "runTipTitle").text, long_)
      verify(findByName(o.island, "runTipMeta").text.indexOf("2/5 · piše · 1 min") === 0, findByName(o.island, "runTipMeta").text)
      tryVerify(function() { return lines(o)[1].opacity < 0.5 }, 1000)
      compare(lines(o)[0].opacity, 1)
      var tip = findByName(o.island, "runTip"), box = findByName(o.island, "runLines")
      var at = tip.mapToItem(box, 0, 0)
      verify(at.x >= 0 && at.y >= 0 && at.x + tip.width <= box.width && at.y + tip.height <= box.height + 1, "oblačić je u kartici")
      done(o)
    }
    function test_06_the_job_under_the_mouse_goes() {
      var o = open([job(1), job(2), job(3)])
      hover(lines(o)[2])
      tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000)
      var gone = ids(o)[2]
      o.svc.active = o.svc.active.filter(function(j) { return j.key !== gone })
      tryVerify(function() { return lines(o).length === 2 }, 1500)
      wait(600)
      var tip = findByName(o.island, "runTip"), box = findByName(o.island, "runLines")
      verify(!tip || findByName(o.island, "runTipTitle").text !== "posao " + gone.split(":")[1], "nema oblačića nestalog posla")
      verify(box.picked !== gone)
      verify(lines(o).every(function(l) { return l.opacity === 1 === (box.picked === "" || l.itemId === box.picked) }), "istaknuta je samo linija pod mišem")
      done(o)
    }
    function test_07_a_click_opens_the_right_job_after_a_change_of_order() {
      var o = open([job(1), job(2), job(3)])
      o.svc.active = [job(3), job(2)]
      tryVerify(function() { return lines(o).length === 2 }, 1500)
      wait(800)
      lines(o).forEach(function(l) {
        o.svc.opened = []
        mouseClick(l, 40, 10)
        compare(o.svc.opened, [l.itemId])
      })
      done(o)
    }
    function test_08_a_line_that_just_moved_takes_no_click() {
      var o = open([job(1), job(2)])
      o.svc.active = [job(2)]
      tryVerify(function() { return lines(o).length === 1 }, 1500)
      mouseClick(lines(o)[0], 40, 10)
      compare(o.svc.opened, [])
      done(o)
    }
    function test_09_the_pull_request_is_the_last_station_and_opens_itself() {
      var o = open([job(1, { branch: "damir/x7", repo: "damir/otok" })], [pr(7)],
        function(s) { s.openPrs = [{ url: pr(7).url, done: 3, total: 5 }] })
      compare(lines(o).length, 1)
      var station = findByName(o.island, "runPr")
      compare(findByName(o.island, "runPrText").text, "PR #7 · 3/5")
      compare(all(o.island, "runDot").length, 5)
      mouseClick(station)
      compare(o.svc.opened, ["pr:u7"])
      o.svc.opened = []
      mouseClick(lines(o)[0], 40, 10)
      compare(o.svc.opened, ["cc:1"])
      done(o)
    }
    function test_10_a_pull_request_of_no_job_has_its_own_line() {
      var o = open([job(1)], [pr(7, { kind: "prfail" })])
      compare(lines(o).length, 2)
      o.svc.opened = []
      var own = lines(o).find(function(l) { return l.itemId === "pr:u7" })
      mouseClick(own, 40, 10)
      compare(o.svc.opened, ["pr:u7"])
      done(o)
    }
    function test_11_music_alone_opens_nothing_and_goes_with_a_job() {
      var svc = loadRealService()
      svc.demoMusic = { trackTitle: "Noćna vožnja", trackArtist: "Mirna Luka", trackArtUrl: "", isPlaying: true }
      svc.look({ id: "music" }, "T")
      compare(svc.shown, null)
      svc.destroy()
      var o = open([job(1)], [], function(s) { s.demoMusic = { trackTitle: "Noćna vožnja", trackArtist: "Mirna Luka", trackArtUrl: "", isPlaying: true } })
      compare(findByName(o.island, "runSong").text, "Noćna vožnja")
      o.svc.demoMusic = null
      tryVerify(function() { return !findByName(o.island, "runSong") }, 1000)
      done(o)
    }
    function test_12_a_question_stays_a_row_above_the_lines() {
      var ask = { key: "cc:q", kind: "need", app: "terminal", name: "Claude", avatar: "", text: "Nastavljam?", ask: "Nastavljam?", said: "", since: Date.now(), pids: [], tx: "" }
      var o = open([job(1)], [], function(s) { s.rawWait = [ask]; s.applyWait() })
      verify(!!findByName(o.island, "rowTitle"))
      compare(lines(o).length, 1)
      done(o)
    }
    function test_13_nothing_moves_when_the_card_is_closed() {
      var o = open([job(1)])
      var box = findByName(o.island, "runLines")
      verify(box.moving)
      o.island.out = false
      verify(!box.moving)
      done(o)
    }
    function test_15_a_full_conversation_says_so_and_a_job_can_be_held_by_the_clock() {
      var o = open([job(1, { load: 85 }), job(2, { load: 20 })])
      compare(all(o.island, "runLoad").map(function(t) { return t.text }), ["85 %"])
      var line = lines(o)[0], pin = findByName(line, "runPin")
      compare(pin.opacity, 0, "dok miš nije na liniji")
      hover(line)
      tryVerify(function() { return pin.opacity === 1 }, 1000)
      mouseMove(pin, pin.width / 2, pin.height / 2)
      wait(100)
      compare(pin.opacity, 1, "ne treperi na samom gumbu")
      mouseClick(pin)
      compare(o.svc.pinKey, line.itemId)
      compare(o.svc.opened, [], "prikvačivanje ne otvara razgovor")
      done(o)
    }
    function perm() {
      return { key: "cc:s:5:i1", kind: "need", app: "claude", name: "Claude", avatar: "", text: "Bash", ask: "Smijem?", since: Date.now(), pids: [], tx: "",
        to: "ask:i1", options: ["Dozvoli", "Odbij"], answers: true,
        perm: { kind: "bash", text: "rm -rf x", rows: ["rm -rf x"], lines: "", fits: true, why: "", limit: 8, long: "x", id: "i1" } }
    }
    function openAsk(svc) {
      svc.look(svc.person(svc.wait[0]), "T"); svc.at = "T"
      var island = loadIsland(svc); island.height = 1080
      tryVerify(function() { return island.up }, 2000); island.out = true; wait(900)
      return { svc: svc, island: island }
    }
    function cardW(o) { return findByName(o.island, "islandPill").width }
    function centre(item) { return item.mapToItem(root, item.width / 2, item.height / 2) }
    function test_16_a_job_that_arrives_moves_nothing_of_a_permission() {
      var svc = loadRealService(); svc.rawWait = [perm()]; svc.applyWait()
      var o = openAsk(svc)
      compare(cardW(o), 400)
      var allow = findByName(o.island, "permAllow"), at = centre(allow)
      svc.active = [job(1)]; wait(900)
      compare(lines(o).length, 1, "posao je linija ispod dozvole")
      compare(cardW(o), 400)
      compare(centre(findByName(o.island, "permAllow")), at, "gumb stoji gdje je bio")
      compare(svc.picks, ({}))
      svc.active = []; wait(900)
      compare(cardW(o), 400)
      compare(centre(findByName(o.island, "permAllow")), at)
      done(o)
    }
    function test_17_a_permission_that_arrives_into_the_lines_takes_no_click_at_once() {
      var o = open([job(1)])
      compare(cardW(o), 540)
      var at = lines(o)[0].mapToItem(root, 60, 40)
      o.svc.movedAt = 0
      o.svc.rawWait = [perm()]; o.svc.applyWait()
      tryVerify(function() { return !!findByName(o.island, "rowTitle") }, 1000)
      verify(o.svc.movedAt > 0)
      mouseClick(root, at.x, at.y)
      compare(o.svc.opened, [])
      compare(o.svc.picks, ({}))
      tryVerify(function() { return Math.abs(cardW(o) - 400) < 1 }, 2000)
      o.svc.movedAt = 0
      o.svc.rawWait = []; o.svc.applyWait()
      tryVerify(function() { return Math.abs(cardW(o) - 540) < 1 }, 2000)
      verify(o.svc.movedAt > 0, "i kad pitanje ode")
      done(o)
    }
    function test_18_a_long_question_keeps_its_600_with_lines() {
      var long_ = "Ispis naloga reže zadnji stupac kad je naziv artikla dugačak. ".repeat(9)
      var ask = { key: "cc:q", kind: "need", app: "terminal", name: "Claude", avatar: "", text: "Pitanje", ask: long_, said: "", to: "x", options: ["A", "B"], since: Date.now(), pids: [], tx: "" }
      var svc = loadRealService(); svc.rawWait = [ask]; svc.applyWait(); svc.active = [job(1)]
      var o = openAsk(svc)
      compare(cardW(o), 600)
      compare(lines(o).length, 1)
      done(o)
    }
    // The mouse rests on a place, something changes, and a click within 400 ms opens nothing; a moment later it does.
    function shift(jobs, which, change) {
      var o = open(jobs)
      var l = lines(o)[which], at = l.mapToItem(root, 60, which ? 4 : 40)
      mouseMove(root, at.x, at.y); wait(100)
      var moved = o.island.linesMovedAt
      change(o.svc); wait(120)
      verify(o.island.linesMovedAt > moved, "pomak je zabilježen")
      o.svc.opened = []
      mouseClick(root, at.x, at.y)
      compare(o.svc.opened, [])
      wait(800)  // the lines slide for a moment, and the click counts 400 ms after
      mouseClick(lines(o)[0], 60, 10)
      compare(o.svc.opened, [lines(o)[0].itemId])
      done(o)
    }
    function test_19_a_job_that_arrives_moves_the_lines() { shift([job(1)], 0, function(s) { s.active = [job(1), job(2)] }) }
    function test_20_a_job_that_goes_moves_the_lines() { shift([job(1), job(2)], 1, function(s) { s.active = [job(1)] }) }
    function test_21_steps_and_helpers_that_arrive_move_the_lines() {
      shift([job(1), job(2), job(3)], 1, function(s) {
        s.active = [job(1, { steps: { n: 1, of: 3, text: "t" }, agents: { n: 2, done: 0, text: "" } }), job(2), job(3)] })
    }
    function test_22_a_pull_request_under_the_mouse_takes_no_click_at_once() {
      var o = open([job(1, { branch: "damir/x7", repo: "damir/otok" })])
      var at = lines(o)[0].mapToItem(root, lines(o)[0].width - 28, lines(o)[0].mid)
      mouseMove(root, at.x, at.y); wait(100)
      o.svc.movedAt = 0
      o.svc.prs = [pr(7)]; wait(120)
      mouseClick(root, at.x, at.y)
      compare(o.svc.opened, [])
      done(o)
    }
    function test_23_music_that_arrives_comes_under_the_lines_and_moves_none() {
      var o = open([job(1), job(2)])
      var places = function() { return lines(o).map(function(l) { return l.mapToItem(root, 0, 0).y }).join() }
      var was = places()
      o.svc.demoMusic = { trackTitle: "Pjesma", trackArtist: "A", trackArtUrl: "", isPlaying: true }
      tryVerify(function() { return !!findByName(o.island, "runSong") }, 1000)
      wait(500)
      compare(places(), was)
      done(o)
    }
    // The mouse travels, it does not jump: every few pixels the line under it is told.
    function path(from, to) {
      for (var i = 1, n = Math.ceil(Math.abs(to.y - from.y) / 4); i <= n; i++) mouseMove(root, to.x, from.y + (to.y - from.y) * i / n)
    }
    function away(o) {
      mouseMove(root, root.width - 5, root.height - 5)
      tryVerify(function() { return findByName(o.island, "runLines").picked === "" && !findByName(o.island, "runTip") }, 1000)
    }
    function test_24_from_above_the_click_opens_the_line_under_the_mouse_and_no_bubble_takes_it() {
      ;[2, 3, 4].forEach(function(n) {
        var jobs = []
        for (var i = 1; i <= n; i++) jobs.push(job(i, { said: i % 2 ? "Gotovo, sve prolazi." : "" }))
        var o = open(jobs), box = findByName(o.island, "runLines")
        for (var target = 0; target < n; target++) {
          ;[0, 500].forEach(function(rest) {
            var ls = lines(o), id = ls[target].itemId, say = "linija " + target + " od " + n + ", " + rest
            var top = ls[0].mapToItem(root, 200, -30), p = ls[target].mapToItem(root, 200, 30)
            mouseMove(root, top.x, top.y)
            path(top, p)
            if (rest) wait(rest)
            compare(box.picked, id, say)
            o.svc.opened = []
            mouseClick(root, p.x, p.y)
            compare(o.svc.opened, [id], say)
            away(o)
          })
        }
        done(o)
      })
    }
    function test_25_the_bubble_waits_for_the_mouse_to_rest_and_then_follows_at_once() {
      var o = open([job(1), job(2), job(3)]), box = findByName(o.island, "runLines")
      var ls = lines(o), p = ls[0].mapToItem(root, 200, 30)
      for (var i = 0; i < 6; i++) { mouseMove(root, p.x + i * 3, p.y); wait(100) }
      compare(box.picked, ls[0].itemId, "isticanje ide odmah")
      compare(findByName(o.island, "runTip"), null, "miš se još miče")
      wait(400)
      var tip = findByName(o.island, "runTip")
      verify(!!tip)
      verify(tip.mapToItem(box, 0, 0).y >= ls[0].mapToItem(box, 0, 0).y + ls[0].height, "ne pokriva svoju liniju")
      var q = ls[1].mapToItem(root, 200, 30)
      mouseMove(root, q.x, q.y)
      compare(box.picked, ls[1].itemId)
      compare(findByName(o.island, "runTipTitle").text, "posao 2", "otvoreni se zamijeni odmah")
      done(o)
    }
    function test_27_the_arrow_in_the_name_row_opens_its_line() {
      var o = open([job(1), job(2)])
      var line = lines(o)[1], open_ = findByName(line, "runOpen")
      compare(open_.opacity, 0)
      hover(line)
      tryVerify(function() { return open_.opacity === 1 }, 1000)
      compare(findByName(o.island, "runTipOpen"), null, "u oblačiću nema strelice")
      var a = open_.mapToItem(root, open_.width / 2, open_.height / 2)
      mouseMove(root, a.x, a.y)
      compare(open_.opacity, 1)
      mouseClick(root, a.x, a.y)
      compare(o.svc.opened, [line.itemId])
      done(o)
    }
    function test_28_the_station_and_the_arrow_of_a_pull_request_open_it() {
      var o = open([job(1, { branch: "damir/x7", repo: "damir/otok" })], [pr(7)], function(s) { s.openPrs = [{ url: pr(7).url, done: 3, total: 5 }] })
      var box = findByName(o.island, "runLines")
      ;["runPr", "runPrOpen"].forEach(function(name) {
        var it = findByName(o.island, name), c = it.mapToItem(root, it.width / 2, it.height / 2)
        mouseMove(root, c.x, c.y); mouseMove(root, c.x + 1, c.y)
        wait(500)
        compare(box.picked, "pr:u7", name)
        compare(findByName(o.island, "runTipTitle").text, "PR #7", name)
        o.svc.opened = []
        mouseClick(root, c.x, c.y)
        compare(o.svc.opened, ["pr:u7"], name)
        away(o)
      })
      done(o)
    }
    function test_29_a_job_under_a_permission_leaves_its_buttons_working() {
      var svc = loadRealService(); svc.rawWait = [perm()]; svc.applyWait(); svc.active = [job(1)]
      var o = openAsk(svc)
      wait(700)
      var allow = findByName(o.island, "permAllow"), at = centre(allow)
      svc.movedAt = 0
      svc.active = [job(1, { steps: { n: 1, of: 3, text: "t" } }), job(2)]; wait(500)
      compare(centre(findByName(o.island, "permAllow")), at)
      compare(svc.movedAt, 0, "ništa od dozvole nije pomaknuto")
      mouseClick(root, at.x, at.y)
      verify(Object.keys(svc.picks).length > 0, "Dozvoli radi")
      done(o)
    }
    function test_26_the_last_words_of_the_job_are_in_the_bubble() {
      var words = "Gotovo je, a testovi prolaze. ".repeat(12)
      var o = open([job(1, { said: words }), job(2)])
      hover(lines(o)[0])
      tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000)
      var said = findByName(o.island, "runTipSaid")
      compare(said.text, words)
      compare(said.lineCount, 2)
      verify(said.truncated)
      mouseMove(root, root.width - 5, root.height - 5)
      tryVerify(function() { return !findByName(o.island, "runTip") }, 1000)
      hover(lines(o)[1])
      tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000)
      compare(findByName(o.island, "runTipSaid"), null, "samo kad postoji")
      done(o)
    }
    // The bubble of the last line makes the card longer; with the mouse on it it closes, and what stands under the lines comes
    // up under the mouse.
    function test_30_what_stands_under_the_lines_takes_no_click_as_it_comes_up_under_the_mouse() {
      var q = function(n) { return { key: "cc:q" + n, kind: "need", app: "terminal", name: "Claude", avatar: "", text: "P", ask: "Nastavljam " + n + "?", said: "", since: Date.now() - n, pids: [], tx: "" } }
      var o = open([job(1, { said: "Gotovo, sve prolazi, pogledaj ispis i javi se kad stigneš pa idemo dalje." })], [], function(s) { s.rawWait = [q(1), q(2)]; s.applyWait() })
      var chip = function() { return findByName(o.island, "allRead") }
      var at = centre(chip()), p = lines(o)[0].mapToItem(root, 200, 30)
      mouseMove(root, p.x, p.y); mouseMove(root, p.x + 1, p.y)
      tryVerify(function() { return !!findByName(o.island, "runTip") && centre(chip()).y > at.y + 20 }, 1500, "oblačić je produljio karticu")
      mouseMove(root, at.x, at.y)
      tryVerify(function() { return Math.abs(centre(chip()).y - at.y) < 1 }, 1000, "čip je došao pod miš")
      mouseClick(root, at.x, at.y)
      compare(o.svc.wait.length, 2)
      wait(500)
      mouseClick(root, at.x, at.y)
      tryVerify(function() { return o.svc.wait.length === 0 }, 1000, "poslije klik radi")
      done(o)
    }
    function test_14_the_left_click_is_as_before() {
      var o = open([job(1)])
      o.svc.toggleList("T", false)
      tryVerify(function() { return o.island.listed && !o.svc.looking }, 2000)
      compare(all(o.island, "runLine").length, 0)
      done(o)
    }
  }
}
