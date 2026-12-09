import QtQuick
import qs.Commons
import qs.Commons as Commons

// The recording and the reminders in the open island, each with the button that ends it.
Column {
  id: root
  required property var otok
  readonly property var live: otok.film
  readonly property int most: 3
  property real inset: Style.space(9)
  // Whole minutes up, as the capsule by the clock counts (Live.until): 2 min 30 s is "3 min" in both.
  function up(ms) { return ms < 60000 ? Math.max(1000, Math.ceil(ms / 1000) * 1000) : Math.ceil(ms / 60000) * 60000 }
  component Line: Item {
    id: line
    property string title
    property string text
    property string button
    property bool strong: false
    default property alias sign: box.data
    signal clicked()
    width: root.width
    height: Math.max(Style.space(48), words.implicitHeight + Style.space(18))  // a long reminder takes a second line
    Rectangle { id: box; x: root.inset; anchors.verticalCenter: parent.verticalCenter; width: Style.space(30); height: width; radius: Style.space(9); color: Util.alpha(Commons.Color.popups.text, 0.1) }
    Column {
      id: words
      anchors { left: box.right; leftMargin: Style.space(11); right: end.left; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
      spacing: Style.space(1)
      Plain { width: parent.width; font.pixelSize: Style.font.body; font.bold: true; wrapMode: Text.Wrap; maximumLineCount: 2; text: line.title }
      Plain { width: parent.width; font.pixelSize: Style.font.bodySmall; color: root.otok.dim(0.72); text: line.text }
    }
    Chip { id: end; anchors { right: parent.right; rightMargin: root.inset; verticalCenter: parent.verticalCenter } width: Math.max(fit, Style.space(76)); text: line.button; tint: Commons.Color.urgent; glow: line.strong ? 1 : 0; ink: !line.strong ? Commons.Color.popups.text : root.otok.filledInk; onClicked: line.clicked() }
  }
  Line {
    visible: root.live.rec > 0
    title: "Snima se ekran"
    text: root.live.recTime
    button: "Zaustavi"
    strong: true
    onClicked: root.otok.stopFilm()
    Rectangle { anchors.centerIn: parent; width: Style.space(12); height: width; radius: width / 2; color: Commons.Color.urgent }
  }
  Repeater {
    model: root.live.reminders.slice(0, root.most)
    Line {
      required property var modelData
      title: modelData.label
      text: "još " + root.otok.duration(root.up(modelData.at - root.live.now)) + ", u " + Qt.formatTime(new Date(modelData.at), "HH:mm")
      button: "Obriši"
      onClicked: root.otok.dropReminder(modelData)
      Gauge { anchors.centerIn: parent; tint: Commons.Color.accent; pct: root.live.part(modelData) }
    }
  }
  Plain {
    visible: root.live.reminders.length > root.most
    width: parent.width; height: Style.space(22)
    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
    font.pixelSize: Style.font.bodySmall; color: root.otok.dim(0.6)
    text: "još " + (root.live.reminders.length - root.most)
  }
}
