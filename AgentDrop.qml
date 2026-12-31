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
  // Two ways the ball splits (1.112.0). The handover: after its check, one part with the next job's logo, or with the sign of
  // the pull request this job made, goes right and the done one flows into it. Several done together: up to three logos part,
  // each gets its check, and they flow into one ball with the number of all of them.
  property var next: null  // the face of the next job, as `d`, or {pr: true}
  property var many: []  // the faces of the jobs done together (at most three), from two of them
  property int count: 0  // how many were done, more than the faces
  property real manyFrom: 0  // `life` when the second one came
  readonly property bool group: many.length > 1
  function ease(x) { return x * x * (3 - 2 * x) }
  function clamped(x) { return Math.max(0, Math.min(1, x)) }
  readonly property real since: life - manyFrom
  readonly property real apart: group ? ease(clamped(since / 420)) : next ? ease(part(1000, 380)) : 0
  readonly property real joined: group ? ease(clamped((since - 1180) / 380)) : next ? ease(part(1420, 330)) : 0
  // Of several done together the logos fade as one while the number comes out of the merge, in the middle.
  readonly property real gone: group ? clamped(joined * 1.4) : 0
  readonly property real numbers: group ? clamped((joined - 0.3) / 0.7) : 0
  readonly property real shift: group ? 0 : Style.spaceReal(17) * (apart - joined)
  // One more that comes slides in from the side.
  property real slots: Math.max(1, many.length)
  Behavior on slots { enabled: ball.apart > 0; NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
  function place(i) { return Style.spaceReal(40) * (i - (slots - 1) / 2) * apart * (1 - joined) }
  split: apart > 0 && joined < 1
  readonly property color cut: Qt.tint(Commons.Color.background, fill)  // what cuts a thing out of the ball is full
  readonly property real grown: 1 - Math.pow(1 - Math.max(0, Math.min(1, (at - 170) / 270)), 3)  // the logo grows with the drop
  function part(from, span) { return Math.max(0, Math.min(1, (life - from) / span)) }
  function back(x) { return 1 + 2.70158 * Math.pow(x - 1, 3) + 1.70158 * Math.pow(x - 1, 2) }  // a little past 1, then home

  // Balls side by side, [{x, r}] from the left, and the necks between neighbours. The pieces overlap, so the line is drawn first,
  // twice as wide, and the fill over it: only the outer pixel of it stays and they read as one liquid. A neck thins as its two
  // part and is gone at `reach`.
  function blob(balls, cy) {
    function f(v) { return v.toFixed(2) }
    function circle(x, r) { return "M" + f(x - r) + " " + f(cy) + "A" + f(r) + " " + f(r) + " 0 1 1 " + f(x + r) + " " + f(cy) + "A" + f(r) + " " + f(r) + " 0 1 1 " + f(x - r) + " " + f(cy) + "Z" }
    var list = balls.filter(function(o) { return o.r >= 0.5 }), out = list.map(function(o) { return circle(o.x, o.r) }).join("")
    for (var i = 1; i < list.length; i++) {
      var a = list[i - 1], b = list[i], reach = a.r + b.r + Style.spaceReal(8), d = b.x - a.x
      if (d >= reach) continue
      var k = 0.8, mid = (a.x + b.x) / 2, h = Math.min(a.r, b.r) * k * (1 - 2 * d / reach)
      out += "M" + f(a.x) + " " + f(cy - a.r * k) + "Q" + f(mid) + " " + f(cy - h) + " " + f(b.x) + " " + f(cy - b.r * k)
          + "L" + f(b.x) + " " + f(cy + b.r * k) + "Q" + f(mid) + " " + f(cy + h) + " " + f(a.x) + " " + f(cy + a.r * k) + "Z"
    }
    return out
  }
  readonly property real radius: Style.spaceReal(value("wide", at))
  readonly property string balls: !split ? "" : blob(group ? many.map(function(f, i) { return { x: place(i), r: radius } })
      : [{ x: -shift, r: radius * (1 - joined) }, { x: shift, r: radius }], rootY + Style.spaceReal(value("wideY", at)))
  ShapePath {
    strokeColor: ball.split ? ball.edge : "transparent"; strokeWidth: ball.split ? 2 : -1
    fillColor: "transparent"; joinStyle: ShapePath.RoundJoin
    PathSvg { path: ball.balls }
  }
  ShapePath {
    strokeColor: "transparent"; strokeWidth: -1
    fillColor: ball.split ? ball.fill : "transparent"; fillRule: ShapePath.WindingFill
    PathSvg { path: ball.balls }
  }

  // The one that comes: its logo with the ring of a start.
  Item {
    objectName: "dropNext"
    visible: ball.apart > 0
    x: ball.shift
    y: ball.rootY + Style.spaceReal(ball.value("wideY", ball.at))
    scale: ball.grown * ball.apart
    readonly property bool pr: !!ball.next && ball.next.pr === true
    Glyph { objectName: "dropPr"; visible: parent.pr; anchors.centerIn: parent; text: "\u{F04C2}"; color: Theme.accent; font.pixelSize: Style.space(14) }
    MiniFace { objectName: "dropNextFace"; visible: !parent.pr && (!ball.next || !ball.next.amp); anchors.centerIn: parent; d: parent.pr ? null : ball.next; cut: ball.cut }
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

  // The middle of the ball: who it is, or one of those done together. The first of them then shows their number.
  Repeater {
    model: Math.max(1, ball.many.length)
    Item {
      id: mark
      required property int index
      objectName: "dropMark"
      readonly property var face: ball.group ? ball.many[index] : ball.d
      readonly property var amp: face && face.amp || null
      readonly property bool numbered: ball.group && index === 0 && ball.numbers > 0
      readonly property bool faced: ball.gone < 1
      // Those done together start their check a moment after they part; the one that was out already keeps its own time.
      readonly property real life: ball.group && !(index === 0 && ball.manyFrom > 0) ? ball.since - 200 : ball.life
      function part(from, span) { return ball.clamped((life - from) / span) }
      x: ball.group ? ball.place(index) : -ball.shift
      visible: opacity > 0
      // Of those done together the first one's ring and check stay on top and whole, with the number; the others flow into it.
      z: ball.group && index === 0 ? 1 : 0
      opacity: !ball.group ? 1 - ball.joined : index === 0 ? 1 : (1 - ball.gone) * ball.apart
      y: ball.rootY + Style.spaceReal(ball.value("wideY", ball.at))
      scale: ball.grown * (ball.group ? (numbered ? 1 + 0.12 * Math.sin(ball.clamped((ball.since - 1560) / 300) * Math.PI) : 1)
          : (1 - ball.joined) * (ball.amp ? 1 : ball.done ? 1 + 0.12 * Math.sin(part(420, 500) * Math.PI) : 1 + 0.14 * Math.sin(part(0, 700) * Math.PI)))
      // One quiet glow around the ball.
      Rectangle {
        objectName: "dropAmpGlow"
        readonly property real t: mark.part(0, 1200)
        visible: !!mark.amp && ball.done && mark.faced
        anchors.centerIn: parent
        width: 2 * (Style.spaceReal(15) + Style.spaceReal(4) * t); height: width; radius: width / 2
        color: "transparent"
        border { width: width / 2 - Style.spaceReal(14); color: ampIcon.color }
        opacity: t < 1 ? 0.25 * Math.sin(t * Math.PI) : 0
      }
      AmpIcon {
        id: ampIcon
        objectName: "dropAmp"
        visible: !!mark.amp && mark.faced
        opacity: mark.index === 0 ? 1 - ball.gone : 1
        anchors.centerIn: parent
        thread: mark.amp ? mark.amp.id : ""
        shape: mark.amp ? mark.amp.shape : "orb"
        yaw: ball.done ? 0 : 2 * Math.PI * mark.life / 8000  // one turn in 8 s, as in Amp
      }
      MiniFace { objectName: "dropFace"; visible: !mark.amp && mark.faced; opacity: mark.index === 0 ? 1 - ball.gone : 1; anchors.centerIn: parent; d: mark.face; cut: ball.cut }
      Text {
        objectName: "dropCount"
        visible: mark.numbered
        opacity: ball.numbers
        anchors.centerIn: parent
        anchors.horizontalCenterOffset: -mark.x
        text: ball.count
        color: Theme.fg(0.95)
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
        font { family: Style.font.family; pixelSize: Style.space(12); bold: true }
      }
      Ring {
        objectName: "dropRing"
        visible: !ball.done && !mark.amp
        anchors.centerIn: parent
        width: Style.space(26)
        kind: "start"; tint: Theme.accent; live: ball.visible
      }
      // An Amp in an Orb alone is only its icon; among others each gets its check.
      readonly property bool checked: ball.done && (ball.group || !amp)
      Shape {
        id: closing
        objectName: "dropClosing"
        visible: mark.checked
        anchors.centerIn: parent
        width: Style.space(26); height: width
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          strokeColor: Theme.accent; strokeWidth: Style.space(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
          PathAngleArc {
            centerX: closing.width / 2; centerY: closing.height / 2; radiusX: closing.width * 0.4; radiusY: radiusX
            startAngle: -90; sweepAngle: 360 * (1 - Math.pow(1 - mark.part(0, 520), 3))
          }
        }
      }
      Rectangle {
        objectName: "dropGlow"
        visible: mark.checked
        anchors.centerIn: parent
        width: Style.space(30); height: width; radius: width / 2
        color: "transparent"
        border { width: Style.spaceReal(2.5); color: Theme.accent }
        opacity: 0.55 * Math.max(0, 1 - Math.max(0, mark.life - 520) / 600) * (mark.life > 520 ? 1 : 0)
      }
      Rectangle {
        objectName: "dropCheck"
        visible: mark.checked
        x: Style.spaceReal(8) - width / 2; y: Style.spaceReal(8) - height / 2
        width: Style.space(12); height: width; radius: width / 2
        color: Theme.accent
        border { width: 1; color: ball.cut }
        scale: ball.back(mark.part(420, 360))
        Ring { anchors.centerIn: parent; width: Style.space(12); kind: "done"; tint: ball.cut; live: ball.done && mark.life > 0; wait: 450 }
      }
    }
  }
}
