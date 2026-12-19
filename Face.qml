import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// Who it is: a bot's picture, an app's icon, or the sign of Claude, Gemini or a pull request.
ClippingRectangle {
  id: face
  property string avatar: ""
  property string sign: "✻"
  property color ink: "#D97757"
  property bool worker: false  // a worker of the bot in the picture
  property string appIcon: ""  // Claude or Amp itself: the icon of the installed app, the sign if there is none
  property string mark: ""  // a result in the tile instead of the sign: "done" (a check) or "error" (a cross), in `markTone`
  property color markTone: "white"
  property bool live: false
  property real covered: 0  // how much of its right side the next face of a row lies over
  readonly property bool logo: appIcon !== "" && !avatar && picture.status === Image.Ready
  width: Style.space(30); height: width
  radius: Style.space(9)
  color: logo ? "transparent" : mark !== "" ? Util.alpha(markTone, 0.2) : Util.alpha(Commons.Color.popups.text, 0.1)  // see-through, as the card behind it
  // So nothing of it is drawn under the next one: it would show through.
  layer.enabled: covered > 0
  layer.effect: MultiEffect {
    id: cut
    autoPaddingEnabled: false
    maskEnabled: true
    maskInverted: true
    maskThresholdMin: 0.5
    maskSpreadAtMin: 1
    maskSource: next
    Item {
      id: next
      width: cut.width; height: cut.height
      visible: false
      layer.enabled: true
      Rectangle { x: parent.width - face.covered; width: parent.width; height: parent.height; radius: face.radius }
    }
  }
  Image {
    id: picture
    anchors.fill: parent
    source: face.avatar ? Qt.resolvedUrl("assets/" + face.avatar + ".png") : face.appIcon
    fillMode: Image.PreserveAspectCrop
    mipmap: true
  }
  // A worker of a bot without a picture: a gear, so it is not taken for Claude.
  Ring { objectName: "faceMark"; visible: face.mark !== ""; anchors.centerIn: parent; width: Style.space(20); kind: face.mark === "" ? "done" : face.mark; cross: true; tint: face.markTone; live: face.live }
  Plain { anchors.centerIn: parent; visible: !face.avatar && !face.logo && face.mark === ""; font.pixelSize: Style.font.title; text: face.worker ? "⚙" : face.sign; color: face.worker ? Util.alpha(Commons.Color.popups.text, 0.7) : face.ink }
  Rectangle {
    visible: face.worker && face.avatar !== ""
    anchors { right: parent.right; bottom: parent.bottom; margins: Style.space(1) }
    width: Style.space(13); height: width; radius: width / 2
    color: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 1)
    Plain { anchors.centerIn: parent; font.pixelSize: Style.space(11); text: "✻"; color: "#D97757" }
  }
}
