import QtQuick
import qs.Commons
import qs.Commons as Commons

// A message to a bot's main chat: pick the bot, write, Enter.
Item {
  id: row
  required property var otok
  readonly property string bot: otok.toBot
  readonly property bool typing: otok.typingKey === otok.newKey
  readonly property string reply: otok.replies[otok.newKey] || ""
  readonly property bool sending: reply === "sending"
  readonly property bool failed: reply !== "" && !sending
  readonly property var forWhom: ({ Doktor: "Doktora", Dizajner: "Dizajnera", Pomocnik: "Pomoćnika", Pregled: "Pregled", Cistac: "Čistača" })
  height: Style.space(50) + (failed ? Style.space(18) : 0)

  Row {
    id: faces
    y: Style.space(12)
    spacing: Style.space(6)
    Repeater {
      model: row.otok.bots.slice(0, 5)
      Item {
        id: one
        required property var modelData
        readonly property bool picked: modelData.bot === row.bot
        width: Style.space(26); height: width
        Rectangle {
          anchors { fill: parent; margins: -Style.space(3) }
          visible: one.picked
          radius: Style.space(12)
          color: "transparent"
          border { width: Style.space(1.5); color: Commons.Color.accent }
        }
        Face {
          anchors.fill: parent
          cut: row.otok.capsule
          radius: Style.space(9)
          avatar: one.modelData.avatar
          sign: one.modelData.name.charAt(0)
          ink: Commons.Color.popups.text
          opacity: one.picked || pick.containsMouse ? 1 : 0.5
          Behavior on opacity { NumberAnimation { duration: Style.duration(140) } }
        }
        MouseArea { id: pick; anchors.fill: parent; hoverEnabled: true; enabled: !row.sending; cursorShape: Qt.PointingHandCursor; onClicked: row.otok.pickedBot = one.modelData.bot }
      }
    }
  }
  Field {
    anchors { left: faces.right; leftMargin: Style.space(12); right: parent.right }
    y: Style.space(10)
    lit: row.typing
    TextInput {
      id: field
      anchors { fill: parent; leftMargin: Style.space(12); rightMargin: Style.space(12) }
      verticalAlignment: TextInput.AlignVCenter
      font.family: Style.font.family
      font.pixelSize: Style.font.bodySmall
      color: Commons.Color.popups.text
      selectionColor: Util.alpha(Commons.Color.accent, 0.4)
      clip: true
      maximumLength: 2000
      readOnly: row.sending || !row.typing
      opacity: row.sending ? 0.5 : 1
      // What was not sent is still there when the overview opens again.
      Component.onCompleted: text = row.otok.draft
      onTextEdited: { row.otok.draft = text; row.otok.typed = text }
      onActiveFocusChanged: row.otok.keyed = activeFocus
      Keys.onReturnPressed: row.otok.sendNew()
      Keys.onEnterPressed: row.otok.sendNew()
      Keys.onEscapePressed: row.otok.leaveField(text)
      Connections {
        target: row
        function onTypingChanged() { field.focus = row.typing; if (row.typing) field.forceActiveFocus() }
      }
      Connections {
        target: row.otok
        function onDraftChanged() { if (field.text !== row.otok.draft) field.text = row.otok.draft }
      }
      Plain {
        width: parent.width
        anchors.verticalCenter: parent.verticalCenter
        visible: field.text === "" && !row.otok.sentNew
        font.pixelSize: Style.font.bodySmall
        color: row.otok.dim(0.65)
        text: "Poruka za " + (row.forWhom[row.bot] || row.bot) + (row.typing ? ", Enter šalje, Esc odustaje" : "")
      }
      // Sent: a check that draws itself, where "Poslano" stood (Damir, 12.12.2026.: less text).
      Ring { visible: field.text === "" && row.otok.sentNew; anchors.verticalCenter: parent.verticalCenter; kind: "done"; tint: Commons.Color.accent; live: visible }
    }
    MouseArea { anchors.fill: parent; enabled: !row.typing; cursorShape: Qt.IBeamCursor; onClicked: row.otok.startNew() }
  }
  // Sending: a turning ring at the end of the field.
  Ring { visible: row.sending; x: parent.width - width - Style.space(10); y: Style.space(10) + (Style.space(30) - height) / 2; kind: "start"; tint: Commons.Color.accent; live: visible }
  Plain {
    visible: row.failed
    anchors { bottom: parent.bottom; bottomMargin: Style.space(6) }
    width: parent.width
    font.pixelSize: Style.font.bodySmall
    color: row.otok.ink(Commons.Color.urgent)
    text: "Nije poslano: " + row.reply
  }
}
