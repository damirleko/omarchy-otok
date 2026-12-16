import QtQuick
import qs.Commons
import qs.Commons as Commons

// The words of a sign, said while the mouse is on it (Damir, 12.12.2026.: less text, more signs). It lies over
// what is there and takes no room, so nothing under the mouse moves.
Rectangle {
  id: tip
  property string text
  property bool open: false
  property real maxWidth: 0
  property int lines: 1  // more than 1: the words wrap, to this many lines
  property color ink: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 1)
  z: 100
  visible: opacity > 0
  opacity: open && text !== "" ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  width: maxWidth > 0 ? Math.min(maxWidth, label.implicitWidth + Style.space(14)) : label.implicitWidth + Style.space(14)
  height: label.implicitHeight + Style.space(6)
  radius: lines > 1 ? Style.space(10) : height / 2
  color: Commons.Color.popups.text
  Plain {
    id: label
    anchors.centerIn: parent
    width: tip.maxWidth > 0 ? Math.max(0, tip.width - Style.space(14)) : implicitWidth
    elide: tip.maxWidth > 0 ? Text.ElideRight : Text.ElideNone
    wrapMode: tip.lines > 1 ? Text.Wrap : Text.NoWrap
    maximumLineCount: tip.lines
    font.pixelSize: Style.font.bodySmall
    color: tip.ink
    text: tip.text
  }
}
