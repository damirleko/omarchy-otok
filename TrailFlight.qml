import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "LinearInk.js" as LI

// A card whose time is up flies to the picture by the clock (1.102.0): 370 ms it shrinks into a ball of 28 under it, then 270 ms
// the ball rises into the picture's place, 14 wide. Both parts InOutSine. The ball flies free, without the neck of a drop. It carries
// the picture that will stand by the clock. Service.flight decides it and ends it; this only draws it (Island.qml).
Item {
  id: root
  required property var otok
  property var mini: null        // the clock's capsule of this screen
  property rect from             // the card
  property real t                // ms since it began
  property var card: ({})        // Service.flight.card, kept: the flight is over before this is gone
  readonly property int shrink: 370
  readonly property int rise: 270
  NumberAnimation on t { from: 0; to: root.shrink + root.rise; duration: Style.duration(root.shrink + root.rise) }

  function ease(x) { return (1 - Math.cos(Math.PI * Math.max(0, Math.min(1, x)))) / 2 }
  function mix(a, b, p) { return a + (b - a) * p }
  readonly property real one: ease(t / shrink)          // the card into the ball
  readonly property real two: ease((t - shrink) / rise) // the ball into the picture
  // Followed while the capsule stretches: in the end it is where the picture stands.
  property point spot: Qt.point(from.x + from.width / 2, from.y)
  function find() { if (mini) spot = mini.trailSpot() }
  onTChanged: find()
  Component.onCompleted: { card = otok.flight.card; find() }

  readonly property real tiny: mini && mini.trailSize || Style.space(14)  // the picture by the clock
  readonly property real ball: Style.space(28)
  readonly property real low: Style.space(62)
  readonly property real wide: two > 0 ? mix(ball, tiny, two) : mix(from.width, ball, one)
  readonly property real tall: two > 0 ? wide : mix(from.height, ball, one)
  readonly property real cx: two > 0 ? spot.x : mix(from.x + from.width / 2, spot.x, one)
  readonly property real upper: two > 0 ? mix(low, spot.y, two) - tall / 2 : mix(from.y, low - ball / 2, one)
  readonly property rect box: Qt.rect(cx - wide / 2, upper, wide, tall)

  Rectangle {
    objectName: "flightBall"
    x: root.box.x; y: root.box.y; width: root.box.width; height: root.box.height
    radius: Math.min(root.mix(Theme.radius(Style.space(24)), Style.space(24), root.one), width / 2, height / 2)  // the card's corners into a ball
    color: root.otok.cardGround
    border.width: root.two > 0 ? 0 : 1
    border.color: Theme.rim
  }
  Item {
    id: face
    objectName: "flightFace"
    readonly property var shows: root.otok.trailFace(root.otok.trailRows)
    // From the card's own picture (48 at its inset; main's sign is 30, in the middle of its row) to the whole of the ball.
    readonly property real start: Style.space(root.card.main ? 30 : 48)
    readonly property real size: root.two > 0 ? root.wide : root.mix(start, root.ball, root.one)
    x: root.box.x + root.mix(Style.space(16), (root.wide - size) / 2, root.one)
    // A picture that stands in the middle of its card stays in the middle all the way; the others start at their inset.
    y: root.box.y + (root.card.middle ? (root.tall - size) / 2 : root.mix(Style.space(14), (root.tall - size) / 2, root.one))
    // Another picture than the card's (Linear's initials, main's sign, one of Karlo's over a mixed trail) comes in over 100 ms.
    readonly property bool same: root.card.karlo === true && !shows.linear && root.card.pictured === (shows.avatar !== "")
    opacity: same ? 1 : Math.min(1, root.t / 100)
    // Drawn once at 48 and scaled: a new size would read the picture from the file again in every frame.
    KarloFace { objectName: "flightKarlo"; visible: !face.shows.linear; size: Style.space(48); badge: false; bare: true; job: ({ avatar: face.shows.avatar }); transformOrigin: Item.TopLeft; scale: face.size / Style.space(48) }
    LinearSign { objectName: "flightLinear"; visible: face.shows.linear; size: Style.space(48); kind: "logo"; tone: LI.ink.card; transformOrigin: Item.TopLeft; scale: face.size / Style.space(48) }
  }
}
