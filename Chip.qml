import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// A small button with a word or two, or with a sign only (`glyph`): then it is round and its words are
// the tip, said while the mouse is on it (Damir, 12.12.2026.: less text, more signs). With an `image` (the logo of an
// app) it is round too, and the glyph is only there until the image is.
Rectangle {
  id: chip
  property string text
  property string glyph: ""
  property string image: ""  // a picture in the circle: Amp, Claude, Orca
  property string tip: ""
  property bool done: false  // the sign is a check that draws itself
  property bool tipRight: false  // the tip ends where the button ends, for one at the right edge
  property bool tipLeft: false  // the tip begins where the button begins, for one at the left edge
  property bool tipBelow: false  // under the button, for one at the top edge
  property bool bubble: true  // false: the tip is only the name of the button, someone else says it (a card that clips its bubble)
  signal clicked()
  property color tint: "transparent"
  property color ink: Commons.Color.popups.text
  property real pad: Style.space(8)
  property string number: ""  // the key that does the same
  property real glow: 0  // how much of the tint it has
  readonly property bool round: glyph !== "" || image !== ""
  readonly property bool pictured: image !== "" && picture.status === Image.Ready
  readonly property real fit: round ? height : Math.min(label.implicitWidth + 2 * pad + (number !== "" ? Style.space(20) : 0), Style.space(300))
  width: fit
  height: Style.space(24)
  radius: height / 2
  opacity: enabled ? 1 : 0.5
  readonly property bool hovered: mouse.containsMouse
  z: hovered ? 10 : 0  // its tip over the buttons next to it
  Accessible.name: round ? tip : text
  color: Qt.tint(Util.alpha(Commons.Color.popups.text, mouse.containsMouse ? 0.16 : 0.03), Util.alpha(tint, glow))
  // Like the main button: it lights up softly and gives a little under the click.
  scale: mouse.pressed ? 0.96 : pictured && hovered ? 1.08 : 1
  Behavior on color { ColorAnimation { duration: Style.duration(140) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  border.width: 1
  border.color: Util.alpha(Commons.Color.popups.text, 0.16)
  Plain {
    id: sign
    anchors.centerIn: parent
    visible: chip.glyph !== "" && !chip.done && !chip.pictured
    elide: Text.ElideNone
    font.pixelSize: Style.font.body
    color: chip.ink
    text: chip.glyph
  }
  ClippingRectangle {
    visible: chip.pictured
    anchors { fill: parent; margins: Style.space(3) }
    radius: width / 2
    color: "transparent"
    Image { id: picture; anchors.fill: parent; source: chip.image; fillMode: Image.PreserveAspectCrop; mipmap: true }
  }
  Ring { visible: chip.glyph !== "" && chip.done; anchors.centerIn: parent; width: Style.space(16); kind: "done"; tint: chip.ink; live: chip.done }
  Tip {
    open: chip.bubble && chip.tip !== "" && mouse.containsMouse
    text: chip.tip
    y: chip.tipBelow ? chip.height + Style.space(4) : -height - Style.space(4)
    x: chip.tipRight ? chip.width - width : chip.tipLeft ? 0 : (chip.width - width) / 2
  }
  Plain {
    id: label
    visible: !chip.round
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
