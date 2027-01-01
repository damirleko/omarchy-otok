import QtQuick
import qs.Commons
import "theme"
import "Buttons.js" as B

Item {
  id: ps
  required property var overview
  required property var task
  required property var host  // the card or the row: the strip stays inside it
  property string field: "state"
  property var lv: ({})
  property real size: Style.space(16)
  property bool alignRight: false  // the strip grows to the left
  property bool above: false  // the strip stands over the sign, not beside it (the big card: beside it, it would cover the round button)
  property bool edge: false  // 1.92.0: no sign, a coloured line along the left edge of a small card says it (a click on it opens the same choices)
  property alias mouseArea: signMouse
  readonly property string key: String(task.id || "") + "|" + field
  // A card has the sign of its state twice (big and small), only the shown one opens; while the details are open (1.83.0), only theirs (the list under them is faded, not gone).
  readonly property bool opened: ps.overview.pickKey === key && visible && (!ps.overview.detailOn || host.detail === true)
  readonly property bool pending: field === "state" ? !!lv.stateWait : !!lv.prioWait
  readonly property string stateType: String(lv.state || "")
  readonly property int level: Math.max(0, Math.min(4, Math.floor(Number(lv.priority) || 0)))
  readonly property var choices: ps.overview.otok.linearChoices ? ps.overview.otok.linearChoices(task, field) : []
  readonly property var current: field === "state" ? lv.stateId : level
  property real pulse: 1
  width: edge ? Style.space(9) : size; height: size
  z: opened ? 20 : 0  // over the round button and the signs beside it
  Pulse on pulse { low: 0.35; running: ps.pending && !Style.reduceMotion }
  onPendingChanged: if (!pending) pulse = 1
  Rectangle {
    objectName: "linearEdge"
    visible: ps.edge
    width: Style.space(signMouse.containsMouse || ps.opened ? 5 : 3); height: parent.height; radius: Theme.radius(Style.space(2))
    // urgent red, high orange, medium yellow, low grey; none: a faint line, so there is still something to click
    color: ps.level === 1 ? Theme.urgent : ps.level === 2 ? ps.overview.linearInk.high : ps.level === 3 ? ps.overview.linearInk.medium : Theme.fg(ps.level === 4 ? 0.45 : 0.16)
    opacity: ps.pending ? ps.pulse : 1
  }
  LinearSign {
    visible: !ps.edge
    kind: ps.field === "state" ? "state" : "prio"
    level: ps.level
    stateType: ps.stateType
    size: ps.size
    opacity: ps.pending ? ps.pulse : 1
  }
  MouseArea {
    id: signMouse
    anchors { fill: parent; margins: -Style.space(3) }
    hoverEnabled: true
    cursorShape: ps.choices.length > 0 && !!ps.overview.otok.linearSet ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: if (ps.choices.length > 0 && !!ps.overview.otok.linearSet) ps.overview.pickKey = ps.opened ? "" : ps.key  // never the task under it: without choices nothing happens
  }
  Timer {
    interval: 280
    running: ps.opened && !signMouse.containsMouse && !stripHover.hovered
    onTriggered: if (ps.opened) ps.overview.pickKey = ""
  }
  onOpenedChanged: if (opened) place()
  function place() {
    var at = ps.mapToItem(host, 0, 0)
    var x = alignRight ? at.x - strip.width - Style.space(4) : at.x + ps.width + Style.space(4)  // beside the sign, which stays under the mouse to close it
    var y = 0
    if (above) { x = at.x; y = Math.min(at.y - strip.height - Style.space(4), host.height - Style.space(B.SIZE + 12) - strip.height) }  // over the round button too (the narrower card, 1.92.0)
    else y = at.y + (ps.height - strip.height) / 2
    strip.x = Math.max(Style.space(2), Math.min(host.width - strip.width - Style.space(2), x)) - at.x
    strip.y = Math.max(Style.space(1), Math.min(host.height - strip.height - Style.space(1), y)) - at.y
  }
  Rectangle {
    id: strip
    objectName: "pickStrip"
    visible: ps.opened
    z: 50
    readonly property real cell: Math.min(Style.space(26), host.height - Style.space(4))
    width: row.width + Style.space(6); height: cell + Style.space(2)
    onWidthChanged: if (ps.opened) ps.place()  // the choices come after it opens
    radius: Theme.radius(height / 2)
    color: Theme.solid
    border { width: 1; color: Theme.rim }
    HoverHandler { id: stripHover }
    MouseArea { anchors.fill: parent }  // the room between the choices is not the task under it
    Row {
      id: row
      anchors.centerIn: parent
      Repeater {
        model: ps.opened ? ps.choices : []
        Item {
          id: ch
          required property var modelData
          objectName: "pickChoice"
          readonly property var value: modelData.value
          readonly property bool current: modelData.value === ps.current
          readonly property bool hovered: chMouse.containsMouse
          width: strip.cell; height: strip.cell
          onHoveredChanged: ps.overview.tipHover(ch, modelData.name)
          Component.onDestruction: ps.overview.tipOff(ch)
          Rectangle {
            anchors.fill: parent
            radius: Theme.radius(width / 2)
            color: Theme.fill(Theme.fg(chMouse.containsMouse ? 0.16 : ch.current ? 0.10 : 0))
            border.width: Theme.edgeWidth(ch.current ? 1 : 0, ch.current)
            border.color: Theme.edge(Theme.stroke(0.55), chMouse.containsMouse, ch.current)
          }
          LinearSign {
            anchors.centerIn: parent
            kind: ps.field === "state" ? "state" : "prio"
            level: ps.field === "priority" ? ch.modelData.value : 0
            stateType: ch.modelData.type
            size: strip.cell * 0.62
          }
          MouseArea {
            id: chMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { ps.overview.otok.linearSet(ps.task, ps.field, ch.modelData.value); ps.overview.tipOff(ch); ps.overview.pickKey = "" }  // the strip goes with the last of it
          }
        }
      }
    }
  }
}
