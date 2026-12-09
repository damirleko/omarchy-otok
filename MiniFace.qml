import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// A face in the small island, in a ring that says how its job is doing: working, working long,
// asking, or stopped by an error (d.tone, from Service.qml).
Rectangle {
  id: face
  property var d: null  // a line of Service.qml: avatar, worker, tone
  readonly property bool ringed: !!d && d.tone !== undefined
  width: Style.space(18); height: width; radius: width / 2
  color: ringed ? d.tone : "transparent"
  Behavior on color { ColorAnimation { duration: Style.duration(240) } }
  ClippingRectangle {
    anchors.centerIn: parent
    width: face.width - (face.ringed ? Style.space(3) : 0); height: width; radius: width / 2
    color: Qt.tint(Commons.Color.background, Util.alpha(Commons.Color.popups.text, 0.14))
    Image {
      anchors.fill: parent
      source: face.d && face.d.avatar ? Qt.resolvedUrl("assets/" + face.d.avatar + ".png") : ""
      sourceClipRect: Qt.rect(22, 2, 84, 84)  // only the head, of 128 x 128
      fillMode: Image.PreserveAspectCrop
      mipmap: true
    }
    // Claude: the icon of the installed app, without its empty edge.
    Image {
      id: logo
      anchors { fill: parent; margins: -Style.space(2) }
      source: face.d && face.d.claude ? "file:///usr/share/icons/hicolor/256x256/apps/claude-desktop.png" : ""
      mipmap: true
    }
    Rectangle {
      visible: !!face.d && face.d.worker === true && !!face.d.avatar
      anchors { right: parent.right; bottom: parent.bottom; margins: Style.space(1) }
      width: Style.space(6); height: width; radius: width / 2
      color: "#D97757"
      border { width: 1; color: Commons.Color.background }
    }
    Plain { anchors.centerIn: parent; visible: !!face.d && !face.d.avatar && logo.status !== Image.Ready; font.pixelSize: Style.font.bodySmall; text: "✻"; color: "#D97757" }
  }
}
