import QtQuick
import qs.Commons
import "theme"

// One view in a capsule: its shape in a circle, its name in the bubble.
Item {
  id: pick
  property string name  // "cards", "board", "rows" or "rings"; or a sign of its own (`glyph`, 1.87.0)
  property string words
  property string glyph: ""
  property bool current: false
  property bool open: false  // the capsule is open: the place takes clicks
  readonly property color shapeInk: Theme.fg(current || pickMouse.containsMouse ? 0.95 : 0.55)
  signal chosen()
  width: Style.space(26); height: Style.space(26)
  Accessible.role: Accessible.Button
  Accessible.name: words
  Accessible.onPressAction: pick.chosen()
  Rectangle {
    anchors.centerIn: parent
    width: Style.space(24); height: width; radius: Theme.radius(width / 2)
    color: Theme.fill(Theme.fg(pick.current ? 0.16 : pickMouse.containsMouse ? 0.12 : 0))
    border { width: Theme.edgeWidth(pick.current ? 1.5 : 0, pick.current); color: Theme.edge(Theme.stroke(0.55), pickMouse.containsMouse, pick.current) }
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }
  }
  Row {  // the board (1.84.0): three columns, the middle one shorter
    anchors.centerIn: parent
    spacing: Style.space(2)
    Repeater {
      model: pick.name === "board" ? [10, 7, 10] : []
      Rectangle {
        required property int modelData
        anchors.top: parent.top
        width: Style.space(3); height: Style.space(modelData); radius: Style.space(1)
        color: pick.shapeInk
      }
    }
  }
  Column {  // the shape of the view: cards are two bars, rows are three lines
    anchors.centerIn: parent
    spacing: Style.space(2)
    Repeater {
      model: pick.name === "cards" ? [6, 4] : pick.name === "rows" ? [2, 2, 2] : []
      Rectangle {
        required property int modelData
        width: Style.space(12); height: Style.space(modelData); radius: pick.name === "cards" ? Style.space(2) : height / 2
        color: pick.shapeInk
      }
    }
  }
  Plain {  // a sign (1.87.0: the menu of the pen)
    visible: pick.glyph !== ""
    anchors.centerIn: parent
    elide: Text.ElideNone
    font.pixelSize: Style.space(15)
    color: pick.shapeInk
    text: pick.glyph
  }
  Rectangle {  // rings (1.86.0)
    visible: pick.name === "rings"
    anchors.centerIn: parent
    width: Style.space(12); height: width; radius: width / 2
    color: "transparent"
    border { width: Style.space(2.5); color: pick.shapeInk }
  }
  MouseArea {
    id: pickMouse
    objectName: pick.objectName + "Mouse"
    anchors.fill: parent
    enabled: pick.open
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: pick.chosen()
  }
  Tip {
    open: pickMouse.containsMouse
    anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: Style.space(2) }
    text: pick.words
  }
}
