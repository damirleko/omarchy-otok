import QtQuick
import QtQuick.Shapes
import qs.Commons
import "theme"

// A task on the board: the importance (a click opens its strip), the identifier, the title in two lines; the state is the column's. A click opens the details (1.83.0),
// a press moved 6 px takes it in the hand. While Linear has not answered a change it pulses and stays where it is.
TaskBase {
  id: bc
  property TaskBoard board: null
  property int column: -1
  readonly property bool inHand: !!board && !!board.hand && board.hand.id === ident
  objectName: "boardCard"
  round: Theme.radius(Style.space(12))
  bare: inHand
  cut: titleMeasure.truncated
  property real pulse: 1
  Pulse on pulse { low: 0.45; running: bc.lv.stateWait && !Style.reduceMotion }
  // A change that failed puts the card back in its column as a new one: the bubble says why there too, over it once the column has placed it.
  Component.onCompleted: if (lv.note) { bc.overview.tipOn(bc, lv.note); noted = lv.note }
  onYChanged: if (noted !== "" && bc.overview.tipRow === bc) bc.overview.tipOn(bc, noted)
  // News that moves the card while it is in the hand makes it anew elsewhere: the hand is let go, so the overview may close again.
  Component.onDestruction: if (inHand) board.end()
  Shape {  // its place while it is in the hand
    objectName: "boardHole"
    id: hole
    visible: bc.inHand
    anchors.fill: parent
    ShapePath {
      fillColor: Theme.fg(0.03)
      strokeColor: Theme.stroke(0.35)
      strokeWidth: 1.5
      strokeStyle: ShapePath.DashLine
      dashPattern: [3, 2.5]
      PathRectangle { x: 1; y: 1; width: hole.width - 2; height: hole.height - 2; radius: Theme.radius(Style.space(12)) }
    }
  }
  Item {
    anchors.fill: parent
    opacity: bc.inHand ? 0 : bc.lv.stateWait ? bc.pulse : 1
    MouseArea {  // under the signs, so they keep their clicks: a press that moves 6 px takes the card in the hand, one that does not is a click
      objectName: "boardDrag"
      anchors.fill: parent
      enabled: !!bc.board
      preventStealing: true
      cursorShape: bc.inHand ? Qt.ClosedHandCursor : Qt.PointingHandCursor
      property point at: Qt.point(0, 0)
      property bool lifted: false
      onPressed: function(m) { at = Qt.point(m.x, m.y); lifted = false }
      onPositionChanged: function(m) {
        if (!pressed) return
        if (!lifted) {
          if (bc.lv.stateWait || !bc.overview.otok.linearSet || Math.abs(m.x - at.x) + Math.abs(m.y - at.y) < Style.space(6)) return
          lifted = true
          bc.board.lift(bc, bc.modelData, bc.column, at)
        }
        bc.board.move(mapToItem(bc.board, m.x, m.y))
      }
      onReleased: if (lifted) { var b = bc.board; Qt.callLater(function() { b.drop() }) }  // the card may go to another column: not while its own handler still runs
      onClicked: if (!lifted) bc.clicked()
      onCanceled: if (lifted) { lifted = false; bc.board.end() }
    }
    PickSign {
      overview: bc.overview
      objectName: "linearPrio"
      task: bc.modelData; host: bc; field: "priority"; lv: bc.lv
      size: Style.space(13)
      x: Style.space(10); y: Style.space(9)
    }
    Plain {
      objectName: "linearId"
      x: Style.space(29); y: Style.space(7)
      width: bc.width - x - Style.space(8) - (prMark.visible ? Style.space(18) : 0) - (undo.visible ? undo.width + Style.space(4) : 0)
      font.pixelSize: Style.font.caption
      color: bc.overview.soft
      text: bc.ident
    }
    Plain {
      id: prMark
      objectName: "linearPr"
      visible: bc.prSign !== ""
      x: bc.width - Style.space(8) - (undo.visible ? undo.width + Style.space(4) : 0) - width; y: Style.space(6)
      text: bc.prSign; font.pixelSize: Style.space(13); color: bc.prInk; elide: Text.ElideNone
    }
    UndoButton {
      id: undo
      otok: bc.overview.otok; tips: bc.overview
      visible: bc.lv.undo !== ""
      task: bc.modelData; field: bc.lv.undo
      x: bc.width - Style.space(8) - width; y: Style.space(6)
    }
    Plain {
      id: titleText
      objectName: "linearTitle"
      x: Style.space(10); y: Style.space(25)
      width: bc.width - Style.space(20)
      font.pixelSize: Style.font.body; font.bold: true
      wrapMode: Text.Wrap; maximumLineCount: 2
      text: bc.title
    }
    CutMeasure { id: titleMeasure; of: titleText }
  }
}
