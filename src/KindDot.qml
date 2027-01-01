import QtQuick
import qs.Commons
import "theme"

// The round sign of an event of a pull request, in the color of its kind: a line of Karlo's list, a row of the trail.
Rectangle {
  property var otok: null
  property string kind: ""
  width: Style.space(26); height: width; radius: Theme.dot(width)
  color: Theme.fill(otok ? otok.kindTone(kind) : "transparent")
  border.width: Theme.edgeWidth(0, false)
  border.color: Theme.edge("transparent", false, false, otok ? otok.kindTone(kind) : "")
  Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.space(14); color: otok ? (Theme.wire ? otok.kindTone(kind) : otok.filledInk) : "transparent"; text: otok ? otok.kindGlyph(kind) : "" }
}
