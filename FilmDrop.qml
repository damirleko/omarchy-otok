import QtQuick
import qs.Commons
import qs.Commons as Commons

// The screen recording has started (Damir, 8.12.2026.): a drop leaves the clock's capsule, a red dot blinks in
// it as on a camera, and it goes back in, where the dot and the time then stay. Service.qml moves it.
Drop {
  id: ball
  property bool blinks: false
  readonly property real grown: Math.max(0, Math.min(1, (at - 150) / 250))  // the dot grows with the drop
  fill: Commons.Color.background  // as the capsule

  component Dot: Rectangle {
    x: -width / 2
    y: ball.rootY + Style.spaceReal(ball.value("wideY", ball.at)) - height / 2
    height: width; radius: width / 2
    antialiasing: true
  }
  Dot {
    id: wave
    property real part: 0
    visible: ball.blinks
    width: Style.spaceReal(10 + 14 * part)
    color: "transparent"
    border { width: Style.spaceReal(1.5); color: Commons.Color.urgent }
    opacity: 0.7 * (1 - part)
  }
  Dot { id: dot; property real lit: 1; width: Style.spaceReal(10) * ball.grown; color: Commons.Color.urgent; opacity: lit }
  SequentialAnimation {
    running: ball.blinks
    loops: Animation.Infinite
    onStopped: dot.lit = 1
    ParallelAnimation {
      NumberAnimation { target: wave; property: "part"; from: 0; to: 1; duration: Style.duration(600); easing.type: Easing.OutCubic }
      SequentialAnimation {
        NumberAnimation { target: dot; property: "lit"; to: 0.35; duration: Style.duration(300); easing.type: Easing.InOutSine }
        NumberAnimation { target: dot; property: "lit"; to: 1; duration: Style.duration(300); easing.type: Easing.InOutSine }
      }
    }
  }
}
