import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "LinearInk.js" as LI

// The card of the trail (1.79.0): what the cards said and nobody looked at, opened by a click on the picture by the clock.
// A head (Karlo's picture and "Karlo: N događaja" when all are his, else the sign of GitHub and "GitHub: N događaja" with whose they are),
// a row for each pull request, the last state of it, up to eight in view and the rest under the wheel, and a small "Sve pogledano".
// A click on a row opens the pull request and takes the row away; the x only takes it away (Service.qml, trail*).
Item {
  id: card
  property var otok: null
  property real inset: Style.space(16)
  readonly property var rows: otok ? otok.trail : []
  readonly property int most: 8
  readonly property real rowHeight: Style.space(36)
  // The row under the mouse and its middle on the card, for the bubble of details (TrailTip.qml, 1.106.0). From where the mouse is and how far
  // the list is scrolled, so it is the row that is there also when the list moves under a still mouse.
  // On the card itself: an item over the rows would take the hover from them (their ground and ×).
  HoverHandler { id: over }
  readonly property real overIn: over.point.position.y - list.y  // from the top of what of the list is seen
  readonly property int overAt: over.hovered && overIn >= 0 && overIn < list.height && over.point.position.x >= list.x && over.point.position.x < list.x + list.width
    ? Math.floor((overIn + list.contentY) / rowHeight) : -1
  readonly property var overRow: rows[overAt] || null
  readonly property real overY: list.y + (overAt + 0.5) * rowHeight - list.contentY
  readonly property int karlos: rows.filter(function(r) { return String(r.kind).indexOf("karlo") === 0 }).length
  readonly property int linears: rows.filter(function(r) { return String(r.kind).indexOf("linear") === 0 }).length  // Linear's (1.80.0) are in the same trail
  readonly property bool allLinear: rows.length > 0 && linears === rows.length
  readonly property bool allKarlo: rows.length > 0 && karlos === rows.length
  readonly property var face: allKarlo ? (rows.find(function(r) { return !!r.avatar }) || rows[0]) : ({})
  // 1 Karlov, 2 Karlova, 5 Karlovih; 1 tvoj, 2 tvoja, 5 tvojih; with Linear's: "3 GitHub, 2 Linear".
  readonly property string whose: {
    if (allKarlo || allLinear || !otok) return ""
    if (linears > 0) return (rows.length - linears) + " GitHub, " + linears + " Linear"
    var own = rows.length - karlos, out = []
    if (karlos > 0) out.push(karlos + " " + otok.plural(karlos, "Karlov", "Karlova", "Karlovih"))
    if (own > 0) out.push(own + " " + otok.plural(own, "tvoj", "tvoja", "tvojih"))
    return out.join(", ")
  }
  width: parent ? parent.width : Style.space(400)
  height: Style.space(14) + Style.space(48) + Style.space(8) + list.height + Style.space(8) + button.height + Style.space(14)

  Item {
    id: head
    x: card.inset; y: Style.space(14)
    width: parent.width - 2 * card.inset; height: Style.space(48)
    KarloFace { objectName: "trailFace"; visible: !card.allLinear; job: card.face; badge: false }
    LinearSign { objectName: "trailLinearFace"; visible: card.allLinear; tone: LI.ink.card; size: Style.space(40); x: Style.space(4); y: Style.space(4); kind: "logo" }
    Column {
      x: Style.space(48) + Style.space(13); width: parent.width - x
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(2)
      Plain {
        objectName: "trailTitle"; width: parent.width; font.pixelSize: Style.font.body; font.bold: true
        text: (card.allKarlo ? "Karlo: " : card.allLinear ? "Linear: " : card.linears > 0 ? "Nepogledano: " : "GitHub: ") + card.rows.length + " " + (card.otok ? card.otok.plural(card.rows.length, "događaj", "događaja", "događaja") : "")
      }
      Plain { objectName: "trailSub"; visible: card.whose !== ""; width: parent.width; font.pixelSize: Style.font.bodySmall; color: card.otok ? card.otok.dim(0.8) : Commons.Color.popups.text; text: card.whose }
    }
  }

  Flickable {
    id: list
    objectName: "trailList"
    x: card.inset; y: head.y + head.height + Style.space(8)
    width: parent.width - 2 * card.inset
    height: Math.min(card.rows.length, card.most) * card.rowHeight
    contentWidth: width; contentHeight: col.height
    clip: contentHeight > height
    interactive: false
    boundsBehavior: Flickable.StopAtBounds
    readonly property real farthest: Math.max(0, contentHeight - height)
    onContentHeightChanged: contentY = Math.max(0, Math.min(farthest, contentY))
    // A WheelHandler here gets no wheel in the real shell (only in tests; Damir, 15.12.2026.): a MouseArea that takes no button.
    MouseArea {
      objectName: "trailWheel"
      parent: list
      anchors.fill: parent
      acceptedButtons: Qt.NoButton
      onWheel: function(e) {
        var dy = e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y / 2
        var next = Math.max(0, Math.min(list.farthest, list.contentY - dy))
        e.accepted = next !== list.contentY
        if (e.accepted) list.contentY = next
      }
    }
    Column {
      id: col
      width: parent.width
      Repeater {
        model: card.rows
        Item {
          id: line
          required property var modelData
          objectName: "trailRow"
          readonly property string rowId: modelData.id
          width: col.width; height: card.rowHeight
          Rectangle {
            anchors { fill: parent; topMargin: Style.space(1); bottomMargin: Style.space(1) }
            radius: Theme.radius(Style.space(12))
            color: Theme.fill(Theme.fg(0.07))
            border.width: Theme.edgeWidth(0, false)
            border.color: Theme.edge("transparent", true, false)
            opacity: open.containsMouse || gone.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
          }
          MouseArea { id: open; objectName: "trailOpen"; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.otok.trailOpen(line.modelData) }
          KindDot { id: dot; objectName: "trailKind"; x: Style.space(4); anchors.verticalCenter: parent.verticalCenter; otok: card.otok; kind: line.modelData.kind }
          Plain {
            id: when
            objectName: "trailTime"
            anchors { right: x2.left; rightMargin: Style.space(4); verticalCenter: parent.verticalCenter }
            elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: card.otok ? card.otok.dim(0.6) : Commons.Color.popups.text
            text: card.otok ? card.otok.trailAgo(line.modelData, card.otok.now) : ""
          }
          Row {
            anchors { left: dot.right; leftMargin: Style.space(11); right: when.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
            spacing: Style.space(7)
            Plain { id: num; objectName: "trailNumber"; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; font.bold: true; text: line.modelData.ident ? line.modelData.ident : "#" + line.modelData.number }
            Plain {
              objectName: "trailText"
              width: parent.width - num.width - parent.spacing
              font.pixelSize: Style.font.bodySmall; color: card.otok ? card.otok.dim(0.8) : Commons.Color.popups.text
              text: String(line.modelData.text || line.modelData.title || "")
            }
          }
          // Only takes it away: no pull request opens.
          Item {
            id: x2
            anchors { right: parent.right; rightMargin: Style.space(2); verticalCenter: parent.verticalCenter }
            width: Style.space(28); height: Style.space(28)
            Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: card.otok ? card.otok.dim(gone.containsMouse ? 1 : 0.6) : Commons.Color.popups.text; text: "\u{F0156}" }
            MouseArea { id: gone; objectName: "trailDismiss"; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: card.otok.trailSeen(line.modelData) }
          }
        }
      }
    }
    // A thin track on the right while there is more under the wheel.
    Rectangle {
      objectName: "trailTrack"
      parent: list
      visible: list.farthest > 0
      x: list.width - width - Style.space(1)
      y: list.contentY * (list.height - height) / Math.max(1, list.farthest)
      width: Style.space(2); radius: Theme.radius(width / 2)
      height: list.height * list.height / Math.max(1, list.contentHeight)
      color: Theme.fg(0.35)
    }
  }

  // In the middle: everything here has been seen.
  Chip {
    id: button
    objectName: "trailAll"
    width: Math.ceil(fit)  // whole, so that it stands in the middle
    x: Math.round((parent.width - width) / 2); y: list.y + list.height + Style.space(8)
    text: "Sve pogledano"
    onClicked: card.otok.trailAll()
  }
}
