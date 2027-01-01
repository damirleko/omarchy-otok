import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Buttons.js" as B

// One offered answer: as wide as the card, all of them under each other; a long one takes more lines.
// A number before it (the key that picks it), a line about it
// under it, and a mark on the advised one (Damir, 7.12.2026.).
// Right after "Odgovori" that button widens into the first one and the others come under it.
Rectangle {
  id: answer
  property string text
  property string number: ""  // the key that picks it
  property int index: 0
  property string note: ""
  property bool best: false
  property bool picked: false
  property bool checkable: false  // one of several answers: a box instead of the number
  property bool checked: false
  property color tint
  property color filledInk: Theme.solid  // words on it when it is lit (Service.filledInk)
  property real from: width  // how wide the button was
  property bool arrives: false
  scale: mouse.pressed ? 0.98 : 1  // gives a little under the click, like Chip
  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
  property real come: 1
  readonly property real glow: picked ? 1 : index === 0 ? 1 - come : 0
  readonly property bool lit: picked || glow > 0.5
  signal clicked()
  height: Math.max(Style.space(B.SIZE), words.implicitHeight + Style.space(8))
  radius: Theme.radius(Style.space(B.SIZE) / 2)
  color: "transparent"
  opacity: (index === 0 ? 1 : come) * (enabled || picked ? 1 : 0.4)
  transform: Translate { y: answer.index === 0 ? 0 : -Style.space(8) * (1 - answer.come) }
  Component.onCompleted: if (arrives) { come = 0; arrive.start() }
  SequentialAnimation {
    id: arrive
    PauseAnimation { duration: Style.duration(50 * answer.index) }
    NumberAnimation { target: answer; property: "come"; to: 1; duration: Style.duration(280); easing.type: Easing.OutCubic }
  }
  Rectangle {
    objectName: "answerGround"
    width: answer.index === 0 ? answer.from + (answer.width - answer.from) * answer.come : answer.width
    height: parent.height
    radius: answer.radius
    color: Theme.fill(Qt.tint(Theme.fg(mouse.containsMouse ? 0.16 : 0.03), Util.alpha(answer.tint, answer.glow)))
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }  // like Chip
    readonly property bool chosen: answer.checked || answer.picked
    border.width: Theme.edgeWidth(1, chosen)
    border.color: Theme.edge(answer.checked ? Util.alpha(answer.tint, 0.8) : Theme.stroke(B.LINE), mouse.containsMouse, chosen)
  }
  Rectangle {
    x: Style.space(5)
    // Beside the title, however much is under it.
    y: words.y + (head.height - height) / 2
    width: Style.space(16)
    height: width
    radius: Theme.radius(answer.checkable ? Style.space(4) : width / 2)
    color: Theme.fill(answer.checked ? answer.tint : Util.alpha(words.ink, 0.12))
    border.width: Theme.wire ? 1 : 0
    border.color: Theme.edge("transparent", false, false, answer.checked ? answer.tint : "")
    opacity: answer.come
    Plain {
      anchors.centerIn: parent
      font.pixelSize: Style.font.caption
      font.bold: true
      color: answer.checked ? (Theme.wire ? answer.tint : answer.filledInk) : words.ink
      // The key that picks it, also when the keyboard is off; one of several shows a check when it is ticked, and its number only with the keyboard.
      text: answer.checkable ? (answer.checked ? "\u2713" : answer.number) : answer.number !== "" ? answer.number : String(answer.index + 1)
    }
  }
  Column {
    id: words
    readonly property color ink: answer.lit && !Theme.wire ? answer.filledInk : Commons.Color.popups.text
    x: Style.space(28)
    anchors.verticalCenter: parent.verticalCenter
    width: parent.width - x - Style.space(9)
    spacing: 0
    opacity: answer.come * answer.come
    Item {
      id: head
      width: parent.width
      height: Math.max(title.implicitHeight, mark.visible ? mark.height : 0)
      Plain {
        id: title
        objectName: "answerText"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - (mark.visible ? mark.width + Style.space(8) : 0)
        font.pixelSize: Style.font.bodySmall
        font.bold: answer.note !== ""
        color: words.ink
        wrapMode: Text.Wrap
        maximumLineCount: 8
        text: answer.text
      }
      Rectangle {
        id: mark
        visible: answer.best
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: advised.implicitWidth + Style.space(12)
        height: advised.implicitHeight
        radius: Theme.radius(height / 2)
        color: Theme.fill(Util.alpha(answer.lit ? words.ink : answer.tint, answer.lit ? 0.12 : 0.22))
        border.width: Theme.wire ? 1 : 0
        border.color: Theme.edge("transparent", false, false, answer.tint)
        // A star in the color of the question says it is the advised one (Damir, 12.12.2026.: less text).
        Plain { id: advised; anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.caption; color: answer.lit ? words.ink : Theme.ink(answer.tint); text: "\u{F04CE}"; Accessible.name: "Preporučeno" }
      }
    }
    Plain {
      visible: answer.note !== ""
      width: parent.width
      font.pixelSize: Style.font.caption
      color: words.ink
      opacity: 0.9  // small letters on glass: at 0.82 they read badly (Dizajner 9.12.2026.)
      wrapMode: Text.Wrap
      maximumLineCount: 20
      text: answer.note
    }
  }
  MouseArea { id: mouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: answer.clicked() }
}
