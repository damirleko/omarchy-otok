import QtQuick
import qs.Commons
import "theme"
import "LinearInk.js" as LI

// Clickable lilac badge for a Linear task (1.85.0), built from Chip, LinearSign and LinearInk.js.
Chip {
  id: badge
  required property var otok
  property var task: null
  property bool compact: false
  readonly property bool light: Boolean(otok && otok.light)
  readonly property string ident: task ? String(task.id || "") : ""
  readonly property real iconSize: Style.space(compact ? 9 : 13)
  readonly property real leftGap: Style.space(compact ? 6 : 8)
  readonly property real midGap: Style.space(compact ? 4 : 5)
  readonly property real rightGap: Style.space(compact ? 7 : 9)
  visible: ident !== ""
  text: ""
  bubble: false
  width: leftGap + iconSize + midGap + identLabel.implicitWidth + rightGap
  height: Style.space(compact ? 14 : 24)
  color: Theme.fill(Util.alpha(LI.ink.lilac, 0.12))
  ink: otok.ink(Qt.color(light ? LI.ink.done : LI.ink.card))
  border.color: Theme.edge(Util.alpha(light ? LI.ink.done : LI.ink.lilac, hovered ? 0.45 : 0.22), hovered, false, light ? LI.ink.done : LI.ink.lilac)
  tip: task ? ident + (task.title ? " \u00B7 " + task.title : "") : ""
  Accessible.name: ident

  LinearSign {
    objectName: "taskChipLogo"
    x: badge.leftGap
    anchors.verticalCenter: parent.verticalCenter
    kind: "logo"
    tone: badge.otok.ink(Qt.color(badge.light ? LI.ink.done : LI.ink.lilac))
    size: badge.iconSize
  }
  Plain {
    id: identLabel
    objectName: "taskChipId"
    x: badge.leftGap + badge.iconSize + badge.midGap
    anchors.verticalCenter: parent.verticalCenter
    elide: Text.ElideNone
    font.pixelSize: Style.font.caption
    font.bold: true
    color: badge.ink
    text: badge.ident
  }
}
