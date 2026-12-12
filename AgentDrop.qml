import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons

// Who started or finished (Damir, 12.12.2026.): a drop leaves the clock's capsule, the agent's logo moves in it,
// and it goes back in. No words. Started: a ring turns around the logo. Finished: the ring closes, glows once and
// a check comes. Service.qml moves it: `at` as in Drop.qml, `life` is how many ms the ball has hung free.
Drop {
  id: ball
  property var d: null  // who: avatar, worker, appIcon (as MiniFace.qml)
  property bool done: false
  property real life: 0
  readonly property real grown: 1 - Math.pow(1 - Math.max(0, Math.min(1, (at - 170) / 270)), 3)  // the logo grows with the drop
  function part(from, span) { return Math.max(0, Math.min(1, (life - from) / span)) }
  function back(x) { return 1 + 2.70158 * Math.pow(x - 1, 3) + 1.70158 * Math.pow(x - 1, 2) }  // a little past 1, then home
  fill: Commons.Color.background  // as the capsule

  // The middle of the ball.
  Item {
    id: mark
    y: ball.rootY + Style.spaceReal(ball.value("wideY", ball.at))
    scale: ball.grown * (ball.done ? 1 + 0.12 * Math.sin(ball.part(420, 500) * Math.PI) : 1 + 0.14 * Math.sin(ball.part(0, 700) * Math.PI))
    MiniFace { anchors.centerIn: parent; d: ball.d }
    Ring {
      visible: !ball.done
      anchors.centerIn: parent
      width: Style.space(26)
      kind: "start"; tint: Commons.Color.accent; live: ball.visible
    }
    Shape {
      id: closing
      visible: ball.done
      anchors.centerIn: parent
      width: Style.space(26); height: width
      preferredRendererType: Shape.CurveRenderer
      ShapePath {
        strokeColor: Commons.Color.accent; strokeWidth: Style.space(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
        PathAngleArc {
          centerX: closing.width / 2; centerY: closing.height / 2; radiusX: closing.width * 0.4; radiusY: radiusX
          startAngle: -90; sweepAngle: 360 * (1 - Math.pow(1 - ball.part(0, 520), 3))
        }
      }
    }
    Rectangle {
      visible: ball.done
      anchors.centerIn: parent
      width: Style.space(30); height: width; radius: width / 2
      color: "transparent"
      border { width: Style.spaceReal(2.5); color: Commons.Color.accent }
      opacity: 0.55 * Math.max(0, 1 - Math.max(0, ball.life - 520) / 600) * (ball.life > 520 ? 1 : 0)
    }
    Rectangle {
      visible: ball.done
      x: Style.spaceReal(8) - width / 2; y: Style.spaceReal(8) - height / 2
      width: Style.space(12); height: width; radius: width / 2
      color: Commons.Color.accent
      border { width: 1; color: Commons.Color.background }
      scale: ball.back(ball.part(420, 360))
      Ring { anchors.centerIn: parent; width: Style.space(12); kind: "done"; tint: Commons.Color.background; live: ball.done && ball.life > 0; wait: 450 }
    }
  }
}
