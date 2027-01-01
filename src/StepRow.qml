import QtQuick
import qs.Commons
import "theme"

// One step of a job under it (1.75.0): 21 high, the time in a field of 32, the words in one line; a click opens its chat.
Item {
  id: step
  required property var overview
  required property var modelData
  objectName: "doneStep"
  readonly property bool hovered: stepMouse.containsMouse
  width: parent ? parent.width : 0
  height: Style.space(21)
  Rectangle {
    anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
    radius: Theme.radius(Style.space(9))
    color: Theme.fill(Theme.fg(0.07))
    border.width: Theme.edgeWidth(0, false)
    border.color: Theme.edge("transparent", true, false)
    opacity: step.hovered ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
  }
  Plain { width: Style.space(32); anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.font.caption; color: step.overview.soft; text: Qt.formatTime(new Date(step.modelData.at), "HH:mm") }
  Plain {
    objectName: "entryText"
    x: Style.space(40); width: parent.width - x
    anchors.verticalCenter: parent.verticalCenter
    font.pixelSize: Style.font.caption
    text: step.modelData.text || step.modelData.name || ""
  }
  onHoveredChanged: step.overview.tipHover(step, step.overview.doneTipText(modelData))
  Component.onDestruction: step.overview.tipOff(step)
  MouseArea {
    id: stepMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onPositionChanged: function(m) { if (step.overview.mouseMoved(stepMouse, m)) step.overview.tipMove(step, step.overview.doneTipText(step.modelData)) }
    onClicked: { step.overview.tipOff(step); step.overview.otok.openJob(step.modelData) }
  }
}
