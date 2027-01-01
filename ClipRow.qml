import QtQuick
import qs.Commons
import "theme"

// One copied text (1.87.0): one line, cut at the end, how long ago on the right; a click copies it again (the whole text).
Item {
  id: cr
  required property var otok
  required property color soft
  required property var ago
  objectName: "clipRow"
  property var entry: null  // not `clip`: that is Item's own
  property bool copied: false
  width: parent ? parent.width : 0
  height: Style.space(30)
  Accessible.role: Accessible.Button
  Accessible.name: "Kopiraj ponovno"
  Rectangle {
    objectName: "clipTile"
    anchors.fill: parent
    radius: Theme.radius(Style.space(6))  // a row as the rows of PRs and tasks, not a pill
    color: Theme.fill(Theme.fg(clipMouse.containsMouse ? 0.12 : 0.06))
    border.width: 1
    border.color: Theme.edge(Theme.stroke(clipMouse.containsMouse ? 0.3 : 0.12), clipMouse.containsMouse, false)
  }
  Plain {
    objectName: "clipText"
    x: Style.space(12)
    anchors.verticalCenter: parent.verticalCenter
    width: parent.width - x - Style.space(48)
    font.pixelSize: Style.font.bodySmall
    wrapMode: Text.NoWrap
    maximumLineCount: 1
    elide: Text.ElideRight
    text: cr.entry ? String(cr.entry.text).replace(/\s+/g, " ").trim().slice(0, 300) : ""  // the row shows the start only
  }
  Small {
    objectName: "clipTime"
    anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
    visible: !clipMouse.containsMouse
    elide: Text.ElideNone
    color: cr.soft
    text: cr.entry ? cr.ago(cr.entry.at) : ""
  }
  Plain {
    anchors { right: parent.right; rightMargin: Style.space(11); verticalCenter: parent.verticalCenter }
    visible: clipMouse.containsMouse
    elide: Text.ElideNone
    font.pixelSize: Style.font.body
    color: cr.copied ? Theme.done : Theme.accent
    text: cr.copied ? "\u{F012C}" : "\u{F018F}"
  }
  MouseArea {
    id: clipMouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onContainsMouseChanged: if (!containsMouse) cr.copied = false
    onClicked: { if (cr.entry) cr.otok.copyClip(cr.entry.text); cr.copied = true }
  }
}
