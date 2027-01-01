import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// Odgovori na Claudeova pitanja s više pitanja i s više dopuštenih odgovora (1.65.0): skice A (kvačice), B (jedan odgovor vodi dalje),
// C (pregled prije slanja). Pravi Service, Island i Overview; odabir živi u Service.drafts.
Item {
  id: root
  width: 1920
  height: 900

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
  function findAll(item, name, out) {
    out = out || []
    if (!item) return out
    if (item.objectName === name) out.push(item)
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) findAll(kids[i], name, out)
    return out
  }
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

  function q(text, options, multi, extra) {
    return Object.assign({ ask: text, options: options, notes: options.map(function() { return "" }), best: -1, multi: !!multi }, extra || {})
  }
  readonly property var features: q("Što ide u ovu verziju?", ["Limiti", "Bilješke", "Podsjetnik"], true)
  readonly property var slot: q("Kada ide na traku?", ["Odmah", "Navečer"], false, { notes: ["Restart shella čim prođu testovi", ""], best: 0 })
  readonly property var slot2: q("Treće?", ["X", "Y"], false)
  function job(qs, over) {
    return Object.assign({ key: "cc:s1:100", kind: "need", app: "terminal", name: "Claude", avatar: "", text: "otok 1.65.0", where: "otok 1.65.0",
      ask: qs[0].ask, to: "ask:i1", options: qs[0].options, notes: qs[0].notes, best: qs[0].best, qs: qs, said: "", since: Date.now(), pids: [], tx: "" }, over || {})
  }
  function show(svc, j) {
    svc.rawWait = [j]
    svc.applyWait()
    return svc.wait[0]
  }

  TestCase {
    name: "VisePitanja"
    when: windowShown

    function openCard(svc, j) {
      svc.rawWait = [j]; svc.applyWait(); svc.queue([{ k: "alert", job: j }])
      tryVerify(function() { return !!svc.shown }, 2000, "pitanje stiglo")
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000, "kartica se otvorila")
      wait(60)
      return island
    }

    function test_01_one_answer_questions_stay_as_they_were() {
      var svc = loadRealService()
      var j = show(svc, { key: "cc:s9:1", kind: "need", app: "terminal", name: "Claude", text: "P", ask: "Što?", to: "ask:x1", options: ["A", "B"], notes: [], best: -1, said: "" })
      compare(svc.view(j), null)
      svc.click(j, "A")
      compare(svc.replies[j.key], "sending")
      svc.destroy()
    }

    function test_02_several_answers_tick_and_dalje_needs_one() {
      var svc = loadRealService()
      var j = show(svc, job([features, slot]))
      var v = svc.view(j)
      compare([v.step, v.count, v.review, v.can, v.label, v.q.multi], [0, 2, false, false, "Dalje", true])
      svc.forward(j)
      compare(svc.view(j).step, 0, "Dalje bez odabira ne radi")
      svc.choose(j, "Limiti"); svc.choose(j, "Bilješke")
      verify(svc.ticked(j, "Limiti") && svc.ticked(j, "Bilješke") && !svc.ticked(j, "Podsjetnik"))
      verify(svc.view(j).can)
      compare(svc.replies[j.key] || "", "", "kvačica ništa ne šalje")
      svc.choose(j, "Limiti")
      verify(!svc.ticked(j, "Limiti"), "drugi klik isključuje")
      svc.choose(j, "Nešto što se ne nudi")
      compare(svc.draftOf(j).sel[0].join("|"), "Bilješke")
      svc.destroy()
    }

    function test_03_one_answer_goes_on_back_returns_and_the_review_comes_before_sending() {
      var svc = loadRealService()
      var j = show(svc, job([features, slot]))
      svc.choose(j, "Limiti"); svc.choose(j, "Podsjetnik")
      svc.forward(j)
      compare(svc.view(j).step, 1)
      compare(svc.view(j).label, "Dalje")
      verify(!svc.view(j).can)
      svc.choose(j, "Navečer")  // jedan odgovor: odmah vodi na pregled
      var v = svc.view(j)
      verify(v.review)
      compare(v.label, "Pošalji")
      compare(JSON.stringify(v.rows), JSON.stringify([{ ask: features.ask, text: "Limiti, Podsjetnik" }, { ask: slot.ask, text: "Navečer" }]))
      compare(svc.replies[j.key] || "", "", "pregled još ništa ne šalje")
      svc.backward(j)
      verify(!svc.view(j).review); compare(svc.view(j).step, 1)
      verify(svc.ticked(j, "Navečer"), "odabrano ostaje kad se vratiš")
      svc.backward(j)
      compare(svc.view(j).step, 0)
      verify(svc.ticked(j, "Limiti"))
      verify(!svc.view(j).back)
      svc.forward(j)
      svc.choose(j, "Odmah")  // promijenjen odgovor
      compare(svc.view(j).rows[1].text, "Odmah")
      compare(JSON.parse(svc.payload(j)).a.length, 2)
      compare(svc.payload(j), JSON.stringify({ a: [["Limiti", "Podsjetnik"], ["Odmah"]] }))
      compare(svc.replies[j.key] || "", "")
      svc.forward(j)  // Pošalji
      compare(svc.replies[j.key], "sending")
      compare(svc.picks[j.key], "Limiti, Podsjetnik · Odmah")
      svc.destroy()
    }

    function test_04_one_question_with_several_answers_has_no_review() {
      var svc = loadRealService()
      var j = show(svc, job([features]))
      var v = svc.view(j)
      compare([v.count, v.label], [1, "Pošalji"])
      verify(!v.back)
      svc.forward(j)
      compare(svc.replies[j.key] || "", "", "ništa odabrano: ne šalje")
      svc.choose(j, "Bilješke")
      compare(svc.payload(j), JSON.stringify({ a: [["Bilješke"]] }))
      svc.forward(j)
      compare(svc.replies[j.key], "sending")
      svc.destroy()
    }

    function test_05_own_words_for_every_question() {
      var svc = loadRealService()
      var j = show(svc, job([features, slot]))
      svc.choose(j, "Limiti")
      svc.ownWords(j, "  svoje  ")  // uz kvačice, pa dalje
      compare(svc.view(j).step, 1)
      compare(svc.draftOf(j).own[0], "svoje")
      svc.ownWords(j, "Možda sutra")  // jedan odgovor: vlastite riječi su odgovor, pregled
      verify(svc.view(j).review)
      compare(svc.payload(j), JSON.stringify({ a: [["Limiti", "svoje"], ["Možda sutra"]] }))
      svc.backward(j)
      svc.choose(j, "Odmah")  // odgovor s ponude zamjenjuje vlastite riječi
      compare(svc.payload(j), JSON.stringify({ a: [["Limiti", "svoje"], ["Odmah"]] }))
      svc.ownWords(j, "")
      compare(svc.draftOf(j).own[1], "", "prazno se ne računa")
      svc.destroy()
    }

    function test_06_words_equal_to_an_offer_are_that_offer_and_never_twice() {
      var svc = loadRealService()
      var j = show(svc, job([features]))
      svc.choose(j, "Limiti")
      svc.ownWords(j, "Limiti")
      compare(svc.payload(j), JSON.stringify({ a: [["Limiti"]] }))
      svc.destroy()
    }

    function test_07_the_choice_stays_when_the_card_closes_and_goes_with_its_question() {
      var svc = loadRealService()
      var j = show(svc, job([features, slot]))
      svc.choose(j, "Podsjetnik"); svc.forward(j)
      svc.close()
      compare(svc.view(j).step, 1)
      verify(svc.draftOf(j).sel[0][0] === "Podsjetnik")
      // isto pitanje, isti posao koji stigne iznova
      var again = show(svc, job([features, slot]))
      compare(svc.view(again).step, 1)
      // novo pitanje iste sesije (drugi id) počinje prazno
      var other = show(svc, job([features, slot], { to: "ask:i2", key: "cc:s1:200" }))
      compare(svc.view(other).step, 0)
      verify(!svc.view(other).can)
      compare(Object.keys(svc.drafts).length, 0, "staro pitanje je otišlo i njegov odabir s njim")
      // odgovoreno u Claudeu: posao nestane, odabir s njim
      svc.choose(other, "Limiti")
      compare(Object.keys(svc.drafts).length, 1)
      svc.rawWait = []; svc.applyWait()
      compare(Object.keys(svc.drafts).length, 0)
      svc.destroy()
    }

    function test_08_a_draft_is_never_written_down() {
      var svc = loadRealService()
      var j = show(svc, job([features]))
      svc.choose(j, "Limiti")
      compare(svc.replies[j.key] || "", "")
      var other = loadRealService()
      compare(Object.keys(other.drafts).length, 0, "nova instanca (restart) ne zna ništa")
      svc.destroy(); other.destroy()
    }

    function test_09_only_the_buttons_answer_a_many_question() {
      var svc = loadRealService()
      var j = show(svc, job([features, slot]))
      compare(svc.answerBy(j.key, "Limiti"), "")
      svc.answer(j, "Limiti")
      svc.answer(j, "{\"a\":[[\"Limiti\"],[\"Odmah\"]]}")
      compare(svc.replies[j.key] || "", "", "ni IPC ni sirovi tekst ne šalju odgovore više pitanja")
      svc.destroy()
    }

    function test_10_keys_numbers_tick_enter_goes_on_and_one_more_is_own_words() {
      var svc = loadRealService()
      var j = show(svc, job([features, slot]))
      svc.keys = true
      svc.replyKey = j.key
      svc.replyAt = Date.now() - 5000
      svc.pick(1); svc.pick(3)
      compare(svc.draftOf(j).sel[0].join("|"), "Limiti|Podsjetnik")
      svc.pick(1)
      compare(svc.draftOf(j).sel[0].join("|"), "Podsjetnik", "broj isključuje kvačicu")
      svc.replyAt = Date.now() - 100
      svc.enterKey()
      compare(svc.view(j).step, 0, "Enter odmah iza otvaranja ne vrijedi")
      svc.replyAt = Date.now() - 5000
      svc.enterKey()
      compare(svc.view(j).step, 1)
      svc.replyAt = Date.now() - 5000
      svc.pick(2)  // jedan odgovor: bira i vodi na pregled
      verify(svc.view(j).review)
      svc.replyAt = Date.now() - 5000
      svc.pick(1)
      verify(svc.view(j).review, "na pregledu brojevi ništa ne biraju")
      svc.replyAt = Date.now() - 5000
      svc.enterKey()
      compare(svc.replies[j.key], "sending")
      svc.setReply(j.key, "")
      var k = show(svc, job([features, slot], { to: "ask:i3", key: "cc:s1:300" }))
      svc.replyKey = k.key
      svc.replyAt = Date.now() - 5000
      svc.pick(4)
      compare(svc.typingKey, k.key, "broj iza odgovora su vlastite riječi")
      svc.destroy()
    }

    function test_11_the_card_shows_ticks_counter_and_buttons() {
      var svc = loadRealService()
      var island = openCard(svc, job([features, slot]))
      svc.startReply(svc.wait[0])
      svc.movedAt = 0
      tryVerify(function() { return root.findAll(island, "answer").length === 3 }, 2000, "tri odgovora")
      var rows = root.findAll(island, "answer")
      verify(rows.every(function(a) { return a.checkable }), "kvačice")
      verify(rows.every(function(a) { return !a.checked }))
      compare(root.findByName(island, "count").text, "1 / 2")
      verify(root.findByName(island, "count").visible)
      verify(!root.findByName(island, "back").visible)
      var next = root.findByName(island, "forward")
      verify(next.visible); verify(!next.enabled); compare(next.text, "Dalje")
      compare(root.findByName(island, "rowAsk").text, features.ask)
      rows[0].clicked(); rows[1].clicked()
      tryVerify(function() { return root.findAll(island, "answer")[0].checked && root.findAll(island, "answer")[1].checked }, 2000, "dvije kvačice")
      verify(!root.findAll(island, "answer")[2].checked)
      verify(next.enabled)
      svc.movedAt = 0
      next.clicked()
      tryVerify(function() { return root.findByName(island, "count").text === "2 / 2" }, 2000, "drugo pitanje")
      compare(root.findByName(island, "rowAsk").text, slot.ask)
      rows = root.findAll(island, "answer")
      compare(rows.length, 2)
      verify(rows.every(function(a) { return !a.checkable }), "jedan odgovor: bez kvačice")
      verify(root.findByName(island, "back").visible)
      svc.movedAt = 0
      rows[1].clicked()
      tryVerify(function() { return root.findAll(island, "review").length === 2 }, 2000, "pregled")
      compare(root.findByName(island, "rowAsk").text, "Tvoji odgovori")
      compare(root.findAll(island, "reviewAnswer").map(function(t) { return t.text }).join("|"), "Limiti, Bilješke|Navečer")
      compare(root.findAll(island, "answer").length, 0)
      verify(!root.findByName(island, "ownWords").visible, "na pregledu nema Drugo…")
      compare(root.findByName(island, "forward").text, "Pošalji")
      verify(!root.findByName(island, "count").visible)
      root.findByName(island, "back").clicked()
      tryVerify(function() { return root.findAll(island, "answer").length === 2 }, 2000, "natrag na pitanje")
      verify(root.findAll(island, "answer")[1].checked, "prije odabrano je označeno")
      svc.movedAt = 0
      root.findAll(island, "answer")[0].clicked()
      tryVerify(function() { return root.findAll(island, "review").length === 2 }, 2000)
      wait(450)  // a second click on "Pošalji" right after the answer moved the card is not meant (1.70.1)
      root.findByName(island, "forward").clicked()
      tryVerify(function() { return svc.replies["cc:s1:100"] === "sending" }, 2000, "poslano")
      compare(svc.picks["cc:s1:100"], "Limiti, Bilješke · Odmah")
      island.destroy(); svc.destroy()
    }

    function test_12_the_field_takes_own_words_for_the_question() {
      var svc = loadRealService()
      var island = openCard(svc, job([features, slot]))
      svc.startReply(svc.wait[0])
      svc.movedAt = 0
      tryVerify(function() { return root.findAll(island, "answer").length === 3 }, 2000)
      root.findByName(island, "ownWords").clicked()
      tryVerify(function() { return svc.typingKey === "cc:s1:100" }, 2000, "polje otvoreno")
      svc.ownWords(svc.wait[0], "svoje riječi")
      compare(svc.typingKey, "")
      compare(svc.view(svc.wait[0]).step, 1)
      island.destroy(); svc.destroy()
    }

    function test_14_a_second_click_right_after_the_step_does_not_answer_the_next_question() {
      var svc = loadRealService()
      var j = show(svc, job([slot, features, slot2]))
      svc.movedAt = 0
      svc.click(j, "Odmah")
      compare(svc.view(j).step, 1)
      svc.click(j, "Limiti")  // dvoklik: padne na odgovor idućeg pitanja
      compare(svc.draftOf(j).sel[1].length, 0)
      svc.keys = true; svc.replyKey = j.key
      svc.pick(1)
      compare(svc.draftOf(j).sel[1].length, 0, "ni broj odmah iza prijelaza")
      svc.replyAt = Date.now() - 5000
      svc.pick(1)
      compare(svc.draftOf(j).sel[1].join("|"), "Limiti")
      svc.destroy()
    }

    function test_15_own_words_can_be_taken_back() {
      var svc = loadRealService()
      var j = show(svc, job([features]))
      svc.choose(j, "Limiti")
      svc.ownWords(j, "greška")
      compare(svc.view(j).step, 0, "jedno pitanje: ostaje na pitanju")
      compare(svc.view(j).own, "greška")
      svc.choose(j, "greška")  // klik na redak vlastitih riječi ga ukloni
      compare(svc.payload(j), JSON.stringify({ a: [["Limiti"]] }))
      var k = show(svc, job([slot, features], { to: "ask:i5", key: "cc:s1:500" }))
      svc.ownWords(k, "nešto")
      compare(svc.view(k).step, 1)
      svc.backward(k)
      compare(svc.view(k).own, "nešto")
      svc.choose(k, "nešto")
      verify(!svc.view(k).can)
      svc.destroy()
    }

    function test_16_the_card_shows_his_own_words_as_a_row_to_tick_off() {
      var svc = loadRealService()
      var island = openCard(svc, job([features]))
      svc.startReply(svc.wait[0]); svc.movedAt = 0
      tryVerify(function() { return root.findAll(island, "answer").length === 3 }, 2000)
      svc.ownWords(svc.wait[0], "svoje")
      tryVerify(function() { return root.findAll(island, "answer").length === 4 }, 2000, "redak vlastitih riječi")
      var rows = root.findAll(island, "answer")
      compare(rows[3].text, "svoje"); verify(rows[3].checked)
      rows[3].clicked()
      tryVerify(function() { return root.findAll(island, "answer").length === 3 }, 2000, "uklonjen")
      island.destroy(); svc.destroy()
    }

    function test_17_too_long_own_words_are_not_taken() {
      var svc = loadRealService()
      var j = show(svc, job([features]))
      var long = ""
      for (var i = 0; i < 2001; i++) long += "x"
      svc.ownWords(j, long)
      compare(svc.draftOf(j).own[0], "")
      svc.destroy()
    }

    function test_13_a_long_answer_of_four_questions_is_one_whole_payload() {
      var svc = loadRealService()
      var four = [features, slot, q("Treće?", ["a", "b"], false), q("Četvrto?", ["c", "d"], true)]
      var j = show(svc, job(four))
      var words = ""
      for (var i = 0; i < 2000; i++) words += "č"
      svc.choose(j, "Limiti"); svc.ownWords(j, words)
      svc.choose(j, "Odmah"); svc.choose(j, "b")
      svc.ownWords(j, words)
      var t = JSON.parse(svc.payload(j))
      compare(t.a.length, 4)
      compare(t.a[0][1].length, 2000)
      compare(t.a[3][0].length, 2000)
      svc.destroy()
    }
  }
}
