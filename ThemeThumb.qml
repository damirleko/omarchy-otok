import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"

// A small picture of one theme on a piece of the wallpaper (the tiles of Settings.qml): the capsule and a card with four
// small cards and a bar, in that theme's colors, whichever theme is chosen.
ClippingRectangle {
  id: thumb
  objectName: "thumb"
  required property string theme
  radius: Theme.radius(Style.space(14))
  color: "#000000"
  readonly property color bad: Theme.tone(theme, "red", "#F85149")
  readonly property color good: Theme.tone(theme, "green", "#3FB950")
  readonly property color info: Theme.tone(theme, "blue", "#58B8F5")
  readonly property color special: Theme.tone(theme, "magenta", "#58B8F5")
  readonly property color accent: Theme.role(theme, Commons.Color.accent)
  readonly property bool lines: Theme.wired(theme)
  readonly property color rim: Theme.rimOf(theme)  // its own edge, not the chosen theme's
  readonly property bool edged: Theme.flattened(theme) || Theme.glassy(theme)

  Image {
    anchors.fill: parent
    source: "file://" + Quickshell.env("HOME") + "/.local/state/omarchy/current/background"
    cache: false
    asynchronous: true
    fillMode: Image.PreserveAspectCrop
    sourceSize.width: 600
  }
  Rectangle {  // the capsule
    anchors.horizontalCenter: parent.horizontalCenter
    y: parent.height * 0.06
    width: parent.width * 0.56; height: parent.height * 0.11; radius: Theme.radiusOf(thumb.theme, height / 2)
    color: Theme.capsuleOf(thumb.theme)
    border { width: thumb.edged ? 1 : 0; color: thumb.rim }
    Rectangle { x: parent.height * 0.3; anchors.verticalCenter: parent.verticalCenter; width: parent.height * 0.5; height: width; radius: thumb.lines ? 0 : width / 2; color: "#D97757" }
    Rectangle { anchors { right: parent.right; rightMargin: parent.height * 0.35; verticalCenter: parent.verticalCenter } width: parent.height * 0.9; height: parent.height * 0.3; radius: Theme.radiusOf(thumb.theme, height / 2); color: thumb.accent }
  }
  Rectangle {
    id: card
    objectName: "thumbCard"
    x: parent.width * 0.08; y: parent.height * 0.23; width: parent.width * 0.84; height: parent.height * 0.71
    radius: Theme.radiusOf(thumb.theme, Style.space(11))
    color: Theme.cardGroundOf(thumb.theme)
    border { width: 1; color: thumb.edged ? thumb.rim : Theme.stroke(0.16) }
    readonly property real gap: width * 0.05
    Repeater {
      model: [thumb.bad, thumb.good, thumb.special, thumb.info]
      Rectangle {
        required property color modelData
        required property int index
        x: card.gap + (index % 2) * (width + card.gap); y: card.gap + Math.floor(index / 2) * (height + card.gap)
        width: (card.width - 3 * card.gap) / 2; height: (card.height * 0.8 - 3 * card.gap) / 2
        radius: Theme.radiusOf(thumb.theme, Style.space(6))
        color: Util.alpha(modelData, thumb.lines ? 0 : 0.22)
        border { width: 1; color: Util.alpha(modelData, thumb.lines ? 0.85 : 0.45) }
        Rectangle { x: parent.width * 0.12; y: parent.height * 0.22; width: Math.min(parent.width, parent.height) * 0.3; height: width; radius: thumb.lines ? 0 : width / 2; color: parent.modelData }
        Rectangle { x: parent.width * 0.12; y: parent.height * 0.68; width: parent.width * 0.64; height: Math.max(2, parent.height * 0.09); radius: Theme.radiusOf(thumb.theme, height / 2); color: Theme.fg(0.8) }
      }
    }
    Rectangle {  // a bar of a limit
      x: card.gap; y: card.height * 0.85; width: card.width - 2 * card.gap; height: card.height * 0.055; radius: Theme.radiusOf(thumb.theme, height / 2)
      color: Theme.fg(0.16)
      Rectangle { width: parent.width * 0.4; height: parent.height; radius: Theme.radiusOf(thumb.theme, height / 2); color: thumb.accent }
      Blocks { objectName: "thumbBlocks"; shown: thumb.lines; cut: Theme.cardGroundOf(thumb.theme) }
    }
  }
}
