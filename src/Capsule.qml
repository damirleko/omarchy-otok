import QtQuick
import qs.Commons
import "theme"
import "Buttons.js" as B

// The capsule that the views open in, beside the icon: a line stands between the two.
Rectangle {
  property real reveal: 0
  property real extra: 0
  visible: reveal > 0
  y: (parent.height - height) / 2
  // As high as the sign's circle and starting on it; the views end where they did beside a circle of 26.
  width: Style.space(B.SIZE) + (extra - Style.space(2)) * reveal; height: Style.space(B.SIZE); radius: Theme.radius(height / 2)
  color: Theme.fill(Theme.fg(0.08))
  border { width: Theme.hem; color: Theme.hemColor }
  Rectangle {
    opacity: parent.reveal
    x: Style.space(31); y: Style.space(8)
    width: 1; height: Style.space(12)
    color: Theme.fg(0.22)
  }
}
