import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"

// A face in the small island, in a ring that says how its job is doing: working, working long,
// asking, or stopped by an error (d.tone, from Service.qml).
// Claude and Amp (d.sign) are not pictures: a picture of the app's icon is cut down from 256 px to about 17, and it is blurred.
// Their sign is drawn, on whole points, in a ring of one point: a star of lines for Claude, the word "amp" for Amp (otok 1.62.0).
Rectangle {
  id: face
  property var d: null  // a line of Service.qml: avatar, worker, tone, sign
  property color cut: Commons.Color.background  // what is behind it: the capsule
  property bool compact: false  // a picture a little smaller, for the second place
  readonly property string sign: d && d.sign || ""
  readonly property bool ringed: !!d && d.tone !== undefined
  // Asks d itself, not `ringed`: when d goes away a color can be read before `ringed` is (1.62.1).
  readonly property color ring: d && d.tone !== undefined ? d.tone : "transparent"
  readonly property bool light: cut.hslLightness > 0.5
  readonly property color claudeInk: light ? Qt.darker("#e08a6c", 1.7) : "#e08a6c"
  width: sign === "amp" ? Math.max(Style.space(28), 2 * Math.ceil(word.implicitWidth / 2) + Style.space(10)) : Style.space(sign ? 20 : compact ? 16 : 18)
  height: sign ? Style.space(20) : width
  radius: height / 2
  color: sign ? cut : ring
  border { width: sign ? 1 : 0; color: ring }
  // Red comes fast, the shake goes with it (1.102.0); every other change is calm.
  function turn(to) { return Style.duration(Qt.colorEqual(to, Theme.urgent) ? 80 : 240) }
  Behavior on color { id: fill; ColorAnimation { duration: face.turn(fill.targetValue) } }
  Behavior on border.color { id: rim; ColorAnimation { duration: face.turn(rim.targetValue) } }

  Item {
    visible: face.sign === "claude"
    anchors.centerIn: parent
    width: Style.space(14); height: width
    Repeater {
      model: 4
      Rectangle {
        required property int index
        objectName: "claudeSpoke"
        antialiasing: true
        x: parent.width / 2 - Style.space(1); y: 0
        width: Style.space(2); height: parent.height; radius: Style.space(1)
        color: face.claudeInk
        rotation: index * 45
      }
    }
  }
  Text {
    id: word
    objectName: "ampWord"
    visible: face.sign === "amp"
    width: Math.ceil(implicitWidth); height: Math.ceil(implicitHeight)
    x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
    text: "amp"
    color: Commons.Color.popups.text
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font { family: Style.font.family; pixelSize: Style.space(10); bold: true }
  }

  ClippingRectangle {
    visible: !face.sign
    anchors.centerIn: parent
    width: face.width - (face.ringed ? Style.space(3) : 0); height: width; radius: width / 2
    color: Qt.tint(face.cut, Theme.fg(0.14))
    Image {
      anchors.fill: parent
      source: !face.sign && face.d && face.d.avatar ? Qt.resolvedUrl("assets/" + face.d.avatar + ".png") : ""
      sourceClipRect: Qt.rect(22, 2, 84, 84)  // only the head, of 128 x 128
      fillMode: Image.PreserveAspectCrop
      mipmap: true
    }
    // Claude or Amp as a picture (a drop, which has no sign): the icon of the installed app, without its empty edge.
    Image {
      id: logo
      anchors { fill: parent; margins: -Style.space(2) }
      source: !face.sign && face.d && face.d.appIcon || ""
      mipmap: true
    }
    Rectangle {
      visible: !!face.d && face.d.worker === true && !!face.d.avatar
      anchors { right: parent.right; bottom: parent.bottom; margins: Style.space(1) }
      width: Style.space(6); height: width; radius: width / 2
      color: "#D97757"
      border { width: 1; color: face.cut }
    }
    Plain { anchors.centerIn: parent; visible: !!face.d && !face.d.avatar && logo.status !== Image.Ready; font.pixelSize: Style.font.bodySmall; text: face.d && face.d.mark || "✻"; color: face.d && face.d.mark ? Theme.fg(0.7) : "#D97757" }
  }
}
