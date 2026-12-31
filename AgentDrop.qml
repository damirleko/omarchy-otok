import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import "theme"

// Who started or finished (Damir, 12.12.2026.): a drop leaves the clock's capsule, the agent's logo moves in it,
// and it goes back in. No words. Started: a ring turns around the logo. Finished: the ring closes, glows once and
// a check comes. An Amp thread in an Orb or on a Runner is only its own icon (13.12.2026.): it turns slowly, then
// stands and glows once in its colour. Service.qml moves it: `at` as in Drop.qml, `life` is how many ms the ball has hung free.
Drop {
  id: ball
  property var d: null  // who: avatar, worker, appIcon (as MiniFace.qml); amp: {id, shape} for only Amp's icon
  property bool done: false
  property real life: 0
  readonly property var amp: d && d.amp || null
  // The handover (1.112.0): after its check the ball splits, the one with the next job's logo goes right, and the done one flows into it.
  property var next: null  // the face of the next job, as `d`, or null
  function ease(x) { return x * x * (3 - 2 * x) }
  readonly property real apart: next ? ease(part(1000, 380)) : 0
  readonly property real joined: next ? ease(part(1420, 330)) : 0
  readonly property real shift: Style.spaceReal(17) * (apart - joined)
  split: apart > 0 && joined < 1
  readonly property color cut: Qt.tint(Commons.Color.background, fill)  // what cuts a thing out of the ball is full
  readonly property real grown: 1 - Math.pow(1 - Math.max(0, Math.min(1, (at - 170) / 270)), 3)  // the logo grows with the drop
  function part(from, span) { return Math.max(0, Math.min(1, (life - from) / span)) }
  function back(x) { return 1 + 2.70158 * Math.pow(x - 1, 3) + 1.70158 * Math.pow(x - 1, 2) }  // a little past 1, then home

  // Two balls and the neck between them. The pieces overlap, so the line is drawn first, twice as wide, and the fill over it: only
  // the outer pixel of it stays and they read as one liquid. The neck thins as they part and is gone at `reach`.
  function blob(x1, r1, x2, r2, cy) {
    function f(v) { return v.toFixed(2) }
    function circle(x, r) { return "M" + f(x - r) + " " + f(cy) + "A" + f(r) + " " + f(r) + " 0 1 1 " + f(x + r) + " " + f(cy) + "A" + f(r) + " " + f(r) + " 0 1 1 " + f(x - r) + " " + f(cy) + "Z" }
    var out = circle(x2, r2)
    if (r1 < 0.5) return out
    out += circle(x1, r1)
    var reach = r1 + r2 + Style.spaceReal(8), d = x2 - x1, k = 0.8, mid = (x1 + x2) / 2, h = Math.min(r1, r2) * k * (1 - 2 * d / reach)
    if (d < reach) out += "M" + f(x1) + " " + f(cy - r1 * k) + "Q" + f(mid) + " " + f(cy - h) + " " + f(x2) + " " + f(cy - r2 * k)
        + "L" + f(x2) + " " + f(cy + r2 * k) + "Q" + f(mid) + " " + f(cy + h) + " " + f(x1) + " " + f(cy + r1 * k) + "Z"
    return out
  }
  readonly property real radius: Style.spaceReal(value("wide", at))
  readonly property string two: split ? blob(-shift, radius * (1 - joined), shift, radius, rootY + Style.spaceReal(value("wideY", at))) : ""
  ShapePath {
    strokeColor: ball.split ? ball.edge : "transparent"; strokeWidth: ball.split ? 2 : -1
    fillColor: "transparent"; joinStyle: ShapePath.RoundJoin
    PathSvg { path: ball.two }
  }
  ShapePath {
    strokeColor: "transparent"; strokeWidth: -1
    fillColor: ball.split ? ball.fill : "transparent"; fillRule: ShapePath.WindingFill
    PathSvg { path: ball.two }
  }

  // The one that comes: its logo with the ring of a start.
  Item {
    objectName: "dropNext"
    visible: ball.apart > 0
    x: ball.shift
    y: ball.rootY + Style.spaceReal(ball.value("wideY", ball.at))
    scale: ball.grown * ball.apart
    MiniFace { visible: !ball.next || !ball.next.amp; anchors.centerIn: parent; d: ball.next; cut: ball.cut }
    AmpIcon {
      visible: !!ball.next && !!ball.next.amp
      anchors.centerIn: parent
      thread: visible ? ball.next.amp.id : ""
      shape: visible ? ball.next.amp.shape : "orb"
      yaw: 2 * Math.PI * ball.life / 8000
    }
    Ring {
      visible: !ball.next || !ball.next.amp
      anchors.centerIn: parent
      width: Style.space(26)
      kind: "start"; tint: Theme.accent; live: ball.visible && ball.apart > 0
    }
  }

  // The middle of the ball.
  Item {
    id: mark
    objectName: "dropMark"
    x: -ball.shift
    opacity: 1 - ball.joined
    y: ball.rootY + Style.spaceReal(ball.value("wideY", ball.at))
    scale: ball.grown * (1 - ball.joined) * (ball.amp ? 1 : ball.done ? 1 + 0.12 * Math.sin(ball.part(420, 500) * Math.PI) : 1 + 0.14 * Math.sin(ball.part(0, 700) * Math.PI))
    // One quiet glow around the ball.
    Rectangle {
      objectName: "dropAmpGlow"
      readonly property real t: ball.part(0, 1200)
      visible: !!ball.amp && ball.done
      anchors.centerIn: parent
      width: 2 * (Style.spaceReal(15) + Style.spaceReal(4) * t); height: width; radius: width / 2
      color: "transparent"
      border { width: width / 2 - Style.spaceReal(14); color: ampIcon.color }
      opacity: t < 1 ? 0.25 * Math.sin(t * Math.PI) : 0
    }
    AmpIcon {
      id: ampIcon
      objectName: "dropAmp"
      visible: !!ball.amp
      anchors.centerIn: parent
      thread: ball.amp ? ball.amp.id : ""
      shape: ball.amp ? ball.amp.shape : "orb"
      yaw: ball.done ? 0 : 2 * Math.PI * ball.life / 8000  // one turn in 8 s, as in Amp
    }
    MiniFace { objectName: "dropFace"; visible: !ball.amp; anchors.centerIn: parent; d: ball.d; cut: ball.cut }
    Ring {
      objectName: "dropRing"
      visible: !ball.done && !ball.amp
      anchors.centerIn: parent
      width: Style.space(26)
      kind: "start"; tint: Theme.accent; live: ball.visible
    }
    Shape {
      id: closing
      objectName: "dropClosing"
      visible: ball.done && !ball.amp
      anchors.centerIn: parent
      width: Style.space(26); height: width
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: Theme.accent; strokeWidth: Style.space(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
        PathAngleArc {
          centerX: closing.width / 2; centerY: closing.height / 2; radiusX: closing.width * 0.4; radiusY: radiusX
          startAngle: -90; sweepAngle: 360 * (1 - Math.pow(1 - ball.part(0, 520), 3))
        }
      }
    }
    Rectangle {
      objectName: "dropGlow"
      visible: ball.done && !ball.amp
      anchors.centerIn: parent
      width: Style.space(30); height: width; radius: width / 2
      color: "transparent"
      border { width: Style.spaceReal(2.5); color: Theme.accent }
      opacity: 0.55 * Math.max(0, 1 - Math.max(0, ball.life - 520) / 600) * (ball.life > 520 ? 1 : 0)
    }
    Rectangle {
      objectName: "dropCheck"
      visible: ball.done && !ball.amp
      x: Style.spaceReal(8) - width / 2; y: Style.spaceReal(8) - height / 2
      width: Style.space(12); height: width; radius: width / 2
      color: Theme.accent
      border { width: 1; color: ball.cut }
      scale: ball.back(ball.part(420, 360))
      Ring { anchors.centerIn: parent; width: Style.space(12); kind: "done"; tint: ball.cut; live: ball.done && ball.life > 0; wait: 450 }
    }
  }
}
