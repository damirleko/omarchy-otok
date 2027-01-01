import QtQuick
import qs.Commons
import "theme"

// A small tag with the author or the repository.
Rectangle {
  id: tag
  required property color soft
  property alias text: tagLabel.text
  readonly property real natural: Math.min(tagLabel.implicitWidth + Style.space(8), Style.space(96))
  objectName: "prTagBox"
  width: natural
  radius: Theme.radius(Style.space(4))
  color: Theme.fill(Theme.fg(0.07))
  border.width: Theme.edgeWidth(0, false)
  border.color: Theme.edge("transparent", false, false)
  Plain {
    id: tagLabel
    anchors { left: parent.left; right: parent.right; leftMargin: Style.space(4); rightMargin: Style.space(4); verticalCenter: parent.verticalCenter }
    font.pixelSize: Style.font.caption
    color: tag.soft
  }
}
