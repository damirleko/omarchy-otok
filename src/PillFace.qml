import QtQuick
import Quickshell.Widgets
import qs.Commons
import "theme"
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
  property color heat: "transparent"  // the sign takes it while the pill calls (PillCall.qml)
  property string art: ""
  property PillSize fit: PillSize {}
  readonly property bool shown: !!face && !face.idle
  // The rhythm speaks of the first agent in its color. During a long run of tests it is green, and the yellow of "working long"
  // is a dot; the blue of a short one would say nothing new.
  readonly property bool toneLost: shown && !!face.line.tone && Qt.colorEqual(face.line.tone, Theme.warning) && !Qt.colorEqual(face.line.tone, face.rhythmTone)
  readonly property bool withCover: music && !shown
  readonly property real rest: withCover ? fit.sign + Style.space(14) : 0  // what is left of it when nothing is told
  implicitWidth: shown ? now.x + now.needs + Style.space(8) : rest
  implicitHeight: fit.pill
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
  // Drawn as curves, as the sign of micBadge: the font's own pixels leave coloured edges at scale 1.
  component Glyph: Small { elide: Text.ElideNone; renderType: Text.CurveRendering }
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
      Glyph { visible: !!one.d && one.d.pin === true; text: "\u{F0403}"; color: Theme.accent; font.pixelSize: root.fit.icon(11) }
      MiniFace { objectName: "pillMini"; fit: root.fit; heat: root.heat; dotted: root.toneLost && !!one.d && one.d.id === root.face.line.id; visible: one.icon === "face"; d: one.d; cut: root.cut; anchors.verticalCenter: parent.verticalCenter; transform: Translate { x: root.jolt } }
      Glyph { visible: one.icon === "pr"; text: "\u{F04C2}"; font.pixelSize: root.fit.icon(14) }
      Checks { visible: one.icon === "checks"; live: root.live; width: root.fit.icon(14); line: root.fit.stroke; anchors.verticalCenter: parent.verticalCenter }
      // The font sets this circle high: at its largest size it needs 1 px down to stand in the middle.
      Glyph { visible: one.icon === "failed"; text: "\u{F05D6}"; color: Theme.urgent; font.pixelSize: root.fit.icon(14); anchors.verticalCenterOffset: root.fit.sign > Style.space(18) ? 1 : 0 }
      LinearSign { objectName: "pillLinear"; visible: one.icon === "linear"; kind: "logo"; tone: LI.ink.card; size: root.fit.icon(15); anchors.verticalCenter: parent.verticalCenter }
    }
    Small {
      id: name
      objectName: "pillName"
      renderType: Text.NativeRendering  // as "amp": no coloured edges at scale 1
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
    width: root.fit.sign; height: width; radius: Theme.radius(Math.round(Style.space(5) * root.fit.k))
    color: Theme.fg(0.12)
    Plain { anchors.centerIn: parent; visible: pic.status !== Image.Ready; elide: Text.ElideNone; font.pixelSize: root.fit.icon(11); text: "\u{F075A}" }
    Image { id: pic; anchors.fill: parent; source: root.art; sourceSize.width: 64; sourceSize.height: 64; fillMode: Image.PreserveAspectCrop; asynchronous: true }
  }
  // The old line leaves upwards as the new one comes from below.
  Line { d: root.before; visible: root.turned < 1; y: -root.fit.icon(16) * root.turned; opacity: 1 - root.turned }
  Line { id: now; d: root.line; y: root.fit.icon(16) * (1 - root.turned); opacity: root.turned }
}
