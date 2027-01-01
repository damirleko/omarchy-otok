import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import "theme"
import "CheckProgress.js" as CP

// The checks of a pull request in the small island (1.126.0), in one of three looks: "sign" (the sign of the PR fills up),
// "dots" or "train". It moves only while they run and it is seen; when they pass it hops once. Each look keeps one width,
// so that the pill does not jerk as the numbers change.
Item {
  id: mark
  objectName: "checkMark"
  property var row: null  // news.py's row of the pull request
  property string look: "sign"
  property bool live: true  // on screen, so it may move
  property PillSize fit: PillSize {}
  readonly property var p: CP.progress(row)
  readonly property string checkState: p.state
  readonly property var spots: CP.dots(p)
  readonly property color tone: checkState === "fail" ? Theme.urgent : checkState === "ok" ? Theme.green : Theme.warning
  readonly property color dim: Qt.tint(Commons.Color.background, Theme.fg(0.55))  // the part of the sign that is not filled
  readonly property bool moving: visible && live && checkState === "wait" && !Style.reduceMotion
  property real phase: 0  // 0..1, one round of the movement
  readonly property real t: moving ? phase : 0
  // Drawn for a box of 20 px, smaller where the bar is low.
  readonly property real u: Math.min(fit.sign, Style.space(20)) / 20
  implicitWidth: (look === "dots" ? 37 : look === "train" ? 44 : 20) * u
  implicitHeight: 20 * u
  width: implicitWidth; height: implicitHeight

  // Twenty steps a second are enough, and far cheaper than every frame over a long run of checks.
  Timer { interval: 50; repeat: true; running: mark.moving; onTriggered: mark.phase = (mark.phase + 50 / 1600) % 1 }
  onCheckStateChanged: if (checkState === "ok" && visible && !Style.reduceMotion) hop.restart()
  SequentialAnimation {
    id: hop
    NumberAnimation { target: mark; property: "scale"; to: mark.look === "train" ? 1.14 : 1.28; duration: 160; easing.type: Easing.OutQuad }
    NumberAnimation { target: mark; property: "scale"; to: 1; duration: 340; easing.type: Easing.OutBounce }
  }

  // GitHub's pull request sign (octicon, 16 x 16)
  readonly property string prPath: "M1.5 3.25a2.25 2.25 0 1 1 3 2.122v5.256a2.251 2.251 0 1 1-1.5 0V5.372A2.25 2.25 0 0 1 1.5 3.25Zm5.677-.177L9.573.677A.25.25 0 0 1 10 .854V2.5h1A2.5 2.5 0 0 1 13.5 5v5.628a2.251 2.251 0 1 1-1.5 0V5a1 1 0 0 0-1-1h-1v1.646a.25.25 0 0 1-.427.177L7.177 3.427a.25.25 0 0 1 0-.354ZM3.75 2.5a.75.75 0 1 0 0 1.5.75.75 0 0 0 0-1.5Zm0 9.5a.75.75 0 1 0 0 1.5.75.75 0 0 0 0-1.5Zm8.25.75a.75.75 0 1 0 1.5 0 .75.75 0 0 0-1.5 0Z"

  // ---- the sign fills up; with no number the level rises and falls
  Canvas {
    id: sign
    visible: mark.look === "sign"
    anchors.centerIn: parent
    width: 80 * mark.u; height: width; scale: 0.25  // drawn four times as large, so that the edges are smooth
    property real level: mark.checkState !== "wait" ? 1.15 : mark.p.unknown ? 0.42 + 0.18 * Math.sin(2 * Math.PI * mark.t) : 0.08 + 0.84 * mark.p.share
    Behavior on level { enabled: !mark.p.unknown && !Style.reduceMotion; NumberAnimation { duration: 550; easing.type: Easing.InOutCubic } }
    property color tint: mark.tone
    Behavior on tint { enabled: !Style.reduceMotion; ColorAnimation { duration: 300 } }
    readonly property color empty: mark.dim
    readonly property real wave: mark.t
    onWaveChanged: requestPaint()
    onLevelChanged: requestPaint()
    onTintChanged: requestPaint()
    onEmptyChanged: requestPaint()
    onPaint: {
      var c = getContext("2d")
      c.reset()
      c.scale(width / 16, height / 16)
      c.fillRule = Qt.WindingFill
      c.lineWidth = 0.5
      c.lineJoin = "round"
      function draw(color) {
        c.path = mark.prPath
        c.fillStyle = color; c.fill()
        c.strokeStyle = color; c.stroke()
      }
      draw(empty)
      var top = 16 * (1 - level), amp = level > 1 || !mark.moving ? 0 : 0.8
      c.save()
      c.beginPath()
      c.moveTo(-1, 17)
      for (let x = -1; x <= 17; x += 0.5) c.lineTo(x, top + amp * Math.sin(2 * Math.PI * (x / 10 + wave)))
      c.lineTo(17, 17)
      c.closePath()
      c.clip()
      draw(tint)
      c.restore()
    }
  }

  // ---- dots: one wave runs along those that still run
  Row {
    visible: mark.look === "dots"
    anchors.centerIn: parent
    spacing: 3 * mark.u
    Repeater {
      model: mark.look === "dots" ? mark.spots.length : 0
      Item {
        required property int index
        readonly property string st: mark.spots[index] || "wait"
        readonly property real w: mark.moving ? 0.5 + 0.5 * Math.cos(2 * Math.PI * (mark.t - index * 0.14)) : 1
        width: 5 * mark.u; height: width
        Rectangle {
          objectName: "checkDot"
          anchors.centerIn: parent
          width: (parent.st === "wait" ? 4.2 + 1.6 * parent.w : 5) * mark.u; height: width; radius: width / 2
          color: parent.st === "ok" ? Theme.green : parent.st === "fail" ? Theme.urgent : Theme.warning
          opacity: parent.st === "wait" ? 0.62 + 0.38 * parent.w : 1
        }
      }
    }
  }

  // ---- the little train drives to the sign of the PR; with no number it goes back and forth
  Item {
    id: line
    visible: mark.look === "train"
    anchors.fill: parent
    readonly property real a: 4
    readonly property real b: 28
    readonly property bool failed: mark.checkState === "fail"
    readonly property bool passed: mark.checkState === "ok"
    readonly property int stops: mark.spots.length
    readonly property real frac: passed ? 1 : failed ? Math.max(0.2, mark.p.total ? (mark.p.done - mark.p.failed) / mark.p.total : 0)
      : mark.p.unknown ? 0.38 - 0.38 * Math.cos(2 * Math.PI * mark.t) : mark.p.share
    property real at: a + (b - a) * frac
    Behavior on at { enabled: !mark.p.unknown && !Style.reduceMotion; NumberAnimation { duration: 550; easing.type: Easing.InOutCubic } }
    Rectangle { x: mark.u; y: 9 * mark.u; width: 30 * mark.u; height: 2 * mark.u; radius: mark.u; color: Theme.fg(0.4) }
    Rectangle { x: mark.u; y: 9 * mark.u; height: 2 * mark.u; radius: mark.u; color: Theme.green; visible: !mark.p.unknown; width: (line.passed ? 30 : Math.max(0, line.at - 1)) * mark.u }
    Repeater {
      model: mark.look === "train" && mark.p.total > 1 ? line.stops - 1 : 0
      Rectangle {
        required property int index
        readonly property real sx: line.a + (line.b - line.a) * (index + 1) / line.stops
        readonly property bool reached: line.passed || sx <= line.at + 0.5
        x: sx * mark.u - width / 2; y: 10 * mark.u - height / 2; width: 4 * mark.u; height: width; radius: width / 2
        color: reached ? Theme.green : Theme.capsule
        border { width: mark.u; color: reached ? Theme.green : Theme.fg(0.65) }
      }
    }
    Rectangle {  // the train; it rocks a little as it drives
      visible: !line.passed
      x: (line.at + (mark.moving && !mark.p.unknown ? 1.2 * Math.sin(4 * Math.PI * mark.t) : 0)) * mark.u - width / 2
      y: 10 * mark.u - height / 2; width: 10 * mark.u; height: 8 * mark.u; radius: 3 * mark.u
      color: mark.tone
      Rectangle { x: 5.5 * mark.u; y: 2 * mark.u; width: 2.6 * mark.u; height: width; radius: 0.8 * mark.u; color: Theme.capsule }
    }
    Shape {
      x: 30 * mark.u; y: 3 * mark.u; width: 16; height: 16; scale: 0.875 * mark.u; transformOrigin: Item.TopLeft
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: "transparent"; fillRule: ShapePath.WindingFill
        fillColor: line.failed || line.passed ? mark.tone : Theme.fg(0.95)
        PathSvg { path: mark.prPath }
      }
    }
  }
}
