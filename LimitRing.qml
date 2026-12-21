import QtQuick
import qs.Commons
import qs.Commons as Commons

// The ring of a small limit card in the overview (1.73.0), bigger in the view of rings (1.86.0): the number of the limit in it, a lock when it is used up, a triangle
// when it will not last. The words and the bubble are the card's.
Item {
  id: one
  objectName: "limitRing"
  required property var otok
  required property var modelData
  property bool onScreen: true  // for the beat of a limit that is nearly gone
  property real size: Style.space(38)
  property real line: Style.space(4)
  property real textSize: Style.font.caption
  readonly property bool stale: modelData.stale === true
  readonly property bool blocked: modelData.blocked === true
  readonly property bool muted: stale || blocked
  readonly property int rest: otok.limitLeft(modelData)
  readonly property int shown: otok.limitShown(modelData)
  readonly property bool locked: rest === 0 && !stale
  readonly property bool runs: !muted && otok.runsOut(modelData)
  readonly property color tone: muted ? Util.alpha(Commons.Color.popups.text, 0.28) : otok.limitTint(rest)
  width: size; height: size
  Beat { id: beat; objectName: "limitBeat"; beating: one.rest <= 5 && one.rest > 0 && !one.muted && one.onScreen }
  Gauge { anchors.fill: parent; line: one.line; pct: one.shown; tint: one.locked ? Commons.Color.urgent : one.tone; opacity: 1 - 0.4 * beat.value }
  FontMetrics { id: fm; font: pct.font }
  TextMetrics { id: digits; font: pct.font; text: "0" }
  // The digits stand in the middle of the ring by their ink, not by their line.
  Plain {
    id: pct
    objectName: "limitRingPct"
    anchors.centerIn: parent
    anchors.verticalCenterOffset: Math.round(height / 2 - (fm.ascent + digits.tightBoundingRect.y + digits.tightBoundingRect.height / 2))
    visible: !one.locked
    opacity: 1 - 0.4 * beat.value
    elide: Text.ElideNone
    font.pixelSize: one.textSize
    font.bold: true
    color: one.muted ? one.otok.dim(0.55) : one.rest <= 20 ? one.otok.ink(one.tone) : one.otok.dim(0.95)
    text: String(one.shown)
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
}
