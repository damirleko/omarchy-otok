// 1.102.1: the island's window is never hidden and shown again in one turn. Quickshell deletes a hidden layer window only later
// and never asks blur for the one made before that, so the card stayed without blur. Real Service.qml and Island.qml.
import QtQuick
import QtTest
import Quickshell.Hyprland
import "../src/Notes.js" as N
import "izvor.js" as Izvor

Item {
  id: root
  width: 1920; height: 1080
  property var testOtok: null
  property var testScreen: ({ name: "DP-1", height: 1080, width: 1920 })

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    s.at = "DP-1"
    return s
  }
  function island(svc) {
    testOtok = svc
    return Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
  }
  function fullscreen(on) {
    Hyprland.focusedMonitor = { name: "DP-1", activeWorkspace: { id: 1, hasFullscreen: on } }
    Hyprland.toplevels = { values: on ? [{ workspace: { id: 1 }, lastIpcObject: { fullscreen: 2 } }] : [] }
  }

  TestCase {
    name: "Zamucenje1102"
    when: windowShown
    property var s: null
    property var isl: null
    property var seen: []

    function init() {
      root.fullscreen(false)
      s = root.service()
      isl = root.island(s)
      seen = []
      var list = seen, w = isl
      w.visibleChanged.connect(function() { list.push(w.visible) })
    }
    function cleanup() {
      if (isl) isl.destroy()
      s.destroy()
      isl = s = null
      wait(10)
      root.fullscreen(false)
    }

    function test_shown_at_start() {
      compare(isl.visible, true)
    }
    function test_no_blink_in_one_turn() {
      s.shell = { sessionLocked: true }
      s.shell = { sessionLocked: false }
      wait(20)
      compare(seen.length, 0, "window hidden and shown in one turn: " + JSON.stringify(seen))
      compare(isl.visible, true)
    }
    function test_lock_hides_and_unlock_shows() {
      s.shell = { sessionLocked: true }
      tryCompare(isl, "visible", false, 100)
      s.shell = { sessionLocked: false }
      tryCompare(isl, "visible", true, 100)
    }
    function test_fullscreen_hides_but_urgent_shows() {
      root.fullscreen(true)
      tryCompare(isl, "visible", false, 100)
      s.shown = { k: "urgent", jobs: [N.join(null, { group: "g", app: "Pošta", summary: "Poruka", body: "Tekst", urgent: true, actions: [], execActions: [], since: Date.now() })] }
      tryCompare(isl, "visible", true, 100)
      s.shown = null
      tryCompare(isl, "visible", false, 100)
      root.fullscreen(false)
      tryCompare(isl, "visible", true, 100)
    }
    function test_destroyed_while_waiting() {
      failOnWarning(/TypeError|ReferenceError/)
      s.shell = { sessionLocked: true }
      isl.destroy()
      isl = null
      wait(20)
    }
  }
}
