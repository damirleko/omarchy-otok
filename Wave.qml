pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Wave.js" as W

// Five dashes that follow the sound of the song (1.77.0), in the small island and in the card of the music. Sound.qml measures, this only
// draws. `seen` says that it is on a screen that is open; only then is the sound measured. Without a measure (no stream found, reduced
// motion) the dashes stand low and still.
Item {
  id: wave
  property var sound: null
  property bool seen: false
  property var ground: Qt.rgba(0, 0, 0, 1)  // what it is drawn on (a color, or a list of them where the ground is not one): the dashes are made light or dark enough to be seen on it
  property color fallback: Commons.Color.accent  // the color of a grey cover or of none
  property real most: Style.space(17)
  property real rest: Style.space(3)
  property real dash: Style.space(3)
  property real gap: Style.space(2)
  readonly property color tone: sound ? sound.toneOn(ground, fallback) : W.ink(fallback, ground)
  readonly property var levels: sound ? sound.levels : [0, 0, 0, 0, 0]
  implicitWidth: W.BARS * dash + (W.BARS - 1) * gap
  implicitHeight: most

  // Counted by the sound while it is on a screen.
  property bool held: false
  function hold() {
    var want = seen && !!sound
    if (want === held) return
    held = want
    sound.viewers += want ? 1 : -1
  }
  onSeenChanged: hold()
  Component.onCompleted: hold()
  Component.onDestruction: if (held && sound) sound.viewers -= 1

  Row {
    spacing: wave.gap
    anchors.fill: parent
    Repeater {
      model: W.BARS
      Rectangle {
        required property int index
        objectName: "waveDash"
        anchors.verticalCenter: parent.verticalCenter
        width: wave.dash; radius: width / 2
        color: wave.tone
        height: W.height(wave.levels[index] || 0, index, W.BARS, wave.rest, wave.most)
      }
    }
  }
}
