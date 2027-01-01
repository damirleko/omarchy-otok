import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// Usklađenost redaka pitanja (1.61.1): bez ponavljanja teksta kad su odgovori otvoreni, gumb govori što radi,
// jedno ime Claude i opis (said) pitanja u oblačiću na miš. Pravi Service i IslandRow.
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
  function loadRealService() {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../src/Service.qml"), false)
    xhr.send()
    var src = Izvor.strict(xhr.responseText, "Service.qml").replace("Island { otok: root }", "Item {}").text
    var svc = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    if (!svc) throw new Error("Service.qml se ne može učitati (QML_XHR_ALLOW_FILE_READ=1)")
    svc.demo = true  // nikad prava obavijest ni otvaranje prozora
    return svc
  }
  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1920, height: 1080 })
  function loadIsland(svc) {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../src/Island.qml"), false)
    xhr.send()
    testOtok = svc
    var src = Izvor.strict(xhr.responseText, "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
  }
  Component { id: rowComp; IslandRow { width: 400; live: true } }

  readonly property string cmd: "git push -u origin damir/h-102"
  function perm(text) { return { kind: "bash", text: text, rows: String(text).split("\n"), lines: "", fits: true, why: "", limit: 8, long: "Ovo otvori u Claudeu", id: "i1" } }
  function permJob(over) {
    return Object.assign({ key: "cc:s1:100:i1", kind: "need", app: "terminal", name: "Claude", avatar: "", text: "Želi pokrenuti naredbu",
      where: "h-102 ostatak palete", ask: "Želi pokrenuti naredbu", perm: perm(cmd), to: "ask:i1", options: ["Dozvoli", "Odbij"], notes: [], best: -1,
      said: "", since: Date.now(), pids: [], tx: "" }, over || {})
  }
  function askJob(over) {
    return Object.assign({ key: "amp:q", kind: "need", app: "amp", name: "Amp", avatar: "", text: "Koji pristup biramo?", ask: "Koji pristup biramo?",
      where: "otok 1.61.1 uskladi", said: "I compared two ways of doing it and the second one is shorter.", to: "x", options: ["A", "B"], notes: [], best: -1,
      since: Date.now(), pids: [] }, over || {})
  }
  function show(svc, j) { svc.rawWait = [j]; svc.applyWait(); return svc.wait[0] }

  TestCase {
    name: "Uskladi"
    when: windowShown

    function mk(svc, j, props) {
      return rowComp.createObject(root, Object.assign({ otok: svc, kind: j.kind, jobs: [j] }, props || {}))
    }

    // 1. No repeat
    function test_01_open_answers_do_not_repeat_the_line() {
      var svc = loadRealService()
      var j = show(svc, permJob())
      var row = mk(svc, j)
      var line = findByName(row, "rowLine")
      compare(line.text, "Želi pokrenuti naredbu", "zatvoren redak ostaje kakav jest")
      verify(line.visible)
      svc.startReply(j)
      wait(50)
      verify(findByName(row, "rowAsk").visible, "pitanje je ispod")
      compare(line.text, "h-102 ostatak palete", "otvoreno: podnaslov je naziv sesije")
      svc.stopTyping(); svc.replyKey = ""
      wait(50)
      compare(line.text, "Želi pokrenuti naredbu", "zatvoreno opet kao prije")
      row.destroy(); svc.destroy()
    }

    function test_02_an_ordinary_question_does_not_say_the_same_twice() {
      var svc = loadRealService()
      var j = show(svc, askJob())
      var row = mk(svc, j)
      var line = findByName(row, "rowLine")
      compare(line.text, "Koji pristup biramo?")
      svc.startReply(j)
      wait(50)
      compare(line.text, "otok 1.61.1 uskladi")
      row.destroy()
      // Without a session name the same words are not drawn twice.
      j = show(svc, askJob({ where: undefined, key: "amp:r" }))
      row = mk(svc, j)
      svc.startReply(j)
      wait(50)
      verify(findByName(row, "rowAsk").visible)
      verify(!findByName(row, "rowLine").visible, "ista riječi ne dvaput")
      row.destroy(); svc.destroy()
    }

    function test_02b_a_permission_without_a_session_name_does_not_say_the_same_twice() {
      var svc = loadRealService()
      var j = show(svc, permJob({ where: undefined }))
      ;[{}, { big: true }, { big: true, overview: true }].forEach(function(props) {
        var row = mk(svc, j, props)
        svc.startReply(j)
        wait(50)
        verify(findByName(row, "rowAsk").visible)
        verify(!findByName(row, "rowLine").visible, "ista riječi ne dvaput")
        svc.stopTyping(); svc.replyKey = ""
        row.destroy()
      })
      svc.destroy()
    }

    // 2. The right button
    function test_03_a_question_that_cannot_be_answered_here_says_what_a_click_does() {
      var svc = loadRealService()
      var cases = [["terminal", "Otvori Claude"], ["claude", "Otvori Claude"], ["amp", "Otvori nit"], ["orca", "Otvori chat"]]
      cases.forEach(function(c) {
        var j = askJob({ app: c[0], to: undefined, options: undefined, key: "k:" + c[0] })
        var row = mk(svc, j)
        compare(findByName(row, "rowAction").text, c[1], c[0])
        compare(row.openText, c[1])
        row.destroy()
      })
      var a = mk(svc, show(svc, askJob()))
      compare(findByName(a, "rowAction").text, "Odgovori", "odgovorivo ostaje Odgovori")
      a.destroy()
      var pr = mk(svc, { key: "pr:1", kind: "prdone", app: "github", name: "PR", text: "PR #1", url: "u" })
      compare(pr.openText, "Otvori PR")
      pr.destroy(); svc.destroy()
    }

    function test_04_the_click_does_what_the_button_says() {
      var svc = loadRealService()
      var j = show(svc, askJob({ to: undefined, options: undefined }))
      var row = mk(svc, j)
      var act = findByName(row, "rowAction")
      compare(act.text, "Otvori nit")
      mouseClick(act)
      wait(50)
      compare(svc.replyKey, "", "ne otvara odgovore")
      compare(svc.wait.length, 0, "otvoreno u aplikaciji: kartica ode")
      row.destroy()
      j = show(svc, askJob())
      row = mk(svc, j)
      mouseClick(findByName(row, "rowAction"))
      wait(50)
      compare(svc.replyKey, j.key, "Odgovori otvara odgovore")
      row.destroy(); svc.destroy()
    }

    function test_05_a_longer_label_does_not_break_the_row_nor_a_long_title() {
      var svc = loadRealService()
      var title = "Vrlo dugi naslov sesije koji se mora prelomiti u najviše dva retka i nikad ne smije širiti redak niti gurnuti gumb"
      var j = askJob({ app: "terminal", name: "Claude", title: title, to: undefined, options: undefined })
      var row = mk(svc, j)
      wait(450)
      var t = findByName(row, "rowTitle"), act = findByName(row, "rowAction")
      compare(row.width, 400)
      verify(t.lineCount <= 2, "naslov u najviše 2 retka: " + t.lineCount)
      var at = act.mapToItem(row, 0, 0)
      verify(at.x + act.width <= row.width, "gumb ostaje u retku")
      var tt = t.mapToItem(row, 0, 0)
      verify(tt.x + t.width <= at.x, "naslov ne ulazi u gumb")
      row.destroy(); svc.destroy()
    }

    // 4. The description on the mouse, in a bubble under the whole card (Island.qml)
    function hoverAsk(island) {
      var ask = null
      function f(it) { if (it.objectName === "rowAsk" && it.visible) ask = it; (it.children || []).forEach(f) }
      f(island)
      mouseMove(ask, ask.width / 2, ask.height / 2)
      mouseMove(ask, ask.width / 2 + 2, ask.height / 2 + 1)
    }
    function openCard(svc, j) {
      svc.rawWait = [j]; svc.applyWait(); svc.queue([{ k: "alert", job: j }])
      tryVerify(function() { return !!svc.shown }, 2000, "pitanje stiglo")
      svc.at = "T"
      var island = loadIsland(svc)
      island.height = 1080
      tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000, "kartica se otvorila")
      wait(450)
      return island
    }
    function checkBubble(island, said) {
      var tip = findByName(island, "hintTip"), pill = findByName(island, "islandPill")
      verify(tip && !tip.visible, "oblačić je zatvoren")
      var h = pill.height
      hoverAsk(island)
      tryVerify(function() { return tip.visible && tip.opacity === 1 }, 1000, "oblačić na pitanju")
      compare(tip.text, said)
      compare(pill.height, h, "kartica ne mijenja veličinu")
      verify(tip.y >= pill.y + pill.height, "oblačić je ispod kartice: " + tip.y + " < " + (pill.y + pill.height))
      verify(tip.x >= pill.x && tip.x + tip.width <= pill.x + pill.width + 1, "poravnat s karticom")
      verify(tip.y + tip.height <= island.height, "unutar zaslona")
      // A new reading with the same words neither takes it nor makes it blink.
      var seen = 0
      tip.opacityChanged.connect(function() { seen++ })
      island.otok.rawWait = [Object.assign({}, island.otok.wait[0])]; island.otok.applyWait()
      wait(150)
      verify(tip.visible && tip.opacity === 1, "novi snapshot ne gasi oblačić")
      compare(seen, 0, "ni treptaja")
      mouseMove(root, root.width - 5, root.height - 5)
      tryVerify(function() { return !tip.visible }, 1000, "nestaje na odlazak miša")
    }
    readonly property string long300: "I compared the two ways of building the list and the second one keeps every row aligned with the others, needs less code and no extra state. " +
        "The first needs a helper per row and breaks when the title wraps. I would go with the second, but it changes the buttons a little, so please say if that is fine."

    function test_06_card_without_answers_and_with_them_has_the_bubble_under_the_whole_card() {
      var svc = loadRealService()
      var island = openCard(svc, askJob({ said: long300, to: undefined, options: undefined }))
      checkBubble(island, long300)
      island.destroy(); svc.destroy()
      svc = loadRealService()
      island = openCard(svc, askJob({ said: long300 }))
      checkBubble(island, long300)
      island.destroy(); svc.destroy()
    }

    function test_07_the_bubble_goes_with_the_row_and_without_words_there_is_none() {
      var svc = loadRealService()
      var island = openCard(svc, askJob())
      var tip = findByName(island, "hintTip")
      hoverAsk(island)
      tryVerify(function() { return tip.visible }, 1000)
      svc.rawWait = []; svc.applyWait()
      tryVerify(function() { return !tip.visible }, 1500, "redak nestaje, oblačić ide s njim")
      island.destroy(); svc.destroy()
      svc = loadRealService()
      island = openCard(svc, askJob({ said: "" }))
      hoverAsk(island)
      wait(250)
      verify(!findByName(island, "hintTip").visible, "bez said nema oblačića")
      island.destroy(); svc.destroy()
    }

    function test_07b_a_long_bubble_stays_above_the_bottom_of_the_screen() {
      var svc = loadRealService()
      var island = openCard(svc, askJob({ said: "riječ ".repeat(400) }))
      island.height = 520  // a low screen
      hoverAsk(island)
      var tip = findByName(island, "hintTip")
      tryVerify(function() { return tip.visible }, 1000)
      wait(200)
      verify(tip.y + tip.height <= island.height, "unutar zaslona: " + (tip.y + tip.height) + " > " + island.height)
      island.destroy(); svc.destroy()
    }

    function test_07c_in_a_list_the_bubble_does_not_cross_the_card() {
      var svc = loadRealService()
      var a = askJob(), b = askJob({ key: "amp:z", where: "druga", ask: "Drugo pitanje?", text: "Drugo pitanje?", said: "Second description of the other one." })
      svc.rawWait = [a, b]; svc.applyWait()
      svc.queue([{ k: "alert", job: svc.wait[0] }])
      tryVerify(function() { return !!svc.shown }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      island.height = 1080
      tryVerify(function() { return island.up && island.rows.length > 0 }, 2000)
      wait(450)
      var pill = findByName(island, "islandPill"), tip = findByName(island, "hintTip")
      hoverAsk(island)
      tryVerify(function() { return tip.visible }, 1000)
      verify(tip.y >= pill.y + pill.height, "ne siječe se s karticom")
      island.destroy(); svc.destroy()
    }

    function test_07d_a_group_of_questions_says_only_open() {
      var svc = loadRealService()
      var row = mk(svc, askJob(), { jobs: [askJob(), askJob({ key: "amp:2" })] })
      compare(row.openText, "Otvori")
      compare(findByName(row, "rowAction").text, "Otvori")
      row.destroy(); svc.destroy()
    }

    function test_08_a_permission_keeps_its_command_and_other_kinds_keep_their_said() {
      var svc = loadRealService()
      var row = mk(svc, show(svc, permJob({ said: "Not for a permission, but if it were." })), { big: true })
      wait(450)
      verify(findByName(row, "permBlock").visible, "naredba ostaje vidljiva")
      verify(!findByName(row, "rowSaid").visible)
      row.destroy()
      var done = { key: "bot:d", kind: "done", app: "orca", name: "Doktor", text: "Gotovo", said: "Sve je gotovo i provjereno.", ms: 1000, at: Date.now() }
      row = mk(svc, done, { big: true })
      wait(450)
      verify(findByName(row, "rowSaid").visible, "gotov posao ostaje kakav jest")
      row.destroy()
      var err = { key: "bot:e", kind: "error", app: "orca", name: "Doktor", text: "Greška", ask: "Nešto je puklo", said: "Detalji greške su ovdje.", since: Date.now() }
      row = mk(svc, err, { big: true })
      wait(450)
      verify(findByName(row, "rowSaid").visible, "greška ostaje kakva jest")
      row.destroy(); svc.destroy()
    }
  }
}
