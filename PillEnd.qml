import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "LinearInk.js" as LI

// Right of the clock: the rhythm of the job in the color of its state, and who else works or asks (R3, Damir, 14.12.2026.).
// `face` comes from Service.qml. While the music plays and nobody works (1.77.0, `music`) it is five dashes that follow the sound (Wave.qml).
Item {
  id: root
  property var face: null
  property bool live: true  // on screen, so it may move
  property color cut: "black"  // the capsule behind it
  property var sound: null
  property real jolt: 0  // the red line moves aside with the agent's sign (BarWidget.qml)
  property bool music: false  // it plays and nothing else is to be told
  property bool blind: false  // a source of the island's data does not answer (otok 1.67.0): a small red dot at the end, also when nobody works
  // The trail (1.79.0): a round picture with how many events nobody looked at, in the color of the newest. Karlo's when all are his and
  // the picture is there, else the sign of GitHub. It is there while nobody works, and with the music and the dot.
  property int trailCount: 0
  property string trailAvatar: ""  // Karlo's picture, when every event of the trail is his
  property bool trailLinear: false  // every event of the trail is Linear's: its logo
  property color trailTone: "transparent"
  property color trailInk: "#0F1215"
  property bool trailEmpty: false  // a card is on its way to the first event: its place opens, with nothing in it yet (1.102.0)
  readonly property bool trailed: trailCount > 0 || trailEmpty
  property PillSize fit: PillSize {}
  readonly property int trailDrop: Math.round(Style.space(1) + 2 * (fit.k - 1))  // the picture stands lower: the number is above it
  // The middle of the picture, on the screen (BarWidget.trailSpot).
  function picSpot() { return trailPic.mapToItem(null, fit.sign / 2, Math.round((trailPic.height - fit.sign) / 2) + fit.sign / 2 + trailDrop) }
  function pop() { jump.restart() }  // the card has landed: only the number jumps
  readonly property real trailFrom: row.x + trailPic.x - Style.space(3)  // the place that a click on it takes, in this item
  readonly property bool shown: !!face && !face.idle
  readonly property bool linear: !!face && !!face.linear
  readonly property bool dashes: music && !shown
  readonly property real dotX: row.x + dot.x  // for the place that says what it is (BarWidget.qml)
  implicitWidth: shown || dashes || blind || trailed ? row.x + row.width + Style.space(9) : 0
  implicitHeight: fit.pill
  clip: true

  component Glyph: Plain { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall }
  // Signs of the font are drawn as curves, as that of micBadge: the font's own pixels leave coloured edges at scale 1.
  component Sign: Glyph { renderType: Text.CurveRendering }
  Row {
    id: row
    x: spacing
    height: parent.height
    spacing: Style.space(6) + Math.round(Style.space(4) * (root.fit.k - 1))
    Rhythm {
      objectName: "pillRhythm"
      k: root.fit.k
      line: root.fit.stroke
      visible: root.shown && !root.linear
      anchors.verticalCenter: parent.verticalCenter
      kind: root.face ? root.face.rhythm : ""
      tint: root.face ? root.face.rhythmTone : "transparent"
      live: root.live
      transform: Translate { x: root.jolt }
    }
    // While a card of Linear's is open: a plus (a new task) or a bubble (a comment), in its lilac.
    Sign { objectName: "pillLinearSign"; visible: root.shown && root.linear; text: root.face && root.face.linear === "linearcomment" ? "\u{F017A}" : "\u{F0415}"; color: LI.ink.card; font.pixelSize: root.fit.icon(15) }
    Wave {
      objectName: "pillWave"
      visible: root.dashes
      anchors.verticalCenter: parent.verticalCenter
      sound: root.sound
      seen: root.dashes && root.live && root.width > 0
      ground: root.cut
      dash: Math.floor(Style.space(3) * root.fit.k)
      gap: Math.round(Style.space(2) * root.fit.k)
      rest: Math.round(Style.space(3) * root.fit.k)
      most: root.fit.icon(17)
    }
    Sign { visible: root.shown && root.face.checks === "prfail"; text: "\u{F05D6}"; color: Theme.urgent; font.pixelSize: root.fit.icon(12) }
    Checks { visible: root.shown && root.face.checks === "prwait"; live: root.live; width: root.fit.icon(12); line: root.fit.stroke; anchors.verticalCenter: parent.verticalCenter }
    // Who else works or asks: a circle of its own.
    MiniFace { objectName: "pillSecond"; fit: root.fit; cut: root.cut; compact: true; visible: root.shown && !!root.face.second; d: root.face ? root.face.second : null; anchors.verticalCenter: parent.verticalCenter }
    Glyph { visible: root.shown && text !== ""; renderType: Text.NativeRendering; font.pixelSize: root.fit.word; text: root.face && root.face.more > 0 ? "+" + root.face.more : "" }
    // The trail: the picture, and its number over its upper right corner (sketch 1.79.0/trag.png, as small as the capsule).
    Item {
      id: trailPic
      objectName: "trailPic"
      visible: root.trailed
      anchors.verticalCenter: parent.verticalCenter
      width: root.fit.sign + Style.space(4); height: parent.height
      opacity: root.trailEmpty ? 0 : 1
      KarloFace { x: 0; y: Math.round((parent.height - size) / 2) + root.trailDrop; size: root.fit.sign; badge: false; bare: true; visible: !root.trailLinear; job: ({ avatar: root.trailAvatar }) }
      LinearSign { objectName: "trailLinearLogo"; visible: root.trailLinear; x: 0; y: Math.round((parent.height - size) / 2) + root.trailDrop; size: root.fit.sign; kind: "logo"; tone: LI.ink.card }
      Rectangle {
        id: badge
        objectName: "trailBadge"
        transformOrigin: Item.Top  // it grows downwards: above it the capsule cuts
        x: parent.width - width; y: Math.max(0, Math.round((parent.height - root.fit.sign - Style.space(4)) / 2))
        width: Math.max(height, count.implicitWidth + Style.space(5)); height: Math.round(root.fit.sign * 14 / 22); radius: Theme.radius(height / 2)
        color: root.trailTone
        // A thin rim of the capsule, so that the number stands apart from the picture.
        Rectangle { z: -1; anchors { fill: parent; margins: -1 } radius: Theme.radius(height / 2); color: root.cut }
        Plain { id: count; objectName: "trailCount"; anchors.centerIn: parent; elide: Text.ElideNone; font { pixelSize: Math.round(root.fit.sign * 10 / 22); bold: true } color: root.trailInk; text: String(Math.min(20, root.trailCount)) }
      }
    }
    SequentialAnimation {
      id: jump
      NumberAnimation { target: badge; property: "scale"; to: 1.45; duration: Style.duration(180); easing.type: Easing.InOutSine }
      NumberAnimation { target: badge; property: "scale"; to: 1; duration: Style.duration(180); easing.type: Easing.InOutSine }
    }
    // With a soft glow (sketch widgeti/slijep.png).
    Item {
      id: dot
      objectName: "blindDot"
      visible: root.blind
      anchors.verticalCenter: parent.verticalCenter
      width: root.fit.icon(7); height: width
      Rectangle { anchors.centerIn: parent; width: root.fit.icon(15); height: width; radius: Theme.dot(width); color: Util.alpha(Theme.urgent, 0.14) }
      Rectangle { anchors.centerIn: parent; width: root.fit.icon(11); height: width; radius: Theme.dot(width); color: Util.alpha(Theme.urgent, 0.26) }
      Rectangle { anchors.fill: parent; radius: Theme.dot(width); color: Theme.urgent }
    }
  }
}
