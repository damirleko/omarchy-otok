import QtQuick
import qs.Commons
import qs.Commons as Commons

// Right of the clock: the rhythm of the job in the color of its state, and who else works or asks (R3, Damir, 14.12.2026.).
// `face` comes from Service.qml.
Item {
  id: root
  property var face: null
  property bool live: true  // on screen, so it may move
  property color cut: "black"  // the capsule behind it
  readonly property bool shown: !!face && !face.idle
  implicitWidth: shown ? row.width + Style.space(15) : 0
  implicitHeight: Style.space(20)
  clip: true

  component Glyph: Plain { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall }
  Row {
    id: row
    x: Style.space(6)
    height: parent.height
    spacing: Style.space(6)
    Rhythm {
      anchors.verticalCenter: parent.verticalCenter
      kind: root.face ? root.face.rhythm : ""
      tint: root.face ? root.face.rhythmTone : "transparent"
      live: root.live
    }
    Glyph { visible: !!root.face && root.face.checks === "prfail"; text: "\u{F05D6}"; color: Commons.Color.urgent; font.pixelSize: Style.space(12) }
    Checks { visible: !!root.face && root.face.checks === "prwait"; live: root.live; width: Style.space(12); anchors.verticalCenter: parent.verticalCenter }
    // Who else works or asks: a circle of its own.
    MiniFace { cut: root.cut; visible: !!root.face && !!root.face.second; d: root.face ? root.face.second : null; width: Style.space(16); anchors.verticalCenter: parent.verticalCenter }
    Glyph { visible: text !== ""; font.pixelSize: Style.font.bodySmall; text: root.face && root.face.more > 0 ? "+" + root.face.more : "" }
  }
}
