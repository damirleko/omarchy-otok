import QtQuick
import qs.Commons
import "theme"

// The card of the upper lists (1.75.0), small (gray) or big (the color of its kind): its ground, its mouse and its bubble; what stands
// in it is the card's own (a PR below, the day). The colors are the theme's, a ground and an edge that grow while the
// mouse is on it or its steps are open. The ground of the big PR card grows stronger on news of it (1.76.0, `heat`).
Item {
  id: card
  required property var overview
  property real enterRow: -1
  readonly property real come: card.overview.come(enterRow)
  property bool away: false  // 1.99.0: the details are on their way out of it, or back into it
  opacity: away ? 0 : come
  property real groundW: width   // 1.99.0: the ground and what it shows may be smaller than the card (the details while they grow)
  property real groundH: height
  property real contentOpacity: 1
  property alias slide: shift.x  // to the side, for a card that leaves
  transform: Translate { id: shift; y: (1 - card.come) * Style.space(16) }  // drawn lower, the layout does not move
  property bool big: false
  property color ink: card.overview.signInk.prs  // the color of the kind, for the big card
  property bool lit: false  // open: it looks as if the mouse were on it
  property real round: Theme.radius(Style.space(big ? 16 : 14))  // the radius of its ground
  property real heat: 0  // the big card's ground grows stronger (a conflict that just came, a merge)
  property string tipWords: ""  // what its bubble says (the overview's own bubble)
  property bool bare: false  // no card: a line of the list that only stands there (a quiet of 3 h or more)
  property real hitHeight: -1  // the mouse is on this much of the top of it (the steps of an open job have their own); -1: all
  readonly property bool hovered: cardMouse.containsMouse
  readonly property bool cardTip: true
  property bool tipInside: false  // 1.83.0: its bubble stays inside it, over its foot (the big card of Linear: above it are the signs of the lists)
  readonly property bool on: hovered || lit
  default property alias content: inner.data
  signal clicked()
  signal rightClicked()
  signal moved()
  Rectangle {
    objectName: "cardGround"
    visible: !card.bare
    width: card.groundW
    height: card.groundH
    radius: card.round
    color: Theme.fill(card.big ? Util.alpha(card.ink, (card.on ? 0.16 : 0.11) + 0.17 * card.heat) : Theme.fg(card.on ? 0.12 : 0.07))
    border.width: 1
    border.color: Theme.edge(card.big ? Util.alpha(card.ink, card.on ? 0.50 : 0.36) : Theme.stroke(card.on ? 0.20 : 0.12), card.on, false, card.big ? card.ink : "")
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    Behavior on border.color { ColorAnimation { duration: Style.duration(140) } }
  }
  // Under what stands in it, so a button in the card (a cross, a step) gets its own clicks.
  MouseArea {
    id: cardMouse
    enabled: !card.bare
    width: card.groundW
    height: card.hitHeight >= 0 ? card.hitHeight : card.groundH
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    onPositionChanged: function(m) { if (card.overview.mouseMoved(cardMouse, m)) card.moved() }
    onClicked: function(e) { if (e.button === Qt.RightButton) card.rightClicked(); else card.clicked() }
  }
  Item { id: inner; width: card.groundW; height: card.groundH; opacity: card.contentOpacity; clip: card.groundW < card.width || card.groundH < card.height }
  onHoveredChanged: card.overview.tipHover(card, tipWords)
  onMoved: card.overview.tipMove(card, tipWords)
  onTipWordsChanged: if (card.overview.tipRow === card && tipWords) card.overview.tipText = tipWords
  Component.onDestruction: card.overview.tipOff(card)
}
