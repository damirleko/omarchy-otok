import QtQuick
import qs.Commons
import "theme"

// The ground of a line under the mouse. It only shows: whoever places it says when and where.
Rectangle {
  property bool on: false
  radius: Theme.radius(Style.space(12))
  color: Theme.fill(Theme.fg(0.07))
  border.width: Theme.edgeWidth(0, false)
  border.color: Theme.edge("transparent", true, false)
  opacity: on ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
}
