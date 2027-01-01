import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// "Vrati" (1.82.0): the arrow that stays for 6 s after a change that went through.
Rectangle {
  id: ub
  required property var otok
  required property var tips
  property var task: null
  property string field: ""
  property real size: Style.space(17)
  property alias mouseArea: ubMouse
  readonly property bool hovered: ubMouse.containsMouse
  objectName: "linearUndo"
  width: size; height: size; radius: Theme.radius(size / 2)
  color: Theme.fill(ubMouse.containsMouse ? Theme.fg(0.28) : Theme.fg(0.14))
  border.width: Theme.edgeWidth(0, false)
  border.color: Theme.edge("transparent", ubMouse.containsMouse, false)
  Accessible.role: Accessible.Button
  Accessible.name: "Vrati"
  Accessible.onPressAction: ub.otok.linearUndo(ub.task, ub.field)
  onHoveredChanged: ub.tips.tipHover(ub, "Vrati")
  Component.onDestruction: ub.tips.tipOff(ub)
  Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: ub.size * 0.7; color: Commons.Color.popups.text; text: "\u21B6" }
  MouseArea {
    id: ubMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: { ub.tips.tipOff(ub); ub.otok.linearUndo(ub.task, ub.field) }
  }
}
