import QtQuick
import qs.Commons

// The round sign of an event of a pull request, in the color of its kind: a line of Karlo's list, a row of the trail.
Rectangle {
  property var otok: null
  property string kind: ""
  width: Style.space(26); height: width; radius: width / 2
  color: otok ? otok.kindTone(kind) : "transparent"
  Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.space(14); color: otok ? otok.filledInk : "transparent"; text: otok ? otok.kindGlyph(kind) : "" }
}
