import QtQuick
import qs.Commons
import "theme"

// One of Linear's tasks as a row (1.81.0; the view "Redci"): the importance, the state, the identifier, the title; at the right the sign of its PR and, while the mouse is on
// the row, a small round button with Linear's mark (its room is kept, so nothing moves). What the card said in words is in the bubble.
TaskBase {
  id: tr
  cut: titleMeasure.truncated
  objectName: "linearRow"
  round: Theme.radius(Style.space(6))
  readonly property real button: Style.space(17)
  readonly property real identX: Style.space(46)
  readonly property real titleX: identX + tr.overview.identRoom + Style.space(8)
  readonly property real prRoom: prSign !== "" ? Style.space(16) : 0
  readonly property real titleW: Math.max(0, width - Style.space(9) - prRoom - button - Style.space(8) - titleX - Style.space(6))
  CutMeasure { id: titleMeasure; of: titleText }
  PickSign {
    overview: tr.overview
    objectName: "linearPrio"
    task: tr.modelData; host: tr; field: "priority"; lv: tr.lv
    size: Style.space(13)
    x: Style.space(8) + (Style.space(18) - width) / 2
    y: (tr.height - height) / 2
  }
  PickSign {
    overview: tr.overview
    objectName: "linearState"
    task: tr.modelData; host: tr; field: "state"; lv: tr.lv
    size: Style.space(12)
    x: Style.space(29)
    y: (tr.height - height) / 2
  }
  Plain {
    objectName: "linearId"
    x: tr.identX; y: (tr.height - height) / 2
    font.pixelSize: Style.font.caption
    color: tr.overview.soft
    text: tr.ident
  }
  Plain {
    id: titleText
    objectName: "linearTitle"
    x: tr.titleX; y: (tr.height - height) / 2
    width: tr.titleW
    font.pixelSize: Style.font.body
    wrapMode: Text.NoWrap
    maximumLineCount: 1
    text: tr.title
  }
  Plain {  // the pull request of the task, at the right edge
    objectName: "linearPr"
    visible: tr.prSign !== ""
    x: tr.width - Style.space(9) - width; y: (tr.height - height) / 2
    width: Style.space(16)
    horizontalAlignment: Text.AlignRight
    text: tr.prSign
    font.pixelSize: Style.space(13)
    color: tr.prInk
    elide: Text.ElideNone
  }
  LinearButton {
    otok: tr.overview.otok
    id: rowButton
    objectName: "linearRowButton"
    size: tr.button
    x: tr.width - Style.space(9) - tr.prRoom - width
    y: (tr.height - height) / 2
    task: tr.modelData
    opacity: tr.lv.undo === "" && (tr.hovered || rowButton.containsMouse) ? 1 : 0
    enabled: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
  }
  UndoButton { otok: tr.overview.otok; tips: tr.overview;  // in the place of that button for 6 s after a change
    visible: tr.lv.undo !== ""
    task: tr.modelData; field: tr.lv.undo
    size: tr.button
    x: tr.width - Style.space(9) - tr.prRoom - width
    y: (tr.height - height) / 2
  }
}
