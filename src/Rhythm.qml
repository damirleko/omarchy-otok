import QtQuick
import qs.Commons

// What the job does, as a rhythm in the color of its state (R3, Damir, 14.12.2026.): three dashes that jump
// while it works, three dots that type while it asks, a flat red line for an error, a check when it is done.
Item {
  id: root
  property string kind: ""  // work, ask, error, done
  property color tint: "white"
  property bool live: true
  property real k: 1  // how much larger than in its box of 18 x 14 (the pill of 1.114.0 is 30 instead of 20)
  property real line: Style.spaceReal(1.8)  // of the ring of the tests
  readonly property int mark: 2 * Math.floor(Style.space(14) * k / 2)  // the ring of the tests and the check
  readonly property int dot: Style.space(4) + Math.round(Style.space(2) * (k - 1))
  // One width whatever it says, so that the clock does not step aside: wide enough for the three dots, the widest of them.
  width: kind === "" ? 0 : 2 * Math.ceil(Math.max(Style.space(18), 3 * dot + 2 * Style.space(3)) / 2)
  height: Math.round(Style.space(14) * k)

  Row {
    visible: root.kind === "work"
    anchors.centerIn: parent
    spacing: Style.space(3)
    Repeater {
      model: [{ lo: 4, hi: 12, rest: 5 }, { lo: 5, hi: 13, rest: 11 }, { lo: 4, hi: 11, rest: 7 }]
      Rectangle {
        id: dash
        required property int index
        required property var modelData
        anchors.verticalCenter: parent.verticalCenter
        width: Math.floor(Style.space(3) * root.k); radius: width / 2
        color: root.tint
        height: Math.round(Style.space(modelData.rest) * root.k)
        SequentialAnimation on height {
          running: root.live && root.kind === "work" && !Style.reduceMotion
          loops: Animation.Infinite
          PauseAnimation { duration: 140 * dash.index }
          NumberAnimation { to: Math.round(Style.space(dash.modelData.hi) * root.k); duration: 280; easing.type: Easing.InOutSine }
          NumberAnimation { to: Math.round(Style.space(dash.modelData.lo) * root.k); duration: 280; easing.type: Easing.InOutSine }
          PauseAnimation { duration: 140 * (2 - dash.index) }
        }
      }
    }
  }
  // Tests run: a ring that turns a quarter every 4 s, in the green of the tests.
  Checks { objectName: "rhythmTest"; visible: root.kind === "test"; anchors.centerIn: parent; tint: root.tint; live: root.live; width: root.mark; line: root.line }
  Dots { visible: root.kind === "ask"; anchors.centerIn: parent; ink: root.tint; live: root.live; size: root.dot; spacing: Style.space(3) }
  Rectangle {
    visible: root.kind === "error"
    anchors.centerIn: parent
    width: Math.min(Style.space(18), Math.round(Style.space(14) * root.k)); height: root.k > 1 ? Style.space(4) : Style.space(2); radius: height / 2
    color: root.tint
  }
  Ring { visible: root.kind === "done"; anchors.centerIn: parent; width: root.mark; kind: "done"; tint: root.tint; live: root.live; wait: 600 }
}
