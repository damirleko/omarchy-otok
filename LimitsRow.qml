import QtQuick
import qs.Commons
import qs.Commons as Commons

// All limits as one row of rings, like the batteries on an iPhone (Damir, 7.12.2026.): how much is used in
// the ring, whose and how long under it, then when it is whole again. The ring is the theme's accent,
// warning from 80 %, urgent from 95 %. A number Omarchy could not refresh is grey, with a question mark.
Item {
  id: row
  required property var otok
  height: rings.implicitHeight + Style.space(22)
  // Every ring as wide as the widest words under one of them, so none is cut; the card grows to it.
  FontMetrics { id: caption; font.family: Style.font.family; font.pixelSize: Style.font.caption }
  FontMetrics { id: boldCaption; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: true }
  function label(l) { return otok.limitLabel(l).replace(/ (5 h|tj\.)$/, "\n$1") }  // whose over how long, so two side by side do not read as one
  readonly property real wanted: {
    var one = 0
    otok.limits.forEach(function(l) {
      label(l).split("\n").concat([l.resets || "–"]).forEach(function(t) { one = Math.max(one, caption.advanceWidth(t)) })
      one = Math.max(one, boldCaption.advanceWidth(otok.limitVerdict(l) || ""))
    })
    return 2 * Style.space(10) + otok.limits.length * (one + Style.space(10))
  }

  Rectangle { x: Style.space(16); width: parent.width - 2 * x; height: 1; color: Util.alpha(Commons.Color.popups.text, 0.1) }

  Row {
    id: rings
    anchors { left: parent.left; right: parent.right; leftMargin: Style.space(10); rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
    Repeater {
      model: row.otok.limits
      Column {
        id: one
        required property var modelData
        readonly property bool stale: modelData.stale === true
        readonly property color tone: stale ? row.otok.dim(0.4) : row.otok.limitTint(modelData.pct)
        width: rings.width / Math.max(1, row.otok.limits.length)
        spacing: Style.space(2)
        Item {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Style.space(38); height: width
          Gauge { anchors.fill: parent; line: Style.space(4); pct: one.modelData.pct; tint: one.tone }
          Plain {
            anchors.centerIn: parent
            elide: Text.ElideNone
            font.pixelSize: Style.font.caption
            font.bold: true
            color: one.modelData.pct >= 80 && !one.stale ? row.otok.ink(one.tone) : row.otok.dim(0.95)
            text: row.otok.percent(one.modelData.pct)  // an old number is grey and says "staro" under it
          }
        }
        Plain { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Style.font.caption; maximumLineCount: 2; lineHeight: 0.9; text: row.label(one.modelData) }
        Plain { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Style.font.caption; color: row.otok.dim(0.6); text: one.modelData.resets || "–" }
        // As in the overview; the line is there only while one of them has something to say.
        Plain { visible: row.otok.limits.some(function(l) { return l.stale === true || l.pct >= 80 }); width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Style.font.caption; font.bold: true; color: row.otok.ink(one.tone); text: row.otok.limitVerdict(one.modelData) || " " }
      }
    }
  }
}
