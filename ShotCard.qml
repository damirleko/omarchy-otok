import QtQuick
import Quickshell.Widgets
import qs.Commons
import "theme"

// One screenshot (1.87.0): the picture cut to its card; a click copies it, a right click opens it. Its time is in the bubble.
Item {
  id: sc
  required property var otok
  objectName: "shotCard"
  property var shot: null
  property bool big: false
  property bool copied: false
  z: shotMouse.containsMouse ? 20 : 0
  readonly property real corner: Theme.radius(Style.space(big ? 16 : 14))
  readonly property string at: shot && shot.at ? Qt.formatTime(new Date(shot.at), "HH:mm") : ""
  readonly property string path: shot ? String(shot.path) : ""
  Accessible.role: Accessible.Button
  Accessible.name: "Slika zaslona " + at
  ClippingRectangle {
    anchors.fill: parent
    radius: sc.corner
    color: Theme.fg(0.06)
    Image {
      objectName: "shotImage"
      anchors.fill: parent
      source: sc.path !== "" ? "file://" + sc.path : ""
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: false
      sourceSize.width: Math.ceil(sc.width * 2)
    }
  }
  Rectangle {
    anchors.fill: parent
    radius: sc.corner
    color: "transparent"
    border.width: Theme.edgeWidth(shotMouse.containsMouse ? 2 : 1, false)
    border.color: Theme.edge(shotMouse.containsMouse ? Theme.accent : Theme.stroke(0.12), shotMouse.containsMouse, false)
  }
  MouseArea {
    id: shotMouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    cursorShape: Qt.PointingHandCursor
    onContainsMouseChanged: if (!containsMouse) sc.copied = false
    onClicked: function(mouse) {
      if (mouse.button === Qt.RightButton) sc.otok.openShot(sc.path)
      else { sc.otok.copyShot(sc.path); sc.copied = true }
    }
  }
  Tip {
    open: shotMouse.containsMouse
    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.space(6) }
    text: sc.copied ? "Kopirano" : (sc.at !== "" ? sc.at + " \u00B7 " : "") + "klik kopira"
  }
}
