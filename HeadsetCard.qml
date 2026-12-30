import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// The headset just turned on (1.108.0, LHub's hint x-lhub-headset; sketch 6 without words): its picture, the battery as
// a bar and as a number, a bolt while it charges. Red at 15 % and under, unless it charges. A click anywhere opens LHub.
Item {
  id: card
  objectName: "headsetCard"
  required property var otok
  required property var group  // { notes: newest first }, the newest has `headset`
  readonly property var battery: group && group.notes.length && group.notes[0].headset || ({ percent: null, charging: false })
  readonly property bool known: battery.percent !== null
  readonly property bool low: known && battery.percent <= 15 && !battery.charging
  readonly property color tint: low ? Theme.headsetLow : Theme.adds
  implicitHeight: Style.space(72)  // with the column's 5 above and below, the sketch's 82

  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: card.otok.noteMain(card.group)
  }

  // A PNG of LHub's drawing: Qt's SVG leaves out its masks and filters.
  Image {
    id: picture
    objectName: "headsetImage"
    x: Style.space(12)
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(52)
    height: Style.space(58)
    source: "assets/lhub-g733.png"
    fillMode: Image.PreserveAspectFit
    mipmap: true
  }
  Rectangle {
    id: bar
    objectName: "headsetBar"
    anchors { left: picture.right; leftMargin: Style.space(14); right: value.left; rightMargin: Style.space(14); verticalCenter: parent.verticalCenter }
    height: Style.space(6)
    radius: Theme.dot(height)
    color: Theme.fg(0.15)
    Rectangle {
      objectName: "headsetFill"
      width: card.known ? bar.width * card.battery.percent / 100 : 0
      height: bar.height
      radius: bar.radius
      color: card.tint
    }
  }
  Row {
    id: value
    anchors { right: parent.right; rightMargin: Style.space(18); verticalCenter: parent.verticalCenter }
    spacing: Style.space(2)
    Plain {
      objectName: "headsetBolt"
      visible: card.battery.charging || !card.known
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideNone
      font.pixelSize: Style.space(card.known ? 18 : 26)
      color: card.battery.charging ? card.tint : card.otok.dim(0.9)
      text: "\u{F140B}"
    }
    Plain {
      objectName: "headsetNumber"
      visible: card.known
      elide: Text.ElideNone
      font { pixelSize: Style.space(26); bold: true }
      color: card.tint
      text: card.known ? String(card.battery.percent) : ""
    }
  }
}
