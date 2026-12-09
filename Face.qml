import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// Who it is: a bot's picture, or the sign of Claude, Gemini or a pull request.
ClippingRectangle {
  id: face
  property string avatar: ""
  property string sign: "✻"
  property color ink: "#D97757"
  property bool worker: false  // a worker of the bot in the picture
  property bool claude: false  // Claude itself: the icon of the installed app, the sign if there is none
  readonly property bool logo: claude && !avatar && picture.status === Image.Ready
  width: Style.space(30); height: width
  radius: Style.space(9)
  color: logo ? "transparent" : Qt.tint(Commons.Color.background, Util.alpha(Commons.Color.popups.text, 0.1))
  Image {
    id: picture
    anchors.fill: parent
    source: face.avatar ? Qt.resolvedUrl("assets/" + face.avatar + ".png") : face.claude ? "file:///usr/share/icons/hicolor/256x256/apps/claude-desktop.png" : ""
    fillMode: Image.PreserveAspectCrop
    mipmap: true
  }
  // A worker of a bot without a picture: a gear, so it is not taken for Claude.
  Plain { anchors.centerIn: parent; visible: !face.avatar && !face.logo; font.pixelSize: Style.font.title; text: face.worker ? "⚙" : face.sign; color: face.worker ? Util.alpha(Commons.Color.popups.text, 0.7) : face.ink }
  Rectangle {
    visible: face.worker && face.avatar !== ""
    anchors { right: parent.right; bottom: parent.bottom; margins: Style.space(1) }
    width: Style.space(13); height: width; radius: width / 2
    color: Commons.Color.background
    Plain { anchors.centerIn: parent; font.pixelSize: Style.space(11); text: "✻"; color: "#D97757" }
  }
}
