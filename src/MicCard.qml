import QtQuick
import qs.Commons
import "theme"

// The headset's microphone was just switched (1.109.0, LHub's hint x-lhub-mic; sketch 7 without words): on, a green
// wave and a green microphone; muted, twelve grey dots and a red crossed-out one. The wave is a drawing, it does not
// follow the sound.
LhubCard {
  id: card
  objectName: "micCard"
  readonly property bool muted: !!(group && group.notes.length && group.notes[0].mic && group.notes[0].mic.muted)

  Item {
    id: wave
    anchors { left: card.picture.right; leftMargin: Style.space(14); right: sign.left; rightMargin: Style.space(14); verticalCenter: parent.verticalCenter }
    height: Style.space(34)
    Repeater {
      model: [8, 14, 24, 12, 30, 20, 34, 16, 26, 10, 18, 8]
      Rectangle {
        required property int modelData
        required property int index
        objectName: "micBar"
        x: index * (wave.width - width) / 11
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(4)
        height: card.muted ? width : Style.space(modelData)
        radius: Theme.dot(width)
        color: card.muted ? Theme.fg(0.25) : Theme.adds
      }
    }
  }
  Plain {
    id: sign
    objectName: "micSign"
    anchors { right: parent.right; rightMargin: Style.space(18); verticalCenter: parent.verticalCenter }
    elide: Text.ElideNone
    font.pixelSize: Style.space(34)
    color: card.muted ? Theme.headsetLow : Theme.adds
    text: card.muted ? "\u{F036D}" : "\u{F036C}"
  }
}
