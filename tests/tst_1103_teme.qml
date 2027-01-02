import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/theme"
import "izvor.js" as Izvor

// 1.103.0: one place for the look (theme/Theme.qml), the choice of a theme (prefs.json), the settings screen behind the gear and
// the themes "Omarchy boje" and "Omarchy" (corners from Style.cornerRadius, opaque, no blur). "Otok" keeps the values of 1.102.1 (bb27c36), on a dark and on a light theme.
Item {
  id: root
  width: 1920
  height: 1080

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}")
      .replace("Timer { id: idle;", "property alias idleTimer: idle\n  Timer { id: idle;").text  // the deadline of the keyboard, for the test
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
  Component { id: faceComp; MiniFace { d: ({ avatar: "", worker: false }) } }
  Component { id: karloComp; KarloFace { job: ({ avatar: "" }); badge: false } }
  Component { id: dotsComp; Dots {} }
  Component { id: chipComp; Chip { glyph: "x" } }
  Component { id: fieldComp; Field { width: 200 } }
  Component { id: kindDotComp; KindDot { kind: "karloopen" } }
  property var testOtok: null
  property var testScreen: ({ name: "DP-1", height: 1080, width: 1920 })
  property var fakeBar: null
  Component {
    id: barRow
    Item {
      width: 500; height: 26
      property alias slot: clockSlot
      Item { id: clockSlot; objectName: "moduleSlot"; property string moduleName: "clock"; property var activeItem: Item { width: 110; property bool opened: false }; width: 110; height: 26 }
    }
  }
  function island(svc) {
    testOtok = svc
    return Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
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

  readonly property string latte: 'accent = "#1e66f5"\nred = "#d20f39"\nyellow = "#df8e1d"\norange = "#d84e2b"\ngreen = "#40a02b"\nblue = "#1e66f5"\nmagenta = "#ea76cb"\n'
  readonly property string gruvbox: 'accent = "#7daea3"\nred = "#ea6962"\norange = "#e1875c"\ngreen = "#a9b665"\nblue = "#7daea3"\nmagenta = "#d3869b"\nyellow = "#d8a657"\n'

  TestCase {
    name: "Teme1103"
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

    // ---- "Otok" is what it was

    readonly property var both: ({
      attention: "#FF5A1F", green: "#3FB950", refuse: "#F85149", diffOld: "#f85149", diffOldInk: "#ff7b72", diffNew: "#3fb950", diffNewInk: "#56d364",
      violet: "#BC8CFF", run: "#58A6FF", karloOpen: "#58B8F5", open: "#60a5fa", write: "#E3B341", own: "#f0a33a", grey: "#9AA0A6", onFill: "#0D1117" })
    function test_01_otok_dark_has_the_values_of_1_102_1() {
      for (var k in both) same(Theme[k], both[k], k)
      var pairs = { done: "#7FD18B", mic: "#F0A35E", adds: "#86D993", dels: "#F08A92", pr: "#A78BFA" }
      for (var p in pairs) same(Theme[p], pairs[p], p)
      same(Theme.accent, Commons.Color.accent, "accent")
      same(Theme.warning, Commons.Color.warning, "warning")
      same(Theme.urgent, Commons.Color.urgent, "urgent")
      same(Theme.capsule, "#000000", "capsule")
      same(Theme.ground, Commons.Color.popups.background, "ground")
      same(Theme.solid, Commons.Color.popups.background, "solid")
      same(Theme.cardGround, Util.alpha(Commons.Color.popups.background, 0.78), "cardGround")
      same(Theme.rim, Commons.Color.popups.border, "rim")
      same(Theme.seam, Qt.tint(Commons.Color.background, Util.alpha(Commons.Color.popups.text, 0.2)), "seam")
      same(Theme.fg(0.07), Util.alpha(Commons.Color.popups.text, 0.07), "fg")
      same(Theme.stroke(0.12), Util.alpha(Commons.Color.popups.text, 0.12), "stroke")
      same(Theme.ink(Qt.color("#3FB950")), "#3FB950", "ink")
      compare(Theme.radius(16), 16)
      same(Theme.linear.urgent, "#FF7A45", "linear urgent")
      same(Theme.linear.started, "#4CB782", "linear started")
    }
    function test_02_otok_light_has_the_values_of_1_102_1() {
      lightOn()
      for (var k in both) same(Theme[k], both[k], k)
      var pairs = { done: "#2F8A3C", mic: "#C25A00", adds: "#2F8A3C", dels: "#B3363F", pr: "#6D4AC8" }
      for (var p in pairs) same(Theme[p], pairs[p], p)
      same(Theme.accent, "#1e66f5", "accent")
      same(Theme.capsule, "#eff1f5", "capsule")
      same(Theme.ink(Qt.color("#3FB950")), Qt.darker("#3FB950", 1.7), "ink")
      var s = root.service()
      same(s.filledInk, "#FFFFFF", "filledInk")
      same(s.capsule, "#eff1f5", "capsule of the service")
      s.destroy()
    }
    function test_03_the_service_says_what_it_said() {
      var s = root.service()
      same(s.attention, "#FF5A1F", "attention")
      same(s.filledInk, Commons.Color.popups.background, "filledInk")
      same(s.prInk, "#A78BFA", "prInk")
      same(s.micColor, "#F0A35E", "mic")
      same(s.camColor, "#7FD18B", "cam")
      same(s.kindTone("karloopen"), "#58B8F5", "karloopen")
      same(s.kindTone("other"), "#9AA0A6", "other")
      s.destroy()
    }

    // ---- the theme "Omarchy boje"

    function test_04_omarchy_colours_come_from_the_palette() {
      Theme.loadPalette(root.gruvbox)
      Theme.name = "omarchy-colors"
      same(Theme.green, "#a9b665", "green")
      same(Theme.attention, "#e1875c", "attention")
      same(Theme.pr, "#d3869b", "pr")
      same(Theme.run, "#7daea3", "run")
      same(Theme.refuse, "#ea6962", "refuse")
      same(Theme.own, "#d8a657", "own")
      same(Theme.linear.urgent, "#e1875c", "linear urgent")
      same(Theme.linear.lilac, "#8C95F0", "Linear keeps its own colour")
      same(Theme.capsule, Qt.tint(Commons.Color.background, Util.alpha(Commons.Color.accent, 0.13)), "capsule tinted")
      verify(Theme.cardGround.a <= 0.78)
      verify(!Qt.colorEqual(Theme.cardGround, Util.alpha(Commons.Color.popups.background, 0.78)), "ground tinted")
    }
    function test_05_a_key_that_is_missing_has_todays_colour() {
      Theme.loadPalette('green = "#a9b665"\n')
      Theme.name = "omarchy-colors"
      same(Theme.green, "#a9b665", "green")
      same(Theme.attention, "#FF5A1F", "orange missing")
      same(Theme.pr, "#A78BFA", "magenta missing")
      same(Theme.run, "#58A6FF", "blue missing")
      Theme.loadPalette('color2 = "#123456"\n')
      same(Theme.green, "#123456", "color2 is green")
    }
    function test_06_on_a_light_theme_the_palette_can_be_read() {
      lightOn()
      Theme.loadPalette(root.latte)
      Theme.name = "omarchy-colors"
      var names = ["attention", "green", "done", "mic", "adds", "dels", "refuse", "pr", "violet", "run", "karloOpen", "open", "write", "own", "accent", "warning", "urgent"]
      for (var i = 0; i < names.length; i++) {
        var on = Theme.cardGround
        var r = contrast(Theme[names[i]], Qt.tint(Commons.Color.popups.background, on))
        verify(r >= 4.5, names[i] + " " + Theme[names[i]] + " kontrast " + r.toFixed(2))
      }
      verify(contrast(Theme.ink(Qt.color("#d84e2b")), Commons.Color.background) >= 4.5)
      same(Theme.onFill, "#FFFFFF", "words on a filled button")
    }
    function test_07_a_new_omarchy_theme_is_read_at_once() {
      var file = Theme.colorsFile
      var before = file.reloads
      Commons.Color.accent = "#ff0000"
      tryVerify(function() { return file.reloads > before })
      file.setText('green = "#010203"\n'); file.loaded()
      Theme.name = "omarchy-colors"
      same(Theme.green, "#010203", "read again")
      before = file.reloads
      Theme.generationFile.fileChanged()
      tryVerify(function() { return file.reloads > before })
      file.setText("")
    }

    // ---- the choice is kept

    function loaded(s, text) { s.prefs.setText(text); s.prefs.loaded() }
    function test_08_the_choice_is_saved_and_read() {
      var s = root.service()
      s.demo = false
      loaded(s, "{}")
      compare(s.themeName, "otok")
      s.setTheme("omarchy-colors")
      compare(Theme.name, "omarchy-colors")
      compare(JSON.parse(s.prefs.text()).theme, "omarchy-colors")
      s.setTheme("otok")
      verify(!("theme" in JSON.parse(s.prefs.text())), "the default is left out")
      s.destroy()
    }
    function test_09_read_unknown_and_old_prefs() {
      var s = root.service(); s.demo = false
      loaded(s, '{"theme":"omarchy-colors"}')
      compare(s.themeName, "omarchy-colors")
      compare(Theme.name, "omarchy-colors")
      s.destroy()
      s = root.service(); s.demo = false
      compare(Theme.name, "otok", "a new service starts with its own choice")
      loaded(s, '{"theme":"neon"}')
      compare(s.themeName, "otok")
      s.destroy()
      s = root.service(); s.demo = false
      loaded(s, '{"limitsMode":"used"}')
      compare(s.themeName, "otok")
      s.destroy()
    }
    function test_10_a_click_before_the_file_is_read_does_not_overwrite_the_rest() {
      var s = root.service(); s.demo = false
      s.prefsReady = false
      s.setTheme("omarchy-colors")
      compare(s.prefs.text(), "", "nothing is written yet")
      loaded(s, '{"limitsMode":"used","limitsView":"rings","theme":"otok"}')
      var d = JSON.parse(s.prefs.text())
      compare(d.theme, "omarchy-colors")
      compare(d.limitsView, "rings")
      compare(d.limitsMode, "used")
      s.destroy()
    }

    // ---- the settings screen

    function open(s) {
      var v = overviewComp.createObject(root, { otok: s })
      s.shown = { k: "all", jobs: [] }
      wait(80)
      return v
    }
    function click(item) { verify(!!item, "nema gumba"); mouseClick(item, item.width / 2, item.height / 2); wait(30) }
    function test_11_the_gear_opens_the_settings_and_closing_gives_the_size_back() {
      var s = root.service(), v = open(s)
      var gear = root.find(v, "gear"), moon = root.find(v, "hush")
      verify(gear.mapToItem(v, 0, 0).x < moon.mapToItem(v, 0, 0).x, "left of the moon")
      var h = v.implicitHeight
      click(gear)
      verify(s.settingsOpen)
      var page = root.find(v, "settings")
      verify(page && page.visible)
      verify(v.implicitHeight >= h, "never lower with the settings (1.127.0)")
      compare(root.find(v, "peopleColumn").opacity, 0)
      verify(!root.find(v, "peopleColumn").enabled)
      verify(root.find(v, "sectionLook") !== null, "the section Look")
      compare(root.find(v, "themeGrid").columns, 3)
      verify(root.find(v, "theme-otok") && root.find(v, "theme-omarchy-colors"))
      verify(root.find(v, "theme-omarchy") !== null)
      verify(root.find(v, "theme-mono") === null, "only the themes there are")
      verify(root.find(v, "theme-otok").current)
      click(root.find(v, "gear"))
      verify(!s.settingsOpen)
      compare(v.implicitHeight, h, "the size it had")
      compare(root.find(v, "peopleColumn").opacity, 1)
      verify(root.find(v, "peopleColumn").enabled)
      v.destroy(); s.destroy()
    }
    function test_12_a_click_on_a_tile_changes_the_whole_island() {
      var s = root.service(), v = open(s)
      Theme.loadPalette(root.gruvbox)
      click(root.find(v, "gear"))
      click(root.find(v, "theme-omarchy-colors"))
      compare(s.themeName, "omarchy-colors")
      same(s.capsule, Qt.tint(Commons.Color.background, Util.alpha(Commons.Color.accent, 0.13)), "capsule")
      verify(root.find(v, "theme-omarchy-colors").current)
      verify(s.settingsOpen, "the settings stay")
      click(root.find(v, "theme-otok"))
      same(s.capsule, "#000000", "back")
      v.destroy(); s.destroy()
    }
    function test_13_esc_goes_back_and_closing_shuts_the_settings() {
      var s = root.service(), v = open(s)
      s.toggleSettings()
      verify(s.settingsKey({ key: Qt.Key_Escape, text: "", modifiers: 0 }))
      verify(!s.settingsOpen)
      verify(!!s.shown, "the overview stays")
      verify(!s.settingsKey({ key: Qt.Key_Escape, text: "", modifiers: 0 }), "not taken when the settings are shut")
      s.toggleSettings()
      s.shown = null
      verify(!s.settingsOpen)
      v.destroy(); s.destroy()
    }
    function test_15_a_new_question_does_not_take_the_keys_from_the_settings() {
      var s = root.service(), v = open(s)
      s.toggleSettings()
      s.rawWait = [{ key: "n1", kind: "need", app: "terminal", name: "Claude", avatar: "", text: "?", where: "x", ask: "?", to: "ask:n1", options: ["A"], notes: [""], best: -1, said: "", since: Date.now(), pids: [] }]
      s.applyWait()
      wait(50)
      compare(s.typingKey, "settings")
      v.destroy(); s.destroy()
    }
    function test_14_the_keyboard_picks_a_theme() {
      var s = root.service(), v = open(s)
      verify(s.settingsKey({ key: Qt.Key_Comma, text: ",", modifiers: Qt.ControlModifier }), "Ctrl+, opens")
      verify(s.settingsOpen)
      compare(s.typingKey, "settings", "the island keeps the keyboard")
      verify(s.settingsKey({ key: Qt.Key_2, text: "2", modifiers: 0 }))
      compare(s.themeName, "omarchy-colors")
      verify(s.settingsKey({ key: Qt.Key_Left, text: "", modifiers: 0 }))
      compare(s.themeName, "otok")
      verify(s.settingsKey({ key: Qt.Key_Right, text: "", modifiers: 0 }))
      compare(s.themeName, "omarchy-colors")
      verify(s.settingsKey({ key: Qt.Key_Return, text: "\r", modifiers: 0 }))
      verify(!s.settingsOpen)
      compare(s.typingKey, "")
      v.destroy(); s.destroy()
    }

    // ---- the theme "Omarchy": the corners of the system, opaque, a line round the card and the capsule

    function test_16_the_corners_follow_the_system() {
      Theme.name = "omarchy"
      compare(Theme.radius(24), 0, "cornerRadius 0: square")
      compare(Theme.radius(11), 0)
      Style.cornerRadius = 18
      compare(Theme.radius(24), 18, "the outer corner of the card is the system's")
      verify(Theme.radius(16) > 0 && Theme.radius(16) < 16, "inner ones in proportion: " + Theme.radius(16))
      compare(Theme.radius(16), 12)
      compare(Theme.radius(24) * 16 / 24, Theme.radius(16))
      Style.cornerRadius = 40
      compare(Theme.radius(24), 24, "never rounder than today")
      compare(Theme.radius(11), 11)
    }
    function test_17_otok_and_omarchy_colours_keep_todays_corners() {
      for (var i = 0; i < 2; i++) {
        var n = ["otok", "omarchy-colors"][i]
        Theme.name = n
        for (var cr = 0; cr <= 40; cr += 18) {
          Style.cornerRadius = cr
          compare(Theme.radius(24), 24, n + " " + cr)
          compare(Theme.radius(5), 5, n + " " + cr)
          compare(Theme.radiusOf(n, 16), 16)
        }
      }
      Theme.name = "otok"
      Style.cornerRadius = 0
      compare(Theme.radiusOf("omarchy", 16), 0, "a thumbnail of another theme has its own corners")
    }
    function test_18_omarchy_is_opaque_and_edged() {
      Commons.Color.popups.background = Qt.rgba(0.1, 0.11, 0.15, 0.6)
      Theme.name = "omarchy"
      same(Theme.cardGround, Util.alpha(Commons.Color.popups.background, 1), "opaque card")
      same(Theme.capsule, Util.alpha(Commons.Color.popups.background, 1), "opaque capsule")
      same(Theme.ground, Util.alpha(Commons.Color.popups.background, 1), "ground")
      verify(Theme.flat)
      compare(Theme.hem, 1)
      same(Theme.hemColor, Util.alpha(Commons.Color.popups.text, 0.12), "soft line inside")
      Theme.name = "omarchy-colors"
      verify(!Theme.flat)
      compare(Theme.hem, 0)
    }
    function test_19_faces_rings_and_dots_stay_round() {
      Theme.name = "omarchy"
      var face = faceComp.createObject(root), karlo = karloComp.createObject(root), dots = dotsComp.createObject(root)
      var chip = chipComp.createObject(root), field = fieldComp.createObject(root)
      compare(face.radius, face.height / 2, "a face")
      compare(root.find(karlo, "karloGround").radius, karlo.width / 2, "a person's face")
      var dot = dots.children.filter(function(c) { return c.radius !== undefined })[0]
      verify(!!dot)
      compare(dot.radius, dot.width / 2, "a dot of the state")
      compare(chip.radius, 0, "a button follows the system")
      compare(field.radius, 0, "a field too")
      Style.cornerRadius = 18
      compare(chip.radius, chip.height / 2 * 0.75)
      Theme.name = "otok"
      compare(chip.radius, chip.height / 2)
      face.destroy(); karlo.destroy(); dots.destroy(); chip.destroy(); field.destroy()
    }
    function test_20_the_card_and_the_capsule_have_the_line_and_no_blur() {
      var s = root.service(), b = root.bar(s), isl = root.island(s)
      s.at = "DP-1"
      var card = root.find(isl.contentItem, "islandPill") || root.find(isl, "islandPill")
      var pill = root.find(b.item, "barPill")
      if (!pill) pill = root.find(b.row, "barPill")
      verify(!!card && !!pill)
      compare(card.radius, 24)
      compare(pill.radius, pill.height / 2)
      compare(pill.border.width, 0)
      s.shown = { k: "all", jobs: [] }
      tryVerify(function() { return isl.blurItem !== null }, 2000, "the glass card of Otok is blurred")
      s.setTheme("omarchy")
      compare(card.radius, 0)
      compare(pill.radius, 0)
      compare(pill.border.width, 1)
      same(pill.border.color, Commons.Color.popups.border, "the line of the capsule")
      compare(card.border.width, 1)
      compare(isl.blurItem, null, "nothing to blur behind an opaque card")
      s.setTheme("otok")
      compare(card.radius, 24)
      compare(pill.border.width, 0)
      isl.destroy(); b.row.destroy(); s.destroy()
    }
    function test_21_quick_changes_of_the_theme() {
      var s = root.service(), v = open(s)
      click(root.find(v, "gear"))
      failOnWarning(/TypeError|ReferenceError|loop/)
      for (var i = 0; i < 12; i++) s.setTheme(["otok", "omarchy-colors", "omarchy"][i % 3])
      wait(50)
      compare(s.themeName, "omarchy")
      compare(Theme.name, "omarchy")
      compare(root.find(v, "themeGrid").columns, 3)
      v.destroy(); s.destroy()
    }
    function test_22_the_third_tile_and_its_picture() {
      var s = root.service(), v = open(s)
      click(root.find(v, "gear"))
      var tile = root.find(v, "theme-omarchy")
      verify(!!tile, "the third tile")
      var pic = root.find(tile, "thumb")
      verify(!!pic)
      compare(root.find(pic, "thumbCard").radius, 0, "its own corners, whatever the chosen theme")
      compare(root.find(pic, "thumbCard").color.a, 1, "opaque")
      compare(root.find(pic, "thumbCard").border.width, 1)
      verify(root.find(root.find(v, "theme-otok"), "thumbCard").radius > 0)
      click(tile)
      compare(s.themeName, "omarchy")
      verify(s.settingsKey({ key: Qt.Key_Left, text: "", modifiers: 0 }))
      compare(s.themeName, "omarchy-colors")
      verify(s.settingsKey({ key: Qt.Key_3, text: "3", modifiers: 0 }))
      compare(s.themeName, "omarchy")
      v.destroy(); s.destroy()
    }
    function test_23_on_a_light_theme_all_three_can_be_read() {
      lightOn()
      Theme.loadPalette(root.latte)
      var names = ["attention", "green", "done", "mic", "adds", "dels", "refuse", "pr", "violet", "run", "karloOpen", "open", "write", "own", "accent"]
      Theme.name = "omarchy"
      for (var i = 0; i < names.length; i++) {
        var r = contrast(Theme[names[i]], Theme.cardGround)
        verify(r >= 4.5, names[i] + " " + Theme[names[i]] + " kontrast " + r.toFixed(2))
      }
      verify(contrast(Theme.ink(Qt.color("#d84e2b")), Commons.Color.background) >= 4.5)
      Theme.name = "otok"
      same(Theme.cardGround, Util.alpha(Commons.Color.popups.background, 0.78), "otok stays glass")
      compare(Theme.radius(24), 24)
    }

    // ---- after the review

    function key(code, text, mods) { return { key: code, text: text || "", modifiers: mods || 0 } }
    function question() { return { key: "n1", kind: "need", app: "terminal", name: "Claude", avatar: "", text: "?", where: "x", ask: "?", to: "ask:n1", options: ["A", "B"], notes: ["", ""], best: -1, said: "", since: Date.now(), pids: [] } }
    function test_24_leaving_the_settings_keeps_the_open_question() {
      var ways = ["esc", "enter", "gear"]
      for (var i = 0; i < ways.length; i++) {
        var s = root.service()
        s.rawWait = [question()]
        s.applyWait()
        s.toggleKeys()
        compare(s.replyKey, "n1", "SUPER + P is on the question")
        verify(s.settingsKey(key(Qt.Key_Comma, ",", Qt.ControlModifier)))
        if (ways[i] === "gear") s.toggleSettings()
        else verify(s.settingsKey(key(ways[i] === "esc" ? Qt.Key_Escape : Qt.Key_Return)))
        verify(!s.settingsOpen)
        compare(s.typingKey, "")
        compare(s.replyKey, "n1", "1, 2, 3 still answer after " + ways[i])
        s.destroy()
      }
    }
    function test_25_the_settings_start_the_deadline_of_the_keyboard_again() {
      var ways = ["a number", "an arrow", "a click"]
      for (var i = 0; i < ways.length; i++) {
        var s = root.service(), v = open(s)
        click(root.find(v, "gear"))
        s.idleTimer.interval = 600
        s.idleTimer.restart()
        wait(400)
        if (ways[i] === "a number") verify(s.settingsKey(key(Qt.Key_2, "2")))
        else if (ways[i] === "an arrow") verify(s.settingsKey(key(Qt.Key_Right)))
        else click(root.find(v, "theme-omarchy"))
        wait(400)
        compare(s.typingKey, "settings", "the keyboard stays after " + ways[i])
        verify(s.settingsOpen && !!s.shown, "and so do the settings")
        v.destroy(); s.destroy()
      }
    }
    function test_26_the_dot_of_an_event_stays_round() {
      Theme.name = "omarchy"
      var dot = kindDotComp.createObject(root)
      compare(dot.radius, dot.width / 2)
      dot.destroy()
    }
    function test_27_a_colour_of_the_palette_is_darkened_once() {
      lightOn()
      Theme.loadPalette(root.latte)
      var names = ["omarchy-colors", "omarchy"]
      for (var i = 0; i < names.length; i++) {
        Theme.name = names[i]
        var chip = chipComp.createObject(root, { hue: Qt.binding(function() { return String(Theme.own) }) })
        compare(String(chip.ink), String(Theme.own), "the sign of a button, " + names[i])  // a hue is a string: 8 bits a channel
        var dots = dotsComp.createObject(root, { ink: Qt.binding(function() { return Theme.attention }) })
        same(dots.shade, Theme.attention, "the dots, " + names[i])
        chip.destroy(); dots.destroy()
      }
      Theme.name = "otok"
      var c = chipComp.createObject(root, { hue: "#f0a33a" }), d = dotsComp.createObject(root, { ink: "#FF5A1F" })
      same(c.ink, Qt.darker("#f0a33a", 1.7), "Otok as before")
      same(d.shade, Qt.darker("#FF5A1F", 1.7), "Otok as before")
      c.destroy(); d.destroy()
    }
    function test_28_a_grey_palette_keeps_the_colours_of_the_states() {
      var grey = 'orange = "#b9b9b9"\nred = "#a4a4a4"\ngreen = "#b6b6b6"\n'
      Theme.loadPalette(grey)
      Theme.name = "omarchy-colors"
      same(Theme.attention, "#FF5A1F", "an agent asks in orange")
      same(Theme.green, "#3FB950", "green")
      same(Theme.refuse, "#F85149", "red")
      lightOn()
      Theme.loadPalette(grey)
      var names = ["attention", "green", "refuse"]
      for (var i = 0; i < names.length; i++) {
        var c = Theme[names[i]]
        verify(c.hsvSaturation > 0.5, names[i] + " keeps its hue: " + c)
        verify(contrast(c, Commons.Color.background) >= 4.5, names[i] + " " + c)
      }
      // A muted colour of a theme is still its own.
      Theme.loadPalette('orange = "#d2ab8d"\n')
      verify(Theme.attention.hsvSaturation < 0.5 && !Qt.colorEqual(Theme.attention, "#FF5A1F"))
    }
    // Some themes of Omarchy name a blue (lumon, lupine), a green (hackerman) or a red as their orange.
    function test_29_an_agent_asks_in_orange_in_every_theme() {
      Theme.name = "omarchy-colors"
      var others = ["#026fde", "#8bc9eb", "#50f7a3", "#c63d3d"]
      for (var i = 0; i < others.length; i++) {
        Theme.loadPalette('orange = "' + others[i] + '"\n')
        same(Theme.attention, "#FF5A1F", others[i])
      }
      Theme.loadPalette('orange = "#f6b6ab"\n')
      same(Theme.attention, "#f6b6ab", "an orange of a theme stays")
      Theme.loadPalette('orange = "#ffb86c"\n')
      same(Theme.attention, "#ffb86c", "a yellowish one too")
    }
  }
}
