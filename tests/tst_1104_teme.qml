import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/theme"
import "izvor.js" as Izvor

// 1.104.0: the theme "Terminal": opaque, square, no fills (a thing is a thin line: lighter under the mouse, the accent and 2 px
// when chosen), squares for the dots of a state and blocks for the bars of the limits. The three themes of 1.103.0 stay as they were.
Item {
  id: root
  width: 1920
  height: 1080

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    return s
  }
  function find(item, name) {
    if (!item) return null
    if (item.objectName === name) return item
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) { var r = find(kids[i], name); if (r) return r }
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
  Component { id: overviewComp; Overview { width: 940; height: implicitHeight; rows: []; fresh: ({}); more: 0; live: true } }
  Component { id: chipComp; Chip { glyph: "x" } }
  Component { id: permComp; PermAnswer { text: "Dozvoli"; glyph: "x"; tint: Theme.green } }
  Component { id: answerComp; Answer { width: 300; text: "A"; tint: Theme.attention } }
  Component { id: fieldComp; Field { width: 200 } }
  Component { id: dotsComp; Dots {} }
  property var testOtok: null
  property var testScreen: ({ name: "DP-1", height: 1080, width: 1920 })
  Component { id: blocksComp; Blocks { width: 80; height: 10 } }
  Component { id: runoutComp; Runout { width: 300 } }

  readonly property string latte: 'accent = "#1e66f5"\nred = "#d20f39"\nyellow = "#df8e1d"\norange = "#d84e2b"\ngreen = "#40a02b"\nblue = "#1e66f5"\nmagenta = "#ea76cb"\n'
  readonly property string gruvbox: 'accent = "#7daea3"\nred = "#ea6962"\norange = "#e1875c"\ngreen = "#a9b665"\nblue = "#7daea3"\nmagenta = "#d3869b"\nyellow = "#d8a657"\n'

  TestCase {
    name: "Teme1104"
    when: windowShown

    property var was: ({})
    function init() {
      was = { bg: String(Commons.Color.background), pbg: String(Commons.Color.popups.background), ptext: String(Commons.Color.popups.text), accent: String(Commons.Color.accent) }
      Theme.name = "otok"
      Theme.loadPalette("")
      Style.cornerRadius = 0
    }
    function cleanup() {
      Style.cornerRadius = 0
      Commons.Color.background = was.bg; Commons.Color.popups.background = was.pbg; Commons.Color.popups.text = was.ptext; Commons.Color.accent = was.accent
      Theme.name = "otok"
      Theme.loadPalette("")
    }
    function lightOn() { Commons.Color.background = "#eff1f5"; Commons.Color.popups.background = "#eff1f5"; Commons.Color.popups.text = "#4c4f69"; Commons.Color.accent = "#1e66f5" }
    function same(got, want, what) { verify(Qt.colorEqual(got, want), what + ": " + got + " nije " + want) }
    function lum(c) {
      function lin(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
      return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }
    function contrast(a, b) { var x = lum(a), y = lum(b); return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05) }
    function open(s) {
      var v = overviewComp.createObject(root, { otok: s })
      s.shown = { k: "all", jobs: [] }
      wait(80)
      return v
    }

    function test_01_the_theme_is_there_and_is_kept() {
      compare(Theme.known("terminal"), "terminal")
      compare(Theme.all[4].label, "Terminal")  // "Staklo" stands before it since 1.105.0
      compare(Theme.all.length, 5)
      var s = root.service(); s.demo = false
      s.prefs.setText("{}"); s.prefs.loaded()
      s.setTheme("terminal")
      compare(Theme.name, "terminal")
      compare(JSON.parse(s.prefs.text()).theme, "terminal")
      s.destroy()
    }
    function test_02_the_fifth_tile_and_the_key_5() {
      var s = root.service(), v = open(s)
      s.toggleSettings()
      wait(30)
      verify(!!root.find(v, "theme-terminal"), "the tile")
      verify(root.find(v, "theme-mono") === null)
      var pic = root.find(root.find(v, "theme-terminal"), "thumb")
      var card = root.find(pic, "thumbCard")
      compare(card.radius, 0)
      compare(card.color.a, 1)
      verify(s.settingsKey({ key: Qt.Key_5, text: "5", modifiers: 0 }))
      compare(s.themeName, "terminal")
      same(card.border.color, Theme.accent, "its edge")
      same(root.find(root.find(v, "theme-omarchy"), "thumbCard").border.color, Commons.Color.popups.border, "the other picture keeps its own edge")
      var tile = root.find(v, "tileEdge-terminal")
      compare(tile.border.width, 2)
      same(tile.border.color, Theme.accent, "the chosen tile")
      compare(root.find(v, "tileEdge-otok").border.width, 1)
      v.destroy(); s.destroy()
    }
    function test_03_square_opaque_and_the_colours_of_the_palette() {
      Commons.Color.popups.background = Qt.rgba(0.1, 0.11, 0.15, 0.6)
      Theme.loadPalette(root.gruvbox)
      Theme.name = "terminal"
      Style.cornerRadius = 18
      compare(Theme.radius(24), 0)
      compare(Theme.radius(5), 0)
      compare(Theme.radiusOf("terminal", 16), 0)
      compare(Theme.dot(8), 0)
      var solid = Util.alpha(Commons.Color.popups.background, 1)
      same(Theme.cardGround, solid, "card"); same(Theme.capsule, solid, "capsule"); same(Theme.ground, solid, "ground")
      verify(Theme.flat)
      compare(Theme.hem, 1)
      same(Theme.rim, Theme.accent, "the edge of the card and of the capsule")
      same(Theme.green, "#a9b665", "green")
      same(Theme.attention, "#e1875c", "attention")
    }
    function test_04_the_lines() {
      Theme.name = "terminal"
      compare(Theme.fill(Qt.color("#ff0000")).a, 0)
      var rest = Theme.edge("red", false, false), hot = Theme.edge("red", true, false)
      verify(hot.a > rest.a, "lighter under the mouse")
      same(Theme.edge("red", false, true), Theme.accent, "chosen")
      compare(Theme.edgeWidth(0, false), 1)
      compare(Theme.edgeWidth(1.5, true), 2)
      var red = Theme.edge("red", false, false, Theme.refuse)
      verify(Math.abs(red.r - Theme.refuse.r) < 0.01 && Math.abs(red.g - Theme.refuse.g) < 0.01, "the colour of a state")
      var redHot = Theme.edge("red", true, false, Theme.refuse)
      verify(!Qt.colorEqual(redHot, red), "a coloured line is lighter under the mouse too")
    }
    function test_05_the_three_themes_stay_as_they_were() {
      var names = ["otok", "omarchy-colors", "omarchy"]
      for (var i = 0; i < names.length; i++) {
        Theme.name = names[i]
        verify(!Theme.wire)
        same(Theme.fill(Qt.color("#80ff0000")), "#80ff0000", "fill " + names[i])
        same(Theme.edge(Qt.color("#40ffffff"), true, true), "#40ffffff", "edge " + names[i])
        compare(Theme.edgeWidth(1.5, true), 1.5)
        compare(Theme.edgeWidth(0, false), 0)
        compare(Theme.dot(8), 4)
        same(Theme.hemColor, Util.alpha(Commons.Color.popups.text, 0.12), "hem " + names[i])
      }
      Theme.name = "otok"
      var chip = chipComp.createObject(root)
      same(chip.color, Theme.fg(0.03), "a button of Otok")
      same(chip.border.color, Theme.stroke(0.16), "its edge")
      chip.destroy()
      var dots = dotsComp.createObject(root)
      var dot = dots.children.filter(function(c) { return c.radius !== undefined })[0]
      compare(dot.radius, dot.width / 2)
      dots.destroy()
    }
    function test_06_a_button_a_hue_and_a_hover() {
      Theme.name = "terminal"
      var chip = chipComp.createObject(root, { x: 100, y: 100 })
      compare(chip.color.a, 0, "no fill")
      compare(chip.border.width, 1)
      var rest = String(chip.border.color)
      mouseMove(chip, chip.width / 2, chip.height / 2)
      tryVerify(function() { return chip.hovered })
      verify(String(chip.border.color) !== rest, "lighter under the mouse")
      compare(chip.width, chip.height, "nothing moves")
      mouseMove(root, 900, 900)
      chip.on = true
      compare(chip.border.width, 2)
      same(chip.border.color, Theme.accent, "a button that is on")
      chip.on = false
      chip.tint = Theme.green; chip.glow = 1
      same(chip.signColor, Theme.green, "words in the colour, not on a fill")
      chip.destroy()
    }
    function test_07_allow_and_refuse_are_lines_and_words_in_colour() {
      Theme.name = "terminal"
      var a = permComp.createObject(root), r = permComp.createObject(root, { tint: Qt.binding(function() { return Theme.refuse }), x: 60 })
      compare(a.color.a, 0)
      same(a.border.color, Theme.edge("red", false, false, Theme.green), "green line")
      same(a.ink, Theme.green, "green sign")
      same(r.ink, Theme.refuse, "red sign")
      a.picked = true
      compare(a.border.width, 2)
      a.destroy(); r.destroy()
      Theme.name = "otok"
      var o = permComp.createObject(root)
      same(o.color, Theme.green, "filled in Otok"); same(o.ink, Theme.onFill, "and dark words"); compare(o.border.width, 0)
      o.destroy()
    }
    function test_08_a_chosen_answer_and_the_field_one_types_in() {
      Theme.name = "terminal"
      var a = answerComp.createObject(root)
      var ground = root.find(a, "answerGround")
      compare(ground.color.a, 0)
      compare(ground.border.width, 1)
      a.picked = true
      tryCompare(ground.border, "width", 2)
      tryVerify(function() { return Qt.colorEqual(ground.border.color, Theme.accent) })
      verify(!Qt.colorEqual(root.find(a, "answerText").color, Theme.solid), "words can be read without a fill")
      a.destroy()
      var f = fieldComp.createObject(root)
      compare(f.color.a, 0); compare(f.border.width, 1)
      f.lit = true
      compare(f.border.width, 2)
      tryVerify(function() { return Qt.colorEqual(f.border.color, Theme.accent) })
      f.destroy()
    }
    function test_09_the_bars_of_the_limits_are_blocks() {
      var b = blocksComp.createObject(root)
      verify(!b.visible, "not in Otok")
      Theme.name = "terminal"
      verify(b.visible)
      verify(b.children.length > 5, "gaps: " + b.children.length)
      b.destroy()
    }
    // Nothing on the overview and on the card is a filled box: only bars, faces, logos and pictures are filled.
    function filled(item, out, path) {
      if (!item || item.visible === false) return out  // a part that fades in is still looked at
      var n = item.objectName || ""
      if (/^(karlo|trailBadge|dayCount$|thumb|meter|rowDuo|cardFill|cardTrack|forecast|limitFill)/.test(n)) return out
      if (item.radius !== undefined && item.border !== undefined && item.color !== undefined) {
        var c = item.color
        if (c.a > 0.02 && !Qt.colorEqual(c, Theme.solid) && item.width > 20 && item.height > 12) out.push(path + "/" + (n || item.toString()) + " " + c + " " + Math.round(item.width) + "x" + Math.round(item.height))
      }
      var kids = item.children || []
      for (var i = 0; i < kids.length; i++) filled(kids[i], out, path + "/" + (n || i))
      return out
    }
    function snapshot() {
      var now = Date.now(), ts = Math.floor(now / 1000)
      function job(key, text) { return { app: "claude", avatar: "", bot: "", selector: "", chat: "", text: text, said: "Radi.", to: "", options: [], about: "", key: key, name: "Claude", since: now - 60000 } }
      function done(i) {
        var at = now - i * 600000
        return { id: "chat:p" + i, key: "p" + i, at: at, app: "claude", name: "Claude", text: "Gotov posao " + i, ms: 240000, said: "Gotovo.", branch: "",
                 steps: [{ key: "p" + i, at: at, app: "claude", name: "Claude", text: "Gotov posao " + i, ms: 240000, branch: "" }] }
      }
      function lim(acc, group, short, label, pct, active) {
        return { provider: group.split(" ")[0].toLowerCase(), accountId: acc, account: acc, accountFull: group, plan: "", active: active, paused: false, group: group, short: short,
                 rowLabel: label, name: group, pct: pct, stale: false, resetsAt: ts + 7200, resets: "", fetched: 1, main: active }
      }
      var open = [["prfail", 530], ["prwait", 520], ["prdone", 619]].map(function(p, i) {
        return { key: "pr:" + p[1], url: "https://github.com/a/b/pull/" + p[1], text: "Zahtjev " + p[1], kind: p[0], since: now - i * 3600000 } })
      return { active: [job("cc:1", "Postavke")], wait: [], events: [], prs: [], bots: [],
        jots: [1, 2, 3].map(function(i) { return { id: "n" + i, text: "Bilješka " + i, at: "2026-12-23 12:0" + i } }),
        open: open, limits: [lim("max", "Claude Max", "5h", "5 h", 10, true), lim("max", "Claude Max", "tj", "Tj.", 40, true), lim("pro", "Claude Pro", "tj", "Tj.", 36, false)],
        activeTools: ["claude-new", "claude"], done: [done(1), done(2), done(3)] }
    }
    function fed(s, snap) {
      s.takeNews({ limits: snap.limits, prs: snap.prs, open: snap.open, trail: [] })
      s.take(snap)
    }
    function test_10_no_filled_boxes_in_the_overview() {
      var s = root.service()
      Theme.loadPalette(root.gruvbox)
      s.setTheme("terminal")
      fed(s, snapshot())
      var v = open(s)
      wait(900)
      verify(findAll(v, "cardGround").length > 2, "there are cards: " + findAll(v, "cardGround").length)
      verify(findAll(v, "limitCard").length > 0, "and limits")
      compare(filled(v, [], "").join("\n"), "")
      s.toggleSettings()
      wait(300)
      compare(filled(v, [], "").join("\n"), "", "the settings")
      v.destroy(); s.destroy()
    }
    function island(svc) {
      root.testOtok = svc
      var src = Izvor.strict(root.read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
        .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text
      return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
    }
    function test_12_no_filled_boxes_on_the_cards() {
      var perm = { kind: "edit", text: "a.qml", rows: ["a.qml"], lines: "", fits: true, why: "", limit: 8, long: "", id: "i1", diff: [{ k: "-", t: "- old" }, { k: "+", t: "+ new" }] }
      var jobs = [
        { key: "bot:q1", kind: "need", app: "claude", name: "Claude", avatar: "", text: "Teme", title: "Koju?", ask: "Odaberi.", said: "Odaberi.", to: "x", options: ["A", "B"], notes: ["", ""], best: 0, since: Date.now(), pids: [], where: "x" },
        { key: "cc:s1:100:i1", kind: "need", app: "terminal", name: "Claude", avatar: "", text: "h-102", where: "h-102", ask: "Želi mijenjati", perm: perm, to: "ask:i1", options: ["Dozvoli", "Odbij"], notes: [], best: -1, said: "", since: Date.now(), pids: [], tx: "" }]
      for (var i = 0; i < jobs.length; i++) {
        var s = root.service()
        Theme.loadPalette(root.gruvbox)
        s.setTheme("terminal")
        s.rawWait = [jobs[i]]; s.applyWait(); s.queue([{ k: "alert", job: jobs[i] }])
        tryVerify(function() { return !!s.shown }, 2000, "stigao")
        s.at = "DP-1"
        var isl = island(s)
        tryVerify(function() { return isl.up && isl.rows.length > 0 }, 2000, "kartica")
        s.startReply(s.wait[0])
        wait(900)
        compare(filled(isl.contentItem || isl, [], "").join("\n"), "", "card " + i)
        isl.destroy(); s.destroy()
      }
    }
    function test_11_on_a_light_theme_it_can_be_read() {
      lightOn()
      Theme.loadPalette(root.latte)
      Theme.name = "terminal"
      var names = ["attention", "green", "done", "mic", "adds", "dels", "refuse", "pr", "violet", "run", "karloOpen", "open", "write", "own", "accent", "warning", "urgent"]
      for (var i = 0; i < names.length; i++) {
        var r = contrast(Theme[names[i]], Theme.cardGround)
        verify(r >= 4.5, names[i] + " " + Theme[names[i]] + " kontrast " + r.toFixed(2))
      }
      verify(contrast(Qt.tint(Theme.cardGround, Theme.edge("red", false, true)), Theme.cardGround) >= 3, "the chosen line")
    }
    function test_13_the_agent_that_asks_is_a_line_in_its_colour() {
      var names = ["terminal", "otok", "omarchy"]
      for (var i = 0; i < names.length; i++) {
        var s = root.service()
        s.setTheme(names[i])
        var ask = { key: "q1", name: "Claude", app: "claude", text: "Smijem li?", ask: "Smijem li?", best: -1, since: Date.now() }
        var v = overviewComp.createObject(root, { otok: s, rows: [{ id: "q1", kind: "need", jobs: [ask] }] })
        wait(100)
        var tile = root.find(v, "askTile")
        verify(tile, "the row of the question")
        if (names[i] === "terminal") {
          compare(tile.color.a, 0, "no fill")
          compare(tile.border.width, 1)
          same(tile.border.color, Theme.edge("red", false, false, s.waitColor), "the line in the colour of waiting")
        } else {
          same(tile.color, Util.alpha(s.waitColor, 0.12), "fill " + names[i])
          compare(tile.border.width, Theme.hem)
          if (Theme.hem) same(tile.border.color, Theme.hemColor, "its own line " + names[i])
        }
        v.destroy(); s.destroy()
      }
    }
    function test_14_the_switch_of_the_limits_has_a_hover_and_a_full_line() {
      var s = root.service()
      s.setTheme("terminal")
      fed(s, snapshot())
      var v = open(s)
      wait(300)
      var b = root.find(v, "limitsModeToggle")
      if (s.limitsUsed) s.toggleLimitsMode()
      var rest = String(b.border.color)
      compare(b.border.width, 1)
      mouseMove(b, b.width / 2, b.height / 2)
      tryVerify(function() { return b.hovered })
      verify(String(b.border.color) !== rest, "lighter under the mouse")
      mouseMove(root, 1900, 1000)
      s.toggleLimitsMode()
      compare(b.border.width, 2)
      tryVerify(function() { return Qt.colorEqual(b.border.color, Theme.accent) }, 1000, "the full accent")
      s.setTheme("otok")
      compare(b.border.width, 1)
      same(b.border.color, Util.alpha(Theme.accent, 0.45), "Otok, on")
      s.toggleLimitsMode()
      same(b.border.color, Theme.stroke(0.16), "Otok, off")
      v.destroy(); s.destroy()
    }
    function test_15_the_cross_of_the_search_has_a_line_under_the_mouse() {
      var s = root.service()
      s.setTheme("terminal")
      fed(s, snapshot())
      var v = open(s)
      wait(300)
      mouseClick(root.find(v, "searchButton"))
      wait(80)
      root.find(v, "searchInput").text = "a"
      wait(150)
      var x = root.find(v, "searchClear")
      compare(x.border.width, 0, "no line at rest")
      var w = x.width, at = x.mapToItem(v, 0, 0)
      mouseMove(x, x.width / 2, x.height / 2)
      tryVerify(function() { return x.hovered })
      compare(x.border.width, 1, "a line under the mouse")
      verify(x.border.color.a > 0)
      compare(x.width, w, "nothing moves")
      compare(x.mapToItem(v, 0, 0).x, at.x)
      s.setTheme("otok")
      compare(x.border.width, 0, "Otok has none")
      v.destroy(); s.destroy()
    }
    // Every bar of a limit, in every place that has one, is drawn as blocks in "Terminal" and whole in "Otok".
    function blocksShown(item, what) {
      var all = findAll(item, "meterBlocks").filter(function(b) { return b.parent.visible && b.parent.width > 20 })
      verify(all.length > 0, "there are bars: " + what)
      for (var i = 0; i < all.length; i++) {
        compare(all[i].visible, Theme.wire, what)
        if (Theme.wire) verify(all[i].children.length > 3, "gaps: " + what)
      }
    }
    function test_16_the_blocks_are_drawn_where_the_bars_are() {
      var names = ["terminal", "otok"]
      for (var i = 0; i < names.length; i++) {
        var s = root.service()
        s.setTheme(names[i])
        var snap = snapshot()
        // More accounts than the area has room for: the ones past it are the bars under "+N".
        for (var n = 1; n <= 5; n++) {
          var more = JSON.parse(JSON.stringify(snap.limits[2]))
          more.accountId = more.account = "a" + n; more.accountFull = more.group = more.name = "Claude " + n
          snap.limits.push(more)
        }
        fed(s, snap)
        s.setView("limits", "cards")
        var v = open(s)
        wait(600)
        var cards = findAll(v, "limitCard")
        verify(cards.length > 0)
        blocksShown(v, "LimitCard " + names[i])
        s.setView("limits", "rows")
        v.moreLimits = true
        wait(600)
        var bars = findAll(v, "limitBar")
        verify(bars.length > 0, "the rows of the limits")
        blocksShown(bars[0], "Overview " + names[i])
        v.destroy()
        var r = runoutComp.createObject(root, { otok: s, forecast: { nowText: "a", outText: "b", resetText: "c", frac: 0.5 } })
        wait(80)
        blocksShown(r, "Runout " + names[i])
        r.destroy(); s.destroy()
      }
    }
    function test_17_the_picture_of_terminal_has_a_bar_of_blocks() {
      var s = root.service(), v = open(s)
      s.toggleSettings()
      wait(80)
      var mine = root.find(root.find(v, "theme-terminal"), "thumbBlocks")
      var other = root.find(root.find(v, "theme-otok"), "thumbBlocks")
      verify(mine && mine.visible, "blocks in its picture, though another theme is chosen")
      verify(mine.children.length > 3, "gaps: " + mine.children.length)
      verify(!other || !other.visible)
      s.setTheme("terminal")
      verify(!other || !other.visible, "Otok's picture stays whole")
      v.destroy(); s.destroy()
    }
    function test_18_no_box_in_a_box_in_the_settings() {
      var s = root.service()
      s.setTheme("terminal")
      var v = open(s)
      s.toggleSettings()
      wait(80)
      var capsule = root.find(v, "sectionCapsule"), tab = root.find(v, "sectionLook")
      verify(capsule && tab)
      verify(capsule.border.width === 0 || capsule.border.color.a === 0, "no line round the capsule")
      compare(tab.border.width, 2)
      same(tab.border.color, Theme.accent, "the chosen section keeps its line")
      v.destroy(); s.destroy()
    }
  }
}
