import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Doing.js" as D

// The small parts the looks of the card the mouse opens share (1.127.0): CardParts.Song, .Pin, .Arrow, .Load and .Bubble.
// `card` is the look (CardLook.qml).
QtObject {
  // The cover of the song and its words; `words` wide, `gap` from the cover.
  component Song: Item {
    id: song
    required property var card
    property real words: 0
    property real gap: Style.space(10)
    width: cover.width
    height: cover.height
    ClippingRectangle {
      id: cover
      width: Style.space(28); height: width
      radius: Theme.radius(Style.space(7))
      color: Theme.fg(0.12)
      Image { anchors.fill: parent; source: song.card.song ? song.card.song.art : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true }
      Plain { anchors.centerIn: parent; visible: !song.card.song || !song.card.song.art; text: "\u{F075A}"; color: Theme.fg(0.7) }
    }
    Column {
      anchors { left: cover.right; leftMargin: song.gap; verticalCenter: cover.verticalCenter }
      width: song.words
      Plain { objectName: "runSong"; width: parent.width; font.pixelSize: Style.font.bodySmall; font.bold: true; text: song.card.song ? song.card.song.title : "" }
      Plain { width: parent.width; visible: text !== ""; font.pixelSize: Style.font.caption; color: song.card.otok.dim(0.6); text: song.card.song ? song.card.song.artist : "" }
    }
  }

  // Under the mouse (`here`) a job can be held by the clock; a held one keeps its pin.
  component Pin: Item {
    id: pin
    required property var card
    required property var job
    required property bool here
    property bool over: false  // its words stand over it, not beside it
    signal clicked()
    objectName: "runPin"
    readonly property bool on: !!job && card.otok.pinKey === job.key
    visible: !!job
    width: Style.space(22); height: width
    opacity: on || here ? 1 : 0
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; color: pin.on ? Theme.accent : Commons.Color.popups.text; text: pin.on ? "\u{F0403}" : "\u{F0931}" }
    MouseArea {
      id: pinArea
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: pin.clicked()
    }
    Tip {
      id: words
      open: pinArea.containsMouse
      text: pin.on ? "Otkvači" : "Prikvači uz sat"
      states: [
        State { when: !pin.over; AnchorChanges { target: words; anchors.left: pin.right; anchors.verticalCenter: pin.verticalCenter } PropertyChanges { words.anchors.leftMargin: Style.space(4) } },
        State { when: pin.over; AnchorChanges { target: words; anchors.right: pin.right; anchors.bottom: pin.top } }
      ]
    }
  }

  // The way there: a click opens it.
  component Arrow: Item {
    id: arrow
    required property color tone
    readonly property alias hovered: press.containsMouse
    signal clicked()
    width: Style.space(22); height: width
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; color: arrow.tone; text: "\u{F0054}" }
    MouseArea {
      id: press
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: arrow.clicked()
    }
  }

  // How full the conversation of a job is, yellow from 80 % (1.72.0).
  component Load: Plain {
    required property var card
    property var job: null
    objectName: "runLoad"
    readonly property int full: D.isClaude(job) ? D.loadOf(job) : 0
    visible: full > 0
    elide: Text.ElideNone
    font.pixelSize: Style.font.caption
    font.bold: true
    color: card.otok.ink(Theme.warning)
    text: full + " %"
  }

  // The bubble of the thing under the mouse: all of its name, what goes on and what the job said last. It only shows: it takes
  // no mouse, so what it covers is picked and clicked as if it were not there. The look says where it stands and when.
  component Bubble: Rectangle {
    id: tip
    required property var card
    objectName: "runTip"
    readonly property var it: card.picked === "" ? null : card.find(card.picked)
    readonly property bool ofPr: !!it && !!it.pr && it.pr.key === card.picked
    z: 2
    height: bubble.implicitHeight + Style.space(20)
    radius: Theme.radius(Style.space(12))
    color: Theme.solid
    border { width: 1; color: it ? card.alpha(card.colorOf(it), 0.6) : "transparent" }
    Column {
      id: bubble
      x: Style.space(14); y: Style.space(10)
      width: tip.width - 2 * x
      spacing: Style.space(3)
      Plain {
        objectName: "runTipTitle"
        width: parent.width
        wrapMode: Text.Wrap
        maximumLineCount: 3
        font.pixelSize: Style.font.bodySmall
        font.bold: true
        text: !tip.it ? "" : tip.ofPr ? "PR #" + tip.it.pr.number : tip.it.title
      }
      Plain {
        width: parent.width
        visible: text !== ""
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: Style.font.body
        font.bold: true
        color: tip.it ? tip.card.colorOf(tip.it) : Commons.Color.popups.text
        text: !tip.it ? "" : tip.ofPr ? tip.it.pr.title : tip.it.steps ? String(tip.it.steps.text || "") : ""
      }
      Plain {
        objectName: "runTipSaid"
        width: parent.width
        visible: text !== ""
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: Style.font.caption
        color: tip.card.otok.dim(0.6)
        text: !tip.it || tip.ofPr ? "" : tip.it.said
      }
      Plain {
        objectName: "runTipMeta"
        width: parent.width
        visible: text !== ""
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: Style.font.caption
        color: tip.card.otok.dim(0.75)
        text: {
          var it = tip.it
          if (!it) return ""
          if (tip.ofPr || !it.job) return tip.card.checkWords(it.pr)
          return [it.steps ? it.steps.n + "/" + it.steps.of : "", it.testing ? "testira" : tip.card.verb(it.doing), tip.card.spent(it.since),
            it.agents ? "podagenti " + it.agents.done + "/" + it.agents.n : ""].filter(Boolean).join(" · ")
        }
      }
    }
  }
}
