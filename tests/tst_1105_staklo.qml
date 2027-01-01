import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/theme"
import "izvor.js" as Izvor

// 1.105.0: the theme "Staklo": the card and the overview at 0.55, a black capsule at 0.34, a thin light line round both and
// stronger pale words, a light edge on
// the tiles and rows. Corners, fills and layout are Otok's. The other four themes stay as they were.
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
  Component { id: overviewComp; Overview { width: 940; height: implicitHeight; rows: []; fresh: ({}); more: 0; live: true } }
  Component { id: dropComp; Drop { rootY: 20 } }
  Component { id: agentDropComp; AgentDrop {} }
  Component { id: rowComp; IslandRow { width: 400; live: true } }
  QtObject {
    id: fakeView
    property bool lightTheme: false
    property bool live: false
    property var fresh: ({})
    property var tipRow: null
    property string tipText: ""
    property var signInk: ({ prs: "#a78bfa" })
    function agentRow(id) { return null }
    function tipHover(a, b) {}
    function tipOff(a) {}
  }
  QtObject {
    id: fakeOtok
    property var sound: null
    property var film: ({ reminders: [], rec: 0 })
    property var mains: []
    function dim(a) { return "white" }
    function ink(c) { return c }
  }
  Component { id: activityComp; ActivityCard { width: 300; height: 64; view: fakeView; otok: fakeOtok; act: ({ kind: "agent", rid: "x", key: "x" }) } }
  property var testOtok: null
  property var fakeBar: null
  Component {
    id: barRow
    Item {
      width: 500; height: 26
      property alias slot: clockSlot
      Item { id: clockSlot; objectName: "moduleSlot"; property string moduleName: "clock"; property var activeItem: Item { width: 110; property bool opened: false }; width: 110; height: 26 }
    }
  }
  function bar(svc) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var row = barRow.createObject(root)
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "DP-1"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    var w = Qt.createQmlObject(src, row.slot, Qt.resolvedUrl("../src/BarWidget.qml"))
    w.findClock()
    return { item: w, row: row }
  }

  property var testScreen: ({ name: "DP-1", height: 1080, width: 1920 })

  readonly property string gruvbox: 'accent = "#7daea3"\nred = "#ea6962"\norange = "#e1875c"\ngreen = "#a9b665"\nblue = "#7daea3"\nmagenta = "#d3869b"\nyellow = "#d8a657"\n'
  readonly property string latte: 'accent = "#1e66f5"\nred = "#d20f39"\nyellow = "#df8e1d"\norange = "#d84e2b"\ngreen = "#40a02b"\nblue = "#1e66f5"\nmagenta = "#ea76cb"\n'

  TestCase {
    name: "Staklo1105"
    when: windowShown

    property var was: ({})
    function init() {
      was = { bg: String(Commons.Color.background), pbg: String(Commons.Color.popups.background), ptext: String(Commons.Color.popups.text), accent: String(Commons.Color.accent) }
      Theme.name = "otok"
      Theme.loadPalette("")
      Style.cornerRadius = 0
    }
    function cleanup() {
      Commons.Color.background = was.bg; Commons.Color.popups.background = was.pbg; Commons.Color.popups.text = was.ptext; Commons.Color.accent = was.accent
      Theme.name = "otok"
      Theme.loadPalette("")
    }
    function lightOn() { Commons.Color.background = "#eff1f5"; Commons.Color.popups.background = "#eff1f5"; Commons.Color.popups.text = "#4c4f69"; Commons.Color.accent = "#1e66f5" }
    function same(got, want, what) { verify(Qt.colorEqual(got, want), what + ": " + got + " nije " + want) }
    // The same to 8 bits a channel.
    function near(got, want, what) { verify(Math.abs(got.r - want.r) < 0.01 && Math.abs(got.g - want.g) < 0.01 && Math.abs(got.b - want.b) < 0.01 && Math.abs(got.a - want.a) < 0.01, what + ": " + got + " nije " + want) }
    function open(s) {
      var v = overviewComp.createObject(root, { otok: s })
      s.shown = { k: "all", jobs: [] }
      wait(80)
      return v
    }
    function island(svc) {
      root.testOtok = svc
      var src = Izvor.strict(root.read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
        .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text
      return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
    }

    function test_01_the_theme_is_there_before_terminal_and_is_kept() {
      compare(Theme.known("glass"), "glass")
      compare(Theme.all.map(function(t) { return t.name }).join(" "), "otok omarchy-colors omarchy glass terminal")
      compare(Theme.all[3].label, "Staklo")
      var s = root.service(); s.demo = false
      s.prefs.setText("{}"); s.prefs.loaded()
      s.setTheme("glass")
      compare(Theme.name, "glass")
      compare(JSON.parse(s.prefs.text()).theme, "glass")
      s.destroy()
    }
    function test_02_the_grounds_the_line_and_the_words() {
      Commons.Color.popups.background = Qt.rgba(0.1, 0.11, 0.15, 0.99)
      Commons.Color.popups.text = "#f1f1ec"
      Theme.name = "glass"
      var s = root.service()
      s.setTheme("glass")
      same(Theme.cardGround, Util.alpha(Commons.Color.popups.background, 0.55), "card")
      verify(Theme.cardGround.a > 0.5, "over ignore_alpha of damir-otok, so it is blurred")
      same(Theme.capsule, Qt.rgba(0, 0, 0, 0.34), "capsule")
      same(Theme.rim, Qt.rgba(1, 1, 1, 0.36), "the line")
      same(Theme.solid, Util.alpha(Commons.Color.popups.background, 1), "bubbles stay full")
      verify(!Theme.flat && !Theme.wire && Theme.edged)
      compare(Theme.radius(24), 24)
      compare(Theme.hem, 1)
      same(s.dim(0.6), Util.alpha(Commons.Color.popups.text, 0.88), "pale words")
      same(s.dim(0.95), Util.alpha(Commons.Color.popups.text, 0.95), "strong words stay")
      s.destroy()
    }
    function test_03_the_colours_of_the_palette_and_a_change_while_open() {
      Theme.name = "glass"
      Theme.loadPalette(root.gruvbox)
      same(Theme.green, "#a9b665", "green")
      same(Theme.attention, "#e1875c", "attention")
      Theme.loadPalette('green = "#010203"\norange = "#ffb86c"\n')
      same(Theme.attention, "#ffb86c", "read again")
    }
    function test_04_the_other_themes_are_as_they_were() {
      Commons.Color.popups.background = Qt.rgba(0.1, 0.11, 0.15, 0.99)
      var s = root.service()
      var names = ["otok", "omarchy-colors", "omarchy", "terminal"]
      for (var i = 0; i < names.length; i++) {
        s.setTheme(names[i])
        verify(!Theme.clear, names[i])
        compare(Theme.edged, Theme.flat, names[i])
        same(Theme.rim, names[i] === "terminal" ? Theme.accent : Commons.Color.popups.border, "line " + names[i])
        same(s.dim(0.6), Util.alpha(Commons.Color.popups.text, 0.6), "pale words " + names[i])
        fuzzyCompare(Theme.cardGround.a, Theme.flat ? 1 : 0.78, 0.01)  // as dense as before
      }
      s.setTheme("otok")
      same(Theme.capsule, "#000000", "capsule of Otok")
      same(Theme.cardGround, Util.alpha(Commons.Color.popups.background, 0.78), "card of Otok")
      s.destroy()
    }
    function test_05_on_a_light_theme_it_has_its_own_shape() {
      lightOn()
      Theme.loadPalette(root.latte)
      var s = root.service()
      s.setTheme("glass")
      same(Theme.cardGround, Util.alpha(Commons.Color.popups.background, 0.72), "light card")
      same(Theme.capsule, Util.alpha(Commons.Color.background, 0.72), "light capsule")
      same(Theme.rim, Util.alpha(Commons.Color.popups.text, 0.3), "a dark line")
      same(s.dim(0.6), Util.alpha(Commons.Color.popups.text, 0.9), "as dark as elsewhere on light")
      s.destroy()
    }
    function test_06_the_line_the_blur_and_the_solid_cut() {
      var s = root.service(), b = root.bar(s), isl = island(s)
      s.at = "DP-1"
      var card = root.find(isl.contentItem, "islandPill") || root.find(isl, "islandPill")
      var pill = root.find(b.item, "barPill") || root.find(b.row, "barPill")
      verify(!!card && !!pill)
      s.setTheme("glass")
      compare(pill.border.width, 1)
      same(pill.border.color, Theme.rim, "the line of the capsule")
      compare(card.radius, 24)
      s.shown = { k: "all", jobs: [] }
      tryVerify(function() { return isl.blurItem !== null }, 2000, "the glass is blurred")
      s.setTheme("otok")
      compare(pill.border.width, 0)
      isl.destroy(); b.row.destroy(); s.destroy()
    }
    function test_07_no_double_layer_where_the_drop_hangs() {
      Theme.name = "glass"
      var d = dropComp.createObject(root)
      compare(d.seat, 20.5)  // from the capsule's lower edge, not over it
      Theme.name = "otok"
      compare(d.seat, 19)
      d.destroy()
      Theme.name = "glass"
      var a = agentDropComp.createObject(root, { fill: Qt.rgba(0, 0, 0, 0.34), done: true })
      compare(a.cut.a, 1)  // what cuts a thing out of the ball is full
      compare(root.find(a, "dropFace").cut.a, 1)
      a.destroy()
    }
    function test_09_tiles_and_rows_have_the_light_edge_of_the_sketch() {
      Commons.Color.popups.text = "#f1f1ec"
      Theme.name = "glass"
      same(Theme.hemColor, Qt.rgba(1, 1, 1, 0.2), "a tile with no line of its own")
      same(Theme.edge(Theme.stroke(0.12), false, false), Qt.rgba(1, 1, 1, 0.2), "a grey line")
      var strong = Theme.edge(Theme.stroke(0.55), false, true)
      verify(strong.r === 1 && Math.abs(strong.a - 0.55) < 0.01, "a stronger one stays: " + strong)
      near(Theme.edge(Util.alpha("#f85149", 0.36), false, false), Util.alpha("#f85149", 0.55), "a line in a colour")
      near(Theme.edge(Util.alpha("#f85149", 0.85), false, false), Util.alpha("#f85149", 0.85), "a stronger one in a colour")
      // A palette may have a muted colour for a button: it is still its colour, not grey.
      near(Theme.edge(Util.alpha("#b9a0c4", 0.36), false, false), Util.alpha("#b9a0c4", 0.55), "a muted colour keeps its hue")
      compare(Theme.edge("transparent", false, false).a, 0, "no line stays none")
      var card = activityComp.createObject(root)
      var rim = root.find(card, "cardRim")
      verify(rim.visible, "the tile of a job, narrow too")
      same(rim.border.color, Qt.rgba(1, 1, 1, 0.2), "its edge")
      var s = root.service()
      s.setTheme("otok")
      verify(!rim.visible)
      same(Theme.edge(Theme.stroke(0.12), false, false), Theme.stroke(0.12), "Otok as before")
      compare(Theme.hem, 0)
      lightOn()
      s.setTheme("glass")
      same(Theme.edge(Theme.stroke(0.12), false, false), Theme.stroke(0.12), "light glass as before")
      compare(Theme.hem, 0)
      card.destroy(); s.destroy()
    }
    function test_10_the_drop_of_the_card_is_never_too_thin_for_the_blur() {
      var s = root.service(), isl = island(s)
      var drop = root.find(isl.contentItem, "cardDrop") || root.find(isl, "cardDrop")
      verify(!!drop)
      s.setTheme("glass")
      same(drop.fill, Theme.cardGround, "from the capsule on, as dense as the card")
      verify(drop.fill.a > 0.5)
      s.setTheme("otok")
      same(drop.fill, Theme.capsule, "Otok leaves the capsule in its colour")
      isl.destroy(); s.destroy()
    }
    function test_08_the_fourth_tile_its_picture_and_the_keys() {
      var s = root.service(), v = open(s)
      s.toggleSettings()
      wait(30)
      var tile = root.find(v, "theme-glass")
      verify(!!tile)
      var card = root.find(root.find(tile, "thumb"), "thumbCard")
      fuzzyCompare(card.color.a, 0.55, 0.01)
      same(card.border.color, Theme.rimOf("glass"), "its own line, whatever the chosen theme")
      compare(card.border.width, 1)
      compare(root.find(v, "themeGrid").columns, 3)
      verify(s.settingsKey({ key: Qt.Key_4, text: "4", modifiers: 0 }))
      compare(s.themeName, "glass")
      verify(s.settingsKey({ key: Qt.Key_5, text: "5", modifiers: 0 }))
      compare(s.themeName, "terminal")
      v.destroy(); s.destroy()
    }

    // Every item under `item` for which `ok` says yes.
    function all(item, ok, out) {
      out = out || []
      if (!item) return out
      if (ok(item)) out.push(item)
      var kids = item.children || []
      for (var i = 0; i < kids.length; i++) all(kids[i], ok, out)
      return out
    }
    function named(item, name) { return all(item, function(i) { return i.objectName === name }) }
    function test_11_the_board_has_a_soft_line_until_a_task_is_over_a_column() {
      Commons.Color.popups.text = "#f1f1ec"
      var s = root.service(); s.demo = false
      s.listKind = "linear"; s.linearView = "board"
      var states = [{ id: "s-todo", name: "Todo", type: "unstarted", color: "#e2e2e2" }, { id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" },
        { id: "s-rev", name: "In Review", type: "started", color: "#4cb782" }]
      s.takeNews({ linear: { at: Date.now(), why: "", states: { T1: states }, ops: [], issues: [{ id: "H-1", number: 1, title: "Zadatak", url: "https://linear.app/x/issue/H-1/z",
        team: "H", teamId: "T1", state: "unstarted", stateId: "s-todo", stateName: "Todo", priority: 3, updated: 1, pr: null }] } })
      s.setTheme("glass")
      var v = overviewComp.createObject(root, { otok: s })
      wait(150)
      var board = named(v, "linearBoard")[0]
      var cols = named(board, "boardColumn").sort(function(a, b) { return a.x - b.x })
      compare(cols.length, 3)
      for (var i = 0; i < cols.length; i++) {
        var g = named(cols[i], "boardGround")[0]
        compare(g.border.width, 1)
        same(g.border.color, Theme.hemColor, "nothing is held, column " + i)
      }
      var card = named(board, "boardCard")[0]
      var from = card.mapToItem(board, card.width / 2, card.height / 2)
      var to = Qt.point(cols[1].x + cols[1].width / 2, board.height / 2)
      mousePress(board, from.x, from.y)
      for (var j = 1; j <= 8; j++) mouseMove(board, from.x + (to.x - from.x) * j / 8, from.y + (to.y - from.y) * j / 8, -1, Qt.LeftButton)
      wait(30)
      near(named(cols[1], "boardGround")[0].border.color, Util.alpha("#f2c94c", 0.85), "the column under the hand")
      same(named(cols[2], "boardGround")[0].border.color, Theme.hemColor, "another one while a task is held")
      mouseRelease(board, to.x, to.y)
      v.destroy(); s.destroy()
    }
    function test_12_the_soft_line_is_not_made_stronger_twice() {
      Commons.Color.popups.text = "#f1f1ec"
      Theme.name = "glass"
      same(Theme.edge(Theme.hemColor, false, false), Theme.hemColor, "the hem stays the hem")
      near(Theme.edge(Util.alpha("#f85149", 0.36), false, false), Util.alpha("#f85149", 0.55), "a real colour is still stronger")
    }
    function test_13_the_words_of_an_empty_field_are_pale_on_dark_glass_only() {
      var s = root.service()
      var v = open(s)
      var job = { key: "amp:q", kind: "need", app: "amp", name: "Amp", avatar: "", text: "Koji?", ask: "Koji?", where: "x", said: "", to: "x", options: ["A", "B"], notes: [], best: -1, since: Date.now(), pids: [] }
      var row = rowComp.createObject(root, { otok: s, kind: "need", jobs: [job] })
      var names = ["glass", "otok", "omarchy-colors", "omarchy", "terminal"]
      // the words, the item they are in, how strong they are on a dark theme outside of "Staklo"
      var fields = [["Traži\u2026", v, 0.4], ["Minute", v, 0.4], ["Odgovor, Enter šalje, Esc odustaje", row, 0.65]]
      function check(light) {
        for (var i = 0; i < names.length; i++) {
          s.setTheme(names[i])
          for (var j = 0; j < fields.length; j++) {
            var words = fields[j][0]
            var hint = all(fields[j][1], function(x) { return x.text === words && x.color !== undefined })[0]
            verify(!!hint, words)
            near(hint.color, Util.alpha(Commons.Color.popups.text, light ? 0.9 : names[i] === "glass" ? 0.55 : fields[j][2]), words + " " + names[i] + (light ? " light" : ""))
          }
        }
      }
      Commons.Color.popups.text = "#f1f1ec"
      check(false)
      lightOn()
      check(true)
      row.destroy(); v.destroy(); s.destroy()
    }
    function test_14_what_cuts_a_thing_out_of_the_capsule_is_full() {
      var s = root.service(), b = root.bar(s)
      s.setTheme("glass")
      var sides = all(b.row, function(x) { return x.cut !== undefined && x.jolt !== undefined && x.music !== undefined })
      compare(sides.length, 2)  // left and right of the clock
      for (var i = 0; i < sides.length; i++) compare(sides[i].cut.a, 1)
      b.row.destroy(); s.destroy()
    }
  }
}
