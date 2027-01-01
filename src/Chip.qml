import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Buttons.js" as B

// The button of the island (Buttons.js): with a word or two, or with a sign only (`glyph`): then it is round and its words are
// the tip, said while the mouse is on it (Damir, 12.12.2026.: less text, more signs). With an `image` (the logo of an
// app) it is round too, and the glyph is only there until the image is.
Rectangle {
  id: chip
  property string text
  property string glyph: ""
  property string image: ""  // a picture in the circle: Amp, Claude, Orca
  property string tip: round ? text : ""  // a round one with words says them here
  property bool done: false  // the sign is a check that draws itself
  property bool tipRight: false  // the tip ends where the button ends, for one at the right edge
  property bool tipLeft: false  // the tip begins where the button begins, for one at the left edge
  property bool tipBelow: false  // under the button, for one at the top edge
  property bool bubble: true  // false: the tip is only the name of the button, someone else says it (a card that clips its bubble)
  signal clicked()
  property color tint: "transparent"
  property string hue: ""  // the color of its meaning (Buttons.js), for a round one
  // On a light theme the raw color is too weak to read: the sign is darker there, like otok.ink().
  property color ink: hue === "" ? Commons.Color.popups.text : Theme.ink(Qt.color(hue))
  property real pad: Style.space(8)
  property string number: ""  // the key that does the same
  property real signSize: Style.font.body
  property real glow: 0  // how much of the tint it has
  property bool on: false  // a button that stays on: only "Terminal" says it with its line
  // "Terminal" has no fill under the words of a strong button, so they are in its colour.
  readonly property color signColor: Theme.wire && glow >= 0.5 ? tint : ink
  readonly property bool round: glyph !== "" || image !== ""
  readonly property bool pictured: image !== "" && picture.status === Image.Ready
  readonly property real fit: round ? height : Math.min(label.implicitWidth + 2 * pad + (number !== "" ? Style.space(20) : 0), Style.space(300))
  width: fit
  height: Style.space(B.SIZE)
  radius: Theme.radius(height / 2)
  opacity: enabled ? 1 : 0.5
  readonly property bool hovered: mouse.containsMouse
  z: hovered ? 10 : 0  // its tip over the buttons next to it
  Accessible.role: Accessible.Button
  Accessible.name: round ? tip : text
  Accessible.onPressAction: chip.clicked()
  color: Theme.fill(hue !== "" ? Util.alpha(hue, mouse.containsMouse ? B.WASH_HOVER : B.WASH)
    : Qt.tint(Theme.fg(mouse.containsMouse ? 0.16 : 0.03), Util.alpha(tint, glow)))
  // Like the main button: it lights up softly and gives a little under the click.
  scale: mouse.pressed ? 0.96 : pictured && hovered ? 1.08 : 1
  Behavior on color { ColorAnimation { duration: Style.duration(140) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  border.width: Theme.edgeWidth(1, chip.on)
  border.color: Theme.edge(hue !== "" ? Util.alpha(hue, B.EDGE) : Theme.stroke(B.LINE), mouse.containsMouse, chip.on, hue !== "" ? hue : glow > 0 ? tint : "")
  Glyph {
    id: sign
    visible: chip.glyph !== "" && !chip.done && !chip.pictured
    font.pixelSize: chip.signSize
    color: chip.signColor
    text: chip.glyph
  }
  ClippingRectangle {
    visible: chip.pictured
    anchors { fill: parent; margins: Style.space(3) }
    radius: Theme.radius(width / 2)
    color: "transparent"
    Image { id: picture; anchors.fill: parent; source: chip.image; fillMode: Image.PreserveAspectCrop; mipmap: true }
  }
  Ring { visible: chip.glyph !== "" && chip.done; anchors.centerIn: parent; width: Style.space(16); kind: "done"; tint: chip.signColor; live: chip.done }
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
    color: chip.signColor
    text: chip.text
  }
  // The key in a circle, like the answers above it; on a round button at its lower right corner.
  Rectangle {
    objectName: "chipKey"
    visible: chip.number !== ""
    x: chip.round ? chip.width - width + Style.space(3) : Style.space(5)
    y: chip.round ? chip.height - height + Style.space(2) : (chip.height - height) / 2
    width: Style.space(chip.round ? 13 : 16); height: width; radius: Theme.radius(width / 2)
    color: chip.round ? Theme.solid : Theme.fill(Util.alpha(chip.ink, 0.12))
    border.width: chip.round || Theme.wire ? 1 : 0
    border.color: chip.border.color
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.caption * (chip.round ? 0.85 : 1); font.bold: true; color: chip.round ? Commons.Color.popups.text : chip.ink; text: chip.number }
  }
  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: chip.clicked()
  }
}
