import QtQuick
import qs.Commons
import qs.Commons as Commons
import "LinearInk.js" as LI

// The card of Linear's news (1.80.0, sketch 14): a new task of Damir's, a comment on his task, or several of them at once.
// One new task: the author's circle with a plus, the identifier, the title, the sign of its importance and state, the round buttons x and Kreni
// (only for the teams H and MUL). One comment: the author's circle with a bubble, the identifier, up to two lines of it, x. Several (nobody looked
// at the earlier ones): the circle of the newest author with how many there are, up to three lines (importance and title), newest first, x for all.
// Words other than the identifier, the title and the comment are only in the bubble under the mouse. Everything somebody else wrote is plain text.
// Service.qml has what the buttons do (openLinear, linearDismiss, linearDismissAll, linearGo); the line along the edge and the wash are the row's (IslandRow.qml).
Item {
  id: card
  property var otok: null
  property var jobs: []
  property real inset: Style.space(16)
  property bool live: true  // on screen, so it may move
  readonly property var job: jobs.length ? jobs[0] : ({})
  readonly property bool many: jobs.length > 1
  readonly property bool comment: !many && job.kind === "linearcomment"
  readonly property int most: 3
  readonly property real face: Style.space(48)
  readonly property real textX: inset + face + Style.space(13)
  readonly property real button: Style.space(36)
  readonly property bool goable: !many && !comment && !!otok && !!otok.linearGoable && otok.linearGoable(taskOf(job))
  readonly property var lineRows: jobs.slice(0, most).map(function(j) { return { id: j.key, job: j } })
  function taskOf(j) { return { id: j.ident, number: j.number, title: j.title, url: j.url, team: j.team, state: j.state, stateName: j.stateName, priority: j.priority } }
  function prioWord(p) { return ["Bez važnosti", "Hitno", "Visoka važnost", "Srednja važnost", "Niska važnost"][Math.max(0, Math.min(4, p || 0))] }
  function signWords(j) { return [prioWord(j.priority), String(j.stateName || "")].filter(function(t) { return t !== "" }).join(" \u00B7 ") }
  function dismiss() { if (many) otok.linearDismissAll(); else otok.linearDismiss(job) }

  // The motion: once as the card comes, and never again (none at all with Style.reduceMotion).
  property real reveal: 1  // the bars of the importance, one after the other
  property real glow: 0  // the ring of an urgent task
  property bool settled: false  // the card has been drawn once: what comes now comes into it
  readonly property bool moving: intro.running
  property bool played: false
  function play() {
    if (played || !live || Style.reduceMotion) return
    played = true
    reveal = 0
    intro.start()
  }
  onLiveChanged: play()
  Component.onCompleted: {
    play()
    Qt.callLater(function() { card.settled = true })
  }
  ParallelAnimation {
    id: intro
    SequentialAnimation {
      NumberAnimation { target: circle; property: "badgeScale"; from: 0.4; to: 1.25; duration: Style.duration(150); easing.type: Easing.OutCubic }
      NumberAnimation { target: circle; property: "badgeScale"; to: 1; duration: Style.duration(180); easing.type: Easing.OutBack }
    }
    SequentialAnimation {
      PauseAnimation { duration: Style.duration(120) }
      NumberAnimation { target: card; property: "reveal"; from: 0; to: 1; duration: Style.duration(380); easing.type: Easing.OutCubic }
      NumberAnimation { target: card; property: "glow"; from: 0; to: 1; duration: Style.duration(640); easing.type: Easing.OutCubic }
    }
  }
  // The number turns once when it changes (not when it first comes).
  readonly property int count: jobs.length
  onCountChanged: if (settled && many && !Style.reduceMotion) spin.restart()
  NumberAnimation { id: spin; target: circle; property: "badgeSpin"; from: 0; to: 360; duration: Style.duration(420); easing.type: Easing.OutCubic }

  height: many ? Math.max(face, lines.height) + Style.space(28) : footer.visible ? footer.y + button + Style.space(14) : Math.max(face, texts.implicitHeight) + Style.space(28)

  component Round: Rectangle {
    id: btn
    property string glyph
    property string words
    property color ground: Util.alpha(Commons.Color.popups.text, 0.12)
    property color over: Util.alpha(Commons.Color.popups.text, 0.22)
    property color ink: Commons.Color.popups.text
    property alias area: mouse
    signal clicked()
    width: card.button; height: width; radius: width / 2
    color: mouse.containsMouse ? over : ground
    scale: mouse.pressed ? 0.94 : 1
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    Accessible.role: Accessible.Button
    Accessible.name: words
    Accessible.onPressAction: btn.clicked()
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.space(18); color: btn.ink; text: btn.glyph }
    MouseArea {
      id: mouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: btn.clicked()
    }
    Tip { open: mouse.containsMouse; anchors { right: parent.right; bottom: parent.top; bottomMargin: Style.space(6) } text: btn.words }
  }

  // The whole card of one event opens its task (under the buttons, so they take their own clicks).
  MouseArea {
    id: whole
    objectName: "linearOpen"
    anchors.fill: parent
    enabled: !card.many
    hoverEnabled: true
    cursorShape: card.many ? Qt.ArrowCursor : Qt.PointingHandCursor
    onClicked: card.otok.openLinear(card.job)
    Accessible.role: Accessible.Button
    Accessible.name: card.job.ident ? card.job.ident + " " + card.job.title : ""
    Accessible.onPressAction: card.otok.openLinear(card.job)
  }
  // The whole title, when the card cuts it.
  Tip {
    open: whole.containsMouse && titleText.truncated && !card.comment
    x: card.textX; y: texts.y + texts.height + Style.space(4)
    maxWidth: card.width - card.textX - card.inset
    lines: 3
    text: String(card.job.title || "")
  }

  KarloFace {
    id: circle
    objectName: "linearFace"
    x: card.inset
    y: card.many ? Math.round((card.height - height) / 2) : Style.space(14)
    otok: card.otok
    job: card.job
    initials: String(card.job.initials || "")
    badgeText: card.many ? String(card.jobs.length) : ""
  }

  TextMetrics { id: letter; font: titleText.font; text: "0" }
  // One event: the identifier, and the title or the comment.
  Column {
    id: texts
    visible: !card.many
    x: card.textX; y: Style.space(14)
    width: card.width - x - card.inset - (card.comment ? card.button + Style.space(10) : 0)
    spacing: Style.space(2)
    Plain { objectName: "linearIdent"; width: parent.width; font.pixelSize: Style.font.body; font.bold: true; text: String(card.job.ident || "") }
    Plain {
      id: titleText
      objectName: card.comment ? "linearText" : "linearTitle"
      // A comment is a little narrower than a whole number of letters: at exactly that width Qt drops the last word and draws no "…".
      width: card.comment ? Math.floor(parent.width / Math.max(1, letter.advanceWidth)) * letter.advanceWidth - 1 : parent.width
      font.pixelSize: Style.font.body
      color: card.otok ? card.otok.dim(0.9) : Commons.Color.popups.text
      wrapMode: card.comment ? Text.Wrap : Text.NoWrap
      maximumLineCount: card.comment ? 2 : 1
      text: card.comment ? String(card.job.text || "") : String(card.job.title || "")
    }
  }

  // A new task: its importance and state on the left, x and Kreni on the right.
  Item {
    id: footer
    objectName: "linearFooter"
    visible: !card.many && !card.comment
    x: card.textX; y: Style.space(14) + Math.max(card.face, texts.implicitHeight) + Style.space(12)
    width: card.width - x - card.inset; height: card.button
    Row {
      id: signs
      spacing: Style.space(13)
      anchors.verticalCenter: parent.verticalCenter
      LinearSign { objectName: "linearPrio"; kind: "prio"; level: Number(card.job.priority) || 0; size: Style.space(22); reveal: card.reveal; glow: card.glow }
      LinearSign { objectName: "linearState"; kind: "state"; stateType: String(card.job.state || ""); size: Style.space(22) }
    }
    MouseArea { id: signHover; anchors { left: signs.left; right: signs.right; top: parent.top; bottom: parent.bottom } hoverEnabled: true; acceptedButtons: Qt.NoButton }
    Tip { open: signHover.containsMouse; anchors { left: signs.left; bottom: parent.top; bottomMargin: Style.space(6) } text: card.signWords(card.job) }
    Row {
      spacing: Style.space(10)
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      Round { objectName: "linearClose"; glyph: "\u{F0156}"; words: "Zatvori"; onClicked: card.dismiss() }
      Round {
        objectName: "linearGo"
        visible: card.goable
        glyph: "\u{F040A}"; words: "Kreni"
        ground: LI.ink.go; over: LI.ink.goOver; ink: LI.ink.goSign
        Accessible.name: "Kreni " + String(card.job.ident || "")
        onClicked: { card.otok.trailSeen(card.job); card.otok.linearGo(card.taskOf(card.job)) }
      }
    }
  }

  // A comment: x at the right, in the middle of the card.
  Round {
    objectName: "linearClose"
    visible: card.comment
    x: card.width - card.inset - width; y: Math.round((card.height - height) / 2)
    glyph: "\u{F0156}"; words: "Zatvori"
    onClicked: card.dismiss()
  }

  // Several: a line for each (up to three), the newest on top; a click on it opens that task.
  KeyedModel { id: lineModel; source: card.many ? card.lineRows : [] }
  Column {
    id: lines
    objectName: "linearLines"
    visible: card.many
    x: card.textX; y: Style.space(14)
    width: card.width - x - card.inset - card.button - Style.space(10)
    spacing: Style.space(8)
    add: Transition {
      enabled: card.settled && !Style.reduceMotion
      ParallelAnimation {
        NumberAnimation { property: "y"; from: -Style.space(26); duration: Style.duration(260); easing.type: Easing.OutCubic }
        NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic }
      }
    }
    move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    Repeater {
      model: lineModel
      Item {
        id: line
        required property string rid
        readonly property var entry: lineModel.row(rid)
        readonly property var task: entry ? entry.job : ({})
        objectName: "linearLine"
        width: lines.width; height: Style.space(26)
        Rectangle {
          anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(4) }
          radius: Style.space(12)
          color: Util.alpha(Commons.Color.popups.text, 0.07)
          opacity: lineMouse.containsMouse ? 1 : 0
          Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
        }
        LinearSign { objectName: "linearLinePrio"; kind: "prio"; level: Number(line.task.priority) || 0; size: Style.space(18); anchors.verticalCenter: parent.verticalCenter; reveal: card.reveal; glow: card.glow }
        Plain {
          id: lineText
          objectName: "linearLineText"
          x: Style.space(28); width: parent.width - x
          anchors.verticalCenter: parent.verticalCenter
          font.pixelSize: Style.font.body
          text: String(line.task.title || "")
        }
        MouseArea {
          id: lineMouse
          objectName: "linearLineOpen"
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: card.otok.openLinear(line.task)
          Accessible.role: Accessible.Button
          Accessible.name: String(line.task.ident || "") + " " + String(line.task.title || "")
          Accessible.onPressAction: card.otok.openLinear(line.task)
        }
        Tip {
          open: lineMouse.containsMouse
          x: 0; y: -height - Style.space(4)
          maxWidth: card.width - card.textX - card.inset
          lines: 2
          text: [String(line.task.ident || ""), String(line.task.title || ""), card.signWords(line.task)].filter(function(t) { return t !== "" }).join("\n")
        }
      }
    }
  }
  Round {
    objectName: "linearClose"
    visible: card.many
    x: card.width - card.inset - width; y: Math.round((card.height - height) / 2)
    glyph: "\u{F0156}"; words: "Zatvori"
    onClicked: card.dismiss()
  }
}
