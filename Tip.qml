import QtQuick
import qs.Commons
import qs.Commons as Commons

// The words of a sign, said while the mouse is on it (Damir, 12.12.2026.: less text, more signs). It lies over
// what is there and takes no room, so nothing under the mouse moves. One look for every bubble (1.71.0): a dark full
// ground and an edge, as UseTip.qml and BlindTip.qml; it opens when the mouse has stayed 0.3 s and goes at once.
Rectangle {
  id: tip
  property string text
  property bool open: false
  property real maxWidth: 0
  property int lines: 1  // more than 1: the words wrap, to this many lines
  property int delay: 300
  property bool ripe: false  // the mouse has stayed long enough
  property var who: null  // whose words these are: another one while open starts the 0.3 s again
  onWhoChanged: if (open) { if (delay <= 0) ripe = true; else { ripe = false; wait.restart() } }
  onOpenChanged: if (open) { if (delay <= 0) ripe = true; else wait.restart() } else { wait.stop(); ripe = false }
  Timer { id: wait; interval: Math.max(1, tip.delay); onTriggered: tip.ripe = tip.open }
  z: 100
  visible: opacity > 0
  opacity: open && ripe && text !== "" ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: tip.opacity < 1 && tip.open && tip.ripe ? Style.duration(120) : 0; easing.type: Easing.OutCubic } }
  width: maxWidth > 0 ? Math.min(maxWidth, label.implicitWidth + Style.space(14)) : label.implicitWidth + Style.space(14)
  height: label.implicitHeight + Style.space(6)
  radius: lines > 1 ? Style.space(10) : height / 2
  color: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 1)
  border { width: 1; color: Commons.Color.popups.border }
  Plain {
    id: label
    objectName: "tipText"
    anchors.centerIn: parent
    width: tip.maxWidth > 0 ? Math.max(0, tip.width - Style.space(14)) : implicitWidth
    elide: tip.maxWidth > 0 ? Text.ElideRight : Text.ElideNone
    wrapMode: tip.lines > 1 ? Text.Wrap : Text.NoWrap
    maximumLineCount: tip.lines
    font.pixelSize: Style.font.bodySmall
    text: tip.text
  }
}
