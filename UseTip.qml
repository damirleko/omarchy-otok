import QtQuick
import qs.Commons
import qs.Commons as Commons

// Who uses the microphone or camera, under its sign while the mouse is on it. It takes no clicks and moves nothing.
// Under the moon of Ne ometaj the same tip says it is on and how many notifications wait (4A).
Rectangle {
  id: tip
  required property var otok
  property string screenName
  readonly property bool quiet: otok.quietTipAt === screenName && otok.useTipAt !== screenName
  readonly property var apps: quiet ? [] : otok.film.users
  readonly property bool open: !otok.shown && (quiet || (otok.useTipAt === screenName && apps.length > 0))
  readonly property point spot: quiet ? otok.quietTipSpot : otok.useTipSpot
  visible: opacity > 0
  opacity: open ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  x: Math.max(Style.space(4), Math.min(parent.width - width - Style.space(4), spot.x - Style.space(2)))
  y: spot.y + Style.space(5)
  width: rows.width + Style.space(20)
  height: rows.height + Style.space(10)
  radius: Math.min(height / 2, Style.space(12))
  color: Qt.rgba(Commons.Color.popups.background.r, Commons.Color.popups.background.g, Commons.Color.popups.background.b, 1)
  border { width: 1; color: otok.edge }
  Column {
    id: rows
    anchors.centerIn: parent
    spacing: Style.space(3)
    Plain { objectName: "quietTip"; visible: tip.quiet; font.pixelSize: Style.font.bodySmall; text: tip.quiet ? tip.otok.quietText() : "" }
    Repeater {
      model: tip.apps
      Row {
        id: who
        required property var modelData
        spacing: Style.space(6)
        height: Style.space(16)
        UseMarks { height: parent.height; mic: who.modelData.mic; cam: who.modelData.cam; micColor: tip.otok.micColor; camColor: tip.otok.camColor }
        Plain { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.font.bodySmall; text: who.modelData.name }
        Plain { visible: who.modelData.at !== ""; anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.font.bodySmall; color: tip.otok.dim(0.74); text: "· " + who.modelData.at }
      }
    }
  }
}
