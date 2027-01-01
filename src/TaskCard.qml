import QtQuick
import Quickshell.Widgets
import qs.Commons
import "theme"
import "Buttons.js" as B

// One of Linear's tasks as a card (1.80.0; not LinearCard.qml, which is the card of its news), made like PrCard: small (1.92.0: the importance as a coloured edge, the state over the identifier
// of the task, the title in up to two lines; 1.96.0: the sign of the pull request beside the state) and big (the identifier, the importance, the title, the state and the round button with Linear's mark); the view of rows is TaskRow (1.81.0).
// No words on it: the signs of Linear and of the PRs say them, and the bubble has the whole title and the meanings.
TaskBase {
  id: lc
  cut: titleMeasure.truncated
  readonly property real titleX: big ? Style.space(12) : Math.max(Style.space(50), Style.space(10 + 4) + lc.overview.boldIdentRoom)  // one x for all the small cards
  readonly property real titleW: big ? width - Style.space(24) : width - titleX - Style.space(8) - (lv.undo !== "" ? Style.space(24) : 0)
  objectName: !detail ? (big ? "linearBig" : under ? "underTask" : "linearCard") : lc.overview.detailOn ? "linearDetail" : "linearClosing"
  tipInside: big
  lit: branchButton.hovered
  readonly property real textPart: detail ? lc.overview.detailText : 1
  readonly property var dv: detail && lc.overview.otok.linearDetails ? lc.overview.otok.linearDetails[ident] || null : null
  readonly property var pics: dv ? dv.pics : []
  property int picAt: -1  // the picture shown over the card; -1: none
  onPicsChanged: if (picAt >= pics.length) picAt = -1  // fewer pictures after a new reading: back to the details
  CutMeasure { id: titleMeasure; of: titleText }
  PickSign { overview: lc.overview;  // the importance: the left edge of a small card, the sign at the top right of the big one
    objectName: "linearPrio"
    task: lc.modelData; host: lc; field: "priority"; lv: lc.lv; alignRight: lc.big
    edge: !lc.big
    size: Style.space(lc.big ? 20 : 24)
    x: lc.big ? lc.width - Style.space(12) - width : 0
    y: lc.big ? Style.space(11) : (lc.height - height) / 2
  }
  Plain {
    objectName: "linearId"
    visible: lc.big
    x: Style.space(lc.detail ? 44 : 12)
    y: Style.space(21) - height / 2  // the middle of the importance sign (11 + 20 / 2)
    width: lc.width - Style.space(24) - Style.space(30)
    font.pixelSize: Style.space(15)
    font.bold: true
    color: lc.overview.soft
    text: lc.ident
  }
  Plain {
    id: titleText
    objectName: "linearTitle"
    x: lc.titleX
    y: lc.big ? Style.space(39) : (lc.height - height) / 2
    width: lc.titleW
    font.pixelSize: Style.font.body
    font.bold: lc.big
    wrapMode: lc.detail ? Text.NoWrap : Text.Wrap
    maximumLineCount: lc.detail ? 1 : lc.big ? Math.max(1, Math.min(4, Math.floor((lc.height - y - Style.space(44)) / Math.max(1, Math.ceil(lc.overview.bodyBold.height))))) : 2
    text: lc.title
  }
  PickSign {  // a small card: the state and the pull request at the top of its left column, the identifier under them
    id: smallState
    overview: lc.overview
    objectName: "linearState"
    visible: !lc.big
    task: lc.modelData; host: lc; field: "state"; lv: lc.lv; size: Style.space(12)
    x: Style.space(10)
    y: Math.max(0, (lc.height - size - Style.space(2) - numText.height) / 2)
  }
  Plain {
    id: numText
    objectName: "linearNum"
    visible: !lc.big
    x: Style.space(10)
    y: Math.max(0, (lc.height - Style.space(12) - Style.space(2) - height) / 2) + Style.space(14)
    font.pixelSize: Style.font.caption
    font.bold: true
    color: lc.overview.soft
    elide: Text.ElideNone
    text: lc.ident
  }
  Plain {
    objectName: "linearPr"
    visible: !lc.big && lc.prSign !== ""
    x: Style.space(28)
    y: smallState.y + (smallState.height - height) / 2
    text: lc.prSign
    font.pixelSize: Style.space(12)
    color: lc.prInk
    elide: Text.ElideNone
  }
  PickSign { overview: lc.overview;  // the big card: the state at the bottom left; it and the PR sign are level with the round button's middle
    objectName: "linearState"
    visible: lc.big
    opacity: lc.textPart
    task: lc.modelData; host: lc; field: "state"; lv: lc.lv; above: true
    size: Style.space(19)
    x: Style.space(12)
    y: lc.height - Style.space(10) - (Style.space(B.SIZE) + height) / 2
  }
  Plain {
    objectName: "linearPrBig"
    visible: lc.big && lc.prSign !== ""
    opacity: lc.textPart
    x: Style.space(12) + Style.space(28)
    y: lc.height - Style.space(10) - (Style.space(B.SIZE) + height) / 2
    text: lc.prSign
    font.pixelSize: Style.space(18)
    color: lc.prInk
    elide: Text.ElideNone
  }
  Loader {  // only an open card has these: a list of a hundred tasks would build them for nothing
    anchors.fill: parent
    active: lc.detail
    sourceComponent: Item {
      Row {  // how many comments, left of the importance
        objectName: "linearComments"
        visible: lc.detail && !!lc.dv && lc.dv.comments > 0
        opacity: lc.textPart
        x: lc.width - Style.space(12) - Style.space(20) - Style.space(12) - width
        y: Style.space(21) - height / 2  // on one line with the identifier and the importance
        spacing: Style.space(4)
        Plain { text: "\u{F017A}"; font.pixelSize: Style.space(15); color: lc.overview.linearInk.card; elide: Text.ElideNone }
        Plain { objectName: "linearCommentsN"; text: lc.dv ? lc.dv.comments + (lc.dv.more ? "+" : "") : ""; font.pixelSize: Style.font.bodySmall; font.bold: true; color: lc.overview.soft; elide: Text.ElideNone }
      }
      Flickable {  // the description, in plain words: as many lines as there is room for, the rest on the wheel
        id: descFlick
        objectName: "linearDesc"
        visible: lc.detail
        opacity: lc.textPart
        x: Style.space(12)
        y: titleText.y + titleText.height + Style.space(6)
        width: lc.width - Style.space(30)
        height: Math.max(0, lc.height - Style.space(10) - Style.space(30) - Style.space(6) - y)
        clip: true
        contentHeight: descText.height
        boundsBehavior: Flickable.StopAtBounds
        Plain {
          id: descText
          objectName: "linearDescText"
          width: descFlick.width
          wrapMode: Text.Wrap
          maximumLineCount: 400
          font.pixelSize: Style.font.bodySmall
          color: lc.overview.soft
          text: !lc.dv || (lc.dv.busy && lc.dv.desc === "") ? "\u2026" : lc.dv.desc !== "" ? lc.dv.desc
            : lc.dv.why ? "Opis se ne da pročitati" : "Bez opisa"
        }
      }
      Rectangle {  // where the wheel is in the description
        objectName: "linearDescBar"
        visible: lc.detail && descFlick.contentHeight > descFlick.height + 1
        opacity: lc.textPart
        x: lc.width - Style.space(8)
        width: Style.space(3); radius: Theme.radius(width / 2)
        height: Math.max(Style.space(8), descFlick.height * descFlick.height / Math.max(1, descFlick.contentHeight))
        y: descFlick.y + (descFlick.height - height) * descFlick.contentY / Math.max(1, descFlick.contentHeight - descFlick.height)
        color: Theme.fg(0.4)
      }
      Row {  // the pictures of the description: three, then "+N"
        objectName: "linearPics"
        visible: lc.detail && lc.pics.length > 0 && lc.picAt < 0
        opacity: lc.textPart
        x: Style.space(12) + Style.space(30) + (lc.prSign !== "" ? Style.space(26) : 0)
        y: lc.height - Style.space(10) - Style.space(30)
        spacing: Style.space(6)
        Repeater {
          model: lc.detail ? lc.pics.slice(0, 3) : []
          ClippingRectangle {
            id: thumb
            required property string modelData
            required property int index
            objectName: "linearPic"
            width: Style.space(54); height: Style.space(30)
            radius: Theme.radius(Style.space(6))
            color: Theme.fg(0.08)
            border.width: Theme.edgeWidth(thumbMouse.containsMouse ? 2 : 1, false)
            border.color: Theme.edge(thumbMouse.containsMouse ? lc.overview.linearInk.card : Theme.stroke(0.18), thumbMouse.containsMouse, false)
            Image { anchors.fill: parent; source: "file://" + thumb.modelData; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: Style.space(108) }
            MouseArea { id: thumbMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lc.picAt = thumb.index }
          }
        }
        Rectangle {
          objectName: "linearPicsMore"
          visible: lc.pics.length > 3
          width: Style.space(30); height: Style.space(30); radius: Theme.radius(Style.space(6))
          color: Theme.fill(Theme.fg(moreMouse.containsMouse ? 0.14 : 0.08))
          border.width: 1; border.color: Theme.edge(Theme.stroke(0.14), moreMouse.containsMouse, false)
          Plain { anchors.centerIn: parent; text: "+" + (lc.pics.length - 3); font.pixelSize: Style.font.caption; font.bold: true; color: lc.overview.soft; elide: Text.ElideNone }
          MouseArea { id: moreMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lc.picAt = 3 }
        }
      }
    }
  }
  Chip {  // 1.85.0: copies the task's Linear branch name (wl-copy; nothing in demo)
    id: branchButton
    objectName: "linearBranchButton"
    visible: lc.big && lc.branch !== ""
    opacity: lc.textPart
    x: lc.width - Style.space(10) - Style.space(B.SIZE) - Style.space(8) - width
    y: lc.height - Style.space(10) - height
    glyph: "\u{F062C}"
    tip: "Kopiraj granu"
    bubble: false
    readonly property bool tipLeftOf: true
    Accessible.name: "Kopiraj granu " + lc.branch
    onHoveredChanged: { if (hovered && lc.overview.branchToastOn) return; lc.overview.tipHover(branchButton, branchButton.tip) }
    Component.onDestruction: lc.overview.tipOff(branchButton)
    onClicked: lc.overview.copyTaskBranch(lc.branch, branchButton)
  }
  LinearButton { otok: lc.overview.otok;  // the round button of the big card: the task opens in Linear
    objectName: "linearOpenButton"
    visible: lc.big
    opacity: lc.textPart
    x: lc.width - Style.space(10) - width
    y: lc.height - Style.space(10) - height
    task: lc.modelData
  }
  UndoButton { otok: lc.overview.otok; tips: lc.overview;  // for 6 s after a change: the big card has it beside the round button, a small one at its right edge
    visible: lc.lv.undo !== ""
    opacity: lc.textPart
    task: lc.modelData; field: lc.lv.undo
    size: Style.space(lc.big ? 24 : 20)
    x: lc.big ? lc.width - Style.space(10) - Style.space(B.SIZE) - Style.space(8) - (branchButton.visible ? branchButton.width + Style.space(8) : 0) - width : lc.width - Style.space(8) - width
    y: lc.big ? lc.height - Style.space(10) - Style.space(B.SIZE) + (Style.space(B.SIZE) - height) / 2 : (lc.height - height) / 2
  }
  Loader {  // over everything else: back, the guard of the way there and the picture
    anchors.fill: parent
    active: lc.detail
    sourceComponent: Item {
      Chip {  // 1.83.0: back to the list
        objectName: "linearBack"
        visible: lc.detail
        z: lc.textPart < 1 ? 1 : 0  // over the guard below: it works in the middle of the way too
        x: Style.space(10); y: Style.space(7)
        glyph: "\u{F0141}"; tip: "Natrag"; tipLeft: true; tipBelow: true
        onClicked: lc.overview.otok.linearDetailClose()
      }
      MouseArea {  // 1.99.0: while the details grow, a second click of a double one must not land on a button that is not seen yet
        objectName: "linearGuard"
        anchors.fill: parent
        visible: lc.detail && lc.textPart < 1
      }
      Rectangle {  // 1.83.0: one picture over the whole card; ‹ › go through them, the top ‹ back to the details
        objectName: "linearPicView"
        visible: lc.detail && lc.picAt >= 0 && lc.picAt < lc.pics.length
        anchors.fill: parent
        radius: lc.round
        color: Qt.darker(Theme.ground, 1.4)
        border.width: 1
        border.color: Theme.stroke(0.12)
        MouseArea { anchors.fill: parent; hoverEnabled: true }  // nothing under it takes a click
        Image {
          objectName: "linearPicImage"
          x: Style.space(46); y: Style.space(10)
          width: parent.width - Style.space(92); height: parent.height - Style.space(20)
          source: parent.visible ? "file://" + lc.pics[lc.picAt] : ""
          fillMode: Image.PreserveAspectFit
          asynchronous: true
        }
        Chip { objectName: "linearPicBack"; x: Style.space(10); y: Style.space(7); glyph: "\u{F0141}"; tip: "Natrag"; tipLeft: true; tipBelow: true; onClicked: lc.picAt = -1 }
        Chip { objectName: "linearPicPrev"; visible: lc.pics.length > 1; x: Style.space(10); y: (parent.height - height) / 2; glyph: "\u{F0141}"; tip: "Prethodna"; tipLeft: true
          onClicked: lc.picAt = (lc.picAt + lc.pics.length - 1) % lc.pics.length }
        Chip { objectName: "linearPicNext"; visible: lc.pics.length > 1; x: parent.width - Style.space(10) - width; y: (parent.height - height) / 2; glyph: "\u{F0142}"; tip: "Sljedeća"; tipRight: true
          onClicked: lc.picAt = (lc.picAt + 1) % lc.pics.length }
        Plain { objectName: "linearPicCount"; x: parent.width - Style.space(10) - width; y: parent.height - Style.space(12) - height; text: (lc.picAt + 1) + "/" + lc.pics.length
          font.pixelSize: Style.font.caption; font.bold: true; color: lc.overview.soft; elide: Text.ElideNone }
      }
    }
  }
}
