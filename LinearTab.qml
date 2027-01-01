import QtQuick
import qs.Commons
import "theme"
import "Buttons.js" as B

// The sign of Linear beside the sign of the PRs (1.80.0): a pill that holds Linear's logo, lit while the list of tasks is the shown one. Its words are in the tip.
Item {
  id: tab
  property bool on: false
  property bool bad: false  // the key of Linear is missing or refused: a small orange dot on the mark
  property string tipText: ""
  property bool shut: false
  signal clicked()
  width: Style.space(B.SIZE)
  height: width
  y: (parent.height - height) / 2
  Accessible.role: Accessible.Button
  Accessible.name: "Linear"
  Accessible.onPressAction: tab.clicked()
  Rectangle {
    objectName: "linearPill"
    anchors.centerIn: parent
    width: Style.space(B.SIZE); height: width; radius: Theme.radius(width / 2)
    color: Theme.fill(tab.on ? Util.alpha(Theme.linear.lilac, tabMouse.containsMouse ? B.WASH_HOVER : B.WASH) : Theme.fg(tabMouse.containsMouse ? 0.16 : B.GREY))
    border.width: 1
    border.color: Theme.edge(tab.on ? Util.alpha(Theme.linear.lilac, B.EDGE) : Theme.stroke(B.GREY_LINE), tabMouse.containsMouse, false, tab.on ? Theme.linear.lilac : "")
    scale: tabMouse.pressed ? 0.96 : 1
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    LinearSign {
      objectName: "linearLogo"
      anchors.centerIn: parent
      kind: "logo"
      size: Style.space(12)
      tone: tab.on ? Theme.linear.lilac : Theme.fg(0.5)
    }
    Rectangle {
      objectName: "linearDot"
      visible: tab.bad
      x: parent.width - width - Style.space(1); y: Style.space(1)
      width: Style.space(7); height: width; radius: Theme.dot(width)
      color: Theme.mic
      border { width: 1; color: Util.alpha(Theme.ground, 0.9) }
    }
  }
  MouseArea {
    id: tabMouse
    objectName: "linearHeadButton"
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onContainsMouseChanged: if (!containsMouse) tab.shut = false
    onClicked: { tab.shut = true; tab.clicked() }
  }
  Tip {
    open: tabMouse.containsMouse && !tab.shut && tab.tipText !== ""
    anchors { left: parent.right; leftMargin: Style.space(2); verticalCenter: parent.verticalCenter }
    text: tab.tipText
  }
}
