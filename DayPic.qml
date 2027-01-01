import QtQuick
import Quickshell.Widgets
import qs.Commons
import "theme"

// The picture of a thing of the day: the icon of its app (a glyph while there is none) and a small picture in its corner (T3 on
// the face of Claude); the same box and the same corner for every picture of the day.
Item {
  id: pic
  required property color soft
  property string source: ""
  property string glyph: ""
  property string corner: ""
  property real radius: Theme.radius(Style.space(5))
  property real cornerSize: Style.space(9)
  property real glyphSize: Style.space(13)
  objectName: "entryIcon"
  readonly property bool pictured: source !== "" && img.status === Image.Ready
  // Without a picture (or while it does not load) the box has the ground of a face (Face.qml) and the glyph in its middle.
  Rectangle {
    objectName: "entryIconGround"
    anchors.fill: parent
    visible: !pic.pictured
    radius: pic.radius
    color: Theme.fill(Theme.fg(0.10))
    border.width: Theme.edgeWidth(0, false)
    border.color: Theme.edge("transparent", false, false)
  }
  ClippingRectangle {
    objectName: "entryIconClip"
    anchors.fill: parent
    visible: pic.pictured
    radius: pic.radius
    color: "transparent"
    Image { id: img; anchors.fill: parent; source: pic.source; fillMode: Image.PreserveAspectCrop; mipmap: true }
  }
  Small {
    objectName: "entryGlyph"
    anchors.centerIn: parent
    visible: !pic.pictured && pic.glyph !== ""
    elide: Text.ElideNone
    font.pixelSize: pic.glyphSize
    color: pic.soft
    text: pic.glyph
  }
  Image {
    objectName: "entryCorner"
    visible: pic.corner !== ""
    x: parent.width - width + Style.space(2); y: parent.height - height + Style.space(2)
    width: pic.cornerSize; height: width
    source: pic.corner
    sourceSize: Qt.size(width * 2, height * 2)
    mipmap: true
  }
}
