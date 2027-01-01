import QtQuick
import qs.Commons
import "theme"

// The ring of a note: an empty ring in the yellow of the notes (dim), a check in it and the full color while the mouse is on it.
// Its place to click is 28 x 28 whatever the ring is.
Item {
  id: tick
  required property color ink
  objectName: "jotTick"
  readonly property bool hovered: tickMouse.containsMouse
  signal clicked()
  width: Style.space(28); height: Style.space(28)
  Accessible.name: "Gotovo"  // only the name for the reader of the screen; the word is drawn in the card
  Rectangle {
    id: jotRing
    objectName: "jotRing"
    anchors.centerIn: parent
    width: Style.space(22); height: width; radius: Theme.radius(width / 2)
    color: "transparent"
    border.width: Style.space(2.5)
    border.color: Util.alpha(tick.ink, tick.hovered ? 1 : 0.62)
    Behavior on border.color { ColorAnimation { duration: Style.duration(120) } }
    Plain {
      id: jotCheck
      objectName: "jotCheck"
      anchors.centerIn: parent
      elide: Text.ElideNone
      font.pixelSize: Style.font.body
      color: tick.ink
      opacity: tick.hovered ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
      text: "\u{F012C}"
    }
  }
  MouseArea { id: tickMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tick.clicked() }
}
