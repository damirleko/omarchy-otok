import QtQuick
import QtTest
import Quickshell
import "../src"
import "izvor.js" as Izvor

// wl-paste can end while the clipboard is the shown thing: it is started again after a while. The mock Process keeps `running`
// as the binding gives it, so a start again shows as it going false and then true.
Item {
  id: root
  width: 100
  height: 100

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }

  TestCase {
    name: "MedjuspremnikPonovno"
    when: windowShown

    property var s: null

    function init() {
      s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}")
        .replace("function takeClip(line) {", "property alias clipProc: clipWatch\n  function takeClip(line) {").text, root, Qt.resolvedUrl("../src/Service.qml"))
      s.jotView = "clips"
    }
    function cleanup() { s.destroy(); wait(1) }

    function test_01_started_again_five_seconds_after_it_ends() {
      compare(s.clipProc.running, true)
      s.takeClip(JSON.stringify({ text: "tekst" }))
      var at = Date.now()
      s.clipProc.exited(1, 0)
      compare(s.clipProc.running, false, "waiting")
      compare(s.clips.length, 0, "the list goes when it stops")
      wait(3000)
      compare(s.clipProc.running, false, "not yet")
      tryCompare(s.clipProc, "running", true, 4000)
      verify(Date.now() - at >= 4900, "after " + (Date.now() - at) + " ms")
    }

    function test_02_another_view_ends_the_wait() {
      s.clipProc.exited(1, 0)
      s.jotView = "notes"
      compare(s.clipProc.running, false)
      s.jotView = "clips"
      compare(s.clipProc.running, true, "chosen again: at once")
    }

    function test_03_no_start_when_another_view_is_shown_or_in_demo() {
      s.jotView = "notes"
      s.clipProc.exited(0, 0)
      s.jotView = "clips"
      compare(s.clipProc.running, true)
      s.demo = true
      s.clipProc.exited(0, 0)
      s.demo = false
      compare(s.clipProc.running, true)
    }
  }
}
