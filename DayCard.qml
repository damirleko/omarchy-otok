import QtQuick
import qs.Commons
import "theme"
import "Notes.js" as N

// One thing of the day (1.75.0): an agent that works ("sada"), a job done (its steps open under it) or a group of notifications
// (one card, a cross takes the whole group away). The big one stands beside the column in the view of cards (the whole height of its
// area); the small ones are 36 high in the column, and as cards of the whole width in the view of small ones. A quiet of 3 h
// or more and "+N" are lines without a card (16 high). What it says is read live by its id: the line is built again only when its
// key changes.
ListCard {
  id: dc
  required property var item  // what the line says of it: kind, id, the agent, the words of a pause
  property bool wide: false  // the view of small ones: the whole width, in one line
  property bool first: false  // the first of its list
  readonly property var modelData: item
  readonly property string kind: item.kind || "pause"
  readonly property bool counted: kind !== "pause" && kind !== "more"
  readonly property bool leads: kind === "more" || (kind === "pause" && first)  // it has its height also as the first row
  readonly property var agent: kind === "agent" ? dc.overview.agentRow(item.agent) : null
  readonly property var work: agent ? (dc.overview.fresh[agent.id] || agent).jobs[0] : null
  readonly property var job: kind === "job" ? dc.overview.jobById(item.id) : null
  readonly property var dayTask: kind === "agent" && work ? dc.overview.taskForJob(work) : kind === "job" && job ? dc.overview.taskForJob(job) : null
  readonly property var group: kind === "note" ? dc.overview.groupById(item.id) : null
  readonly property var newest: group ? group.notes[0] : null
  readonly property bool asked: !!newest && N.askedTitle(newest.summary) !== ""  // "Claude is waiting for you": the title of the conversation says it, with a sign
  readonly property var steps: job ? (job.steps || [job]) : []
  readonly property bool many: steps.length > 1
  readonly property bool open: many && dc.overview.jobOpen === item.id
  readonly property bool shown: !counted || !!(work || job || newest)
  readonly property real baseHeight: counted ? dc.overview.prCardH : Style.space(16)  // closed
  readonly property real ran: work ? Math.max(0, dc.overview.otok.now - work.since) : 0
  readonly property bool long: ran > dc.overview.otok.longMs
  readonly property string timeText: kind === "agent" ? "sada" : job ? Qt.formatTime(new Date(job.at), "HH:mm") : newest ? Qt.formatTime(new Date(newest.at), "HH:mm") : ""
  readonly property string words: dc.overview.tlWords(item)
  // What the card does not write, in the bubble on the mouse: how long an agent works and what it said last; what a job took and said;
  // what a notification says, and how many there are in its group. A title that is cut comes first, whole. A row (1.93.0) writes
  // no time, so the bubble of a job or a notification begins with it.
  readonly property string tipText: {
    if (work) return [dc.overview.otok.duration(ran), work.said].filter(Boolean).join(" \u00B7 ")
    var at = wide ? timeText : ""
    if (job) return [at, dc.overview.doneTipText(job)].filter(Boolean).join(" \u00B7 ")
    if (!newest) return ""
    var body = String(newest.body || "").replace(/\s+/g, " ")
    var said = [asked ? newest.summary : "", body, group.notes.length > 1 ? N.notices(group.notes.length) : ""].filter(Boolean).join(" \u00B7 ") || newest.app || ""
    return [at, said].filter(Boolean).join(" \u00B7 ")
  }
  readonly property string picture: work ? (work.avatar ? Qt.resolvedUrl("assets/" + work.avatar + ".png") : dc.overview.doneIcon(work)) : job ? dc.overview.doneIcon(job) : group ? group.icon || "" : ""
  readonly property string corner: work ? dc.overview.otok.appBadge(work) : job ? dc.overview.otok.appBadge(job) : ""
  readonly property string glyph: work ? dc.overview.doneGlyph(work) : job ? dc.overview.doneGlyph(job) : "\u{F009A}"
  readonly property bool cut: counted && titleMeasure.truncated
  readonly property bool tall: big && !open  // the big card closed: the picture above, the title in up to three lines, the sign below
  readonly property real headH: big ? Style.space(40) : baseHeight  // the line of a small card, and of the big one with its steps
  readonly property bool onMouse: hovered || cross.hovered
  readonly property var list: parent && parent.parent && parent.parent.parent && parent.parent.parent.contentY !== undefined ? parent.parent.parent : null
  readonly property real signScale: tall || wide ? 1 : 0.8
  readonly property real imgX: wide ? Style.space(11) : big ? Style.space(12) : Style.space(10)
  readonly property real titleX: tall ? Style.space(12) : imgX + Style.space(31)
  readonly property real countRoom: many ? countBox.width + Style.space(8) : 0
  readonly property bool crossed: wide && kind === "note" && onMouse  // the cross takes the place of the sign
  readonly property real taskRoom: wide && dayTask !== null ? dayTaskChip.width + Style.space(8) : 0
  readonly property real endRoom: wide ? sign.width + Style.space(8) + taskRoom : 0  // a row, from its right edge: the sign and the task
  // The room of the words with nothing else shown on the mouse (this decides whether the bubble needs the whole title) and with the
  // cross of a group (a small card of the column gives it the room only while the mouse is on it).
  readonly property real titleFull: tall ? width - Style.space(24) : wide ? width - titleX - Style.space(11) - endRoom - countRoom : width - titleX - Style.space(11) - countRoom
  readonly property real titleW: Math.max(0, titleFull - (!tall && !wide && kind === "note" && onMouse ? Style.space(32) : 0))
  readonly property real lineH: Math.max(1, Math.ceil(dc.overview.bodyBold.height))
  objectName: big ? "dayBig" : kind === "job" ? "doneJob" : kind === "note" ? "noteEntry" : kind === "agent" ? "workRow" : kind === "pause" ? "tlPause" : "tlMore"
  bare: !counted
  visible: shown
  hitHeight: tall ? -1 : headH
  ink: kind === "agent" ? Theme.accent : kind === "job" ? dc.overview.signInk.done : dc.overview.signInk.notes
  lit: open || cross.hovered || dayTaskChip.hovered  // the card stays lit while the mouse is on its cross or task badge
  z: cross.hovered ? 20 : 0  // the bubble of the cross over the card under it
  tipWords: counted ? (cut ? words + (tipText ? "\n" : "") : "") + tipText : ""
  Accessible.name: counted ? (wide ? words + ", " + timeText : words) : ""
  // Where it stands with every row closed, which is how the rows lie once it is the one open.
  function closedY() {
    var y = 0, kids = parent.children
    for (var i = 0; i < kids.length && kids[i] !== dc; i++) if (kids[i].baseHeight !== undefined && kids[i].visible && kids[i].height > 0) y += kids[i].baseHeight + (list ? list.gap : 0)
    return y
  }
  onClicked: {
    if (!counted) return
    dc.overview.tipOff(dc)
    if (kind === "agent") { dc.overview.otok.openJob(work); return }
    if (kind === "note") { dc.overview.otok.noteOpen(group); return }
    if (!many) { dc.overview.otok.openJob(job); return }
    dc.overview.jobOpen = open ? "" : item.id
    // The open job goes to the top of the list, where there is something to scroll.
    if (open) Qt.callLater(function() { if (dc.list && dc.list.most > 0) dc.list.contentY = Math.min(dc.list.most, dc.closedY()) })
  }
  CutMeasure { id: titleMeasure; of: titleText; width: dc.titleFull }  // without the room of the cross
  DayPic {
    soft: dc.overview.soft
    visible: dc.counted
    x: dc.tall ? Style.space(12) : dc.imgX
    y: dc.tall ? Style.space(11) : (dc.headH - height) / 2
    width: dc.tall ? Style.space(36) : Style.space(22)
    height: width
    radius: Theme.radius(dc.tall ? Style.space(8) : Style.space(5))
    cornerSize: dc.tall ? Style.space(16) : Style.space(10)
    glyphSize: dc.tall ? Style.space(20) : Style.space(13)
    source: dc.picture; glyph: dc.glyph; corner: dc.corner
  }
  Plain {
    id: titleText
    objectName: "entryText"
    visible: dc.counted
    x: dc.titleX
    y: dc.tall ? Style.space(57) : dc.wide ? (dc.headH - height) / 2 : (dc.headH - height - clockText.implicitHeight) / 2
    width: dc.titleW
    font.pixelSize: Style.font.body
    font.bold: dc.big
    wrapMode: dc.tall ? Text.Wrap : Text.NoWrap
    maximumLineCount: dc.tall ? Math.max(1, Math.min(3, Math.floor((dc.height - y - Style.space(36)) / dc.lineH))) : 1
    text: dc.words
  }
  // The sign of what it is: a ring (an agent that works), a ring that is full (a job done) or a dot (a notification). In a row
  // (1.93.0) it stands at the end: the turning ring, a check or a bell; a question that waits has its own sign there (askMark).
  Item {
    id: sign
    objectName: "daySign"
    visible: dc.counted
    width: dc.wide ? Style.space(14) : (dc.kind === "agent" ? Style.space(16) : Style.space(11)) * dc.signScale
    height: width
    opacity: dc.crossed ? 0 : 1
    x: dc.wide ? dc.width - Style.space(11) - width : dc.titleX
    y: dc.tall ? clockText.y + (clockText.implicitHeight - height) / 2 : dc.wide ? (dc.headH - height) / 2 : titleText.y + titleText.height + (clockText.implicitHeight - height) / 2
    Rectangle {
      visible: dc.kind === "job" && !dc.wide
      anchors.fill: parent
      radius: Theme.dot(width)
      color: Qt.rgba(0, 0, 0, 0)
      border.width: Style.space(2) * dc.signScale
      border.color: dc.ink
    }
    Rectangle {
      objectName: "tlDot"
      visible: dc.kind === "note" && !dc.wide
      anchors.centerIn: parent
      width: Style.space(7) * dc.signScale; height: width; radius: Theme.dot(width)
      color: dc.ink
    }
    Ring {
      objectName: "tlCheck"
      visible: dc.kind === "job" && dc.wide
      anchors.fill: parent
      kind: "done"
      tint: dc.ink
    }
    Plain {
      objectName: "tlBell"
      visible: dc.kind === "note" && dc.wide && !dc.asked
      anchors.centerIn: parent
      elide: Text.ElideNone
      font.pixelSize: Style.space(14)
      color: dc.ink
      text: "\u{F009A}"
    }
    Ring {
      objectName: "tlRing"
      visible: dc.kind === "agent"
      anchors.fill: parent
      kind: "start"
      tint: dc.long ? Theme.warning : dc.overview.otok.ink(Theme.accent)
      live: dc.overview.live
    }
  }
  Plain {
    id: clockText
    objectName: "dayClock"
    visible: dc.counted && !dc.wide
    elide: Text.ElideNone
    font.pixelSize: dc.tall ? Style.font.body : Style.font.caption
    font.bold: dc.kind === "agent"
    color: dc.kind === "agent" ? dc.overview.otok.ink(Theme.accent) : dc.overview.soft
    text: dc.timeText
    x: sign.x + sign.width + Style.space(dc.tall ? 7 : 6)
    y: dc.tall ? dc.height - Style.space(12) - implicitHeight : titleText.y + titleText.height
  }
  LinearChip {
    id: dayTaskChip
    objectName: "dayTaskChip"
    otok: dc.overview.otok
    task: dc.counted && !(dc.big && dc.open) ? dc.dayTask : null
    compact: !dc.tall
    x: dc.tall ? clockText.x + clockText.implicitWidth + Style.space(10)
      : dc.wide ? sign.x - Style.space(8) - width
      : clockText.x + clockText.implicitWidth + Style.space(6)
    y: dc.wide ? (dc.headH - height) / 2 : clockText.y + (clockText.implicitHeight - height) / 2
    onHoveredChanged: dc.overview.tipHover(dayTaskChip, dayTaskChip.tip)
    Component.onDestruction: dc.overview.tipOff(dayTaskChip)
    onClicked: { dc.overview.tipOff(dayTaskChip); dc.overview.openTaskDetail(dc.dayTask) }
  }
  // A question that waits (1.80.1): an orange sign of it after the time (in a row in the place of the sign), in place of the words
  // "Claude is waiting for you".
  Rectangle {
    id: askMark
    objectName: "askMark"
    visible: dc.asked
    width: Style.space(12); height: width; radius: Theme.dot(width)
    opacity: dc.crossed ? 0 : 1
    x: dc.wide ? sign.x + (sign.width - width) / 2 : clockText.x + clockText.implicitWidth + Style.space(6)
    y: dc.wide ? (dc.headH - height) / 2 : clockText.y + (clockText.implicitHeight - height) / 2
    color: dc.ink  // the same as the dot beside the time
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.space(9); font.bold: true; color: dc.overview.otok.filledInk; text: "?" }
  }
  // The count of the steps of a job.
  Rectangle {
    id: countBox
    objectName: "dayCount"
    visible: dc.many
    width: Math.max(Style.space(20), countLabel.implicitWidth + Style.space(10))
    height: Style.space(16)
    radius: Theme.radius(height / 2)
    color: Theme.fill(Theme.fg(0.1))
    border.width: Theme.edgeWidth(0, false)
    border.color: Theme.edge("transparent", false, false)
    x: dc.tall ? dc.width - Style.space(12) - width : dc.wide ? (dayTaskChip.visible ? dayTaskChip.x : sign.x) - Style.space(8) - width : dc.width - Style.space(11) - width
    y: dc.tall ? Style.space(11) + (Style.space(36) - height) / 2 : (dc.headH - height) / 2
    Plain { id: countLabel; anchors.centerIn: parent; font.pixelSize: Style.font.caption; color: dc.overview.soft; text: dc.steps.length }
  }
  // The cross takes the whole group of a notification away; it is seen only on the mouse, in room kept for it (in a row the place of
  // the sign), so nothing moves.
  Chip {
    id: cross
    objectName: "noteForget"
    visible: dc.kind === "note"
    x: dc.tall ? dc.width - Style.space(12) - width : dc.wide ? sign.x + (sign.width - width) / 2 : dc.width - Style.space(8) - width
    y: dc.tall ? dc.height - Style.space(12) - height : (dc.headH - height) / 2
    enabled: dc.onMouse  // not a click where it cannot be seen
    opacity: dc.onMouse ? 1 : 0
    glyph: "\u{F0156}"
    tip: "Obriši"
    tipRight: true
    tipBelow: dc.list !== null && dc.y - dc.list.contentY < dc.list.height / 2
    onClicked: dc.overview.otok.notes.forget(dc.group ? dc.group.notes.map(function(n) { return n.id }) : [])
  }
  // The steps of an open job: in the small card under its line, in the big one in a list of their own (the big card does not grow).
  Item {
    id: stepsBox
    objectName: "doneSteps"
    visible: dc.open && !dc.big
    x: dc.wide ? dc.titleX : Style.space(11)
    y: dc.baseHeight
    width: dc.width - x - Style.space(11)
    height: dc.steps.length * Style.space(21)
    Column {
      width: parent.width
      Repeater { model: stepsBox.visible ? dc.steps : []; StepRow { overview: dc.overview } }
    }
  }
  Loader {
    active: dc.big
    x: Style.space(11); y: Style.space(44)
    width: dc.width - Style.space(20)
    height: Math.max(0, Math.floor((dc.height - Style.space(52)) / Style.space(21)) * Style.space(21))  // whole steps, so the fifth does not fade
    sourceComponent: Item {
      id: bigSteps
      objectName: "doneSteps"
      visible: dc.open
      ScrollList {
        objectName: "bigSteps"
        fixed: Math.max(1, parent.height)
        fadeOnCut: true
        model: bigSteps.visible ? dc.steps : []
        row: StepRow { overview: dc.overview }
      }
    }
  }
  // A quiet of 3 h or more: its words in the middle and a thin line each side. "+N": the agents that are not shown.
  Item {
    visible: dc.kind === "pause"
    width: parent.width; height: dc.baseHeight
    Rectangle { x: 0; width: Math.max(0, pauseText.x - Style.space(8)); height: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.fg(0.12) }
    Rectangle { x: pauseText.x + pauseText.width + Style.space(8); width: Math.max(0, parent.width - x); height: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.fg(0.12) }
    Plain { id: pauseText; objectName: "pauseText"; anchors.verticalCenter: parent.verticalCenter; x: (parent.width - implicitWidth) / 2; elide: Text.ElideNone; font.pixelSize: Style.font.caption; color: dc.overview.soft; text: dc.item.text ? "\u{F0594} " + dc.item.text : "" }
  }
  Plain {
    objectName: "moreText"
    visible: dc.kind === "more"
    width: dc.width; height: dc.baseHeight
    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
    font.pixelSize: Style.font.caption
    color: dc.overview.soft
    text: "+" + (dc.item.n || 0)
  }
}
