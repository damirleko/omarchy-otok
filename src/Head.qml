import QtQuick
import qs.Commons
import "theme"
import "Buttons.js" as B

Item {
  id: head
  required property color soft
  property string text
  property string end
  property string sign
  property color tint: head.soft  // the color of the sign
  property real signSize: Style.space(16)  // of a sign of its own
  property string hue: ""  // the circle's ground and edge in the sign's color, as a Chip with a hue
  property bool off: false  // the sign of the list that is not shown: a grey circle
  property string shape: ""  // Amp's icon in place of the sign: "orb" or "cube"
  property var jobs: []  // the icon is the first one's
  property string iconName: ""
  // 1.75.0: the sign of PRs and of the day is a button that changes the view of its list; a part that has no such choice leaves it off.
  property bool button: false
  property string buttonName: ""
  property string tipWords: ""  // the words of the bubble when they are not the name and "klik mijenja prikaz"
  readonly property string tipText: tipWords !== "" ? tipWords : button ? text + " \u00B7 klik mijenja prikaz" : text
  property bool shut: false  // clicked: the bubble stays shut until the mouse has left
  signal clicked()
  // A part with a sign of its own has no title: the sign says what it is, and its words are in the tip and for the reader of the screen.
  readonly property bool signOnly: shape === "" && sign !== ""
  width: parent.width
  height: Style.space(26)
  Accessible.role: Accessible.Heading
  Accessible.name: text
  Glyph {
    id: signed
    objectName: "headSign"
    centered: head.signOnly
    midX: Style.space(B.SIZE) / 2
    width: head.signOnly ? implicitWidth : Style.space(20)
    font.pixelSize: head.signOnly ? head.signSize : Style.font.bodySmall
    text: head.sign
    color: head.signOnly ? head.tint : head.soft
    Accessible.ignored: true  // the Head says its name, the glyph is only a picture
    HoverHandler { id: headAim; enabled: head.signOnly }
    Tip {
      objectName: "headTip"
      open: (headAim.hovered || headButton.containsMouse) && !head.shut
      x: Style.space(B.SIZE + 4) - parent.x  // beside the circle
      y: (parent.height - height) / 2
      text: head.tipText
    }
  }
  // The sign's circle, as big as a round Chip.
  Rectangle {
    id: headCircle
    objectName: "prsHeadCircle"
    visible: head.button
    y: (parent.height - height) / 2
    width: Style.space(B.SIZE); height: width; radius: Theme.radius(width / 2)
    z: -1
    color: Theme.fill(head.hue !== "" ? Util.alpha(head.hue, headButton.containsMouse ? B.WASH_HOVER : B.WASH)
      : Theme.fg(headButton.containsMouse ? 0.16 : head.off ? B.GREY : 0.03))
    border.width: 1
    border.color: Theme.edge(head.hue !== "" ? Util.alpha(head.hue, B.EDGE) : Theme.stroke(head.off ? B.GREY_LINE : B.LINE), headButton.containsMouse, false, head.hue)
    scale: headButton.pressed ? 0.96 : 1
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  }
  MouseArea {
    id: headButton
    objectName: head.buttonName
    enabled: head.button
    anchors.fill: headCircle
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    Accessible.role: Accessible.Button
    Accessible.name: head.tipText
    Accessible.onPressAction: head.clicked()
    onContainsMouseChanged: if (!containsMouse) head.shut = false
    onClicked: { head.shut = true; head.clicked() }
  }
  AmpIcon {
    objectName: parent.iconName
    visible: parent.shape !== ""
    anchors.verticalCenter: signed.verticalCenter
    width: Style.space(13)
    shape: parent.shape || "orb"
    thread: parent.jobs.length ? parent.jobs[0].chat || "" : ""
  }
  Small { visible: !head.signOnly; anchors { left: signed.right; verticalCenter: parent.verticalCenter } text: parent.text; font.bold: true }
  Small { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: parent.end; color: head.soft }
}
