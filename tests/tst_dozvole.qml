import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// Dozvole Claudea na otoku (1.61.0): kartica pokazuje naredbu ili putanju doslovno, odgovor ima samo "Dozvoli"
// i "Odbij" (gumbi su odmah na kartici, 1.64.0), i za predugo, uz oznaku da je to samo početak; što se ne može vjerno pokazati može se samo odbiti ili otvoriti u Claudeu. Pravi Service, Island i Overview.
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
  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: false } }

  readonly property string cmd: "git push -u origin damir/h-102"
  function perm(text, over) {
    return Object.assign({ kind: "bash", text: text, rows: String(text).split("\n"), lines: "", fits: true, why: "", limit: 8, long: "Ovo otvori u Claudeu", id: "i1" }, over || {})
  }
  // Može li se dopustiti: nudi li se "Dozvoli" ili bi točna riječ ipak prošla.
  function allows(svc, j) {
    svc.answer(j, "Dozvoli")
    var went = svc.replies[j.key] === "sending"
    svc.setReply(j.key, "")
    return went || (j.options || []).indexOf("Dozvoli") >= 0
  }
  function job(p, over) {
    return Object.assign({ key: "cc:s1:100:" + p.id, kind: "need", app: "terminal", name: "Claude", avatar: "", text: "h-102 ostatak palete",
      where: "h-102 ostatak palete", ask: "Želi pokrenuti naredbu", perm: p, to: "ask:" + p.id, options: ["Dozvoli", "Odbij"], notes: [], best: -1,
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
      compare(got.options.join("|"), "Dozvoli|Odbij")
      // Osam redaka stane, devet ne (Python to ne bi rekao, ali ovdje se ne vjeruje).
      compare(show(svc, job(perm(many(8), { id: "i2" }))).to, "ask:i2")
      var nine = show(svc, job(perm(many(9), { id: "i3" })))
      compare(nine.options.join("|"), "Odbij")
      verify(!allows(svc, nine))
      compare(nine.ask, "Ovo otvori u Claudeu")
      svc.destroy()
    }

    function test_03_long_lines_are_measured_where_they_are_drawn() {
      var svc = loadRealService()
      // Python je rekao da stane, a redak se u kartici ipak lomi još jednom: nema odgovora.
      var got = show(svc, job(perm("x".repeat(900), { id: "i4", rows: ["x".repeat(900)] })))
      verify(!allows(svc, got))
      compare(got.ask, "Ovo otvori u Claudeu")
      var path = show(svc, job(perm("/" + "d/".repeat(400), { id: "i5", kind: "write", long: "Ovo otvori u Claudeu", rows: ["/" + "d/".repeat(400)] }), { ask: "Želi zapisati datoteku" }))
      verify(!allows(svc, path))
      compare(path.ask, "Ovo otvori u Claudeu")
      // Brojka redaka mora biti jednaka broju nacrtanih, i kad se ne lomi.
      verify(!allows(svc, show(svc, job(perm("a", { id: "i6", rows: ["a\nb"] })))), "redak koji se crta u dva retka")
      verify(!allows(svc, show(svc, job(perm("a", { id: "i7", rows: [] })))), "bez redaka nema odgovora")
      verify(!allows(svc, show(svc, job(perm("a", { id: "i9", rows: undefined })))), "bez rows nema odgovora")
      svc.destroy()
    }

    function test_04_what_ask_py_did_not_offer_whole_is_never_allowed() {
      var svc = loadRealService()
      verify(!allows(svc, show(svc, job(perm(cmd, { fits: false, why: "other" })))), "fits nije istina: ni slučajno")
      verify(!allows(svc, show(svc, job(perm(cmd), { options: ["Dozvoli", "Odbij", "Drugo"] }))))
      verify(!allows(svc, show(svc, job(perm(cmd), { options: ["Da", "Ne"] }))))
      verify(!allows(svc, show(svc, job(perm(""), { options: ["Dozvoli", "Odbij"] }))), "prazan tekst se ne odobrava")
      svc.destroy()
    }

    function test_05_only_the_exact_words_go_and_never_own_words() {
      var svc = loadRealService()
      var j = show(svc, job(perm(cmd)))
      ;["dozvoli", "Dozvoli ", "Drugo", "da", "", "Dopusti", "Uvijek dopusti"].forEach(function(t) {
        svc.answer(j, t)
        compare(svc.replies[j.key] || "", "", "ne ide: '" + t + "'")
      })
      svc.startTyping(j)
      compare(svc.typingKey, "", "nema vlastitih riječi uz dozvolu")
      svc.answer(j, "Odbij")
      compare(svc.replies[j.key], "sending")
      // Preko IPC-a (otok answer) dozvola se ne odgovara nikad, a pitanje i dalje.
      svc.setReply(j.key, "")
      compare(svc.answerBy(j.key, "Dozvoli"), "")
      var q = { key: "bot:q", kind: "need", name: "Doktor", app: "orca", text: "P", ask: "Što?", to: "x", options: ["A", "B"] }
      svc.rawWait = [q]; svc.applyWait()
      compare(svc.answerBy("bot:q", "A"), "sending")
      svc.destroy()
    }

    function test_06_a_stripped_job_cannot_be_allowed_even_when_asked_directly() {
      var svc = loadRealService()
      var j = job(perm(many(9)))
      svc.answer(j, "Dozvoli")  // posao s `to`, ali previše redaka
      compare(svc.replies[j.key] || "", "")
      var shown = show(svc, j)
      svc.answer(shown, "Dozvoli")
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
      svc.click(j, "Dozvoli")
      compare(svc.replies[j.key] || "", "", "gumbi nisu na zaslonu: klik ne vrijedi")
      svc.permShown(j.key)
      svc.startReply(j)
      svc.click(j, "Dozvoli")
      compare(svc.replies[j.key] || "", "", "dvoklik na Odgovori ne dopušta")
      svc.permSeen[j.key] = Date.now() - 800
      svc.click(j, "Dozvoli")
      compare(svc.replies[j.key] || "", "", "odmah iza Odgovori ne vrijedi ni kad su gumbi već dulje tu")
      svc.replyAt = Date.now() - 800
      svc.click(j, "Dozvoli")
      compare(svc.replies[j.key], "sending")
      svc.destroy()
    }

    function test_09_answers_do_not_pop_up_by_themselves() {
      var svc = loadRealService()
      var j = show(svc, job(perm(cmd)))
      svc.shown = { k: "alert", jobs: [j] }
      svc.popAnswers()
      compare(svc.replyKey, "", "dozvola ima svoje gumbe, ne otvara se sama")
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
      var j = job(perm(many(30), { fits: false, why: "long" }), { ask: "Ovo otvori u Claudeu", to: undefined, options: undefined })  // odgovoren ili istekao zahtjev: samo za otvoriti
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
      verify(texts.indexOf("Dozvoli") >= 0, "gumb Dozvoli: " + texts.join("|"))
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

    // ---- gumbi odmah na kartici (1.64.0)

    function test_15_the_buttons_are_on_the_card_at_once_and_a_quick_click_does_not_answer() {
      var svc = loadRealService()
      var island = openCard(svc, job(perm(cmd)))
      var j = svc.wait[0]
      var allow = findByName(island, "permAllow"), refuse = findByName(island, "permRefuse")
      verify(allow.visible && refuse.visible, "bez klika na Odgovori")
      compare(svc.replyKey, "")
      verify(allow.color.g > allow.color.r && refuse.color.r > refuse.color.g, "zeleno dopušta, crveno odbija")
      var buttons = findByName(island, "permButtons")
      verify(buttons.implicitWidth <= buttons.parent.width, "stane u karticu: " + buttons.implicitWidth + " / " + buttons.parent.width)
      svc.movedAt = 0
      verify(svc.permSeen[j.key] > 0, "redak je sam javio da su gumbi na zaslonu")
      svc.permSeen[j.key] = Date.now()
      allow.clicked()
      compare(svc.replies[j.key] || "", "", "klik odmah nakon pojave ne dopušta")
      wait(750)
      allow.clicked()
      compare(svc.replies[j.key], "sending")
      compare(svc.picks[j.key], "Dozvoli")
      verify(!buttons.enabled && allow.picked && !refuse.picked)
      island.destroy(); svc.destroy()
    }

    // ---- okrugli gumbi u zaglavlju kartice (1.89.0)

    function test_20_the_buttons_are_round_and_in_the_header_above_the_command() {
      var svc = loadRealService()
      var island = openCard(svc, job(perm(cmd)))
      var allow = findByName(island, "permAllow"), refuse = findByName(island, "permRefuse"), block = findByName(island, "permBlock")
      compare(allow.width, allow.height, "okrugao")
      compare(refuse.width, refuse.height, "okrugao")
      var top = allow.mapToItem(island, 0, 0).y, code = block.mapToItem(island, 0, 0).y
      verify(top + allow.height <= code, "gumbi su iznad naredbe, ne ispod: " + top + " / " + code)
      verify(allow.mapToItem(island, 0, 0).x > block.mapToItem(island, 0, 0).x + block.width / 2, "desno u zaglavlju")
      compare(allow.Accessible.name, "Dozvoli", "riječi su u oblačiću i za čitač")
      island.destroy(); svc.destroy()
    }

    function test_15b_too_long_can_be_allowed_and_the_card_says_it_is_only_a_start() {
      var svc = loadRealService()
      var long = function(over) { return job(perm(many(30), Object.assign({ fits: false, why: "long", rows: [], lines: "Samo početak, ukupno 30 redaka" }, over || {}))) }
      verify(allows(svc, show(svc, long())))
      verify(!allows(svc, show(svc, long({ lines: "" }))), "bez oznake da nije sve nema zelenog")
      verify(!allows(svc, show(svc, long({ why: "other" }))))
      verify(!allows(svc, show(svc, long({ text: "" }))))
      var island = openCard(svc, long())
      verify(findByName(island, "permAllow").visible && findByName(island, "permRefuse").visible)
      var code = findByName(island, "permCode"), marks = findByName(island, "permLines"), block = findByName(island, "permBlock")
      compare(code.lineCount, 3)
      verify(marks.visible && marks.y >= code.y + code.implicitHeight + code.implicitHeight / 3, "oznaka je ispod zadnjeg, blijedog retka")
      verify(marks.y + marks.height <= block.height, "i unutar bloka")
      verify(block.height < 120, "kartica ne raste s tekstom: " + block.height)
      island.destroy(); svc.destroy()
    }

    function test_16_what_cannot_be_shown_can_only_be_refused_and_keeps_the_numbers() {
      var svc = loadRealService()
      var p = perm(many(30), { fits: false, why: "other", rows: [] })
      var island = openCard(svc, job(p, { ask: "Ovo otvori u Claudeu", options: ["Odbij"] }))
      var j = svc.wait[0]
      verify(!findByName(island, "permAllow").visible, "nema zelenog gumba")
      verify(findByName(island, "permRefuse").visible)
      compare(findByName(island, "permCode").lineCount, 3, "samo početak")
      svc.startReply(j)
      svc.replyAt = Date.now() - 5000
      svc.pick(1)
      compare(svc.replies[j.key] || "", "", "tipka 1 ne radi ništa")
      svc.pick(2)
      compare(svc.replies[j.key], "sending")
      compare(svc.picks[j.key], "Odbij")
      island.destroy(); svc.destroy()
    }

    function test_17_a_new_file_shows_its_rows_and_anything_but_new_rows_is_not_allowed() {
      var svc = loadRealService()
      var p = function(diff) { return perm("/p/nova.txt", { kind: "write", lines: "+2", diff: diff, long: "Ovo otvori u Claudeu" }) }
      verify(!allows(svc, show(svc, job(p([])))), "bez sadržaja")
      verify(!allows(svc, show(svc, job(p([{ k: "+", t: "a" }, { k: "-", t: "b" }])))), "nova datoteka nema što obrisati")
      verify(!allows(svc, show(svc, job(p([{ k: "+", t: "a" }, { k: "…", t: "9 redaka" }])))), "izostavljeno nije viđeno")
      var island = openCard(svc, job(p([{ k: "+", t: "a" }, { k: "+", t: "b" }])))
      verify(findByName(island, "permDiff").visible)
      verify(findByName(island, "permAllow").visible)
      island.destroy(); svc.destroy()
    }

    function test_18_a_permission_that_changes_its_place_takes_no_click_at_once() {
      var svc = loadRealService()
      var mk = function(id) { return job(perm("ls " + id, { id: id })) }
      var a = mk("a"), b = mk("b"), c = mk("c")
      svc.rawWait = [a, b, c]; svc.applyWait(); svc.queue([{ k: "alert", job: c }])
      tryVerify(function() { return !!svc.shown }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryCompare(island.rows, "length", 3, 2000)
      wait(60)
      svc.movedAt = 0
      svc.rawWait = [a, c]; svc.applyWait()  // the middle one goes; the first stays, the last comes up under the mouse
      tryVerify(function() { return island.rows.length === 2 }, 2000)
      verify(Date.now() - svc.movedAt < 1200, "pomaknuta dozvola ne prima klik odmah")
      island.destroy(); svc.destroy()
    }

    function test_19_the_overview_has_the_same_buttons_and_stays_wide_enough() {
      var svc = loadRealService()
      show(svc, job(perm(cmd)))
      var view = overviewComp.createObject(root, { otok: svc, rows: [{ id: "need!x", kind: "need", jobs: [svc.wait[0]], big: true }], fresh: ({}) })
      wait(60)
      var buttons = findByName(view, "permButtons")
      verify(buttons.visible && findByName(view, "permAllow").visible)
      view.width = view.wanted
      wait(60)
      verify(buttons.implicitWidth <= buttons.parent.width, "stane u pregled: " + buttons.implicitWidth + " / " + buttons.parent.width)
      view.destroy(); svc.destroy()
    }
  }
}
