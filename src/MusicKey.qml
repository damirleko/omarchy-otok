import QtQuick
import qs.Commons

// A button of the player (previous, play or pause, next): a sign that is faint when the player does not offer it.
Plain {
  id: key
  property bool can: true
  signal clicked()
  readonly property bool hovered: keyMouse.containsMouse
  elide: Text.ElideNone
  font.pixelSize: Style.font.title
  opacity: !can ? 0.35 : keyMouse.containsMouse ? 1 : 0.8
  MouseArea { id: keyMouse; enabled: key.can; anchors { fill: parent; margins: -Style.space(6) } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: key.clicked() }
}
