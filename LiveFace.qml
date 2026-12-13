import QtQuick
import qs.Commons
import qs.Commons as Commons

// Before the clock: how long the screen is recorded, how long until the next reminder. With both, the
// reminder is only a ring that empties. Farthest from the clock, in its own part: the camera and microphone in use.
Item {
  id: root
  property var live: null
  property color edge
  property bool divider: true
  property bool hidden: false  // the recording is still in its drop
  property color micColor
  property color camColor
  readonly property real useWidth: !!live && (live.mic || live.cam) ? marks.width + Style.space(18) : 0
  readonly property bool films: !!live && live.rec > 0 && !hidden
  readonly property var next: live && live.reminders.length ? live.reminders[0] : null
  readonly property bool more: films || !!next
  implicitWidth: useWidth + (more ? row.width + Style.space(17) : 0)
  implicitHeight: Style.space(20)
  clip: true
  TextMetrics { id: wide; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; text: root.films ? root.live.recTime.replace(/./g, "0") : "000000" }
  UseMarks {
    id: marks
    visible: root.useWidth > 0
    x: Style.space(9)
    height: parent.height
    mic: !!root.live && root.live.mic; cam: !!root.live && root.live.cam
    micColor: root.micColor; camColor: root.camColor
  }
  Rectangle { visible: root.useWidth > 0 && root.more; x: root.useWidth - 1; anchors.verticalCenter: parent.verticalCenter; width: 1; height: parent.height - 2; color: root.edge }
  Row {
    id: row
    x: root.useWidth + Style.space(9)
    height: parent.height
    spacing: Style.space(5)
    Rectangle { visible: root.films; anchors.verticalCenter: parent.verticalCenter; width: Style.space(8); height: width; radius: width / 2; color: Commons.Color.urgent }
    Plain { visible: root.films; anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(wide.advanceWidth); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; text: root.films ? root.live.recTime : "" }
    Gauge { visible: !!root.next; anchors.verticalCenter: parent.verticalCenter; width: Style.space(12); line: Style.spaceReal(1.8); tint: Commons.Color.accent; pct: root.next ? root.live.part(root.next) : 0 }
    Plain { visible: !root.films && !!root.next; anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(wide.advanceWidth); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; text: root.next ? root.live.until(root.next) : "" }
  }
  Rectangle { visible: root.divider; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 1; height: parent.height - 2; color: root.edge }
}
