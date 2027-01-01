import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

Item {
  id: boardRoot
  required property var overview
  objectName: "linearBoard"
  readonly property var cols: boardRoot.overview.boardCols
  readonly property real gap: Style.space(6)
  readonly property real colW: cols.length > 0 ? (width - gap * (cols.length - 1)) / cols.length : width
  // The task in the hand: its card stays in its column as an empty dashed place, a copy of it follows the mouse. While it is held the overview stays.
  property var hand: null
  property int from: -1
  property int over: -1
  property real grabX: 0
  property real grabY: 0
  property real handX: 0
  property real handY: 0
  property real handW: 0
  function colAt(p) {
    if (p.x < 0 || p.y < 0 || p.x > width || p.y > height || cols.length === 0) return -1
    return Math.max(0, Math.min(cols.length - 1, Math.floor((p.x + gap / 2) / (colW + gap))))
  }
  function target(i) { return hand && i >= 0 && i < cols.length && i !== from ? boardRoot.overview.boardTarget(hand, cols[i]) : "" }
  function lift(card, task, col, at) {
    boardRoot.overview.tipOff(card)
    boardRoot.overview.pickKey = ""
    var p = card.mapToItem(boardRoot, 0, 0)
    hand = task; from = col; over = col
    grabX = at.x; grabY = at.y; handX = p.x; handY = p.y; handW = card.width
    if (boardRoot.overview.otok.linearDragging === false) boardRoot.overview.otok.linearDragging = true
  }
  function move(p) { handX = p.x - grabX; handY = p.y - grabY; over = colAt(p) }
  // Let go over another column that takes it: the change; anywhere else (its own column, outside the board): nothing.
  function drop() {
    var t = hand, to = target(over)
    end()
    if (t && to !== "") boardRoot.overview.otok.linearSet(t, "state", to)
  }
  function end() {
    hand = null; from = -1; over = -1
    if (boardRoot.overview.otok && boardRoot.overview.otok.linearDragging === true) boardRoot.overview.otok.linearDragging = false
  }
  Component.onDestruction: end()
  Repeater {
    model: boardRoot.cols
    Item {
      id: boardCol
      objectName: "boardColumn"
      required property var modelData
      required property int index
      readonly property string name: modelData.name
      readonly property var tasks: boardRoot.overview.linearAll.filter(function(t) { var l = boardRoot.overview.linearLiveOf(t); return l.stateName === boardCol.name && l.state !== "completed" })
      readonly property bool lit: boardRoot.hand !== null && boardRoot.over === index && boardRoot.target(index) !== ""
      x: index * (boardRoot.colW + boardRoot.gap)
      width: boardRoot.colW
      height: boardRoot.height
      Rectangle {
        objectName: "boardGround"
        anchors.fill: parent
        radius: Theme.radius(Style.space(14))
        color: Theme.fill(Theme.fg(boardCol.lit ? 0.07 : 0.035))
        border.width: boardCol.lit ? Theme.edgeWidth(1.5, true) : Theme.hem
        border.color: Theme.edge(boardCol.lit || !Theme.hem ? Util.alpha(boardCol.modelData.color || Commons.Color.popups.text, 0.85) : Theme.hemColor, false, boardCol.lit)
        Behavior on color { ColorAnimation { duration: Style.duration(120) } }
      }
      Item {  // the head: the state's sign in Linear's color and how many are in it; the name is in the bubble
        id: head
        objectName: "boardHead"
        readonly property bool hovered: headMouse.containsMouse
        x: Style.space(4); y: Style.space(2)
        width: boardCol.width - 2 * x; height: Style.space(26)
        onHoveredChanged: boardRoot.overview.tipHover(head, boardCol.name)
        Component.onDestruction: boardRoot.overview.tipOff(head)
        LinearSign {
          x: Style.space(6); anchors.verticalCenter: parent.verticalCenter
          kind: "state"; stateType: boardCol.modelData.type; stateColor: boardCol.modelData.color; size: Style.space(14)
        }
        Plain {
          objectName: "boardCount"
          x: Style.space(27); anchors.verticalCenter: parent.verticalCenter
          text: String(boardCol.tasks.length)
          font.pixelSize: Style.font.body; font.bold: true; elide: Text.ElideNone
          color: Commons.Color.popups.text
          opacity: boardCol.tasks.length > 0 ? 0.9 : 0.5
        }
        MouseArea { id: headMouse; anchors.fill: parent; hoverEnabled: true }
      }
      KeyedModel { id: keyedColumn; source: boardCol.tasks }
      Item {
        x: Style.space(5); y: Style.space(30)
        width: boardCol.width - 2 * x; height: boardCol.height - y - Style.space(5)
        ScrollList {
          objectName: "boardList"
          fixed: Math.max(1, parent.height)
          gap: Style.space(6)
          fadeOnCut: true
          model: keyedColumn
          row: boardCard
        }
      }
      Component {
        id: boardCard
        BoardCard {
          overview: boardRoot.overview
          required property string rid
          modelData: keyedColumn.row(rid) || ({})
          width: parent ? parent.width : 0
          height: boardRoot.overview.boardCardH
          board: boardRoot
          column: boardCol.index
        }
      }
    }
  }
  Item {  // the card in the hand
    objectName: "boardHand"
    visible: boardRoot.hand !== null
    z: 10
    x: boardRoot.handX; y: boardRoot.handY
    width: boardRoot.handW; height: boardRoot.overview.boardCardH
    rotation: Style.reduceMotion ? 0 : -2.5
    Rectangle { x: Style.space(3); y: Style.space(6); width: parent.width; height: parent.height; radius: Theme.radius(Style.space(12)); color: Theme.fill(Qt.rgba(0, 0, 0, 0.45)) }
    Rectangle {
      anchors.fill: parent
      radius: Theme.radius(Style.space(12))
      color: Theme.solid
      Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Theme.fill(Theme.fg(0.14))
        border.width: Theme.edgeWidth(1, true)
        border.color: Theme.edge(Theme.stroke(0.28), false, true)
      }
    }
    LinearSign { x: Style.space(10); y: Style.space(9); kind: "prio"; level: boardRoot.hand ? Number(boardRoot.overview.linearLiveOf(boardRoot.hand).priority) || 0 : 0; size: Style.space(13) }
    Plain { x: Style.space(29); y: Style.space(7); text: boardRoot.hand ? String(boardRoot.hand.id || "") : ""; font.pixelSize: Style.font.caption; color: boardRoot.overview.soft }
    Plain {
      x: Style.space(10); y: Style.space(25); width: parent.width - Style.space(20)
      font.pixelSize: Style.font.body; font.bold: true
      wrapMode: Text.Wrap; maximumLineCount: 2
      text: boardRoot.hand ? String(boardRoot.hand.title || "") : ""
    }
  }
}
