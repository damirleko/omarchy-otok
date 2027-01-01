import QtQuick
import QtTest
import "../src"

// When the microphone or camera begins to be used (Live.qml, take): that is what lets the drop out.
Item {
  id: root

  Component { id: liveComp; Live { script: "live.py" } }
  SignalSpy { id: spy; signalName: "started" }

  TestCase {
    name: "PocetakUporabe"

    function make() {
      var live = createTemporaryObject(liveComp, root)
      verify(live)
      spy.clear()
      spy.target = live
      return live
    }
    function use(mic, cam) {
      return { use: { apps: mic || cam ? [{ name: "OBS", at: "", mic: mic, cam: cam }] : [], watch: mic || cam } }
    }

    function test_start_of_use() {
      var live = make()
      live.take(use(false, false))
      live.take(use(true, false))
      compare(spy.count, 1)
      compare(Array.from(spy.signalArguments[0]).join(), "true,false")
      live.take(use(true, false))  // goes on
      compare(spy.count, 1)
      live.take(use(true, true))  // the camera joins
      compare(spy.count, 2)
      compare(Array.from(spy.signalArguments[1]).join(), "false,true")
    }

    function test_recording_keeps_the_microphone() {
      var live = make()
      live.take(use(false, false))
      live.take(use(true, false))
      live.take({ rec: 1765642800000, reminders: [] })
      verify(live.mic)
      compare(live.users.length, 1)
      live.take(use(true, false))
      compare(spy.count, 1)
    }

    function test_what_runs_at_the_start_is_not_a_start() {
      var live = make()
      live.take({ rec: 0, reminders: [] })  // the other reader may answer first
      live.take(use(true, true))
      verify(live.mic && live.cam)
      compare(spy.count, 0)
      live.take(use(false, false))
      live.take(use(true, false))
      compare(spy.count, 1)
    }
  }
}
