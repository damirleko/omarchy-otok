import QtQuick
import qs.Commons
import qs.Commons as Commons

// Before the clock: how long the screen is recorded, how long until the next reminder. With both, the
// reminder is only a ring that empties.
Item {
  id: root
  property var live: null
  property color edge
  property bool divider: true
  property bool hidden: false  // the recording is still in its drop
  readonly property bool films: !!live && live.rec > 0 && !hidden
  readonly property var next: live && live.reminders.length ? live.reminders[0] : null
  implicitWidth: films || next ? row.width + Style.space(17) : 0
  implicitHeight: Style.space(20)
  clip: true
  TextMetrics { id: wide; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; text: root.films ? root.live.recTime.replace(/./g, "0") : "000000" }
  Row {
    id: row
    x: Style.space(9)
    height: parent.height
    spacing: Style.space(5)
    Rectangle { visible: root.films; anchors.verticalCenter: parent.verticalCenter; width: Style.space(8); height: width; radius: width / 2; color: Commons.Color.urgent }
    Plain { visible: root.films; anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(wide.advanceWidth); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; text: root.films ? root.live.recTime : "" }
    Gauge { visible: !!root.next; anchors.verticalCenter: parent.verticalCenter; width: Style.space(12); line: Style.spaceReal(1.8); tint: Commons.Color.accent; pct: root.next ? root.live.part(root.next) : 0 }
    Plain { visible: !root.films && !!root.next; anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(wide.advanceWidth); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; text: root.next ? root.live.until(root.next) : "" }
  }
  Rectangle { visible: root.divider; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 1; height: parent.height - 2; color: root.edge }
}
