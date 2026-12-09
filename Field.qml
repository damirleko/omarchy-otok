import QtQuick
import qs.Commons
import qs.Commons as Commons

// The one field for Damir's own words, the same in the card and in the overview: the TextInput goes in it.
Rectangle {
  property bool lit: false  // while he types in it
  property color tint: Commons.Color.accent
  width: parent ? parent.width : 0
  height: Style.space(30)
  radius: height / 2
  color: Util.alpha(Commons.Color.popups.text, 0.06)
  border.width: 1
  border.color: lit ? Util.alpha(tint, 0.6) : Util.alpha(Commons.Color.popups.text, 0.16)
  Behavior on border.color { ColorAnimation { duration: Style.duration(140) } }
}
