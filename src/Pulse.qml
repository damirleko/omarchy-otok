import QtQuick
import qs.Commons

SequentialAnimation {
  id: beats
  property real low
  loops: Animation.Infinite
  NumberAnimation { to: beats.low; duration: Style.duration(450); easing.type: Easing.InOutSine }
  NumberAnimation { to: 1; duration: Style.duration(450); easing.type: Easing.InOutSine }
}
