import QtQuick
import qs.Commons
import qs.Commons as Commons

// All limits as one row of rings, like the batteries on an iPhone (Damir, 7.12.2026.): how much is left in the
// ring and in its number, whose and how long under it (Damir, 9.12.2026.: left, not used). The ring is the theme's
// accent, warning from 20 % left, urgent from 5 %, where it also beats. When it is whole again says the mouse on
// the ring (Damir, 12.12.2026.: less text). A number Omarchy could not refresh is grey.
Item {
  id: row
  required property var otok
  height: rings.implicitHeight + Style.space(22)
  // Every ring as wide as the widest words under one of them, so none is cut; the card grows to it.
  FontMetrics { id: caption; font.family: Style.font.family; font.pixelSize: Style.font.caption }
  function label(l) { return otok.limitLabel(l).replace(/ (5 h|tj\.)$/, "\n$1") }  // whose over how long, so two side by side do not read as one
  readonly property real wanted: {
    var one = 0
    otok.limits.forEach(function(l) {
      label(l).split("\n").forEach(function(t) { one = Math.max(one, caption.advanceWidth(t)) })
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
        readonly property int rest: row.otok.limitLeft(modelData)
        readonly property color tone: stale ? row.otok.dim(0.4) : row.otok.limitTint(rest)
        width: rings.width / Math.max(1, row.otok.limits.length)
        spacing: Style.space(2)
        Beat { id: beat; beating: one.rest <= 5 && one.rest > 0 && !one.stale && row.visible }
        Item {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Style.space(38); height: width
          z: aim.hovered ? 10 : 0  // its tip over the name under it, which is the next in the column
          Gauge { anchors.fill: parent; line: Style.space(4); pct: one.rest; tint: one.tone; opacity: 1 - 0.4 * beat.value }
          Plain {
            anchors.centerIn: parent
            opacity: 1 - 0.4 * beat.value
            elide: Text.ElideNone
            font.pixelSize: Style.font.caption
            font.bold: true
            color: one.rest <= 20 && !one.stale ? row.otok.ink(one.tone) : row.otok.dim(0.95)
            text: row.otok.percent(one.rest)
          }
          HoverHandler { id: aim }
          Tip {
            open: aim.hovered
            anchors { top: parent.bottom; topMargin: Style.space(2); horizontalCenter: parent.horizontalCenter }
            text: row.otok.renewsIn(one.modelData) ? "\u{F0150} " + row.otok.renewsIn(one.modelData) : ""
            ink: row.otok.filledInk
          }
        }
        Plain { width: parent.width; horizontalAlignment: Text.AlignHCenter; font.pixelSize: Style.font.caption; maximumLineCount: 2; lineHeight: 0.9; text: row.label(one.modelData) }
      }
    }
  }
}
