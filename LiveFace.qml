import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// Before the clock: how long the screen is recorded, how long until the next reminder. With both, the
// reminder is only a ring that empties. Farthest from the clock, in its own part: the camera and microphone in use.
// While Ne ometaj is on, a muted moon first, with how many notifications came meanwhile (4A, Damir, 14.12.2026.).
Item {
  id: root
  property var live: null
  property color edge
  property bool divider: true
  property bool hidden: false  // the recording is still in its drop
  property color micColor
  property color camColor
  property bool hush: false  // Ne ometaj is on
  property int missed: 0  // notifications that came meanwhile
  property color soft: Commons.Color.popups.text
  property PillSize fit: PillSize {}
  readonly property int trim: Style.space(2) + Math.round(Style.space(12) * (fit.k - 1))  // the divider is shorter than the pill
  readonly property real useWidth: !!live && (live.mic || live.cam) ? marks.width + Style.space(18) : 0
  readonly property bool films: !!live && live.rec > 0 && !hidden
  readonly property var next: live && live.reminders.length ? live.reminders[0] : null
  readonly property bool more: films || !!next || hush
  implicitWidth: useWidth + (more ? row.width + Style.space(17) : 0)
  implicitHeight: fit.pill
  clip: true
  TextMetrics { id: wide; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; text: root.films ? root.live.recTime.replace(/./g, "0") : "000000" }
  UseMarks {
    id: marks
    visible: root.useWidth > 0
    x: Style.space(9)
    height: parent.height
    size: root.fit.icon(12)
    render: Text.CurveRendering
    mic: !!root.live && root.live.mic; cam: !!root.live && root.live.cam
    micColor: root.micColor; camColor: root.camColor
  }
  Rectangle { visible: root.useWidth > 0 && root.more; x: root.useWidth - 1; anchors.verticalCenter: parent.verticalCenter; width: 1; height: parent.height - root.trim; color: root.edge }
  Row {
    id: row
    x: root.useWidth + Style.space(9)
    height: parent.height
    spacing: Style.space(5)
    Plain { objectName: "quietMoon"; renderType: Text.CurveRendering; visible: root.hush; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: root.fit.icon(11); color: root.soft; text: "\u{F0594}" }
    Plain { objectName: "quietMissed"; visible: root.hush && root.missed > 0; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: root.fit.word; color: root.soft; text: root.missed }
    Rectangle { visible: root.films; anchors.verticalCenter: parent.verticalCenter; width: root.fit.icon(8); height: width; radius: Theme.dot(width); color: Theme.urgent }
    Plain { visible: root.films; anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(wide.advanceWidth); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; text: root.films ? root.live.recTime : "" }
    Gauge { visible: !!root.next; anchors.verticalCenter: parent.verticalCenter; width: root.fit.icon(12); line: Style.spaceReal(1.8) * root.fit.k; tint: Theme.accent; pct: root.next ? root.live.part(root.next) : 0 }
    Plain { visible: !root.films && !!root.next; anchors.verticalCenter: parent.verticalCenter; width: Math.ceil(wide.advanceWidth); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; text: root.next ? root.live.until(root.next) : "" }
  }
  Rectangle { visible: root.divider; anchors { right: parent.right; verticalCenter: parent.verticalCenter } width: 1; height: parent.height - root.trim; color: root.edge }
}
