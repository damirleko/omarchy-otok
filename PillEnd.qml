import QtQuick
import qs.Commons
import qs.Commons as Commons

// Right of the clock: the rhythm of the job in the color of its state, and who else works or asks (R3, Damir, 14.12.2026.).
// `face` comes from Service.qml. While the music plays and nobody works (1.77.0, `music`) it is five dashes that follow the sound (Wave.qml).
Item {
  id: root
  property var face: null
  property bool live: true  // on screen, so it may move
  property color cut: "black"  // the capsule behind it
  property var sound: null
  property bool music: false  // it plays and nothing else is to be told
  property bool blind: false  // a source of the island's data does not answer (otok 1.67.0): a small red dot at the end, also when nobody works
  readonly property bool shown: !!face && !face.idle
  readonly property bool dashes: music && !shown
  readonly property real dotX: row.x + dot.x  // for the place that says what it is (BarWidget.qml)
  implicitWidth: shown || dashes || blind ? row.width + Style.space(15) : 0
  implicitHeight: Style.space(20)
  clip: true

  component Glyph: Plain { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall }
  Row {
    id: row
    x: Style.space(6)
    height: parent.height
    spacing: Style.space(6)
    Rhythm {
      visible: root.shown
      anchors.verticalCenter: parent.verticalCenter
      kind: root.face ? root.face.rhythm : ""
      tint: root.face ? root.face.rhythmTone : "transparent"
      live: root.live
    }
    Wave {
      objectName: "pillWave"
      visible: root.dashes
      anchors.verticalCenter: parent.verticalCenter
      sound: root.sound
      seen: root.dashes && root.live && root.width > 0
      ground: root.cut
    }
    Glyph { visible: root.shown && root.face.checks === "prfail"; text: "\u{F05D6}"; color: Commons.Color.urgent; font.pixelSize: Style.space(12) }
    Checks { visible: root.shown && root.face.checks === "prwait"; live: root.live; width: Style.space(12); anchors.verticalCenter: parent.verticalCenter }
    // Who else works or asks: a circle of its own.
    MiniFace { cut: root.cut; compact: true; visible: root.shown && !!root.face.second; d: root.face ? root.face.second : null; anchors.verticalCenter: parent.verticalCenter }
    Glyph { visible: root.shown && text !== ""; font.pixelSize: Style.font.bodySmall; text: root.face && root.face.more > 0 ? "+" + root.face.more : "" }
    // With a soft glow (sketch widgeti/slijep.png).
    Item {
      id: dot
      objectName: "blindDot"
      visible: root.blind
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(7); height: width
      Rectangle { anchors.centerIn: parent; width: Style.space(15); height: width; radius: width / 2; color: Util.alpha(Commons.Color.urgent, 0.14) }
      Rectangle { anchors.centerIn: parent; width: Style.space(11); height: width; radius: width / 2; color: Util.alpha(Commons.Color.urgent, 0.26) }
      Rectangle { anchors.fill: parent; radius: width / 2; color: Commons.Color.urgent }
    }
  }
}
