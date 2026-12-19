import QtQuick
import qs.Commons

// What the job does, as a rhythm in the color of its state (R3, Damir, 14.12.2026.): three dashes that jump
// while it works, three dots that type while it asks, a flat red line for an error, a check when it is done.
Item {
  id: root
  property string kind: ""  // work, ask, error, done
  property color tint: "white"
  property bool live: true
  width: kind === "" ? 0 : Style.space(18)
  height: Style.space(14)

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
        width: Style.space(3); radius: width / 2
        color: root.tint
        height: Style.space(modelData.rest)
        SequentialAnimation on height {
          running: root.live && root.kind === "work" && !Style.reduceMotion
          loops: Animation.Infinite
          PauseAnimation { duration: 140 * dash.index }
          NumberAnimation { to: Style.space(dash.modelData.hi); duration: 280; easing.type: Easing.InOutSine }
          NumberAnimation { to: Style.space(dash.modelData.lo); duration: 280; easing.type: Easing.InOutSine }
          PauseAnimation { duration: 140 * (2 - dash.index) }
        }
      }
    }
  }
  // Tests run: a ring that turns a quarter every 4 s, in the green of the tests.
  Checks { objectName: "rhythmTest"; visible: root.kind === "test"; anchors.centerIn: parent; tint: root.tint; live: root.live; width: Style.space(14) }
  Dots { visible: root.kind === "ask"; anchors.centerIn: parent; ink: root.tint; live: root.live; size: Style.space(4); spacing: Style.space(3) }
  Rectangle {
    visible: root.kind === "error"
    anchors.centerIn: parent
    width: Style.space(14); height: Style.space(2); radius: height / 2
    color: root.tint
  }
  Ring { visible: root.kind === "done"; anchors.centerIn: parent; width: Style.space(14); kind: "done"; tint: root.tint; live: root.live; wait: 600 }
}
