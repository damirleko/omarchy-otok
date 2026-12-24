import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// The one field for Damir's own words, the same in the card and in the overview: the TextInput goes in it.
Rectangle {
  property bool lit: false  // while he types in it
  property color tint: Theme.accent
  width: parent ? parent.width : 0
  height: Style.space(30)
  radius: Theme.radius(height / 2)
  color: Theme.fill(Theme.fg(0.06))
  border.width: Theme.edgeWidth(1, lit)
  border.color: Theme.edge(lit ? Util.alpha(tint, 0.6) : Theme.stroke(0.16), false, lit)
  Behavior on border.color { ColorAnimation { duration: Style.duration(140) } }
}
