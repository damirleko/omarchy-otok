import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"

// A face in the small island. How its job is doing (working, working long, asking, or stopped by an error: d.tone, from Service.qml)
// is a ring in the drops and the island, and in the pill a dot, or only the rhythm beside it (1.114.0, `fit`).
// Claude and Amp (d.sign) are not pictures: a picture of the app's icon is cut down from 256 px to about 17, and it is blurred.
// Their sign is drawn, on whole points: a star of lines for Claude, the word "amp" for Amp (otok 1.62.0).
Rectangle {
  id: face
  property var d: null  // a line of Service.qml: avatar, worker, tone, sign
  property color cut: Commons.Color.background  // what is behind it: the capsule
  property bool compact: false  // a picture a little smaller, for the second place
  // In the pill (1.114.0) the face is larger and has no ring: the rhythm tells the state of the first, a dot that of the second.
  // A PillSize there, null in the drops and the island, which look as before.
  property var fit: null
  property bool dotted: compact  // in the pill: the state is also a dot, as the rhythm does not tell it
  property color heat: "transparent"  // tints the drawn sign (1.123.0)
  readonly property string sign: d && d.sign || ""
  readonly property bool ringed: !!d && d.tone !== undefined
  // Asks d itself, not `ringed`: when d goes away a color can be read before `ringed` is (1.62.1).
  readonly property color ring: d && d.tone !== undefined ? d.tone : "transparent"
  readonly property bool light: cut.hslLightness > 0.5
  readonly property color claudeInk: light ? Qt.darker("#e08a6c", 1.7) : "#e08a6c"
  width: fit ? (sign === "amp" ? Math.max(Math.round(fit.sign * 28 / 22), 2 * Math.ceil(word.implicitWidth / 2)) : fit.sign)
    : sign === "amp" ? Math.max(Style.space(28), 2 * Math.ceil(word.implicitWidth / 2) + Style.space(10)) : Style.space(sign ? 20 : compact ? 16 : 18)
  height: fit ? fit.sign : sign ? Style.space(20) : width
  radius: height / 2
  color: fit ? "transparent" : sign ? cut : ring
  border { width: sign && !fit ? 1 : 0; color: ring }
  // Red comes fast, the shake goes with it (1.102.0); every other change is calm.
  function turn(to) { return Style.duration(Qt.colorEqual(to, Theme.urgent) ? 80 : 240) }
  Behavior on color { id: fill; ColorAnimation { duration: face.turn(fill.targetValue) } }
  Behavior on border.color { id: rim; ColorAnimation { duration: face.turn(rim.targetValue) } }

  Item {
    id: star
    visible: face.sign === "claude"
    anchors.centerIn: parent
    width: face.fit ? face.fit.sign : Style.space(14); height: width
    Repeater {
      model: 4
      Rectangle {
        required property int index
        // The straight arms stay 2 px on whole pixels; the slanted ones of the large star are thicker, or they look thinner.
        readonly property bool slanted: !!face.fit && index % 2 === 1
        objectName: "claudeSpoke"
        antialiasing: true
        x: (star.width - width) / 2; y: (star.height - height) / 2
        width: slanted ? Style.spaceReal(2 + (face.fit.sign - Style.space(14)) / 8) : Style.space(2)
        // A slanted arm of the same length looks longer than a straight one, so it is a little shorter.
        height: star.height - (slanted ? 0.4 : 0); radius: width / 2
        color: Qt.tint(face.claudeInk, face.heat)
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
    color: Qt.tint(Commons.Color.popups.text, face.heat)
    textFormat: Text.PlainText
    renderType: Text.NativeRendering
    font { family: Style.font.family; pixelSize: face.fit ? face.fit.word : Style.space(10); bold: true }
  }

  ClippingRectangle {
    visible: !face.sign
    anchors.centerIn: parent
    width: face.width - (face.ringed && !face.fit ? Style.space(3) : 0); height: width; radius: width / 2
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
      anchors { fill: parent; margins: -Math.max(Style.space(2), face.width / 9) }
      source: !face.sign && face.d && face.d.appIcon || ""
      mipmap: true
    }
    Rectangle {
      objectName: "workerMark"
      visible: !!face.d && face.d.worker === true && !!face.d.avatar
      // In the pill the lower right is the dot of the state, so the worker's mark is at the lower left.
      anchors { right: face.fit ? undefined : parent.right; left: face.fit ? parent.left : undefined; bottom: parent.bottom; margins: Style.space(1) }
      width: face.fit ? Math.round(face.fit.sign * 8 / 22) : Style.space(6); height: width; radius: width / 2
      color: "#D97757"
      border { width: 1; color: face.cut }
    }
    Plain { anchors.centerIn: parent; visible: !!face.d && !face.d.avatar && logo.status !== Image.Ready; font.pixelSize: face.fit ? face.fit.word : Style.font.bodySmall; text: face.d && face.d.mark || "✻"; color: face.d && face.d.mark ? Theme.fg(0.7) : "#D97757" }
  }
  // The state of an agent in the pill: 6 px of its color at the lower right, with a rim of the capsule.
  Rectangle {
    objectName: "stateDot"
    visible: !!face.fit && face.dotted && face.ringed
    x: face.width - width + Style.space(4); y: face.height - height + Style.space(2)
    width: Style.space(8); height: width; radius: width / 2
    color: Theme.ink(face.ring)  // darker on a light capsule, where the yellow was hardly seen
    border { width: 1; color: face.cut }
    Behavior on color { ColorAnimation { duration: face.turn(face.ring) } }
  }
}
