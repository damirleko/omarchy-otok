import QtQuick
import qs.Commons

// A small card without words from LHub (1.108.0): the headset's picture on the left, what the card says beside it
// (its own items), and a click anywhere opens LHub.
Item {
  id: card
  required property var otok
  required property var group  // { notes: newest first }
  readonly property alias picture: picture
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
}
