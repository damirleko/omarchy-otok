import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import ".."

// Dozvole Claudea na otoku (1.61.0): kartica pokazuje naredbu ili putanju doslovno, odgovor ima samo "Dopusti jednom"
// i "Odbij", a što se ne može pokazati cijelo ostaje bez odgovora (ostaje samo otvaranje Claudea). Pravi Service, Island i Overview.
Item {
  id: root
  width: 960
  height: 700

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
    xhr.open("GET", Qt.resolvedUrl("../Service.qml"), false)
    xhr.send()
    var src = xhr.responseText.replace("Island { otok: root }", "Item {}")
    var svc = Qt.createQmlObject(src, root, Qt.resolvedUrl("../Service.qml"))
    if (!svc) throw new Error("Service.qml se ne može učitati (QML_XHR_ALLOW_FILE_READ=1)")
    svc.demo = true  // nikad prava obavijest ni otvaranje prozora
    return svc
  }
  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1920, height: 1080 })
  function loadIsland(svc) {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../Island.qml"), false)
    xhr.send()
    testOtok = svc
    var src = xhr.responseText.replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen")
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../Island.qml"))
  }
  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: false } }

  readonly property string cmd: "git push -u origin damir/h-102"
  function perm(text, over) {
    return Object.assign({ kind: "bash", text: text, rows: String(text).split("\n"), lines: "", fits: true, why: "", limit: 8, long: "Naredba je preduga za otok", id: "i1" }, over || {})
  }
  function job(p, over) {
    return Object.assign({ key: "cc:s1:100:" + p.id, kind: "need", app: "terminal", name: "Claude Work", avatar: "", text: "h-102 ostatak palete",
      where: "h-102 ostatak palete", ask: "Želi pokrenuti naredbu", perm: p, to: "ask:" + p.id, options: ["Dopusti jednom", "Odbij"], notes: [], best: -1,
      said: "", since: Date.now(), pids: [], tx: "" }, over || {})
  }
  function show(svc, j) {
    svc.rawWait = [j]
    svc.applyWait()
    return svc.wait[0]
  }
  function many(n) { var l = []; for (var i = 0; i < n; i++) l.push("red " + i); return l.join("\n") }

  TestCase {
    name: "Dozvole"
    when: windowShown

    // Kartica otoka s tim zahtjevom, kao kad stigne alert.
    function openCard(svc, j) {
      svc.rawWait = [j]; svc.applyWait(); svc.queue([{ k: "alert", job: j }])
      tryVerify(function() { return !!svc.shown }, 2000, "pitanje stiglo")
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000, "kartica se otvorila")
      wait(60)
      return island
    }

    function test_01_title_says_claude_asks_for_permission() {
      var svc = loadRealService()
      compare(svc.alertTitle(job(perm(cmd))), "Claude traži dozvolu")
      compare(svc.alertTitle({ name: "Doktor", kind: "need" }), "Doktor te pita")
      compare(svc.alertTitle({ name: "Doktor", kind: "error" }), "Doktor je zapeo")
      svc.destroy()
    }

    function test_02_what_fits_is_answerable_and_the_same_object() {
      var svc = loadRealService()
      var j = job(perm(cmd))
      var got = show(svc, j)
      verify(got === j, "nepromijenjen posao ostaje isti objekt")
      compare(got.to, "ask:i1")
      compare(got.options.join("|"), "Dopusti jednom|Odbij")
      // Osam redaka stane, devet ne (Python to ne bi rekao, ali ovdje se ne vjeruje).
      compare(show(svc, job(perm(many(8), { id: "i2" }))).to, "ask:i2")
      var nine = show(svc, job(perm(many(9), { id: "i3" })))
      compare(nine.to, "")
      compare(nine.options.length, 0)
      compare(nine.ask, "Naredba je preduga za otok")
      svc.destroy()
    }

    function test_03_long_lines_are_measured_where_they_are_drawn() {
      var svc = loadRealService()
      // Python je rekao da stane, a redak se u kartici ipak lomi još jednom: nema odgovora.
      var got = show(svc, job(perm("x".repeat(900), { id: "i4", rows: ["x".repeat(900)] })))
      compare(got.to, "")
      compare(got.ask, "Naredba je preduga za otok")
      var path = show(svc, job(perm("/" + "d/".repeat(400), { id: "i5", kind: "write", long: "Ovo otvori u Claudeu", rows: ["/" + "d/".repeat(400)] }), { ask: "Želi zapisati datoteku" }))
      compare(path.to, "")
      compare(path.ask, "Ovo otvori u Claudeu")
      // Brojka redaka mora biti jednaka broju nacrtanih, i kad se ne lomi.
      compare(show(svc, job(perm("a", { id: "i6", rows: ["a\nb"] }))).to, "", "redak koji se crta u dva retka")
      compare(show(svc, job(perm("a", { id: "i7", rows: [] }))).to, "", "bez redaka nema odgovora")
      compare(show(svc, job(perm("a", { id: "i9", rows: undefined }))).to, "", "bez rows nema odgovora")
      compare(path.to, "")
      svc.destroy()
    }

    function test_04_what_ask_py_did_not_offer_whole_gets_no_answer() {
      var svc = loadRealService()
      verify(!show(svc, job(perm(cmd, { fits: false, why: "other" }))).to, "fits nije istina: ni slučajno")
      compare(show(svc, job(perm(cmd), { options: ["Dopusti jednom", "Odbij", "Drugo"] })).to, "")
      compare(show(svc, job(perm(cmd), { options: ["Da", "Ne"] })).to, "")
      compare(show(svc, job(perm(""), { options: ["Dopusti jednom", "Odbij"] })).to, "", "prazan tekst se ne odobrava")
      svc.destroy()
    }

    function test_05_only_the_exact_words_go_and_never_own_words() {
      var svc = loadRealService()
      var j = show(svc, job(perm(cmd)))
      ;["dopusti jednom", "Dopusti jednom ", "Drugo", "da", "", "Dopusti", "Uvijek dopusti"].forEach(function(t) {
        svc.answer(j, t)
        compare(svc.replies[j.key] || "", "", "ne ide: '" + t + "'")
      })
      svc.startTyping(j)
      compare(svc.typingKey, "", "nema vlastitih riječi uz dozvolu")
      svc.answer(j, "Odbij")
      compare(svc.replies[j.key], "sending")
      // Preko IPC-a (otok answer) dozvola se ne odgovara nikad, a pitanje i dalje.
      svc.setReply(j.key, "")
      compare(svc.answerBy(j.key, "Dopusti jednom"), "")
      var q = { key: "bot:q", kind: "need", name: "Doktor", app: "orca", text: "P", ask: "Što?", to: "x", options: ["A", "B"] }
      svc.rawWait = [q]; svc.applyWait()
      compare(svc.answerBy("bot:q", "A"), "sending")
      svc.destroy()
    }

    function test_06_a_stripped_job_cannot_be_answered_even_when_asked_directly() {
      var svc = loadRealService()
      var j = job(perm(many(9)))
      svc.answer(j, "Dopusti jednom")  // posao s `to`, ali previše redaka
      compare(svc.replies[j.key] || "", "")
      var shown = show(svc, j)
      svc.answer(shown, "Dopusti jednom")
      compare(svc.replies[j.key] || "", "")
      svc.destroy()
    }

    function test_07_keys_one_two_three_and_no_own_words() {
      var svc = loadRealService()
      var j = show(svc, job(perm(cmd)))
      svc.replyKey = j.key
      svc.replyAt = Date.now() - 500
      svc.pick(1)
      compare(svc.replies[j.key] || "", "", "tipka odmah iza otvaranja nije za ovu dozvolu")
      svc.replyAt = Date.now() - 5000
      svc.pick(4)
      compare(svc.typingKey, "")
      compare(svc.replies[j.key] || "", "")
      svc.pick(2)
      compare(svc.replies[j.key], "sending")
      svc.setReply(j.key, "")
      svc.replyAt = Date.now() - 5000
      svc.pick(3)  // "Otvori" umjesto vlastitih riječi
      compare(svc.typingKey, "")
      compare(svc.wait.length, 0, "otvoreno u Claudeu: kartica ode")
      svc.destroy()
    }

    function test_08_a_click_right_after_odgovori_does_not_answer() {
      var svc = loadRealService()
      var j = show(svc, job(perm(cmd)))
      svc.startReply(j)
      svc.click(j, "Dopusti jednom")
      compare(svc.replies[j.key] || "", "", "dvoklik na Odgovori ne dopušta")
      svc.replyAt = Date.now() - 800
      svc.click(j, "Dopusti jednom")
      compare(svc.replies[j.key], "sending")
      svc.destroy()
    }

    function test_09_answers_do_not_pop_up_by_themselves() {
      var svc = loadRealService()
      var j = show(svc, job(perm(cmd)))
      svc.shown = { k: "alert", jobs: [j] }
      svc.popAnswers()
      compare(svc.replyKey, "", "dozvola se otvara samo klikom na Odgovori")
      var q = { key: "bot:q", kind: "need", name: "Doktor", app: "orca", text: "P", ask: "Što?", to: "x", options: ["A", "B"] }
      svc.rawWait = [q]; svc.applyWait()
      svc.shown = { k: "alert", jobs: [q] }
      svc.popAnswers()
      compare(svc.replyKey, "bot:q", "pitanja rade kao prije")
      svc.destroy()
    }

    function test_10_the_card_shows_the_command_verbatim_and_whole() {
      var svc = loadRealService()
      var odd = "echo *.tmp _a_ **b** `c` [d](e)\n# \"x\" '$HOME'   y\n" + "x".repeat(35) + "↩\nrm"
      var j = job(perm(odd), { key: "cc:s1:100:i1" })
      var island = openCard(svc, j)
      var block = findByName(island, "permBlock"), code = findByName(island, "permCode")
      verify(block.visible)
      compare(code.text, odd, "doslovno, ni znak promijenjen")
      compare(code.textFormat, Text.PlainText)
      verify(!code.truncated, "nije skraćeno")
      compare(code.lineCount, 4)
      verify(code.width >= Style.space(300), "blok je barem toliko širok koliko ga je Service mjerio")
      compare(findByName(island, "rowTitle").text, "Claude traži dozvolu")
      island.destroy(); svc.destroy()
    }

    function test_11_the_longest_that_fits_is_not_cut_in_the_card_nor_in_the_overview() {
      var svc = loadRealService()
      var text = many(8)
      var j = job(perm(text))
      var island = openCard(svc, j)
      var code = findByName(island, "permCode")
      verify(!code.truncated)
      compare(code.lineCount, 8)
      island.destroy()
      var view = overviewComp.createObject(root, { otok: svc, rows: [{ id: "need!x", kind: "need", jobs: [svc.wait[0]], big: true }], fresh: ({}) })
      wait(60)
      code = findByName(view, "permCode")
      verify(code && findByName(view, "permBlock").visible)
      compare(code.text, text)
      verify(!code.truncated)
      compare(code.lineCount, 8)
      verify(code.width >= Style.space(300), "i u pregledu je blok barem tako širok: " + code.width)
      view.destroy(); svc.destroy()
    }

    function test_12_too_long_shows_its_start_and_only_opens_claude() {
      var svc = loadRealService()
      var j = job(perm(many(30), { fits: false, why: "long" }), { ask: "Naredba je preduga za otok", to: undefined, options: undefined })
      var island = openCard(svc, j)
      var code = findByName(island, "permCode")
      verify(code.truncated, "samo početak")
      compare(code.lineCount, 3)
      verify(findByName(island, "permBlock").height < 120, "ne raste s dugom naredbom")
      verify(!svc.wait[0].to)
      island.destroy(); svc.destroy()
    }

    function test_13_no_own_words_chip_for_a_permission() {
      var svc = loadRealService()
      var j = show(svc, job(perm(cmd)))
      var island = openCard(svc, j)
      svc.startReply(j)
      wait(400)
      var texts = []
      function walk(it) { if (it.text !== undefined && it.visible) texts.push(String(it.text)); (it.children || []).forEach(walk) }
      walk(island)
      verify(texts.indexOf("Dopusti jednom") >= 0, "gumb Dopusti jednom: " + texts.join("|"))
      verify(texts.indexOf("Odbij") >= 0)
      verify(texts.indexOf("Drugo…") < 0, "nema Drugo…")
      island.destroy(); svc.destroy()
    }

    function test_14_a_new_request_does_not_inherit_what_was_open() {
      var svc = loadRealService()
      var a = show(svc, job(perm(cmd)))
      svc.startReply(a)
      compare(svc.replyKey, a.key)
      var b = show(svc, job(perm("rm -rf /tmp/x", { id: "i9" })))
      verify(b.key !== a.key)
      compare(svc.replyKey, "", "Odgovori otvoren za staru dozvolu ne ostaje otvoren za novu")
      svc.destroy()
    }
  }
}
