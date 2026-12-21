import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Buttons.js" as B

// One of the two answers to a permission of Claude: a round button, filled green or red, with its sign only (the same size as the
// other buttons of the island, Buttons.js). Its words are the bubble under it, and the key that does the same is in its corner.
Rectangle {
  id: answer
  property string text
  property string glyph
  property string number: ""
  property color tint
  property bool picked: false  // it is the one that goes: it stays lit while the other dims
  readonly property color ink: "#0D1117"  // dark on both colors, in every theme
  signal clicked()
  width: Style.space(B.SIZE)
  height: width
  radius: height / 2
  color: mouse.containsMouse ? Qt.lighter(tint, 1.15) : tint
  border.width: picked ? 2 : 0
  border.color: Commons.Color.popups.text
  opacity: enabled || picked ? 1 : 0.35
  scale: mouse.pressed ? 0.96 : 1
  z: mouse.containsMouse ? 10 : 0  // its bubble over the buttons next to it
  Accessible.role: Accessible.Button
  Accessible.name: text
  Accessible.onPressAction: answer.clicked()
  Behavior on color { ColorAnimation { duration: Style.duration(140) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; font.bold: true; color: answer.ink; text: answer.glyph }
  Tip {
    open: mouse.containsMouse
    text: answer.text
    y: answer.height + Style.space(4)
    x: (answer.width - width) / 2
  }
  // The key in a circle at the lower right corner, as on the round buttons of Chip.qml.
  Rectangle {
    objectName: "answerKey"
    visible: answer.number !== ""
    x: answer.width - width + Style.space(3)
    y: answer.height - height + Style.space(2)
    width: Style.space(13); height: width; radius: width / 2
    color: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 1)
    border.width: 1
    border.color: Qt.rgba(Commons.Color.popups.text.r, Commons.Color.popups.text.g, Commons.Color.popups.text.b, B.LINE)
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.caption * 0.85; font.bold: true; color: Commons.Color.popups.text; text: answer.number }
  }
  MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: answer.clicked() }
}
