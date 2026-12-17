import QtQuick
import qs.Commons
import qs.Commons as Commons

// What the island cannot see (otok 1.67.0, sketch widgeti/slijep.png): under the left end of the capsule, while the mouse is on the red dot,
// one row for each source that does not answer, "▲ <source>: <reason> u HH:MM". It takes no clicks and moves nothing.
Rectangle {
  id: tip
  objectName: "blindTip"
  required property var otok
  property string screenName
  readonly property var rows: otok.blind.slice().sort(function(a, b) { return b.since - a.since }).map(otok.blindLine)  // the newest first, as in the sketch
  readonly property bool open: !otok.shown && otok.blindTipAt === screenName && rows.length > 0
  visible: opacity > 0
  opacity: open ? 1 : 0
  z: 100
  Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  x: Math.max(Style.space(4), Math.min(parent.width - width - Style.space(4), otok.blindTipSpot.x))
  y: otok.blindTipSpot.y + Style.space(5)
  width: column.width + Style.space(20)
  height: column.height + Style.space(14)
  radius: Style.space(12)
  color: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 1)
  border { width: 1; color: Commons.Color.popups.border }
  Column {
    id: column
    anchors.centerIn: parent
    spacing: Style.space(4)
    Repeater {
      model: tip.rows
      Row {
        id: line
        required property string modelData
        spacing: Style.space(5)
        Plain { objectName: "blindSign"; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: Commons.Color.urgent; text: "\u{F0026}" }
        Plain { objectName: "blindRow"; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; text: line.modelData }
      }
    }
  }
}
