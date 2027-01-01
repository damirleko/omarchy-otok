import QtQuick
import qs.Commons
import "theme"

// The light around the pill (otok 1.99.0, Damir, 23.12.2026.), only twice: orange while an agent asks, pulsing for about
// 10 s and then standing until the question is gone, and green once when a job is done. A rim and a few fainter rings
// around it: they are drawn once and only their opacity changes, with no blur in any frame. Pulsing for longer costs the
// graphics card power, so it stops (measured: about 5 W).
Item {
  id: root
  property bool asks: false     // a question waits, whatever the pill shows at the moment (Service.questionWaits)
  property bool hushed: false   // every question is held for its window in front: PillCall.qml calls for it (1.123.0)
  property string kind: ""      // the rhythm of the face: nothing is done while it shows that somebody failed
  property color askTone: Theme.attention
  property int questions: 0     // grows with each new question (Service.questions)
  property double doneAt: 0     // when the last job was done (Service.doneAt)
  property bool live: true      // the pill is seen
  property bool hold: false     // the island may be about to open over it: new pulses wait
  property real reach: 4        // how far above and below the pill: the bar is only so high
  // What the pill of this screen has shown already, kept by the service: each question pulses and each end lights once,
  // not again when the island closes, the screen unlocks or this is made anew.
  property var memory: ({})
  property string place: ""     // the screen
  property int beat: 700        // half of a pulse
  property int cycles: 7

  readonly property bool asking: live && asks && !hushed
  readonly property bool pulsing: pulses.running
  readonly property color tint: asks ? askTone : Theme.green
  property real pulse: 1
  property real flash: 0

  function stands() { pulses.stop(); pulse = 1 }
  function calm() { done.stop(); flash = 0 }
  function ask() {
    if (!asking) { stands(); return }
    calm()
    if (!place || memory["ask " + place] === questions) return
    if (hold) { stands(); return }
    memory["ask " + place] = questions
    stands()
    if (!Style.reduceMotion) pulses.start()
  }
  function shine() {
    if (!live || asks || kind === "error") { calm(); return }
    if (!place || !doneAt || memory["done " + place] === doneAt) return
    memory["done " + place] = doneAt
    if (Date.now() - doneAt < 1000) done.restart()  // an old end is not news
  }
  onAskingChanged: ask()
  onQuestionsChanged: ask()
  onHoldChanged: ask()
  onAsksChanged: shine()
  onKindChanged: shine()
  onDoneAtChanged: shine()
  onLiveChanged: shine()
  onPlaceChanged: { ask(); shine() }
  Component.onCompleted: { ask(); shine() }

  SequentialAnimation {
    id: pulses
    loops: root.cycles
    NumberAnimation { target: root; property: "pulse"; from: 1; to: 0.3; duration: root.beat; easing.type: Easing.InOutSine }
    NumberAnimation { target: root; property: "pulse"; from: 0.3; to: 1; duration: root.beat; easing.type: Easing.InOutSine }
  }
  // Without motion it only stands for that long.
  SequentialAnimation {
    id: done
    NumberAnimation { target: root; property: "flash"; from: Style.reduceMotion ? 1 : 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
    PauseAnimation { duration: 400 }
    NumberAnimation { target: root; property: "flash"; to: Style.reduceMotion ? 1 : 0; duration: 900; easing.type: Easing.InCubic }
    PropertyAction { target: root; property: "flash"; value: 0 }
  }

  Item {
    id: light
    objectName: "glowLight"
    anchors.fill: parent
    opacity: root.asking ? root.pulse : root.flash
    visible: opacity > 0
    // The rim on the pill's own edge.
    Rectangle { anchors.fill: parent; radius: Theme.radius(height / 2); color: "transparent"; border.width: 1.5; border.color: root.tint }
    Repeater {
      model: [0.6, 0.36, 0.2, 0.09]
      Rectangle {
        required property int index
        required property real modelData
        readonly property real out: (index + 1) * root.reach / 4
        objectName: "glowRing"
        anchors.fill: parent
        anchors.margins: -out
        radius: Theme.radius(height / 2)
        color: "transparent"
        border.width: root.reach / 4
        border.color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, modelData)
      }
    }
  }
}
