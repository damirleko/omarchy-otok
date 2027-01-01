import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Buttons.js" as B
import "izvor.js" as Izvor

// 1.94.0: the signs of the parts (PRs, Linear, the clock of the day, the pen, the gauge) stand in circles as big as a
// round Chip, and a sign is in the middle of its circle by what is drawn of it.
// Uses the real Service.qml and Overview.qml.
Rectangle {
  id: root
  width: 1050
  height: 950
  color: "black"

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function one(item, name) { var r = find(item, name); return r.length ? r[0] : null }

  Component { id: overviewComp; Overview { width: 940; rows: []; fresh: ({}); more: 0; live: true } }
  Component { id: chipComp; Chip {} }
  // Eight times as large, so the middle of the ink is read to an eighth of a pixel; over everything else.
  Rectangle { id: stage; z: 1000; width: 40; height: 40; scale: 8; transformOrigin: Item.TopLeft; color: "black"; visible: false }

  function setup(list) {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    s.listKind = list || "prs"
    s.takeNews({ open: [{ number: 7, title: "Popravak", url: "https://github.com/x/y/pull/7", repo: "y", author: "damirleko", at: Date.now() }],
      linear: { issues: [{ id: "H-103", number: 103, title: "Brisanje praznih paleta", url: "https://linear.app/h/issue/H-103/x", team: "H", teamId: "T1",
      state: "started", stateId: "s", stateName: "In Progress", priority: 2, updated: Date.now() / 1000, pr: null, branchName: "damir/h-103" }], at: Date.now(), why: "", states: {}, ops: [] } })
    s.limits = [{ provider: "claude", accountId: "max", account: "Max", accountFull: "Claude Max", plan: "Max 5x", active: true, paused: false, group: "Claude", short: "5h", rowLabel: "5 h",
      name: "Claude Max 5 sati", pct: 21, stale: false, resetsAt: Date.now() / 1000 + 4350, resets: "", fetched: 1, main: true }]
    s.done = [{ id: "chat:a", key: "a0", at: Date.now(), app: "claude", name: "Claude", text: "Posao", ms: 60000, said: "Gotovo", branch: "", steps: [] }]
    var v = overviewComp.createObject(root, { otok: s })
    return { s: s, v: v }
  }
  function gone(x) { x.v.destroy(); x.s.destroy() }

  TestCase {
    name: "Ikone194"
    when: windowShown

    function init() { Style.reduceMotion = true; mouseMove(root, root.width - 2, root.height - 2) }

    function headSign(x, part) { return one(one(x.v, part), "headSign") }
    function circle(x, part) { return one(one(x.v, part), "prsHeadCircle") }
    function sections(x) { return ["prsPart", "timelinePart", "jotPart", "limitsPart"].map(function(p) { return circle(x, p) }) }
    function near(a, b, eps, what) { verify(Math.abs(a - b) <= eps, what + ": " + a + " ≠ " + b) }
    function at(item, v) { return item.mapToItem(v, 0, 0) }

    // The box of what is drawn on the stage, in its own units.
    function ink() {
      wait(40)
      var g = grabImage(root), n = 40 * stage.scale, lx = n, hx = -1, ly = n, hy = -1
      for (var i = 0; i < n; i++) for (var j = 0; j < n; j++) if (g.red(i, j) > 127) { if (i < lx) lx = i; if (i > hx) hx = i; if (j < ly) ly = j; if (j > hy) hy = j }
      verify(hx >= 0, "ima crteža")
      return { x: (lx + hx + 1) / 2 / stage.scale, y: (ly + hy + 1) / 2 / stage.scale, w: (hx - lx + 1) / stage.scale, h: (hy - ly + 1) / stage.scale }
    }
    function headInk(x, part) {
      var sign = headSign(x, part), head = sign.parent, c = circle(x, part)
      stage.visible = true
      head.parent = stage; head.x = 0; head.y = 5; head.width = 28
      c.visible = false; sign.color = "white"
      var r = ink()
      r.dx = r.x - (c.x + c.width / 2); r.dy = r.y - (head.y + c.y + c.height / 2)
      head.visible = false; stage.visible = false
      return r
    }
    function chipInk(glyph, size) {
      stage.visible = true
      var chip = chipComp.createObject(stage, { glyph: glyph, ink: "white", color: "transparent", y: 5 })
      if (size) chip.signSize = size
      chip.border.width = 0
      var r = ink()
      r.dx = r.x - chip.width / 2; r.dy = r.y - (chip.y + chip.height / 2)
      chip.visible = false; chip.destroy(); stage.visible = false
      return r
    }
    function middle(r, what) {
      console.log(what, "dx", r.dx.toFixed(3), "dy", r.dy.toFixed(3), "crtež", r.w.toFixed(2), "x", r.h.toFixed(2))
      near(r.dx, 0, 0.3, what + " vodoravno"); near(r.dy, 0, 0.3, what + " okomito")
    }

    function test_the_drawn_sign_of_a_part_is_in_the_middle_of_its_circle() {
      ;["prsPart", "timelinePart", "jotPart", "limitsPart"].forEach(function(part) {
        var x = setup(); wait(80)
        middle(headInk(x, part), part)
        gone(x)
      })
    }

    function test_the_drawn_sign_of_a_chip_is_in_its_middle() {
      // Every sign of a Chip in the island: some float over the baseline (check, chevron, plus, cross), some stand on it.
      ;["\u{F0026}", "\u{F0093}", "\u{F012C}", "\u{F012D}", "\u{F0141}", "\u{F0142}", "\u{F014E}", "\u{F0150}", "\u{F0156}", "\u{F018D}", "\u{F018F}",
        "\u{F0209}", "\u{F02A4}", "\u{F02DA}", "\u{F02E9}", "\u{F0349}", "\u{F03CC}", "\u{F03E4}", "\u{F03EB}", "\u{F040A}", "\u{F0415}", "\u{F04B2}", "\u{F04C2}", "\u{F04DB}",
        "\u{F051B}", "\u{F0594}", "\u{F062C}", "\u{F0954}", "\u{F0A7A}", "\u2726", "\u273B", "G", "O", "T3"].forEach(function(g) {
        var name = "U+" + g.codePointAt(0).toString(16)
        middle(chipInk(g), name)
        middle(chipInk(g, 17), name + " 17")
      })
    }

    function test_the_magnifier_and_the_bin_look_as_large_as_the_signs_of_the_parts() {
      var x = setup(); wait(80)
      var search = one(x.v, "searchButton"), bin = one(x.v, "clearNotes")
      var pen = one(x.v, "jotBack")
      compare(pen.signSize, Style.font.body, "ostali Chipovi ostaju")
      function size(r) { return Math.sqrt(r.w * r.h) }
      var parts = ["prsPart", "timelinePart", "limitsPart"].map(function(p) { var head = headSign(x, p); return size(chipInk(head.text, head.font.pixelSize)) })
      parts.push(12)  // the logo of Linear is a disc of 12
      var mean = parts.reduce(function(a, b) { return a + b }) / parts.length
      var found = [size(chipInk(search.glyph, search.signSize)), size(chipInk(bin.glyph, bin.signSize))]
      console.log("odjeljci", parts.map(function(p) { return p.toFixed(2) }).join(" "), "prosjek", mean.toFixed(2), "povećalo i koš", found[0].toFixed(2), found[1].toFixed(2))
      near(found[0], mean, 0.75, "povećalo"); near(found[1], mean, 0.75, "koš")
      gone(x)
    }

    function test_every_circle_is_as_big_as_a_chip_and_starts_where_its_part_does() {
      var x = setup(); wait(80)
      var chip = one(x.v, "searchButton"), tab = one(x.v, "linearPill")
      sections(x).concat([tab]).forEach(function(c) {
        verify(c.visible)
        compare([c.width, c.height, c.radius, c.border.width], [chip.width, chip.height, chip.radius, 1])
      })
      ;[["prsPart", "prsArea"], ["timelinePart", "todayArea"], ["jotPart", "jotArea"], ["limitsPart", "limitsArea"]].forEach(function(p) {
        compare(at(circle(x, p[0]), x.v).x, at(one(x.v, p[1]), x.v).x, p[0] + ": lijevi rub kao kartice ispod")
      })
      compare(at(tab, x.v).x - at(circle(x, "prsPart"), x.v).x - tab.width, B.GAP)
      compare(at(chip, x.v).x - at(tab, x.v).x - tab.width, B.GAP)
      compare(at(tab, x.v).y, at(chip, x.v).y)
      compare(at(circle(x, "prsPart"), x.v).y, at(chip, x.v).y)
      gone(x)
    }

    function test_the_shown_list_is_in_color_and_the_other_grey() {
      var x = setup("prs"); wait(80)
      var prs = circle(x, "prsPart"), tab = one(x.v, "linearPill"), chip = one(x.v, "searchButton"), text = Commons.Color.popups.text
      compare(String(prs.color), String(Util.alpha(x.v.signInk.prs, B.WASH)))
      compare(String(tab.color), String(Util.alpha(text, B.GREY)))
      compare(String(tab.border.color), String(Util.alpha(text, B.GREY_LINE)))
      verify(tab.color.a > chip.color.a && tab.border.color.a > chip.border.color.a, "sivi krug je jači od sivog gumba")
      x.s.listKind = "linear"; wait(80)
      compare(String(prs.color), String(Util.alpha(text, B.GREY)))
      compare(String(prs.border.color), String(Util.alpha(text, B.GREY_LINE)))
      compare(String(tab.color), String(Util.alpha(x.v.linearInk.lilac, B.WASH)))
      gone(x)
    }

    function test_the_capsule_comes_out_of_the_circle() {
      var cases = [["prs", "prsPart", "listCapsule", "listPick"], ["linear", "linearPill", "listCapsule", "listPick"],
        ["prs", "jotPart", "jotCapsule", "jotPick"], ["prs", "limitsPart", "limitsCapsule", "limitsPick"]]
      cases.forEach(function(k) {
        var x = setup(k[0]); wait(80)
        var c = k[1] === "linearPill" ? one(x.v, k[1]) : circle(x, k[1]), cap = one(x.v, k[2])
        compare(cap.width, B.SIZE, k[1] + ": zatvorena kapsula")
        var was = at(c, x.v)
        x.v[k[3]] = true; wait(80)
        verify(cap.visible && cap.width > B.SIZE, k[2] + " je otvorena")
        compare([at(cap, x.v).x, at(cap, x.v).y, cap.height], [at(c, x.v).x, at(c, x.v).y, c.height], k[1] + ": rubovi")
        compare(at(c, x.v), was, k[1] + ": krug ne skoči")
        gone(x)
      })
    }

    function test_the_whole_circle_takes_the_click() {
      ;[["prs", "prsPart", "listPick"], ["linear", "linearPill", "listPick"]].forEach(function(k) {
        var x = setup(k[0]); wait(80)
        var c = k[1] === "linearPill" ? one(x.v, k[1]) : circle(x, k[1])
        ;[1, c.height - 1].forEach(function(y) {
          var was = x.v[k[2]]
          mouseClick(c, c.width / 2, y); wait(80)
          compare(x.v[k[2]], !was, k[1] + " na " + y)
        })
        gone(x)
      })
    }
  }
}
