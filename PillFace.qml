import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "LinearInk.js" as LI

// Who works, left of the clock: only the face, no name and no words about the job (R3, Damir, 14.12.2026.;
// the name went on 14.12.2026.); those are in the card, the drop and the overview. A PR keeps its short
// "PR #N", which its icon alone cannot tell. The line makes way for the next one. `face` comes from Service.qml.
// While the music plays and nobody works (1.77.0, `music`) there is only the cover of the song here, small, left of the clock.
Item {
  id: root
  objectName: "pillFace"
  property var face: null
  property bool live: true  // on screen, so it may move
  property color cut: "black"  // the capsule behind it
  property bool music: false
  property real jolt: 0  // the agent's sign moves aside as it shakes (BarWidget.qml)
  property string art: ""
  readonly property bool shown: !!face && !face.idle
  readonly property bool withCover: music && !shown
  readonly property real rest: withCover ? Style.space(32) : 0  // what is left of it when nothing is told
  implicitWidth: shown ? now.x + now.needs + Style.space(8) : withCover ? Style.space(32) : 0
  implicitHeight: Style.space(20)
  clip: true

  property var line: null
  property var before: null  // the line on its way out
  property real turned: 1
  onFaceChanged: {
    if (!face) return
    var next = face.line, first = !line
    if (!first && face.idle) next = line  // what it said shrinks away with it
    if (!first && live && width > 0 && next.id !== line.id) { before = line; line = next; turn.restart() }
    else line = next
  }
  onWidthChanged: if (width <= rest && face && face.idle) line = face.line  // gone (to the cover, if it keeps the place): nothing left to turn
  NumberAnimation { id: turn; target: root; property: "turned"; from: 0; to: 1; duration: Style.duration(280); easing.type: Easing.OutCubic; onFinished: root.before = null }

  component Small: Plain { font.pixelSize: Style.font.bodySmall; anchors.verticalCenter: parent.verticalCenter }
  component Glyph: Small { elide: Text.ElideNone }
  component Line: Item {
    id: one
    property var d: null
    readonly property string icon: d ? d.icon : ""
    x: Style.space(8)
    readonly property real needs: lead.width + (name.text ? Style.space(5) : 0) + name.width
    height: root.height
    Row {
      id: lead
      height: parent.height
      spacing: Style.space(4)
      Glyph { visible: !!one.d && one.d.pin === true; text: "\u{F0403}"; color: Commons.Color.accent }
      MiniFace { visible: one.icon === "face"; d: one.d; cut: root.cut; anchors.verticalCenter: parent.verticalCenter; transform: Translate { x: root.jolt } }
      Glyph { visible: one.icon === "pr"; text: "\u{F04C2}"; font.pixelSize: Style.space(14) }
      Checks { visible: one.icon === "checks"; live: root.live; width: Style.space(14); anchors.verticalCenter: parent.verticalCenter }
      Glyph { visible: one.icon === "failed"; text: "\u{F05D6}"; color: Commons.Color.urgent; font.pixelSize: Style.space(14) }
      LinearSign { objectName: "pillLinear"; visible: one.icon === "linear"; kind: "logo"; tone: LI.ink.card; size: Style.space(15); anchors.verticalCenter: parent.verticalCenter }
    }
    Small {
      id: name
      objectName: "pillName"
      x: lead.width + Style.space(5)
      width: Math.min(implicitWidth, Style.space(120))
      font.bold: true
      text: one.d && one.icon !== "face" ? one.d.name : ""
    }
  }
  ClippingRectangle {
    objectName: "pillCover"
    visible: root.withCover
    x: Style.space(8)
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(18); height: width; radius: Style.space(5)
    color: Util.alpha(Commons.Color.popups.text, 0.12)
    Plain { anchors.centerIn: parent; visible: pic.status !== Image.Ready; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; text: "\u{F075A}" }
    Image { id: pic; anchors.fill: parent; source: root.art; sourceSize.width: 64; sourceSize.height: 64; fillMode: Image.PreserveAspectCrop; asynchronous: true }
  }
  Line { d: root.before; visible: root.turned < 1; y: -Style.space(16) * root.turned; opacity: 1 - root.turned }
  Line { id: now; d: root.line; y: Style.space(16) * (1 - root.turned); opacity: root.turned }
}
