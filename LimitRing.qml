import QtQuick
import qs.Commons
import qs.Commons as Commons

// One limit as a ring with the percent in it and its words under it: the small card (LimitsRow.qml) and the
// overview draw the same ring. With `marks` (the overview) a lock stands for a limit that is used up, a triangle for one
// that will not last, and the tip tells more.
Column {
  id: one
  objectName: "limitRing"
  required property var otok
  required property var modelData
  property string caption: ""
  property string fullName: ""  // the whole name of the limit when the caption is shortened: first in the tip
  property bool marks: false
  property bool optical: false  // the digits stand in the middle of the ring by their ink, not by their line (the overview)
  property bool onScreen: true  // for the beat of a limit that is nearly gone
  property Item within: null  // the tip stays inside this item (the overview, the small card), also for the ring at its edge
  property real size: Style.space(38)
  readonly property bool stale: modelData.stale === true
  readonly property bool blocked: modelData.blocked === true
  readonly property bool muted: stale || blocked
  readonly property int rest: otok.limitLeft(modelData)
  readonly property int shown: otok.limitShown(modelData)
  readonly property bool locked: marks && rest === 0 && !stale
  readonly property bool runs: marks && !muted && otok.runsOut(modelData)
  readonly property color tone: muted ? Util.alpha(Commons.Color.popups.text, 0.28) : otok.limitTint(rest)
  readonly property string tipText: {
    if (!marks) return blocked ? "Čeka tjedni limit" : otok.renewsIn(modelData) ? "\u{F0150} " + otok.renewsIn(modelData) : ""
    if (modelData.paused === true || stale) return "Pauzirano"
    if (blocked) return modelData.blockedUntil ? "Čeka tjedni limit · " + modelData.blockedUntil : "Čeka tjedni limit"
    if (runs) return String(modelData.forecast.tip || "")
    var r = otok.renewsIn(modelData)
    return r ? "\u{F0150} Obnova za " + r : ""
  }
  readonly property string tipFull: marks && fullName !== "" ? (tipText !== "" ? fullName + " · " + tipText : fullName) : tipText
  spacing: Style.space(2)
  Beat { id: beat; objectName: "limitBeat"; beating: one.rest <= 5 && one.rest > 0 && !one.muted && one.onScreen }
  Item {
    anchors.horizontalCenter: parent.horizontalCenter
    width: one.size; height: width
    z: aim.hovered ? 10 : 0  // its tip over the name under it, which is the next in the column
    Gauge { anchors.fill: parent; line: Style.space(4); pct: one.shown; tint: one.locked ? Commons.Color.urgent : one.tone; opacity: 1 - 0.4 * beat.value }
    FontMetrics { id: fm; font: pct.font }
    TextMetrics { id: digits; font: pct.font; text: "0" }
    Plain {
      id: pct
      objectName: "limitRingPct"
      anchors.centerIn: parent
      anchors.verticalCenterOffset: one.optical ? Math.round(height / 2 - (fm.ascent + digits.tightBoundingRect.y + digits.tightBoundingRect.height / 2)) : 0
      visible: !one.locked
      opacity: 1 - 0.4 * beat.value
      elide: Text.ElideNone
      font.pixelSize: Style.font.caption
      font.bold: true
      color: one.muted ? one.otok.dim(0.55) : one.rest <= 20 ? one.otok.ink(one.tone) : one.otok.dim(0.95)
      text: one.otok.percent(one.shown)
    }
    Plain {
      objectName: "limitLock"
      anchors.centerIn: parent
      visible: one.locked
      elide: Text.ElideNone
      font.pixelSize: Style.font.body
      color: one.otok.ink(Commons.Color.urgent)
      text: "\u{F033E}"
    }
    Plain {
      objectName: "limitRuns"
      visible: one.runs
      anchors { right: parent.right; top: parent.top; rightMargin: -Style.space(3); topMargin: -Style.space(4) }
      elide: Text.ElideNone
      font.pixelSize: Style.font.caption
      font.bold: true
      color: one.otok.ink(Commons.Color.urgent)
      text: "\u25B2"
    }
    HoverHandler { id: aim }
    Tip {
      objectName: "limitRingTip"
      open: aim.hovered && text !== ""
      anchors { top: parent.bottom; topMargin: Style.space(2) }
      // Centered under the ring, moved in when that would be out of `within` (read when it opens: the ring does not move then).
      x: {
        var mid = (parent.width - width) / 2
        if (!open || !one.within) return mid
        var left = parent.mapToItem(one.within, mid, 0).x
        return mid + Math.max(-left, Math.min(0, one.within.width - (left + width)))
      }
      text: one.tipFull
      ink: one.otok.filledInk
    }
  }
  Plain { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Style.font.caption; maximumLineCount: 2; lineHeight: 0.9; text: one.caption }
}
