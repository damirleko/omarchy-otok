import QtQuick
import qs.Commons
import "Buttons.js" as B

// One of the two answers to a permission of Claude: filled green or red, with its sign, or the key that does the same.
Rectangle {
  id: answer
  property string text
  property string glyph
  property string number: ""
  property color tint
  property bool picked: false  // it is the one that goes: it stays lit while the other dims
  readonly property color ink: "#0D1117"  // dark on both colors, in every theme
  signal clicked()
  width: words.implicitWidth + Style.space(26)
  height: Style.space(B.SIZE)
  radius: height / 2
  color: mouse.containsMouse ? Qt.lighter(tint, 1.15) : tint
  opacity: enabled || picked ? 1 : 0.35
  scale: mouse.pressed ? 0.96 : 1
  Accessible.name: text
  Behavior on color { ColorAnimation { duration: Style.duration(140) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  Row {
    id: words
    anchors.centerIn: parent
    spacing: Style.space(6)
    Plain { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: answer.number ? Style.font.bodySmall : Style.font.body; font.bold: true; color: answer.ink; text: answer.number || answer.glyph }
    Plain { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; font.bold: true; color: answer.ink; text: answer.text }
  }
  MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: answer.clicked() }
}
