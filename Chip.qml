import QtQuick
import qs.Commons
import qs.Commons as Commons

// A small button with a word or two.
Rectangle {
  id: chip
  property string text
  signal clicked()
  property color tint: "transparent"
  property color ink: Commons.Color.popups.text
  property real pad: Style.space(8)
  property string number: ""  // the key that does the same
  property real glow: 0  // how much of the tint it has
  readonly property real fit: Math.min(label.implicitWidth + 2 * pad + (number !== "" ? Style.space(20) : 0), Style.space(300))
  width: fit
  height: Style.space(24)
  radius: height / 2
  opacity: enabled ? 1 : 0.5
  color: Qt.tint(Util.alpha(Commons.Color.popups.text, mouse.containsMouse ? 0.16 : 0.03), Util.alpha(tint, glow))
  // Like the main button: it lights up softly and gives a little under the click.
  scale: mouse.pressed ? 0.96 : 1
  Behavior on color { ColorAnimation { duration: Style.duration(140) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  border.width: 1
  border.color: Util.alpha(Commons.Color.popups.text, 0.16)
  Plain {
    id: label
    anchors.centerIn: parent
    anchors.horizontalCenterOffset: chip.number !== "" ? Style.space(10) : 0  // clear of the circle with the key
    width: Math.min(implicitWidth, chip.width - 2 * chip.pad - (chip.number !== "" ? Style.space(20) : 0))
    font.pixelSize: Style.font.bodySmall
    color: chip.ink
    text: chip.text
  }
  // The key in a circle, like the answers above it.
  Rectangle {
    visible: chip.number !== ""
    x: Style.space(5); anchors.verticalCenter: parent.verticalCenter
    width: Style.space(16); height: width; radius: width / 2
    color: Util.alpha(chip.ink, 0.12)
    Plain { anchors.centerIn: parent; font.pixelSize: Style.font.caption; font.bold: true; color: chip.ink; text: chip.number }
  }
  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: chip.clicked()
  }
}
