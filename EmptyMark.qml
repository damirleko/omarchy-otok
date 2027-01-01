import QtQuick
import qs.Commons
import "theme"

// The quiet sign of an empty list (Linear's logo or the sign of PRs, pale), its words only in the bubble on the mouse.
Item {
  id: mark
  required property color soft
  property bool shown: false
  property bool logo: false
  property string glyph: ""
  property string name: ""
  property string tipText: ""
  property string words: ""  // said on the place of the list too (why it is empty), not only in the bubble
  visible: shown
  width: parent.width
  height: Style.space(32)
  Accessible.role: Accessible.StaticText
  Accessible.name: mark.name
  LinearSign {
    visible: mark.logo
    anchors.verticalCenter: parent.verticalCenter
    x: mark.words !== "" ? Style.space(10) : (parent.width - width) / 2
    kind: "logo"
    size: Style.space(16)
    tone: Theme.fg(0.28)
  }
  Small {
    objectName: "emptyWords"
    visible: mark.words !== ""
    x: Style.space(34); width: parent.width - x - Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    color: mark.soft
    text: mark.words
  }
  Small {
    visible: !mark.logo
    anchors.verticalCenter: parent.verticalCenter
    x: mark.words !== "" ? Style.space(10) : (parent.width - width) / 2
    font.pixelSize: Style.space(18)
    text: mark.glyph
    color: Theme.fg(0.28)
    elide: Text.ElideNone
    Accessible.ignored: true
  }
  MouseArea { id: markMouse; anchors.fill: parent; hoverEnabled: true }
  Tip {
    open: markMouse.containsMouse && mark.visible
    anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: Style.space(2) }
    text: mark.tipText
  }
}
