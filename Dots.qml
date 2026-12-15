import QtQuick
import qs.Commons
import qs.Commons as Commons

// Three dots that blink one after the other: nothing there yet.
Row {
  id: dots
  property color ink: Commons.Color.popups.text
  property bool live: true  // on screen, so it may move
  property real size: Style.space(5)
  // On a light theme the calm dot is darker and fuller: the ink at 0.3 on a light capsule was 1.4:1 (Damir, 15.12.2026.).
  readonly property bool light: Commons.Color.background.hslLightness > 0.5
  readonly property color shade: light ? Qt.darker(ink, 1.7) : ink
  readonly property real rest: light ? 0.65 : 0.3
  spacing: Style.space(4)
  Repeater {
    model: 3
    Rectangle {
      id: dot
      required property int index
      width: dots.size; height: width; radius: width / 2
      color: dots.shade
      opacity: dots.rest
      SequentialAnimation on opacity {
        running: dots.visible && dots.live && !Style.reduceMotion
        loops: Animation.Infinite
        PauseAnimation { duration: 160 * dot.index }
        NumberAnimation { to: 0.85; duration: 280; easing.type: Easing.InOutSine }
        NumberAnimation { to: dots.rest; duration: 280; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 160 * (2 - dot.index) + 400 }
      }
    }
  }
}
