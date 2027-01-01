import QtQuick
import QtTest
import Quickshell
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// Otok 1.67.0: otok zna kad je slijep. Pravi Service: popis `blind` iz onoga što javljaju watch.py i news.py, prag, nestajanje i točka u PillEnd.
Item {
  id: root
  width: 400
  height: 200

  function loadRealService() {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../src/Service.qml"), false)
    xhr.send()
    var src = Izvor.strict(xhr.responseText, "Service.qml").replace("Island { otok: root }", "Item {}").text
    var svc = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    if (!svc) throw new Error("Service.qml se ne može učitati (QML_XHR_ALLOW_FILE_READ=1)")
    svc.demo = true
    return svc
  }
  readonly property int min: 60000
  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1920, height: 1080 })

  TestCase {
    name: "Otok167"
    when: windowShown

    function keys(svc, now) { return svc.blindList(now).map(function(b) { return b.key }) }
    function ago(now, minutes) { return now - minutes * root.min }

    function test_01_nothing_is_blind_at_the_start() {
      var svc = loadRealService()
      compare(svc.blind.length, 0)
      compare(keys(svc, Date.now()), [])
      svc.destroy()
    }

    function test_02_orca_and_amp_are_blind_after_two_minutes_not_before() {
      var svc = loadRealService(), now = Date.now()
      svc.orcaUp = true
      svc.watchHealth = { orca: ago(now, 1.9), amp: ago(now, 1.9) }
      compare(keys(svc, now), [])
      svc.watchHealth = { orca: ago(now, 2), amp: ago(now, 5) }
      compare(keys(svc, now), ["amp", "orca"], "najstarije prvo")
      svc.watchHealth = {}
      compare(keys(svc, now), [], "proradi: nestaje")
      svc.destroy()
    }

    function test_03_a_closed_orca_is_not_blind() {
      var svc = loadRealService(), now = Date.now()
      svc.orcaUp = false
      svc.watchHealth = { orca: ago(now, 30), amp: ago(now, 30) }
      compare(keys(svc, now), ["amp"])
      svc.destroy()
    }

    function test_04_each_line_says_what_since_when() {
      var svc = loadRealService(), now = Date.now(), since = ago(now, 7)
      svc.orcaUp = true
      svc.watchHealth = { orca: since }
      var hm = Qt.formatDateTime(new Date(since), "HH:mm")
      compare(svc.blindLine(svc.blindList(now)[0]), "Orca: ne odgovara u " + hm)
      compare(svc.blindList(now)[0].since, since)
      svc.destroy()
    }

    function test_05_github_waits_ten_minutes_limits_half_an_hour_the_renewal_two() {
      var svc = loadRealService(), now = Date.now()
      var h = function(min, after) { return { since: ago(now, min), after: after } }
      svc.newsHealth = { prs: h(9, 600), limits: h(29, 1800), renew: h(1, 120) }
      compare(keys(svc, now), [])
      svc.newsHealth = { prs: h(11, 600), limits: h(31, 1800), renew: h(3, 120) }
      compare(keys(svc, now), ["limits", "prs", "renew"])
      svc.newsHealth = { limits: h(31, 1800) }
      compare(keys(svc, now), ["limits"])
      svc.newsHealth = {}
      compare(keys(svc, now), [])
      svc.destroy()
    }

    function test_05b_limits_say_why_they_are_blind() {
      var svc = loadRealService(), now = Date.now()
      var text = function(why) { svc.newsHealth = { limits: { since: ago(now, 31), after: 1800, why: why } }; return svc.blindList(now)[0].text }
      compare(text("Limits paused"), "Limiti Claudea: token istekao, pokreni Claude Code")
      compare(text("Sign-in expired"), "Limiti Claudea: prijava istekla")
      compare(text(""), "Limiti Claudea: nisu osvježeni")
      compare(text(undefined), "Limiti Claudea: nisu osvježeni")
      compare(text("Something else"), "Limiti Claudea: nisu osvježeni")
      svc.destroy()
    }

    function test_06_watch_py_down_for_two_minutes_or_restarted_three_times_in_ten() {
      var svc = loadRealService(), now = Date.now()
      svc.watchDownAt = ago(now, 1)
      compare(keys(svc, now), [])
      svc.watchDownAt = ago(now, 3)
      compare(keys(svc, now), ["watch"])
      svc.watchDownAt = 0
      svc.watchExits = [ago(now, 9), ago(now, 8)]
      compare(keys(svc, now), [], "dva puta je normalno")
      svc.watchExits = [ago(now, 9), ago(now, 8), ago(now, 1)]
      compare(keys(svc, now), ["watch"])
      svc.watchExits = [ago(now, 9), ago(now, 8), ago(now, 2)]
      compare(keys(svc, now), [], "radi 2 min bez izlaza: točka nestaje iako su izlazi još u prozoru od 10 min")
      svc.watchExits = [ago(now, 12), ago(now, 11), ago(now, 5)]
      compare(keys(svc, now), [], "starije od 10 min se ne broji")
      svc.destroy()
    }

    function test_07_news_py_the_same() {
      var svc = loadRealService(), now = Date.now()
      svc.newsDownAt = ago(now, 3)
      compare(keys(svc, now), ["news"])
      svc.newsDownAt = 0
      svc.newsExits = [ago(now, 4), ago(now, 3), ago(now, 1)]
      compare(keys(svc, now), ["news"])
      svc.destroy()
    }

    function test_08_a_process_that_exits_and_speaks_again_is_noted_and_forgotten() {
      var svc = loadRealService()
      svc.watchExited()
      verify(svc.watchDownAt > 0)
      compare(svc.watchExits.length, 1)
      svc.newsExited()
      verify(svc.newsDownAt > 0)
      svc.watchDownAt = 0
      verify(svc.blindList(Date.now()).length === 0)
      svc.destroy()
    }

    function test_08b_a_deliberate_restart_is_not_an_exit() {
      var svc = loadRealService(), now = Date.now()
      svc.watchExited(true); svc.watchExited(true); svc.watchExited(true)
      compare(svc.watchExits.length, 0)
      svc.watchDownAt = 0
      compare(keys(svc, now), [])
      svc.watchExited(false); svc.watchExited(false); svc.watchExited(false)
      compare(svc.watchExits.length, 3)
      svc.destroy()
    }

    function process(svc, script) {
      return svc.data.find(function(o) { return o && o.command && String(o.command[o.command.length - 1]).endsWith(script) })
    }

    function test_08c_news_py_is_told_when_the_screen_locks_and_opens() {
      var svc = loadRealService(), news = process(svc, "news.py")
      verify(news)
      news.running = true
      svc.demo = false
      svc.shell = { sessionLocked: true }
      compare(news.writes.filter(function(w) { return w === "sleep\n" }).length, 1)
      svc.shell = { sessionLocked: false }
      compare(news.writes.filter(function(w) { return w === "wake\n" }).length, 1)
      svc.shell = { sessionLocked: true }
      news.started()
      compare(news.writes.filter(function(w) { return w === "sleep\n" }).length, 3, "novi news.py na zaključanom ekranu odmah spava")
      svc.destroy()
    }

    function test_08d_a_restart_asked_for_does_not_outlive_the_watcher_that_was_not_running() {
      var svc = loadRealService(), watcher = process(svc, "watch.py")
      verify(watcher)
      svc.deliberate = true  // demo '' while watch.py is waiting to start again
      watcher.started()
      verify(!svc.deliberate, "idući pad nije namjeran")
      svc.destroy()
    }

    function test_09_the_property_follows_the_clock_and_a_locked_screen_shows_nothing() {
      var svc = loadRealService(), now = Date.now()
      svc.orcaUp = true
      svc.watchHealth = { orca: ago(now, 5) }
      svc.blindNow = now
      compare(svc.blind.length, 1)
      svc.shell = { sessionLocked: true }
      compare(svc.blind.length, 0)
      svc.shell = { sessionLocked: false }
      compare(svc.blind.length, 1)
      compare(svc.blind.map(function(b) { return b.key }), ["orca"])
      svc.destroy()
    }

    function find(item, name) {
      if (!item) return null
      if (item.objectName === name) return item
      var kids = item.children || []
      for (var i = 0; i < kids.length; i++) { var f = find(kids[i], name); if (f) return f }
      return null
    }

    function test_10_the_dot_is_there_also_when_nobody_works() {
      var idle = { idle: true, rhythm: "", rhythmTone: "transparent", checks: "", second: null, more: 0 }
      var pill = Qt.createQmlObject('import QtQuick; import "../src/"; PillEnd { live: false; cut: "#000000" }', root, "pe.qml")
      pill.face = idle
      var dot = find(pill, "blindDot")
      verify(dot)
      compare(pill.implicitWidth, 0)
      verify(!dot.visible)
      pill.blind = true
      wait(40)
      verify(dot.visible)
      verify(pill.implicitWidth >= dot.width, "točka stane: " + pill.implicitWidth)
      verify(pill.dotX >= 0 && pill.dotX + dot.width <= pill.implicitWidth, "točka je unutar kapsule")
      pill.blind = false
      compare(pill.implicitWidth, 0)
      pill.destroy()
    }

    function test_11_the_dot_comes_after_what_the_job_shows() {
      var job = { idle: false, rhythm: "work", rhythmTone: "#ffaa00", checks: "", second: null, more: 0 }
      var pill = Qt.createQmlObject('import QtQuick; import "../src/"; PillEnd { live: false; cut: "#000000" }', root, "pe2.qml")
      pill.face = job
      wait(40)
      var without = pill.implicitWidth
      pill.blind = true
      wait(40)
      verify(pill.implicitWidth > without)
      var dot = find(pill, "blindDot")
      verify(pill.dotX > 0)
      verify(dot.visible)
      pill.destroy()
    }

    function findAll(item, name, out) {
      out = out || []
      if (!item) return out
      if (item.objectName === name) out.push(item)
      var kids = item.children || []
      for (var i = 0; i < kids.length; i++) findAll(kids[i], name, out)
      return out
    }

    function test_12_the_tip_has_a_red_triangle_and_the_source_with_the_reason_and_the_time() {
      var svc = loadRealService(), now = Date.now()
      svc.orcaUp = true
      svc.watchHealth = { orca: now - 7 * root.min, amp: now - 3 * root.min }
      svc.blindNow = now
      var hm = function(ms) { return Qt.formatDateTime(new Date(ms), "HH:mm") }
      var want = ["Orca: ne odgovara u " + hm(now - 7 * root.min), "Amp: CLI pada u " + hm(now - 3 * root.min)]
      compare(svc.blind.map(svc.blindLine), want)
      var island = loadIsland(svc)
      var tip = find(island, "blindTip")
      verify(tip)
      verify(!tip.open, "bez miša nema oblačića")
      svc.blindTip("T", true, Qt.rect(900, 0, 200, 20))
      compare(svc.blindTipAt, "T")
      tryVerify(function() { return tip.open }, 1000)
      compare(findAll(tip, "blindRow").map(function(t) { return t.text }), want.slice().reverse(), "najnoviji redak je prvi, kao na skici")
      var signs = findAll(tip, "blindSign")
      compare(signs.length, 2)
      signs.forEach(function(g) { compare(g.text, "\u{F0026}"); compare(String(g.color), String(Commons.Color.urgent)) })
      compare(tip.x, 900, "poravnat s lijevim rubom kapsule")
      verify(tip.x + tip.width <= island.width, "oblačić je na zaslonu")
      svc.watchHealth = {}
      compare(svc.blindTipAt, "", "kad proradi, oblačić nestaje")
      tryVerify(function() { return !tip.open }, 1000)
      island.destroy(); svc.destroy()
    }

    function loadIsland(svc) {
      var xhr = new XMLHttpRequest()
      xhr.open("GET", Qt.resolvedUrl("../src/Island.qml"), false)
      xhr.send()
      root.testOtok = svc
      var src = Izvor.strict(xhr.responseText, "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
        .replace("anchors { top: true; left: true; right: true }", "width: 1920")
        .replace("required property var otok", "property var otok: root.testOtok")
        .replace("required property var modelData", "property var modelData: root.testScreen").text
      return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
    }
  }
}
