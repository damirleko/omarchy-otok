import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/theme"
import "izvor.js" as Izvor

// 1.127.0: the look of the card the mouse opens is chosen in the settings (Lines, Orbits, Climb), kept in prefs.json, and
// while the settings are open the overview is high enough for both rows of pictures. The mock FileView writes nothing to disk.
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

  TestCase {
    name: "Izbor1125"
    when: windowShown

    function cleanup() { Theme.name = "otok" }
    function loaded(s, text) { s.prefs.setText(text); s.prefs.loaded() }
    function saved(s) { return JSON.parse(s.prefs.text()) }
    function open(s) {
      var v = overviewComp.createObject(root, { otok: s })
      s.shown = { k: "all", jobs: [] }
      wait(80)
      return v
    }
    function click(item) { verify(!!item, "nema gumba"); mouseClick(item, item.width / 2, item.height / 2); wait(30) }
    function settings(s) { var v = open(s); click(root.find(v, "gear")); return v }
    function bottomOf(item, of) { return item.mapToItem(of, 0, item.height).y }

    function test_01_lines_are_the_default_and_are_left_out_of_the_file() {
      var s = root.service(); s.demo = false
      loaded(s, "{}")
      compare(s.cardLook, "lines")
      s.setCardLook("orbits")
      compare(saved(s).cardLook, "orbits")
      s.setCardLook("lines")
      verify(!("cardLook" in saved(s)), "the default is left out")
      s.destroy()
    }
    function test_02_a_click_on_each_picture_chooses_it_at_once() {
      var s = root.service(); s.demo = false
      loaded(s, "{}")
      var v = settings(s)
      var names = ["orbits", "climb", "lines"], words = ["Orbite", "Uspon", "Linije"]
      for (var i = 0; i < names.length; i++) {
        var tile = root.find(v, "look-" + names[i])
        click(tile)
        compare(s.cardLook, names[i])
        verify(tile.current)
        compare(tile.Accessible.name, words[i])
        verify(tile.Accessible.checked)
        verify(root.find(tile, "lookCheck").visible, "a check on the chosen one")
        for (var j = 0; j < names.length; j++) if (j !== i) verify(!root.find(root.find(v, "look-" + names[j]), "lookCheck").visible)
      }
      verify(root.find(v, "look-pulse") === null, "Pulse comes in 1.126.0")
      verify(s.settingsOpen)
      v.destroy(); s.destroy()
    }
    function test_03_the_choice_survives_reading_the_file_again() {
      var s = root.service(); s.demo = false
      loaded(s, "{}")
      s.setCardLook("climb")
      var text = s.prefs.text()
      s.destroy()
      s = root.service(); s.demo = false
      loaded(s, text)
      compare(s.cardLook, "climb")
      s.destroy()
    }
    function test_04_an_unknown_or_missing_value_gives_lines() {
      var texts = ['{"cardLook":"neon"}', '{"cardLook":"pulse"}', '{"cardLook":7}', '{"limitsMode":"used"}', 'nije json']
      for (var i = 0; i < texts.length; i++) {
        var s = root.service(); s.demo = false
        loaded(s, texts[i])
        compare(s.cardLook, "lines", texts[i])
        s.destroy()
      }
      var t = root.service(); t.demo = false
      compare(t.setCardLook("neon"), "lines")
      t.destroy()
    }
    function test_05_a_click_before_the_file_is_read_is_not_lost() {
      var s = root.service(); s.demo = false
      s.prefsReady = false
      s.setCardLook("orbits")
      compare(s.prefs.text(), "", "nothing is written yet")
      loaded(s, '{"cardLook":"climb","limitsView":"rings"}')
      compare(s.cardLook, "orbits")
      compare(saved(s).cardLook, "orbits")
      compare(saved(s).limitsView, "rings")
      s.destroy()
    }
    function test_06_the_other_settings_stay_in_the_file() {
      var s = root.service(); s.demo = false
      loaded(s, '{"limitsMode":"used","limitsView":"rings","theme":"glass","jotView":"clips","listKind":"linear","todayView":"rows","quiet":true}')
      s.setCardLook("climb")
      var d = saved(s)
      compare(d.limitsMode, "used"); compare(d.limitsView, "rings"); compare(d.theme, "glass"); compare(d.jotView, "clips")
      compare(d.listKind, "linear"); compare(d.todayView, "rows"); compare(d.quiet, true); compare(d.cardLook, "climb")
      s.destroy()
    }
    function test_07_the_overview_is_high_enough_with_the_settings_and_back_after() {
      var s = root.service(), v = open(s)
      var h = v.implicitHeight
      click(root.find(v, "gear"))
      var page = root.find(v, "settings")
      verify(v.implicitHeight > h, "higher with the settings " + v.implicitHeight + " " + h)
      compare(v.implicitHeight, page.wanted + Style.space(48))
      var tile = root.find(v, "theme-otok"), look = root.find(v, "look-climb")
      fuzzyCompare(root.find(tile, "thumb").height, Math.round(tile.width * 0.6), 1)
      verify(bottomOf(look, page) <= page.height, "the pictures of the looks are whole")
      verify(bottomOf(root.find(v, "theme-terminal"), page) < look.mapToItem(page, 0, 0).y, "under the themes")
      compare(look.width, tile.width)
      click(root.find(v, "gear"))
      compare(v.implicitHeight, h)
      v.destroy(); s.destroy()
    }
    function test_08_a_low_screen_is_not_passed_and_the_pictures_shrink() {
      var s = root.service(), v = open(s)
      verify(v.roomHeight < v.Window.height, "room under the bar")
      var rooms = [640, 520]
      for (var i = 0; i < rooms.length; i++) {
        v.roomHeight = rooms[i]
        if (!s.settingsOpen) click(root.find(v, "gear"))
        wait(30)
        var page = root.find(v, "settings")
        compare(v.implicitHeight, rooms[i])
        var look = root.find(v, "look-climb"), theme = root.find(v, "theme-terminal")
        verify(bottomOf(look, page) <= page.height, "whole at " + rooms[i] + ": " + bottomOf(look, page) + " of " + page.height)
        verify(bottomOf(theme, page) < look.mapToItem(page, 0, 0).y)
        verify(root.find(theme, "thumb").height >= 20)
      }
      v.destroy(); s.destroy()
    }
    function test_09_the_accessible_press_chooses_too() {
      var s = root.service(), v = settings(s)
      root.find(v, "look-orbits").Accessible.pressAction()
      compare(s.cardLook, "orbits")
      v.destroy(); s.destroy()
    }
    function test_10_the_pictures_are_drawn_in_every_theme() {
      var s = root.service(), v = settings(s)
      for (var t = 0; t < Theme.all.length; t++) {
        s.setTheme(Theme.all[t].name)
        var shots = []
        var names = ["lines", "orbits", "climb"]
        for (var i = 0; i < names.length; i++) {
          var thumb = root.find(root.find(v, "look-" + names[i]), "lookThumb")
          wait(60)
          // The whole overview stands at 0, 0: a grab of an inner item would be cut from the wrong place.
          var img = grabImage(v), at = thumb.mapToItem(v, 0, 0), seen = {}, sig = ""
          for (var x = 8; x < thumb.width - 8; x += 3)
            for (var y = 8; y < thumb.height - 8; y += 3) { var p = String(img.pixel(at.x + x, at.y + y)); seen[p] = true; sig += p }
          verify(Object.keys(seen).length > 5, names[i] + " is blank in " + Theme.all[t].name)
          verify(shots.indexOf(sig) < 0, names[i] + " looks as another in " + Theme.all[t].name)
          shots.push(sig)
        }
      }
      v.destroy(); s.destroy()
    }
  }
}
