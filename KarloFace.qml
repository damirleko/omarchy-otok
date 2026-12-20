import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "LinearInk.js" as LI

// Karlo's round picture, with the sign of the kind of his event in its corner (`badge`). Without a picture (none, or one that cannot
// be read) the sign of GitHub. One for the card of his event, the list of them, the head of the trail and the picture by the clock (size).
// The file is a JPEG called .png and is read by its content; `cache: false` so that a new picture of the same name is read again.
Item {
  id: kf
  property var otok: null  // for the color and sign of the kind; only with a badge
  property var job: ({})  // { avatar, kind }
  property real size: Style.space(48)
  property bool badge: true
  property string initials: ""  // Linear's (1.80.0): without a picture, the first letters of the name instead of the sign of GitHub
  property string badgeText: ""  // Linear's group card: a number in the badge instead of the sign of the kind
  property real badgeScale: 1  // Linear's card: the badge jumps once as it comes
  property real badgeSpin: 0  // and its number turns when it changes (degrees)
  property bool bare: false  // the sign of GitHub alone and large, with no ground (the picture by the clock)
  readonly property string file: { var a = String(job.avatar || ""); return a.charAt(0) === "/" && a.indexOf("..") < 0 ? a : "" }
  readonly property bool pictured: photo.status === Image.Ready
  width: size; height: size
  ClippingRectangle {
    objectName: "karloGround"
    anchors.fill: parent
    radius: width / 2
    color: kf.bare && !kf.pictured ? "transparent" : !kf.pictured && kf.initials !== "" ? Util.alpha(LI.ink.lilac, 0.3) : Util.alpha(Commons.Color.popups.text, 0.1)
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
    Plain {
      objectName: "karloInitials"
      anchors.centerIn: parent
      visible: photo.status !== Image.Ready && kf.initials !== ""
      elide: Text.ElideNone
      font { pixelSize: kf.size * 17 / 48; bold: true }
      color: Commons.Color.popups.text
      text: kf.initials
    }
    Plain { objectName: "karloSign"; anchors.centerIn: parent; visible: photo.status !== Image.Ready && kf.initials === ""; elide: Text.ElideNone; font.pixelSize: kf.bare ? Math.round(kf.size * 13 / 14) : kf.size * 26 / 48; color: Commons.Color.popups.text; text: "\u{F02A4}" }
  }
  Rectangle {
    objectName: "karloBadge"
    visible: kf.badge && !!kf.otok
    scale: kf.badgeScale
    width: Style.space(22); height: width; radius: width / 2
    x: parent.width - width + Style.space(5); y: parent.height - height + Style.space(4)
    color: kf.otok ? kf.otok.kindTone(kf.job.kind) : "transparent"
    border { width: Style.space(2); color: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 1) }
    Plain {
      objectName: "karloBadgeText"
      anchors.centerIn: parent
      rotation: kf.badgeSpin
      elide: Text.ElideNone
      font { pixelSize: Style.space(13); bold: kf.badgeText !== "" }
      color: kf.otok ? kf.otok.filledInk : "transparent"
      text: kf.badgeText !== "" ? kf.badgeText : kf.otok ? kf.otok.kindGlyph(kf.job.kind) : ""
    }
  }
}
