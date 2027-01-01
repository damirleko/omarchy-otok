import QtQuick
import qs.Commons
import "theme"

// The pill calls for an agent whose window is in front, as no card comes for it (1.123.0, sketch 5 "Zatresi i val"): it
// shakes for half a second, a wave of the colour crosses it, and then a rim and a dot stand while the question waits.
// Nothing runs at rest. Without motion the rim and the dot are there at once. For a question known only by its notification
// the same call is played once and leaves nothing behind.
Item {
  id: root
  property bool holding: false  // something is held (Service.holding)
  property color tone: Theme.attention
  property int calls: 0         // Service.calls
  property int pings: 0         // Service.pings
  property double pingAt: 0     // an old one is not news
  property bool live: true      // the pill is seen: a call waits for that
  property color cut: "black"   // the capsule, the rim of the dot
  property var memory: ({})     // as PillGlow's: each call once for each screen
  property string place: ""

  property real t: 1200         // ms into the call
  readonly property bool calling: anim.running
  property bool once: false     // the running call is of a notification alone
  readonly property real fade: t < 800 ? 1 : Math.max(0, 1 - (t - 800) / 400)
  readonly property real jx: calling && !Style.reduceMotion && t < 500 ? Style.space(6) * Math.sin(2 * Math.PI * 3.5 * t / 500) * (1 - t / 500) : 0
  readonly property real hot: holding ? (calling ? Math.min(1, t / 80) : 1) : calling && once ? Math.min(1, t / 80) * fade : 0
  readonly property color heat: Qt.rgba(tone.r, tone.g, tone.b, hot)  // what the agent's sign is tinted with
  readonly property real front: -0.12 + 1.6 * Math.min(1, t / 900)  // where the wave is, in widths of the pill

  function hue(a) { return Qt.rgba(tone.r, tone.g, tone.b, a) }
  function cl(v) { return Math.max(0, Math.min(1, v)) }
  function call() {
    if (!holding) { if (!once) { anim.stop(); t = 1200 } return }
    once = false
    if (!live || !place || (memory["call " + place] || 0) === calls) return
    memory["call " + place] = calls
    if (!Style.reduceMotion) anim.restart()
  }
  // Without motion its rim only stands for that long.
  function ping() {
    if (!live || !place || (memory["ping " + place] || 0) === pings) return
    memory["ping " + place] = pings
    if (holding || Date.now() - pingAt > 10000) return
    once = true
    anim.restart()
  }
  onHoldingChanged: call()
  onCallsChanged: call()
  onPingsChanged: ping()
  onLiveChanged: { call(); ping() }
  onPlaceChanged: { call(); ping() }
  Component.onCompleted: { call(); ping() }
  NumberAnimation { id: anim; target: root; property: "t"; from: 0; to: 1200; duration: 1200 }

  Rectangle {
    objectName: "callWave"
    anchors.fill: parent
    radius: Theme.radius(height / 2)
    visible: root.calling && !Style.reduceMotion && opacity > 0
    opacity: root.fade
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: root.hue(root.front > 0.5 ? 0.18 : root.front > 0 ? 0.3 : 0) }
      GradientStop { position: 0.001 + 0.99 * root.cl(root.front - 0.45); color: root.hue(root.front > 0 ? 0.28 : 0) }
      GradientStop { position: 0.003 + 0.99 * root.cl(root.front); color: root.hue(root.front > 0 ? 0.92 : 0) }
      GradientStop { position: 0.006 + 0.99 * root.cl(root.front + 0.14); color: root.hue(0) }
    }
  }
  Rectangle {
    objectName: "callRim"
    anchors.fill: parent
    radius: Theme.radius(height / 2)
    color: "transparent"
    opacity: root.hot
    visible: opacity > 0
    border { width: 1.5; color: root.tone }
  }
  Rectangle {
    objectName: "callDot"
    visible: root.holding
    width: Style.space(8); height: width; radius: Theme.dot(width)
    x: parent.width - width
    color: root.tone
    border { width: 1; color: root.cut }
  }
}
