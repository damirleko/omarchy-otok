import QtQuick
import qs.Commons

// A slow pulse for what is nearly gone: `value` goes 0, 1, 0 about once a second while `beating`, and rests at 0
// otherwise, also when animations are off.
Item {
  id: beat
  property bool beating: false
  property real value: 0
  visible: false
  SequentialAnimation {
    running: beat.beating && !Style.reduceMotion
    loops: Animation.Infinite
    onRunningChanged: if (!running) beat.value = 0
    NumberAnimation { target: beat; property: "value"; to: 1; duration: 500; easing.type: Easing.InOutSine }
    NumberAnimation { target: beat; property: "value"; to: 0; duration: 500; easing.type: Easing.InOutSine }
  }
}
