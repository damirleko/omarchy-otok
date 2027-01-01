import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// The recording and the reminders in the open island, each with the button that ends it.
Column {
  id: root
  required property var otok
  readonly property var live: otok.film
  readonly property int most: 3
  property real inset: Style.space(9)
  component Line: Item {
    id: line
    property string title
    property string text
    property string glyph  // the sign on its button; the button's words are its tip
    property string button
    property bool strong: false
    default property alias sign: box.data
    signal clicked()
    width: root.width
    z: end.hovered ? 10 : 0  // the tip of its button under it, over the next row
    height: Math.max(Style.space(48), words.implicitHeight + Style.space(18))  // a long reminder takes a second line
    Rectangle { id: box; x: root.inset; anchors.verticalCenter: parent.verticalCenter; width: Style.space(30); height: width; radius: Theme.radius(Style.space(9)); color: Theme.fill(Theme.fg(0.1)); border.width: Theme.edgeWidth(0, false); border.color: Theme.edge("transparent", false, false) }
    Column {
      id: words
      anchors { left: box.right; leftMargin: Style.space(11); right: end.left; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
      spacing: Style.space(1)
      Plain { width: parent.width; font.pixelSize: Style.font.body; font.bold: true; wrapMode: Text.Wrap; maximumLineCount: 2; text: line.title }
      Plain { visible: line.text !== ""; width: parent.width; font.pixelSize: Style.font.bodySmall; color: root.otok.dim(0.72); text: line.text }
    }
    Chip { id: end; anchors { right: parent.right; rightMargin: root.inset; verticalCenter: parent.verticalCenter } glyph: line.glyph; tip: line.button; tipRight: true; tipBelow: true; tint: Theme.urgent; glow: line.strong ? 1 : 0; ink: !line.strong ? Commons.Color.popups.text : root.otok.filledInk; onClicked: line.clicked() }
  }
  Line {
    visible: root.live.rec > 0
    title: root.live.recTime  // a red dot that beats and the time it has run; "Snima se ekran" is not needed
    glyph: "\u{F04DB}"
    button: "Zaustavi"
    strong: true
    onClicked: root.otok.stopFilm()
    Beat { id: pulse; beating: root.live.rec > 0 && root.visible }
    Rectangle { anchors.centerIn: parent; width: Style.space(12); height: width; radius: Theme.dot(width); color: Theme.urgent; opacity: 1 - 0.6 * pulse.value; scale: 1 + 0.2 * pulse.value }
  }
  Repeater {
    model: root.live.reminders.slice(0, root.most)
    Line {
      required property var modelData
      title: modelData.label
      text: Qt.formatTime(new Date(modelData.at), "HH:mm")  // how long is left shows the ring
      glyph: "\u{F0156}"
      button: "Obriši"
      onClicked: root.otok.dropReminder(modelData)
      Gauge { anchors.centerIn: parent; tint: Theme.accent; pct: root.live.part(modelData) }
    }
  }
  Plain {
    visible: root.live.reminders.length > root.most
    width: parent.width; height: Style.space(22)
    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
    font.pixelSize: Style.font.bodySmall; color: root.otok.dim(0.6)
    text: "+" + (root.live.reminders.length - root.most)
  }
}
