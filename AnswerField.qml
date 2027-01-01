import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// The field for Damir's own words to a question, in the row of the card (IslandRow.qml) and in its drop (Drops.qml).
Field {
  id: own
  required property var otok
  required property var job  // the question
  property var to: job  // where the words go (a finished job talks to its chat)
  property var v: null  // several questions or answers (Service.view): Enter confirms this one
  property bool sending: false
  property bool typing: false
  lit: true
  TextInput {
    id: field
    anchors { fill: parent; leftMargin: Style.space(12); rightMargin: Style.space(12) }
    verticalAlignment: TextInput.AlignVCenter
    font.family: Style.font.family
    font.pixelSize: Style.font.bodySmall
    color: Commons.Color.popups.text
    selectionColor: Util.alpha(own.tint, 0.4)
    clip: true
    maximumLength: 2000
    readOnly: own.sending
    // Focus comes with the keyboard the island takes for typing.
    onVisibleChanged: { if (visible) { text = ""; forceActiveFocus() } }
    onActiveFocusChanged: own.otok.keyed = activeFocus
    onTextChanged: if (own.typing) own.otok.typed = text
    Keys.onReturnPressed: if (own.v) own.otok.ownWords(own.job, text); else own.otok.answer(own.to, text)
    Keys.onEnterPressed: if (own.v) own.otok.ownWords(own.job, text); else own.otok.answer(own.to, text)
    Keys.onEscapePressed: own.otok.leaveField(text)
    Plain {
      anchors.verticalCenter: parent.verticalCenter
      visible: field.text === ""
      font.pixelSize: Style.font.bodySmall
      color: Theme.sheer ? Theme.fg(0.55) : own.otok.dim(0.65)
      text: own.v ? "Odgovor, Enter potvrđuje, Esc odustaje" : "Odgovor, Enter šalje, Esc odustaje"
    }
  }
}
