import QtQuick
import qs.Commons

// The signs of the camera and the microphone in use (Damir, 13.12.2026.): the same in the capsule, the drop and the tip.
Row {
  id: marks
  property bool mic: false
  property bool cam: false
  property color micColor
  property color camColor
  property int size: Style.font.body
  property int render: Text.QtRendering  // the pill draws them as curves
  spacing: Style.space(5)
  component Sign: Plain { elide: Text.ElideNone; font.pixelSize: marks.size; renderType: marks.render; anchors.verticalCenter: parent.verticalCenter }
  Sign { visible: marks.cam; text: "\u{F0567}"; color: marks.camColor }
  Sign { visible: marks.mic; text: "\u{F036C}"; color: marks.micColor }
}
