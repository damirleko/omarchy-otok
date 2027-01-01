import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Buttons.js" as B
import "izvor.js" as Izvor

// Jedna vrsta gumba (1.88.0): ista visina, rub i razmak (Buttons.js), sporedne radnje su okrugli ikonski gumbi
// s riječima u oblačiću, s riječima ostaje samo glavna radnja i ponuđeni odgovori.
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
  Component { id: rowComp; IslandRow { width: 400; live: true } }
  Component { id: chipComp; Chip {} }
  Component { id: linearComp; LinearCard { width: 420 } }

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
    name: "Gumbi"
    when: windowShown

    function mk(svc, j, props) {
      return rowComp.createObject(root, Object.assign({ otok: svc, kind: j.kind, jobs: [j] }, props || {}))
    }
    function all(item, out) {
      if (item.objectName !== undefined) out.push(item)
      var kids = item.children || []
      for (var i = 0; i < kids.length; i++) all(kids[i], out)
      return out
    }
    function iconButton(row, tip) {
      var found = all(row, []).filter(function(it) { return it.tip === tip && it.visible })
      compare(found.length, 1, "jedan gumb " + tip)
      compare(found[0].height, Style.space(B.SIZE), tip + " visina")
      compare(found[0].width, found[0].height, tip + " je okrugao")
      compare(found[0].Accessible.name, tip)
      return found[0]
    }

    function marked(chip, hue, tip) {
      verify(Qt.colorEqual(chip.ink, hue), tip + " znak " + chip.ink)
      verify(Qt.colorEqual(chip.color, Util.alpha(hue, 0.16)), tip + " podloga " + chip.color)
      verify(Qt.colorEqual(chip.border.color, Util.alpha(hue, 0.45)), tip + " rub " + chip.border.color)
    }
    function neutral(chip, tip) {
      verify(Qt.colorEqual(chip.border.color, Util.alpha(Commons.Color.popups.text, B.LINE)), tip + " rub ostaje")
      verify(Qt.colorEqual(chip.color, Util.alpha(Commons.Color.popups.text, 0.03)), tip + " podloga ostaje")
    }

    function lum(c) {
      function lin(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
      return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }
    function test_00_on_a_light_theme_the_colored_sign_can_be_read() {
      var was = [String(Commons.Color.background), String(Commons.Color.popups.background)]  // copies, not live references
      Commons.Color.background = "#eff1f5"
      Commons.Color.popups.background = "#eff1f5"
      var hues = [B.OWN, B.OPEN]
      for (var i = 0; i < hues.length; i++) {
        var c = chipComp.createObject(root, { glyph: "x", hue: hues[i] })
        var ground = Qt.tint(Commons.Color.popups.background, c.color)
        var ratio = (lum(ground) + 0.05) / (lum(c.ink) + 0.05)
        verify(ratio >= 3, hues[i] + " kontrast " + ratio.toFixed(2))
        c.destroy()
      }
      Commons.Color.background = was[0]
      Commons.Color.popups.background = was[1]
    }

    function test_01_one_shape() {
      var c = chipComp.createObject(root, { text: "Uredi" })
      compare(c.height, Style.space(B.SIZE))
      compare(c.radius, c.height / 2)
      verify(Qt.colorEqual(c.border.color, Util.alpha(Commons.Color.popups.text, B.LINE)))
      compare(c.tip, "", "gumb s riječima nema oblačić")
      c.destroy()
      c = chipComp.createObject(root, { text: "Drugo\u2026", glyph: "x" })
      compare(c.width, c.height, "sa znakom je okrugao")
      compare(c.tip, "Drugo\u2026", "riječi su u oblačiću")
      c.destroy()
    }

    function test_02_under_the_answers_the_other_two_are_icons() {
      var svc = loadRealService()
      var j = show(svc, askJob())
      var row = mk(svc, j, { big: true })
      svc.startReply(j)
      wait(450)
      marked(iconButton(row, "Drugo\u2026"), "#f0a33a", "olovka")
      marked(iconButton(row, row.openText), "#60a5fa", "strelica")
      row.destroy(); svc.destroy()
    }

    function test_03_beside_allow_and_refuse_opening_is_an_icon_as_high_as_they_are() {
      var svc = loadRealService()
      var j = show(svc, permJob())
      var row = mk(svc, j, { big: true })
      wait(450)
      var open = iconButton(row, "Otvori Claude")
      compare(findByName(row, "permAllow").height, open.height)
      compare(findByName(row, "permRefuse").height, open.height)
      marked(open, "#60a5fa", "strelica")
      verify(Qt.colorEqual(findByName(row, "permAllow").tint, "#3FB950"), "Dozvoli ostaje zelen")
      verify(Qt.colorEqual(findByName(row, "permRefuse").tint, "#F85149"), "Odbij ostaje crven")
      row.destroy(); svc.destroy()
    }

    function test_04_the_main_button_is_as_high_as_the_round_ones() {
      var svc = loadRealService()
      var row = mk(svc, show(svc, askJob()), { big: true, overview: true })
      wait(450)
      compare(findByName(row, "rowMain").height, Style.space(B.SIZE))
      neutral(iconButton(row, "Za 10 min"), "Za 10 min")
      neutral(iconButton(row, "Pro\u010ditano"), "Pro\u010ditano")
      row.destroy(); svc.destroy()
    }

    function test_05_beside_answering_a_finished_turn_opening_is_the_blue_arrow() {
      var svc = loadRealService()
      var row = mk(svc, show(svc, askJob({ kind: "done", ask: "", options: [], app: "orca", key: "bot:x", chat: "0b6f3c1e-2222-4444-8888-123456789abc" })), { big: true })
      wait(450)
      verify(row.talks, "red s kojim se razgovara")
      marked(iconButton(row, row.openText), "#60a5fa", "strelica")
      row.destroy(); svc.destroy()
    }

    function test_06_the_round_buttons_of_linear_are_the_same() {
      var svc = loadRealService()
      var card = linearComp.createObject(root, { otok: svc, jobs: [{ key: "linear:1", kind: "linear", ident: "H-1", title: "T", priority: 2, state: "started", stateName: "In Progress" }] })
      var close = findByName(card, "linearClose"), open = findByName(card, "linearOpenButton")
      compare(close.height, Style.space(B.SIZE))
      compare(close.width, close.height)
      compare(open.height, close.height)
      compare(open.width, open.height)
      compare(close.Accessible.name, "Zatvori")
      compare(open.Accessible.name, "Otvori H-1 u Linearu")
      card.destroy(); svc.destroy()
    }
  }
}
