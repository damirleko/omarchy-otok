import QtQuick
import qs.Commons
import "theme"
import "Buttons.js" as B

// The round button with Linear's mark that opens a task in Linear (the big card, and a row on the mouse).
Rectangle {
  id: lb
  required property var otok
  property real size: Style.space(B.SIZE)
  property var task: null
  readonly property bool containsMouse: lbMouse.containsMouse
  width: size; height: size; radius: Theme.radius(size / 2)
  color: Theme.fill(lbMouse.containsMouse ? Theme.linear.card : Theme.linear.lilac)
  border.width: Theme.edgeWidth(0, false)
  border.color: Theme.edge("transparent", lbMouse.containsMouse, false, Theme.linear.lilac)
  scale: lbMouse.pressed ? 0.94 : 1
  Behavior on color { ColorAnimation { duration: Style.duration(140) } }
  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  Accessible.role: Accessible.Button
  Accessible.name: "Otvori " + (task ? String(task.id || "") : "") + " u Linearu"
  Accessible.onPressAction: lb.otok.linearOpen(lb.task)
  LinearSign { anchors.centerIn: parent; kind: "logo"; size: lb.size * 0.56; tone: Theme.wire ? Theme.linear.lilac : Theme.linear.onLilac }
  MouseArea {
    id: lbMouse
    objectName: parent.objectName + "Mouse"
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: lb.otok.linearOpen(lb.task)
  }
  Tip {
    open: lbMouse.containsMouse
    anchors { right: parent.left; rightMargin: Style.space(6); verticalCenter: parent.verticalCenter }
    text: "Otvori u Linearu"
  }
}
