pragma Singleton
import QtQuick

QtObject {
  id: root
  property bool reduceMotion: false
  property real durationScale: 1.0
  property int cornerRadius: 0
  readonly property var easeOut: Easing.OutCubic

  function space(px) { return px }
  function spaceReal(px) { return px }
  function duration(ms) { return reduceMotion ? 0 : Math.round(ms * durationScale) }

  readonly property QtObject font: QtObject {
    property string family: "JetBrainsMono Nerd Font"
    property int caption: 10
    property int bodySmall: 11
    property int body: 12
    property int subtitle: 13
    property int title: 14
    property int heading: 16
  }

  readonly property QtObject bar: QtObject {
    property int sizeHorizontal: 26
  }
}
