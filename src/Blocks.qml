import QtQuick
import qs.Commons
import "theme"

// "Terminal" draws the bar of a limit as a row of short blocks (1.104.0): gaps of the ground over the track and its fill.
// Laid over the bar, under the mark of the time. Nothing in the other themes.
Item {
  id: blocks
  property bool shown: Theme.wire  // a picture of "Terminal" (ThemeThumb.qml) says so itself
  property color cut: Theme.solid
  readonly property real step: Style.space(6)
  readonly property real gap: Style.space(2)
  anchors.fill: parent
  visible: shown
  Repeater {
    model: blocks.shown ? Math.max(0, Math.floor(blocks.width / blocks.step)) : 0
    Rectangle {
      required property int index
      x: (index + 1) * blocks.step - blocks.gap
      width: blocks.gap; height: blocks.height
      color: blocks.cut
    }
  }
}
