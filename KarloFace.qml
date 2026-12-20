import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// Karlo's round picture, with the sign of the kind of his event in its corner (`badge`). Without a picture (none, or one that cannot
// be read) the sign of GitHub. One for the card of his event, the list of them, the head of the trail and the picture by the clock (size).
// The file is a JPEG called .png and is read by its content; `cache: false` so that a new picture of the same name is read again.
Item {
  id: kf
  property var otok: null  // for the color and sign of the kind; only with a badge
  property var job: ({})  // { avatar, kind }
  property real size: Style.space(48)
  property bool badge: true
  property bool bare: false  // the sign of GitHub alone and large, with no ground (the picture by the clock)
  readonly property string file: { var a = String(job.avatar || ""); return a.charAt(0) === "/" && a.indexOf("..") < 0 ? a : "" }
  readonly property bool pictured: photo.status === Image.Ready
  width: size; height: size
  ClippingRectangle {
    objectName: "karloGround"
    anchors.fill: parent
    radius: width / 2
    color: kf.bare && !kf.pictured ? "transparent" : Util.alpha(Commons.Color.popups.text, 0.1)
    Image {
      id: photo
      objectName: "karloPhoto"
      anchors.fill: parent
      visible: status === Image.Ready
      source: kf.file !== "" ? "file://" + kf.file : ""
      cache: false
      fillMode: Image.PreserveAspectCrop
      sourceSize: Qt.size(width * 2, height * 2)
      mipmap: true
    }
    Plain { objectName: "karloSign"; anchors.centerIn: parent; visible: photo.status !== Image.Ready; elide: Text.ElideNone; font.pixelSize: kf.bare ? Math.round(kf.size * 13 / 14) : kf.size * 26 / 48; color: Commons.Color.popups.text; text: "\u{F02A4}" }
  }
  Rectangle {
    objectName: "karloBadge"
    visible: kf.badge && !!kf.otok
    width: Style.space(22); height: width; radius: width / 2
    x: parent.width - width + Style.space(5); y: parent.height - height + Style.space(4)
    color: kf.otok ? kf.otok.kindTone(kf.job.kind) : "transparent"
    border { width: Style.space(2); color: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 1) }
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.space(13); color: kf.otok ? kf.otok.filledInk : "transparent"; text: kf.otok ? kf.otok.kindGlyph(kf.job.kind) : "" }
  }
}
