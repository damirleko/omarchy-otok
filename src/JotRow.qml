import QtQuick
import qs.Commons
import "theme"

// One quick note as a card like the cards of the limits (1.74.0). The newest is the big card (202 x 162, the yellow of the notes,
// bold words in up to four lines, the ring below); the others are small (36, gray, the ring where the ring of a limit is, one
// line). While the mouse is on a card, when it was written is in it (dim), and "Gotovo" in its place while the mouse is on the
// ring; a small card gives that room to the date only then, so its words are never short for nothing. A note that does not
// fit (measured at the whole width, so the date alone does not count) has a bubble with all its words.
Item {
  id: jotRow
  required property var overview
  property var note: null
  property bool big: false
  objectName: "jotRow"
  width: parent ? parent.width : 0
  height: big ? jotRow.overview.areaH : Style.space(36)
  z: jotAim.hovered ? 20 : 0  // its bubble over the cards under it
  readonly property string said: jotRow.note ? jotRow.overview.jotWhen(jotRow.note.at) : ""
  readonly property real dateRoom: Math.max(whenText.implicitWidth, doneText.implicitWidth) + Style.space(8)
  readonly property real textX: big ? Style.space(12) : Style.space(47)
  readonly property real textFull: width - textX - Style.space(big ? 12 : 11)  // the room of the words with no date
  HoverHandler { id: jotAim }
  Rectangle {
    id: jotTile
    objectName: "jotTile"
    anchors.fill: parent
    radius: Theme.radius(Style.space(jotRow.big ? 16 : 14))
    color: Theme.fill(jotRow.big ? Util.alpha(Theme.warning, 0.11) : Theme.fg(0.07))
    border.width: 1
    border.color: Theme.edge(jotRow.big ? Util.alpha(Theme.warning, 0.36) : Theme.stroke(0.12), jotAim.hovered, false, jotRow.big ? Theme.warning : "")
  }
  Plain {
    id: jotText
    objectName: "jotText"
    x: jotRow.textX
    y: jotRow.big ? Style.space(11) : (parent.height - height) / 2
    width: jotRow.big ? jotRow.textFull : jotRow.textFull - (jotAim.hovered ? jotRow.dateRoom : 0)
    font.pixelSize: Style.font.body
    font.bold: jotRow.big
    wrapMode: jotRow.big ? Text.Wrap : Text.NoWrap
    maximumLineCount: jotRow.big ? 4 : 1
    text: jotRow.note ? jotRow.note.text : ""
  }
  CutMeasure { id: jotMeasure; of: jotText; width: jotRow.textFull }  // at the whole width: the date alone does not cut them
  Small {
    id: whenText
    objectName: "jotWhen"
    anchors { right: parent.right; rightMargin: Style.space(jotRow.big ? 12 : 11); verticalCenter: tickChip.verticalCenter }
    elide: Text.ElideNone
    color: jotRow.overview.soft
    opacity: jotAim.hovered && !tickChip.hovered ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
    text: jotRow.said
  }
  Small {
    id: doneText
    objectName: "jotDone"
    anchors { right: parent.right; rightMargin: Style.space(jotRow.big ? 12 : 11); verticalCenter: tickChip.verticalCenter }
    elide: Text.ElideNone
    color: jotRow.overview.signInk.done
    opacity: tickChip.hovered ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
    text: "Gotovo"
  }
  // Its words are said by the bubble of the overview (jotTip), under the area of the notes, so no note is covered.
  readonly property bool wide: jotAim.hovered && jotMeasure.truncated
  onWideChanged: jotRow.overview.jotHot = wide ? jotRow : (jotRow.overview.jotHot === jotRow ? null : jotRow.overview.jotHot)
  Component.onDestruction: if (jotRow.overview.jotHot === jotRow) jotRow.overview.jotHot = null
  JotTick {
    id: tickChip
    ink: jotRow.overview.signInk.jot
    x: jotRow.big ? Style.space(9) : Style.space(10)
    y: jotRow.big ? parent.height - height - Style.space(8) : (parent.height - height) / 2
    onClicked: if (jotRow.note) jotRow.overview.otok.tick(jotRow.note)
  }
}
