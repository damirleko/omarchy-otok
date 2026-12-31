import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Buttons.js" as B
import "Notes.js" as N

// A notification of the system on the island's card (sketches 1A, 2A, 5A; Damir, 14.12.2026.): the app's icon in the
// circle of a face, its name and when, the title in bold, the words in two lines, and the sender's buttons at once,
// as wide as each other with the number of their key. Several of one conversation are one card: their faces one
// over the other, "3 poruke", and "› Još 2" for the older ones. × closes it. After Ne ometaj it says what came.
Item {
  id: card
  required property var otok
  required property var group  // { key, urgent, sum, notes: newest first }
  property real inset: Style.space(16)
  readonly property var note: group && group.notes.length ? group.notes[0] : ({ app: "", summary: "", body: "", actions: [] })
  readonly property int count: group ? group.notes.length : 0
  readonly property bool sum: !!group && group.sum === true
  readonly property var buttons: sum ? [] : N.buttons(note)
  property bool older: false  // "› Još N" opened
  onGroupChanged: if (count < 2) older = false
  // The first face, from which the logo of a card that shrinks starts (Island.qml).
  readonly property Item firstFace: noteFaces.count ? noteFaces.itemAt(0) : null
  implicitHeight: column.implicitHeight + Style.space(28)
  height: implicitHeight
  Behavior on height { enabled: !Style.reduceMotion; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }

  // A card that stays (an urgent one) shows its time as it goes.
  property double now: Date.now()
  Timer { objectName: "noteClock"; interval: 10000; repeat: true; running: card.visible; onTriggered: card.now = Date.now() }
  function when(n) {
    var ms = Math.max(now, n.at) - n.at
    return ms < 60000 ? "sada" : otok.duration(ms)
  }

  // A click on the card is the sender's own click, or its window (no button says "Otvori" then).
  MouseArea {
    anchors.fill: parent
    cursorShape: Qt.PointingHandCursor
    onClicked: card.otok.noteMain(card.group)
  }

  Row {
    id: faces
    x: card.inset
    y: Style.space(16)
    spacing: -Style.space(12)
    Repeater {
      id: noteFaces
      model: card.sum ? card.group.notes.filter(function(n, i, all) { return all.findIndex(function(o) { return o.app === n.app }) === i }).slice(0, 3)
          : card.group.notes.slice(0, Math.min(3, card.count))
      Face {
        required property var modelData
        required property int index
        covered: index < noteFaces.count - 1 ? -faces.spacing : 0
        appIcon: modelData.icon || ""
        sign: "\u{F009A}"  // a bell, for one without an icon
        ink: card.otok.dim(0.7)
      }
    }
  }
  Column {
    id: column
    anchors { left: faces.right; leftMargin: Style.space(12); right: parent.right; rightMargin: card.inset }
    y: Style.space(14)
    spacing: Style.space(1)
    Plain {
      objectName: "noteFrom"
      width: parent.width - Style.space(34)  // clear of ×
      font.pixelSize: Style.font.bodySmall
      color: card.otok.dim(0.6)
      text: card.sum ? "Dok je bilo tiho" : (card.note.app || "Sustav") + " · " + (card.count > 1 ? N.messages(card.count) : card.when(card.note))
    }
    Plain {
      id: title
      objectName: "noteTitle"
      width: parent.width - Style.space(34)
      font.pixelSize: Style.font.body
      font.bold: true
      wrapMode: Text.Wrap
      maximumLineCount: 2
      text: card.sum ? N.notices(card.count) : card.note.summary || card.note.app || "Obavijest"
    }
    Plain {
      id: words
      objectName: "noteBody"
      visible: text !== ""
      width: parent.width
      font.pixelSize: Style.font.bodySmall
      color: card.otok.dim(0.85)
      wrapMode: Text.Wrap
      maximumLineCount: 2
      text: card.sum ? N.tally(card.group.notes) : card.note.body
    }
    // The older ones of the same conversation (2A): "› Još 2", the existing row for more.
    Item {
      objectName: "noteOlder"
      visible: !card.sum && card.count > 1
      width: parent.width
      height: visible ? Style.space(26) : 0
      Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(4)
        Plain { width: Style.space(16); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: card.otok.dim(0.6); text: card.older ? "\u{F0140}" : "\u{F0142}" }
        Plain { font.pixelSize: Style.font.bodySmall; color: card.otok.dim(0.6); text: card.older ? "Manje" : "Još " + (card.count - 1) }
      }
      MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.older = !card.older }
    }
    Repeater {
      model: card.older ? card.group.notes.slice(1, 6) : []
      Plain {
        required property var modelData
        width: column.width
        font.pixelSize: Style.font.bodySmall
        color: card.otok.dim(0.7)
        wrapMode: Text.Wrap
        maximumLineCount: 2
        text: modelData.body || modelData.summary
      }
    }
    Item { width: 1; height: Style.space(8) }
    // The sender's buttons side by side, as wide as each other; with none only "Otvori" (1A).
    Row {
      id: acts
      objectName: "noteButtons"
      width: parent.width
      spacing: Style.space(B.GAP)
      readonly property var list: card.sum ? [{ id: "", text: "Pogledaj" }] : card.buttons.length ? card.buttons : [{ id: "", text: "Otvori" }]
      Repeater {
        model: acts.list
        Chip {
          required property var modelData
          required property int index
          width: (acts.width - acts.spacing * (acts.list.length - 1)) / acts.list.length
          number: String(index + 1)
          text: modelData.text
          tint: card.group.urgent && index === 0 ? Theme.urgent : "transparent"
          glow: card.group.urgent && index === 0 ? 0.25 : 0
          onClicked: modelData.id ? card.otok.noteAct(card.group, modelData.id) : card.otok.noteMain(card.group)
        }
      }
    }
  }
  // × at the top right, and its word to the left of it while the mouse is on it.
  Chip {
    id: shut
    objectName: "noteClose"
    anchors { right: parent.right; rightMargin: Style.space(12); top: parent.top; topMargin: Style.space(12) }
    glyph: "\u{F0156}"
    onClicked: card.otok.noteClose(card.group)
  }
  Tip {
    open: shut.hovered
    anchors { right: shut.left; rightMargin: Style.space(6); verticalCenter: shut.verticalCenter }
    text: "Zatvori"
  }
}
