import QtQuick
import qs.Commons
import qs.Commons as Commons

// Somebody began to use the microphone or camera (Damir, 13.12.2026.): a drop with its sign leaves the clock's
// capsule, one ring goes out of it, and it goes back in. Service.qml moves it.
Drop {
  id: ball
  property bool mic: false
  property bool cam: false
  property color micColor
  property color camColor
  property bool rings: false
  readonly property real grown: Math.max(0, Math.min(1, (at - 150) / 250))  // the sign grows with the drop
  readonly property real middle: rootY + Style.spaceReal(value("wideY", at))
  fill: Commons.Color.background  // as the capsule

  Rectangle {
    id: wave
    property real part: 1
    visible: part < 1
    x: -width / 2
    y: ball.middle - height / 2
    width: Style.spaceReal(28 + 16 * part); height: width; radius: width / 2
    antialiasing: true
    color: "transparent"
    border { width: Style.spaceReal(1.5); color: ball.mic ? ball.micColor : ball.camColor }
    opacity: 0.7 * (1 - part)
  }
  NumberAnimation { running: ball.rings; target: wave; property: "part"; from: 0; to: 1; duration: Style.duration(600); easing.type: Easing.OutCubic; onStopped: wave.part = 1 }
  UseMarks {
    mic: ball.mic; cam: ball.cam; micColor: ball.micColor; camColor: ball.camColor
    spacing: Style.space(2)
    height: Style.space(16)
    x: -width / 2
    y: ball.middle - height / 2
    scale: ball.grown
  }
}
