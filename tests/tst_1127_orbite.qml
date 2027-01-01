import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.127.0: Orbite, drugi izgled kartice na prelazak mišem. Pravi Service i Island, s izgledom Orbite
// odabranim u postavkama.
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
    var text = Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(text, root, Qt.resolvedUrl("../src/Island.qml"))
  }

  function job(n, over) {
    return Object.assign({ key: "cc:" + n, app: "terminal", name: "Claude", avatar: "", text: "posao " + n, since: Date.now() - 60000 * n, said: "",
      steps: null, doing: "", agents: null, testing: null, branch: "", repo: "", pids: [], tx: "" }, over || {})
  }
  function pr(n, over) {
    return Object.assign({ key: "pr:u" + n, app: "news", kind: "prwait", url: "https://github.com/damir/otok/pull/" + n, title: "PR #" + n,
      text: "Gumb " + n, branch: "damir/x" + n, since: Date.now() - 1000 }, over || {})
  }
  function jobs(n) { var l = []; for (var i = 1; i <= n; i++) l.push(job(i)); return l }
  readonly property string longName: "otok 1.123.0 kraći popup s jako dugim nazivom koji nikako ne stane u jedan redak na kartici od 540 i još malo preko toga"

  TestCase {
    name: "Orbite1125"
    when: windowShown

    // `looked`: what the mouse on the small island is on, when not the first job.
    function open(list, prs, over, looked) {
      var svc = loadRealService()
      svc.setCardLook("orbits")
      svc.active = list
      svc.prs = prs || []
      if (over) over(svc)
      var line = looked ? { job: looked } : list.length ? svc.person(list[0]) : { job: svc.prs[0] }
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
    function view(o) { return findByName(o.island, "runLines") }
    function nodes(o) { return all(o.island, "runLine") }
    function node(o, id) { return nodes(o).find(function(n) { return n.itemId === id }) }
    // The middle of a node's ring, in the window of the test.
    function ring(n) { return n.mapToItem(root, n.ox, n.oy) }
    function hoverAt(p) { mouseMove(root, p.x, p.y); mouseMove(root, p.x + 1, p.y) }
    function hoverNode(n) { hoverAt(ring(n)) }
    function away(o) {
      mouseMove(root, root.width - 5, root.height - 5)
      tryVerify(function() { return view(o).picked === "" && !findByName(o.island, "runTip") }, 1000)
    }
    function clickAt(o, p) { o.svc.opened = []; mouseClick(root, p.x, p.y); return o.svc.opened }
    // Where the words are, in the card; none may lie over another or leave the card.
    function texts(o) {
      var out = []
      var walk = function(item) {
        if (!item.visible || item.opacity === 0) return
        if (item.hasOwnProperty("elide") && item.text !== "" && item.width > 0) {
          var w = item.elide !== Text.ElideNone && item.wrapMode === Text.NoWrap ? Math.min(item.width, item.implicitWidth) : Math.min(item.width, item.contentWidth)
          var x = item.horizontalAlignment === Text.AlignHCenter ? (item.width - w) / 2 : 0
          var p = item.mapToItem(view(o), x, 0)
          out.push({ text: item.text, x: p.x, y: p.y, w: w, h: item.height })
        }
        var kids = item.children || []
        for (var i = 0; i < kids.length; i++) walk(kids[i])
      }
      walk(view(o))
      return out
    }
    function check_words(o, say) {
      var box = view(o), t = texts(o)
      verify(t.length > 0, say)
      t.forEach(function(a) {
        verify(a.x >= -0.5 && a.y >= -0.5 && a.x + a.w <= box.width + 0.5 && a.y + a.h <= box.height + 0.5, say + ": izlazi iz kartice: " + a.text)
      })
      for (var i = 0; i < t.length; i++) for (var j = i + 1; j < t.length; j++) {
        var a = t[i], b = t[j]
        verify(a.x + a.w <= b.x + 1 || b.x + b.w <= a.x + 1 || a.y + a.h <= b.y + 1 || b.y + b.h <= a.y + 1, say + ": " + a.text + " preko " + b.text)
      }
    }

    function init() { failOnWarning(/Orbits\.qml|MiniFace\.qml.*TypeError/) }

    function test_01_one_job_is_the_sun() {
      var o = open([job(1, { text: "otok popup", steps: { n: 2, of: 5, text: "Skratiti popup agenta" }, doing: "write" })])
      compare(findByName(o.island, "islandPill").width, 540)
      compare(view(o).height, 300)
      compare(nodes(o).length, 1)
      verify(nodes(o)[0].sun)
      compare(findByName(o.island, "runLabel").text, "Skratiti popup agenta")
      compare(findByName(o.island, "runName").text, "otok popup")
      compare(findByName(o.island, "runTime").text, "2/5 · 1 min")
      compare(findByName(o.island, "runSign").text, "\u{F03EB}")
      compare(findByName(o.island, "rowTitle"), null, "nema starog retka posla")
      done(o)
    }
    function test_02_jobs_come_and_go_while_open() {
      var o = open(jobs(1))
      ;[1, 2, 5, 6, 2, 1].forEach(function(n) {
        o.svc.active = jobs(n)
        var more = function() { var m = findByName(o.island, "runMore"); return m ? m.text : "" }
        tryVerify(function() { return nodes(o).length === Math.min(4, n) && more() === (n > 4 ? "+" + (n - 4) : "") }, 1500, "čvorovi za " + n)
        compare(nodes(o).filter(function(x) { return x.sun }).length, 1)
        compare(view(o).height, 300, "visina se ne mijenja")
      })
      o.svc.active = []
      o.svc.closeEmpty()
      tryVerify(function() { return !o.svc.shown }, 1500, "bez posla se zatvara")
      done(o)
    }
    function test_03_a_planet_keeps_its_seat_when_another_goes() {
      var o = open(jobs(4))
      var seats = function() { var s = {}; nodes(o).forEach(function(n) { s[n.itemId] = [n.x, n.y].join() }); return s }
      var was = seats()
      o.svc.active = jobs(4).filter(function(j) { return j.key !== "cc:3" })
      tryVerify(function() { return nodes(o).length === 3 }, 1500)
      var is = seats()
      Object.keys(is).forEach(function(id) { compare(is[id], was[id], id) })
      done(o)
    }
    function test_04_nothing_that_is_clicked_goes_round() {
      var o = open(jobs(4))
      var spot = function() { return nodes(o).map(function(n) { var p = ring(n); return p.x + "," + p.y }).join(" ") }
      var was = spot(), phase = view(o).phase
      wait(500)
      verify(view(o).phase !== phase, "nešto se ipak giba")
      compare(spot(), was)
      done(o)
    }
    function test_05_every_job_and_pull_request_opens_itself() {
      var o = open([job(1, { branch: "damir/x7", repo: "damir/otok" }), job(2), job(3)], [pr(7), pr(8)])
      compare(nodes(o).length, 4)
      compare(findByName(o.island, "runMore"), null)
      nodes(o).forEach(function(n) {
        var id = n.itemId
        hoverNode(n)
        compare(view(o).picked, id)
        compare(clickAt(o, ring(n)), [id], "sredina " + id)
        var name = findByName(n, "runName") || findByName(n, "runLabel")  // the sun without steps says its name large
        var p = name.mapToItem(root, name.width / 2, name.height / 2)
        hoverAt(p)
        compare(view(o).picked, id)
        compare(clickAt(o, p), [id], "natpis " + id)
        var arrow = findByName(n, "runOpen"), a = arrow.mapToItem(root, arrow.width / 2, arrow.height / 2)
        hoverAt(a)
        compare(arrow.opacity, 1, "strelica " + id)
        compare(clickAt(o, a), [id], "strelica " + id)
        away(o)
      })
      // The pull request of the sun, by its own sign.
      var own = findByName(node(o, "cc:1"), "runPr"), c = own.mapToItem(root, own.width / 2, own.height / 2)
      compare(findByName(own, "runPrText").text, "PR #7")
      hoverAt(c)
      compare(view(o).picked, "pr:u7")
      tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000)
      compare(findByName(o.island, "runTipTitle").text, "PR #7")
      compare(findByName(o.island, "runTipStep").text, "Gumb 7")
      compare(clickAt(o, c), ["pr:u7"])
      done(o)
    }
    function test_06_the_pull_request_of_a_planet_and_a_failed_one_alone() {
      // The mouse came on the failed one alone, so the job with a pull request of its own is a planet.
      var failed = pr(9, { kind: "prfail" })
      var o = open([job(1, { branch: "damir/x7", repo: "damir/otok" })], [pr(7), failed], null, failed)
      var sun = nodes(o).find(function(n) { return n.sun })
      compare(sun.itemId, "pr:u9")
      compare(findByName(sun, "runLabel").text, "PR #9")
      compare(findByName(sun, "runTime").text, "provjere pale")
      compare(clickAt(o, ring(sun)), ["pr:u9"])
      var planet = node(o, "cc:1"), own = findByName(planet, "runPr")
      var c = own.mapToItem(root, own.width / 2, own.height / 2)
      hoverAt(c)
      compare(view(o).picked, "pr:u7")
      compare(planet.opacity, 1)
      compare(clickAt(o, c), ["pr:u7"])
      compare(clickAt(o, ring(planet)), ["cc:1"])
      done(o)
    }
    function test_07_the_checks_of_a_pull_request() {
      var o = open([job(1)], [pr(7)], function(s) { s.openPrs = [{ url: pr(7).url, done: 3, total: 5 }] })
      var planet = node(o, "pr:u7")
      compare(findByName(planet, "runName").text, "PR #7")
      compare(findByName(planet, "runTime").text, "provjere 3/5")
      compare(planet.progress.of, 5)
      compare(planet.progress.done, 3)
      done(o)
    }
    function test_08_the_mouse_dims_the_others_and_shows_all_of_it_after_a_moment() {
      var o = open([job(1, { text: "otok popup", steps: { n: 2, of: 5, text: "Skratiti" }, doing: "write", agents: { n: 2, done: 1, text: "" }, said: "Testovi prolaze." }), job(2)])
      compare(all(o.island, "runMoon").map(function(m) { return m.working }), [false, true])
      hoverNode(node(o, "cc:1"))
      compare(findByName(o.island, "runTip"), null, "tek nakon 0,3 s")
      tryVerify(function() { return node(o, "cc:2").opacity < 0.5 }, 1000)
      tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000)
      compare(findByName(o.island, "runTipTitle").text, "otok popup")
      compare(findByName(o.island, "runTipStep").text, "Skratiti")
      compare(findByName(o.island, "runTipMeta").text, "2/5 · piše · 1 min · podagenti\u00a01/2")
      compare(findByName(o.island, "runTipSaid").text, "Testovi prolaze.")
      compare(findByName(o.island, "runLabel"), null, "sažetak ustupa pojedinostima")
      hoverNode(node(o, "cc:2"))
      compare(findByName(o.island, "runTipTitle").text, "posao 2", "otvoreni se zamijeni odmah")
      away(o)
      done(o)
    }
    function test_09_without_steps_and_without_an_estimate_there_is_no_progress() {
      var o = open([job(1, { testing: { since: Date.now() - 5000, expect: 0 } }), job(2), job(3, { testing: { since: Date.now() - 5000, expect: 0 } })])
      nodes(o).forEach(function(n) { compare([n.progress.of, n.progress.part], [0, 0], n.itemId) })
      texts(o).forEach(function(t) { verify(t.text.indexOf("%") < 0 && t.text.indexOf("/") < 0, t.text) })
      compare(findByName(node(o, "cc:1"), "runLabel").text, "testovi")
      o.svc.active = [job(1, { testing: { since: Date.now() - 3600000, expect: 10 } }), job(2)]
      tryVerify(function() { return /^testovi 9\d %$/.test(findByName(node(o, "cc:1"), "runLabel").text) }, 1500)
      verify(node(o, "cc:1").progress.part > 0.9 && node(o, "cc:1").progress.part < 1)
      done(o)
    }
    function test_10_long_names_stay_in_the_card_and_apart() {
      var long_ = root.longName
      ;[540, 400, 600].forEach(function(wide) {
        var over = { text: long_, steps: { n: 11, of: 12, text: long_ }, doing: "write", agents: { n: 3, done: 1, text: "" }, said: long_, load: 99,
          branch: "damir/x7", repo: "damir/otok" }
        var o = open([job(1, over), job(2, over), job(3, over), job(4, over), job(5), job(6)], [pr(7, { text: long_ })], function(s) {
          s.demoMusic = { trackTitle: long_, trackArtist: long_, trackArtUrl: "", isPlaying: true }
          s.openPrs = [{ url: pr(7).url, done: 3, total: 5 }]
        })
        var box = view(o)
        if (wide !== 540) { box.width = wide; wait(200) }
        check_words(o, "mirno " + wide)
        nodes(o).forEach(function(n) {
          hoverNode(n)
          tryVerify(function() { return !!findByName(o.island, "runTip") }, 1000)
          verify(waitForRendering(box), "složen prije mjerenja")  // the column of the details is laid out only before a frame
          compare(box.picked, n.itemId, wide + "")
          check_words(o, n.itemId + " " + wide)
          away(o)
        })
        done(o)
      })
    }
    // The mouse rests on a place, something changes, and a click within 400 ms opens nothing; later it opens what is picked.
    function shift(list, which, change, prs) {
      var o = open(list, prs)
      var at = ring(node(o, which))
      hoverAt(at); wait(500)
      var moved = o.island.linesMovedAt
      change(o.svc); wait(120)
      verify(o.island.linesMovedAt > moved, "pomak je zabilježen")
      compare(clickAt(o, at), [])
      wait(800)
      mouseMove(root, at.x + 2, at.y)
      var picked = view(o).picked
      compare(clickAt(o, at), picked === "" ? [] : [picked], "klik otvara istaknuto")
      done(o)
      return picked
    }
    function test_11_the_sun_that_goes_gives_its_place_to_the_next() {
      compare(shift(jobs(3), "cc:1", function(s) { s.active = [job(2), job(3)] }), "cc:2")
    }
    function test_12_a_planet_that_goes_under_the_mouse() {
      compare(shift(jobs(3), "cc:2", function(s) { s.active = [job(1), job(3)] }), "")
    }
    function test_13_a_pull_request_that_arrives_over_the_sun_takes_no_click_at_once() {
      var o = open([job(1, { branch: "damir/x7", repo: "damir/otok" })])
      var s = nodes(o)[0], at = s.mapToItem(root, s.ox, s.oy - 68)
      hoverAt(at); wait(500)
      o.svc.movedAt = 0
      o.svc.prs = [pr(7)]; wait(120)
      compare(clickAt(o, at), [])
      wait(700)
      mouseMove(root, at.x + 2, at.y)
      compare(view(o).picked, "pr:u7")
      compare(clickAt(o, at), ["pr:u7"])
      done(o)
    }
    function test_14_a_step_arrives_and_finishes_while_open_and_a_click_at_once_opens_the_job() {
      var o = open(jobs(2))
      var at = ring(node(o, "cc:2"))
      hoverAt(at); wait(500)
      ;[{ n: 1, of: 3, text: "Prvi" }, { n: 3, of: 3, text: "Treći" }, null].forEach(function(s) {
        o.svc.active = [job(1, { steps: s }), job(2, { steps: s })]; wait(120)
        compare(clickAt(o, at), ["cc:2"], "koraci ništa ne pomiču")
        compare(findByName(o.island, "runTipStep") ? findByName(o.island, "runTipStep").text : "", s ? s.text : "")
      })
      done(o)
    }
    function test_15_a_job_that_arrives_takes_no_click_at_once() {
      var o = open(jobs(2))
      var seat = node(o, "cc:2"), at = Qt.point(ring(seat).x + 340, ring(seat).y - 28)  // the seat up right, still empty
      mouseMove(root, at.x, at.y); wait(100)
      o.svc.active = jobs(3); wait(60)
      compare(clickAt(o, at), [])
      wait(700)
      mouseMove(root, at.x + 2, at.y)
      compare(view(o).picked, "cc:3")
      compare(clickAt(o, at), ["cc:3"])
      done(o)
    }
    function test_16_the_pin_holds_and_opens_nothing() {
      var o = open([job(1, { load: 85 }), job(2, { load: 20 })])
      compare(all(o.island, "runLoad").map(function(t) { return t.text }), ["85 %"])
      ;["cc:1", "cc:2"].forEach(function(id) {
        var n = node(o, id), pin = findByName(n, "runPin")
        compare(pin.opacity, 0)
        hoverNode(n)
        tryVerify(function() { return pin.opacity === 1 }, 1000)
        var p = pin.mapToItem(root, pin.width / 2, pin.height / 2)
        hoverAt(p); wait(100)
        compare(view(o).picked, id, "miš na gumbu drži posao")
        compare(clickAt(o, p), [])
        compare(o.svc.pinKey, id)
        away(o)
      })
      done(o)
    }
    function test_17_the_song_comes_and_goes_and_moves_nothing() {
      var o = open(jobs(3))
      var spot = function() { return nodes(o).map(function(n) { var p = ring(n); return p.x + "," + p.y }).join(" ") }
      var was = spot()
      compare(findByName(o.island, "runTicks"), null)
      compare(findByName(o.island, "runSong"), null)
      o.svc.demoMusic = { trackTitle: "Noćna vožnja", trackArtist: "Mirna Luka", trackArtUrl: "", isPlaying: true }
      tryVerify(function() { return !!findByName(o.island, "runSong") && !!findByName(o.island, "runTicks") }, 1000)
      compare(spot(), was)
      o.svc.demoMusic = null
      tryVerify(function() { return !findByName(o.island, "runSong") }, 1000)
      done(o)
    }
    function test_18_nothing_moves_when_the_card_is_not_live_or_animations_are_off() {
      var o = open([job(1, { agents: { n: 2, done: 0, text: "" }, steps: { n: 1, of: 2, text: "t" } }), job(2)])
      var box = view(o)
      verify(box.moving)
      verify(all(o.island, "runSpark").length > 0)
      o.island.out = false
      verify(!box.moving)
      var phase = box.phase
      wait(200)
      compare(box.phase, phase)
      compare(all(o.island, "runSpark").length, 0)
      compare(findByName(o.island, "runNow").opacity, 1)
      o.island.out = true
      verify(box.moving)
      Style.reduceMotion = true
      verify(!box.moving)
      Style.reduceMotion = false
      done(o)
    }
    // Painted once: nothing is painted again while it only moves.
    function test_19_the_canvases_are_painted_only_when_what_they_show_changes() {
      var o = open([job(1, { steps: { n: 1, of: 3, text: "t" } }), job(2)], [], function(s) {
        s.demoMusic = { trackTitle: "A", trackArtist: "B", trackArtUrl: "", isPlaying: true } })
      var painted = 0
      var canvases = [findByName(o.island, "runSky"), findByName(o.island, "runTicks"), findByName(o.island, "runNow")]
      canvases.forEach(function(c) { c.painted.connect(function() { painted++ }) })
      wait(500)
      compare(painted, 0)
      o.svc.active = [job(1, { steps: { n: 2, of: 3, text: "t" } }), job(2)]
      tryVerify(function() { return painted > 0 }, 1000)
      done(o)
    }
    function test_20_the_ticks_of_the_song_keep_clear_of_the_names() {
      var names = ["otok 1.123.0 kraći popup", "LHub 0.4.0 tipke i dugmad", "otok 1.123.0 kraći popup", "LHub 0.4.0 tipke i dugmad"]
      ;[540, 400].forEach(function(wide) {
        var o = open([1, 2, 3, 4].map(function(i) { return job(i, { topic: names[i - 1], load: 90 }) }), [], function(s) {
          s.demoMusic = { trackTitle: "A", trackArtist: "B", trackArtUrl: "", isPlaying: true } })
        var box = view(o)
        if (wide !== 540) box.width = wide
        wait(400)
        var ticks = findByName(o.island, "runTicks"), painted = 0
        var image = ticks.getContext("2d").getImageData(0, 0, ticks.width, ticks.height)  // grabImage leaves a Canvas white
        var drawn = function(x, y) { return image.data[4 * (y * image.width + x) + 3] > 0 }
        for (var x = 0; x < image.width; x += 2) for (var y = 0; y < image.height; y += 2) if (drawn(x, y)) painted++
        verify(painted > 100, "crtice su nacrtane: " + painted)
        var planets = nodes(o).filter(function(n) { return !n.sun })
        compare(planets.length, 3)
        planets.forEach(function(n) {
          ;["runName", "runTime", "runLoad"].forEach(function(name) {
            var t = findByName(n, name)
            var w = Math.min(t.paintedWidth, t.width), p = t.mapToItem(ticks, t.horizontalAlignment === Text.AlignHCenter ? (t.width - w) / 2 : 0, 0)
            var hit = []
            for (var x = Math.max(0, Math.floor(p.x)); x < Math.min(image.width, p.x + w); x++)
              for (var y = Math.max(0, Math.floor(p.y)); y < Math.min(image.height, p.y + t.height); y++)
                if (drawn(x, y)) hit.push(x + "," + y)
            compare(hit.length, 0, wide + " " + n.itemId + " " + name + " " + t.text + ": " + hit.slice(0, 4).join(" "))
          })
        })
        done(o)
      })
    }
  }
}
