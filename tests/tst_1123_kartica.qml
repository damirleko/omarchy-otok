import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.123.0: kraća kartica pitanja (naslov je posao, dva retka pitanja, miš na kartici pokaže sve).
// Pravi Service, Island i IslandRow.
Item {
  id: root
  width: 1920
  height: 1080

  function findByName(item, name) {
    if (!item) return null
    if (item.objectName === name) return item
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) {
      var found = findByName(kids[i], name)
      if (found) return found
    }
    return null
  }
  function read(file) {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../src/" + file), false)
    xhr.send()
    return xhr.responseText
  }
  function loadRealService() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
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
  Component { id: rowComp; IslandRow { width: 400; live: true } }

  readonly property string longAsk: "Ispis naloga sada reže zadnji stupac kad je naziv artikla dulji od četrdeset znakova. " +
    "Mogu smanjiti slova cijele tablice da sve stane na jednu stranicu ili prelomiti naziv u dva retka, pa nalozi s puno stavki " +
    "ponekad prijeđu na drugu stranicu. Koje od toga da napravim prije sutrašnje isporuke?"

  function askJob(over) {
    return Object.assign({ key: "cc:q", kind: "need", app: "terminal", name: "Claude", avatar: "", text: "Ispis naloga sada reže zadnji stupac…",
      ask: longAsk, where: "Ispis naloga za skladište", said: "", to: "x", options: ["Prelomi naziv u dva retka", "Smanji slova tablice"], notes: [], best: -1,
      since: Date.now(), pids: [], tx: "" }, over || {})
  }
  function permJob(over) {
    var cmd = "git push -u origin damir/h-102"
    return askJob(Object.assign({ key: "cc:p:i1", text: "Želi pokrenuti naredbu", ask: "Želi pokrenuti naredbu", to: "ask:i1", options: ["Dozvoli", "Odbij"],
      perm: { kind: "bash", text: cmd, rows: [cmd], lines: "", fits: true, why: "", limit: 8, long: "Ovo otvori u Claudeu", id: "i1" } }, over || {}))
  }

  TestCase {
    name: "Kartica1123"
    when: windowShown

    function card(svc, jobs) {
      svc.rawWait = jobs; svc.applyWait(); svc.queue([{ k: "alert", job: svc.wait[0] }])
      tryVerify(function() { return !!svc.shown }, 2000, "pitanje stiglo")
      svc.at = "T"
      var island = loadIsland(svc)
      island.height = 1080
      tryVerify(function() { return island.up && island.rows.length > 0 }, 2000, "kartica se otvorila")
      island.out = true  // the mock window never says it is on screen
      if (jobs[0].to && !jobs[0].perm) tryVerify(function() { return svc.replyKey !== "" }, 3000, "odgovori su se otvorili")
      wait(600)
      return island
    }
    function pillOf(island) { return findByName(island, "islandPill") }
    // The mouse on the card, on its title, and away from it.
    function point(island) {
      var t = findByName(island, "rowTitle")
      mouseMove(t, t.width / 2, t.height / 2)
      mouseMove(t, t.width / 2 + 2, t.height / 2)
    }
    function away() { mouseMove(root, root.width - 5, root.height - 5) }
    function done(island, svc) { away(); island.destroy(); svc.destroy() }

    function test_01_the_job_is_the_title_and_the_question_takes_two_lines() {
      var svc = loadRealService()
      var island = card(svc, [askJob()])
      var title = findByName(island, "rowTitle"), ask = findByName(island, "rowAsk")
      compare(title.text, "Ispis naloga za skladište")
      compare(title.maximumLineCount, 1)
      verify(!findByName(island, "rowLine").visible, "bez podnaslova")
      compare(ask.lineCount, 2)
      verify(ask.truncated, "s …")
      verify(findByName(island, "answer").visible, "ponuđeni odgovori odmah")
      compare(pillOf(island).width, 400)
      done(island, svc)
    }

    function test_02_the_mouse_opens_all_of_it_and_leaving_closes_it() {
      var svc = loadRealService()
      var island = card(svc, [askJob()])
      var ask = findByName(island, "rowAsk"), pill = pillOf(island)
      var calm = pill.height
      svc.movedAt = 0
      point(island)
      tryVerify(function() { return ask.lineCount > 2 && !ask.truncated }, 1000, "cijelo pitanje")
      tryVerify(function() { return pill.height > calm + 40 }, 1500)
      verify(svc.movedAt > 0, "odgovori su se pomakli: klik odmah ne vrijedi")
      verify(svc.hovered, "kartica ne istječe, kao i prije")
      // Down at the bottom edge of the open card, which the calm one does not reach: it stays open.
      wait(500)
      mouseMove(pill, 30, pill.height - 3)
      wait(300)
      verify(!ask.truncated, "ne treperi")
      away()
      tryVerify(function() { return ask.truncated && ask.lineCount === 2 }, 1000, "skupljeno")
      tryVerify(function() { return Math.abs(pill.height - calm) < 1 }, 2000)
      verify(!svc.hovered, "istek ide dalje")
      done(island, svc)
    }

    function test_03_a_short_question_has_no_ellipsis_and_the_mouse_moves_nothing() {
      var svc = loadRealService()
      var island = card(svc, [askJob({ ask: "Nastavljam?", text: "Nastavljam?" })])
      var ask = findByName(island, "rowAsk"), h = pillOf(island).height
      verify(!ask.truncated)
      compare(ask.text, "Nastavljam?")
      svc.movedAt = 0
      point(island); wait(400)
      compare(pillOf(island).height, h)
      compare(svc.movedAt, 0, "ništa se nije pomaklo, klik vrijedi")
      done(island, svc)
    }

    function test_04_without_a_name_of_the_job_the_title_is_the_one_as_before() {
      var svc = loadRealService()
      var island = card(svc, [askJob({ where: undefined })])
      compare(findByName(island, "rowTitle").text, "Claude te pita")
      verify(!findByName(island, "rowLine").visible)
      done(island, svc)
    }

    function test_05_a_question_without_words_of_its_own_keeps_what_it_says_under_the_title() {
      var svc = loadRealService()
      var island = card(svc, [askJob({ ask: "", to: undefined, options: undefined, text: "Čeka te u terminalu" })])
      compare(findByName(island, "rowTitle").text, "Ispis naloga za skladište")
      var line = findByName(island, "rowLine")
      verify(line.visible)
      compare(line.text, "Čeka te u terminalu")
      done(island, svc)
    }

    function test_11_a_card_of_orca_has_its_name_in_its_text() {
      var svc = loadRealService()
      var island = card(svc, [askJob({ key: "item:7:abc", app: "orca", name: "Doktor", where: undefined, text: "Popravi ispis naloga" })])
      compare(findByName(island, "rowTitle").text, "Popravi ispis naloga")
      verify(!findByName(island, "rowLine").visible, "ne dvaput")
      done(island, svc)
    }

    function test_12_the_general_words_of_a_chat_are_not_its_name() {
      var svc = loadRealService()
      var island = card(svc, [askJob({ key: "own:s:1", app: "orca", name: "Claude Code", where: undefined, text: "Čeka tvoj odgovor u chatu", ask: undefined, to: undefined, options: undefined })])
      compare(findByName(island, "rowTitle").text, "Claude Code te pita")
      compare(findByName(island, "rowLine").text, "Čeka tvoj odgovor u chatu")
      done(island, svc)
    }

    function test_06_a_permission_says_so_and_shows_its_whole_command() {
      var svc = loadRealService()
      var island = card(svc, [permJob()])
      compare(findByName(island, "rowTitle").text, "Claude traži dozvolu")
      var line = findByName(island, "rowLine")
      verify(line.visible, "koja sesija traži")
      compare(line.text, "Ispis naloga za skladište")
      compare(line.lineCount, 1)
      var code = findByName(island, "permCode")
      verify(findByName(island, "permBlock").visible)
      verify(!code.truncated)
      compare(code.text, "git push -u origin damir/h-102")
      verify(findByName(island, "permAllow").visible)
      done(island, svc)
    }

    function test_07_a_question_that_changes_while_the_card_is_up_stays_brief() {
      var svc = loadRealService()
      var island = card(svc, [askJob({ ask: "Nastavljam?" })])
      var ask = findByName(island, "rowAsk")
      svc.rawWait = [askJob()]; svc.applyWait()
      tryVerify(function() { ask = findByName(island, "rowAsk"); return !!ask && ask.truncated && ask.lineCount === 2 }, 1500)
      point(island)
      tryVerify(function() { return !ask.truncated }, 1000)
      svc.rawWait = [askJob({ ask: "Drugo: " + longAsk })]; svc.applyWait()
      wait(300)
      ask = findByName(island, "rowAsk")
      verify(ask.text.indexOf("Drugo: ") === 0 && !ask.truncated, "pod mišem ostaje cijelo")
      done(island, svc)
    }

    function test_08_the_wider_card_of_a_long_question_comes_with_the_mouse_and_is_never_lower() {
      var svc = loadRealService()
      var note = "Duža napomena uz ovaj odgovor koja se na uskoj kartici lomi u nekoliko redaka, a na širokoj u manje njih. "
      var island = card(svc, [askJob({ ask: "Koji od ova dva odgovora biraš za ispis naloga kad je naziv artikla predugačak za stupac?",
        notes: [note + note + note, note + note + note] })])
      var pill = pillOf(island)
      compare(pill.width, 400, "u mirnom stanju")
      var calm = pill.height
      point(island)
      tryVerify(function() { return Math.abs(pill.width - 600) < 1 }, 2000, "šira pod mišem")
      wait(600)
      verify(pill.height >= calm - 1, "nikad niža: " + pill.height + " < " + calm)
      away()
      tryVerify(function() { return Math.abs(pill.width - 400) < 1 }, 2000)
      done(island, svc)
    }

    function test_09_two_questions_both_brief_and_back_to_one() {
      var svc = loadRealService()
      var island = card(svc, [askJob(), askJob({ key: "cc:r", where: "Druga sesija" })])
      compare(island.rows.length, 2)
      var titles = []
      function walk(it) { if (it.objectName === "rowTitle" && it.visible) titles.push(it.text); (it.children || []).forEach(walk) }
      walk(island)
      compare(titles.sort().join("|"), "Druga sesija|Ispis naloga za skladište")
      svc.rawWait = [askJob()]; svc.applyWait()
      tryVerify(function() { return island.rows.length === 1 }, 1500)
      done(island, svc)
    }

    function test_10_other_rows_are_as_before() {
      var svc = loadRealService()
      svc.rawWait = [askJob()]; svc.applyWait()
      var j = svc.wait[0]
      ;[{ big: true }, { big: true, overview: true }, {}].forEach(function(props) {
        var row = rowComp.createObject(root, Object.assign({ otok: svc, kind: "need", jobs: [j] }, props))
        compare(findByName(row, "rowTitle").text, "Claude te pita")
        compare(findByName(row, "rowLine").text, props.big ? "Ispis naloga za skladište" : j.text)
        row.destroy()
      })
      svc.destroy()
    }
  }
}
