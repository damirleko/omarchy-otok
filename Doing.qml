import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Doing.js" as D

// What a Claude that works is doing, on the right of its card or row: how full its conversation is (yellow, from 80 %), where it is
// in its plan ("3 / 6") and a sign of what it does now. Each has its own place, so a new sign or number moves nothing but itself.
// `prefix` names the parts for the card ("card") and the row ("row"); the words of the bubble are `tipText`, set by the one that holds it.
Row {
  id: doing
  required property var otok
  property string prefix: "card"
  property bool shown: true
  property var steps: null
  property string sign: ""
  property int load: 0
  property string tipText: ""
  objectName: prefix + "Doing"
  readonly property bool any: shown && (load > 0 || !!steps || sign !== "")
  visible: any
  property real gap: Style.space(14)
  spacing: gap

  // The narrow space of "82 %" is in no font of the bar but a fallback one, taller, which lifts the number above the steps: it is left out.
  function percent(n) { return otok.percent(n).replace("\u202F", "") }

  // Each as wide as the widest it can be ("12 / 12" for 12 steps, "100 %" for a number), so "9 / 12", "10 / 12" and "104 %" do not push the sign.
  FontMetrics { id: metrics; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true }
  Plain {
    objectName: doing.prefix + "Load"
    visible: doing.shown && doing.load > 0
    anchors.verticalCenter: parent.verticalCenter
    width: Math.max(implicitWidth, metrics.advanceWidth(doing.percent(100)))
    horizontalAlignment: Text.AlignRight
    elide: Text.ElideNone
    font.pixelSize: Style.font.bodySmall
    font.bold: true
    color: doing.otok.ink(Commons.Color.warning)
    text: doing.load > 0 ? doing.percent(doing.load) : ""
  }
  Plain {
    objectName: doing.prefix + "StepsText"
    visible: doing.shown && !!doing.steps
    anchors.verticalCenter: parent.verticalCenter
    width: doing.steps ? Math.max(implicitWidth, metrics.advanceWidth(doing.steps.of + " / " + doing.steps.of)) : implicitWidth
    horizontalAlignment: Text.AlignRight
    elide: Text.ElideNone
    font.pixelSize: Style.font.bodySmall
    font.bold: true
    color: doing.otok.dim(0.85)
    text: doing.steps ? doing.steps.n + " / " + doing.steps.of : ""
  }
  // A box of its own size, so a new sign moves nothing.
  Item {
    visible: doing.shown && doing.sign !== ""
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(20); height: width
    Plain {
      objectName: doing.prefix + "Sign"
      anchors.centerIn: parent
      elide: Text.ElideNone
      font.pixelSize: Style.font.title
      color: doing.sign !== "" ? doing.otok.ink(Qt.color(D.MARKS[doing.sign].tint)) : "transparent"
      text: doing.sign !== "" ? D.MARKS[doing.sign].glyph : ""
    }
  }
}
