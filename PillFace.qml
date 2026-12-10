import QtQuick
import qs.Commons
import qs.Commons as Commons

// What the small island says beside the clock: one line (who and what) that makes way for the
// next, and at the end what does not change with it. `face` comes from Service.qml.
Item {
  id: root
  property var face: null
  property bool live: true  // on screen, so it may move
  property bool divider: true  // the line between it and the clock
  readonly property color tone: face ? face.tone : "transparent"
  readonly property bool alarm: !!face && face.alarm !== ""
  property bool light: false  // the theme
  readonly property real dim: alarm && light ? 1 : alarm || light ? 0.9 : 0.72
  // Nobody works: nothing. Otherwise a face and a number; the words only while it is stretched.
  readonly property real most: Style.space(264)  // room for the pin too, so the words do not change width when it comes
  readonly property bool crowded: !!face && !!face.second && face.more > 0
  readonly property real full: Math.min(most, Math.ceil(now.x + now.needs + end.width + Style.space(end.width > 0 ? 22 : 15)))  // as wide as its words
  readonly property real compact: !face || face.idle ? 0 : now.x + now.leadWidth + Style.space(6) + (end.width > 0 ? end.width + Style.space(9) : Style.space(1))
  readonly property real words: Math.max(0, Math.min(1, 2 * (width - compact) / Math.max(1, full - compact) - 1))
  implicitWidth: face && face.wide ? full : compact
  implicitHeight: Style.space(20)
  clip: true

  property var line: null
  property var before: null  // the line on its way out
  property real turned: 1
  property string washed: ""
  property bool check: false  // it just finished
  property string flashed: ""  // the finished line that already glowed
  onFaceChanged: {
    if (!face) return
    if (!face.idle) check = face.check
    var next = face.line, first = !line
    if (!first && face.idle) next = line  // what it said shrinks away with it
    if (!first && live && width > 0 && next.id !== line.id) { before = line; line = next; turn.restart() }
    else line = next
    // The mark that something is done glows once and trembles, so that it is seen at the edge of the eye.
    if (face.check && !face.idle && line.id !== flashed) {
      flashed = line.id
      if (!first && live && !Style.reduceMotion) flicker.restart()
    }
    if (face.alarm !== washed) {
      washed = face.alarm
      if (washed !== "" && !first && live && !Style.reduceMotion) wash.restart()
    }
  }
  onWidthChanged: if (width === 0 && face && face.idle) { line = face.line; check = false }  // gone: nothing left to turn
  NumberAnimation { id: turn; target: root; property: "turned"; from: 0; to: 1; duration: Style.duration(280); easing.type: Easing.OutCubic; onFinished: root.before = null }

  // The color goes through once, then a soft ground stays.
  component Ground: Rectangle {
    x: 1; y: 1
    height: root.height - 2
    topRightRadius: height / 2; bottomRightRadius: height / 2
    topLeftRadius: root.divider ? 0 : height / 2; bottomLeftRadius: topLeftRadius
    color: root.tone
  }
  Ground { visible: root.alarm || root.check; width: Math.max(0, root.width - 2); opacity: 0.2 }
  Ground { id: wave; property real part: 1; width: Math.max(0, root.width - 2) * part; visible: wash.running && root.alarm }
  SequentialAnimation {
    id: wash
    PropertyAction { target: wave; property: "opacity"; value: 0.9 }
    NumberAnimation { target: wave; property: "part"; from: 0; to: 1; duration: Style.duration(400); easing.type: Easing.OutCubic }
    NumberAnimation { target: wave; property: "opacity"; to: 0; duration: Style.duration(500); easing.type: Easing.OutCubic }
  }
  Ground { id: glow; width: Math.max(0, root.width - 2); opacity: 0; visible: opacity > 0 }
  SequentialAnimation {
    id: flicker
    NumberAnimation { target: glow; property: "opacity"; to: 0.7; duration: Style.duration(110); easing.type: Easing.OutCubic }
    NumberAnimation { target: glow; property: "opacity"; to: 0.1; duration: Style.duration(140) }
    NumberAnimation { target: glow; property: "opacity"; to: 0.55; duration: Style.duration(110) }
    NumberAnimation { target: glow; property: "opacity"; to: 0; duration: Style.duration(700); easing.type: Easing.OutCubic }
  }
  Rectangle {
    visible: root.divider
    width: 1
    height: parent.height - 2
    anchors.verticalCenter: parent.verticalCenter
    color: root.face ? root.face.edge : "transparent"
  }

  component Small: Plain { font.pixelSize: Style.font.bodySmall; anchors.verticalCenter: parent.verticalCenter }
  component Glyph: Small { elide: Text.ElideNone }
  // Checks that run: a quarter turn every 4 s.
  component Checks: Gauge {
    id: checks
    pct: 28; tint: root.light ? Commons.Color.popups.text : Commons.Color.warning; line: Style.spaceReal(1.8)
    anchors.verticalCenter: parent.verticalCenter
    Behavior on rotation { NumberAnimation { duration: Style.duration(350); easing.type: Easing.OutCubic } }
    Timer { interval: 4000; repeat: true; running: checks.visible && root.live && !Style.reduceMotion; onTriggered: checks.rotation += 90 }
  }

  component Line: Item {
    id: one
    property var d: null
    readonly property string icon: d ? d.icon : ""
    x: Style.space(6)
    readonly property real leadWidth: lead.width
    readonly property real needs: says.x + (about.visible ? about.x + about.implicitWidth : name.implicitWidth)
    width: root.most - end.width - Style.space(15) - x  // as when stretched most, so the words do not reflow
    height: root.height
    Row {
      id: lead
      height: parent.height
      spacing: Style.space(4)
      Glyph { visible: !!one.d && one.d.pin === true; text: "\u{F0403}"; color: Commons.Color.accent }
      MiniFace { visible: one.icon === "face"; d: one.d; anchors.verticalCenter: parent.verticalCenter }
      Glyph { visible: one.icon === "pr"; text: "\u{F04C2}"; font.pixelSize: Style.space(14) }
      Checks { visible: one.icon === "checks"; width: Style.space(14) }
      Glyph { visible: one.icon === "failed"; text: "\u{F05D6}"; color: Commons.Color.urgent; font.pixelSize: Style.space(14) }
    }
    // While it grows or shrinks, the words are cut off before what is at the end.
    Item {
      id: says
      x: lead.width + Style.space(one.icon ? 5 : 2)
      width: Math.max(0, end.x - one.x - x - Style.space(4))
      height: parent.height
      clip: true
      opacity: root.words
      Small {
        id: name
        width: Math.min(implicitWidth, Math.max(0, one.width - parent.x))
        font.bold: true
        text: one.d ? one.d.name : ""
      }
      Small {
        id: about
        x: name.width + (name.text ? Style.space(6) : 0)
        width: Math.max(0, one.width - parent.x - x)
        // With a second circle and "+N" there is no room for words: only the name stays, and the
        // pill is as wide as that (Dizajner 9.12.2026.).
        visible: !root.crowded
        opacity: root.dim
        text: one.d ? one.d.text : ""
      }
    }
  }
  Line { d: root.before; visible: root.turned < 1; y: -Style.space(16) * root.turned; opacity: 1 - root.turned }
  Line { id: now; d: root.line; y: Style.space(16) * (1 - root.turned); opacity: root.turned }

  Row {
    id: end
    x: root.width - width - Style.space(9)
    height: parent.height
    spacing: Style.space(6)
    Ring { visible: root.check; width: Style.space(12); kind: "done"; tint: Commons.Color.accent; live: root.live; wait: 600; anchors.verticalCenter: parent.verticalCenter }
    Glyph { visible: !!root.face && root.face.checks === "prfail"; text: "\u{F05D6}"; color: Commons.Color.urgent; font.pixelSize: Style.space(12) }
    Checks { visible: !!root.face && root.face.checks === "prwait"; width: Style.space(12) }
    Glyph { visible: text !== ""; text: root.face ? root.face.time : "" }
    // Who else works or asks: a circle of its own.
    MiniFace { visible: !!root.face && !!root.face.second; d: root.face ? root.face.second : null; width: Style.space(16); anchors.verticalCenter: parent.verticalCenter }
    Glyph { visible: text !== ""; text: root.face && root.face.more > 0 ? "+" + root.face.more : "" }
  }
}
