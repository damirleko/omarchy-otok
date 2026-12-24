import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Doing.js" as D
import "Buttons.js" as B

// One row of the open island: who, what, and a mark. An alert row can be clicked.
// Under the mouse nothing in it moves: its mark turns into what can be done to it, and what its job
// said last comes at the bottom of the card (Island.qml).
// A question first says what it is about; "Odgovori" brings its offered answers and a field for
// a few words. A permission of Claude has its buttons at once (Damir, 17.12.2026.).
Item {
  id: row
  required property var otok
  required property string kind  // start, done, sum, need, error, limit, prnew, prconf, prdone, prfail, prwait, or work in the list of all
  required property var jobs
  required property bool live  // on screen, so its mark may move
  property real come: 1  // how far an event's lines have come in, one after the other
  function step(n) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, (come * 440 - n * 90) / 260)), 3) }
  component Enter: Translate { property int n: 0; y: Style.space(6) * (1 - row.step(n)) }
  property bool big: false  // all of it, and a way there: a question that comes, or what the mouse on the small island asked for
  property real inset: Style.space(9)  // what is in it begins here
  property bool overview: false  // a question in the overview: shorter, its buttons side by side
  readonly property var job: jobs[0]
  readonly property bool many: jobs.length > 1
  property bool older: false  // the row of the older questions (Service.askRows): "Pokaži" gives each its own
  readonly property bool group: older && kind === "need" && many
  function toggleOlder() { otok.olderOpen = !otok.olderOpen }
  property bool alone: false  // the only row of the card
  // Karlo's events (1.79.0): karloopen, karlomerged, karloapproved, karlochanges, karloclosed are one card each, `karlolist` is one card
  // with a line for each of several (Island.prRows). The picture and the sign are his; the line along the edge is the color of the kind.
  readonly property bool karlo: kind.indexOf("karlo") === 0 && kind !== "karlolist"
  readonly property bool karlos: kind === "karlolist"
  readonly property bool karloAny: karlo || karlos
  // Linear's (1.80.0): a new task (linearnew) or a comment (linearcomment) is one card each, `linearlist` is one card with a line for each of several
  // (Island.linearRows). LinearCard.qml draws all three; the line along the edge is its lilac.
  readonly property bool linear: kind === "linearnew" || kind === "linearcomment"
  readonly property bool linears: kind === "linearlist"
  readonly property bool linearAny: linear || linears
  readonly property bool ownCard: karloAny || linearAny  // a card of its own: the row of the others (`top`) is not drawn
  function karloWord(k, n) {
    var w = { karloopen: ["otvoren", "otvorena", "otvorenih"], karlomerged: ["spojen", "spojena", "spojenih"], karloapproved: ["odobren", "odobrena", "odobrenih"],
      karlochanges: ["traži izmjene", "traže izmjene", "traži izmjene"], karloclosed: ["zatvoren", "zatvorena", "zatvorenih"] }[k]
    return otok.plural(n, w[0], w[1], w[2])
  }
  // The kinds in a list, in the order they first come: [{ kind, n }].
  readonly property var karloKinds: {
    var out = []
    if (!karlos) return out
    jobs.forEach(function(j) { var e = out.find(function(o) { return o.kind === j.kind }); if (e) e.n++; else out.push({ kind: j.kind, n: 1 }) })
    return out
  }
  // What is known of the checks and of a conflict of an approved pull request; what is not known is not said.
  readonly property var karloChecks: {
    if (kind !== "karloapproved") return []
    var j = job, out = [], good = otok.ink(Theme.green)
    if (j.check === "ok") out.push({ glyph: "\u{F012C}", text: "provjere", tone: good })
    else if (j.check === "wait") out.push({ glyph: "\u{F0150}", text: "provjere" + (j.total > 0 ? " " + j.done + "/" + j.total : ""), tone: otok.ink(Theme.warning) })
    else if (j.check === "fail") out.push({ glyph: "\u{F0156}", text: "provjere pale", tone: otok.ink(Theme.urgent) })
    if (j.conflict === false) out.push({ glyph: "\u{F012C}", text: "bez sukoba", tone: good })
    else if (j.conflict === true) out.push({ glyph: "\u{F0026}", text: "sukob", tone: otok.ink(Theme.urgent) })
    return out
  }
  readonly property bool result: alone && (kind === "mainok" || kind === "mainfail" || karloAny || linearAny)  // the card is all green or all red (1.78.0), or the color of Karlo's event
  readonly property bool timed: result && !karlos && !linears  // one event: its full line shows how long the card still stands (1.102.0)
  readonly property color resultTone: karloAny || linearAny ? otok.kindTone(job.kind) : otok.ink(kind === "mainok" ? Theme.green : Theme.urgent)  // as the result of tests on ActivityCard
  readonly property bool pr: kind.indexOf("pr") === 0 || kind.indexOf("main") === 0 || karloAny  // also the result of the checks on main (1.78.0)
  readonly property bool clickable: !karlos && (alert || pr || kind === "work" || kind === "sum" || (!many && (kind === "start" || kind === "done")))
  readonly property bool alert: kind === "need" || kind === "error"
  readonly property bool asksToo: kind === "sum" && job.ms === undefined  // those who ask are first
  readonly property color prInk: otok.prInk  // the sign of a pull request that was just made
  readonly property color tint: kind === "need" || asksToo ? otok.attention : kind === "error" || kind === "prfail" || kind === "prconf" || job.critical ? Theme.urgent
      : kind === "limit" ? Theme.warning : kind === "prnew" ? prInk : Theme.accent
  readonly property string said: many ? "" : String(job.said || "")
  readonly property bool hovered: hover.hovered
  readonly property bool canPeek: hovered && !many && !big && !pr && !linearAny && kind !== "limit" && !showExtra
  onCanPeekChanged: if (canPeek) otok.peekAt(job); else if (hovered) otok.unpeek(); else otok.passBy(job)
  onJobChanged: if (canPeek) otok.peekAt(job)
  // What a click on its mark does.
  readonly property string act: many || typing || busy ? "" : alert ? "Za 10 min" : kind !== "work" ? "" : pinnedHere ? "Otkvači" : "Prikvači uz sat"
  readonly property bool acting: act !== "" && mark.containsMouse
  readonly property bool pinnedHere: kind === "work" && otok.pinKey === job.key
  // Answerable here: a need with somewhere to send the answer, or the chat of what is done.
  readonly property bool talks: kind === "done" && big && !many && otok.canTalk(job)
  readonly property var to: talks ? otok.talk(job) : job
  readonly property bool talked: talks && otok.talked === to.key
  readonly property bool answerable: talks || (kind === "need" && !many && !!job.to)
  // Several questions, or several answers to one (1.65.0): the card shows one question at a time, then a review (Service.view).
  readonly property var v: answerable && !group ? otok.view(job) : null
  readonly property var options: !answerable ? [] : v ? (v.review ? [] : v.q.options) : (job.options || [])
  readonly property var notes: v ? (v.review ? [] : v.q.notes) : (job.notes || [])
  readonly property int best: v ? (v.review ? -1 : v.q.best) : (job.best === undefined ? -1 : job.best)
  readonly property string ask: group ? "" : v ? (v.review ? "Tvoji odgovori" : String(v.q.ask)) : String(job.ask || "")
  readonly property bool askShown: ask !== "" && (big || replying)  // the whole question is under the title
  readonly property var perm: kind === "need" && !many && job.perm ? job.perm : null  // a permission: what it wants, verbatim (ask.py)
  readonly property bool whole: !!perm && answerable && perm.fits === true  // the card shows all of it, not only a start
  readonly property bool decides: !!perm && answerable && (big || replying)  // its buttons are there
  readonly property bool permTop: decides && !overview  // its buttons are in the header of the card
  readonly property string decidesOn: decides && live ? job.key : ""
  onDecidesOnChanged: if (decidesOn !== "") otok.permShown(decidesOn)
  readonly property bool replying: answerable && (otok.replyKey === to.key || busy)
  readonly property string picked: otok.picks[to.key] || ""
  readonly property bool own: went && options.indexOf(picked) < 0  // his own words
  function arrives() { return !Style.reduceMotion && Date.now() - otok.replyAt < 300 }
  readonly property string openText: many ? "Otvori" : otok.openLabel(job, pr)  // a group is not one job
  readonly property bool typing: answerable && otok.typingKey === to.key
  readonly property string reply: otok.replies[to.key] || ""
  readonly property bool sending: reply === "sending"
  readonly property bool went: reply === "sent"
  readonly property bool busy: sending || went
  readonly property bool runs: kind === "limit" && !many && !!job.forecast  // a limit that will not last until it is renewed
  readonly property bool showExtra: !group && (big || replying || typing || runs || (reply !== "" && !busy))
  // As wide as it needs to say its title and its one line whole, and for its buttons side by side. Only the
  // overview asks (Overview.qml): the card of Island.qml is 400 wide and a longer title takes two lines (Damir 15.12.2026.).
  // A big one's line already has three lines, so it does not widen the overview.
  readonly property real wanted: Math.max(
      inset + faces.width + Style.space(11) + Math.max(title.implicitWidth, line.visible && !big ? line.implicitWidth : 0) + Style.space(10) + end.width + Style.space(overview ? 5 : 12),
      buttons.visible || decision.visible ? extra.anchors.leftMargin + (decision.visible ? decision : buttons).implicitWidth + extra.anchors.rightMargin : 0)
  height: linearAny ? lcard.height : karlo ? kcard.height : karlos ? klist.height : top.height + (showExtra ? extra.implicitHeight + Style.space(overview ? 8 : replying ? 9 : 12) : 0)
  Behavior on height { NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }

  HoverHandler { id: hover }

  // The result of the checks on main, alone in the card: a wash over all of it, under the words, and the line full along its
  // edge, cut by the round corners (the same green and red as the result of tests on the activity card).
  ClippingRectangle {
    visible: row.result
    anchors.fill: parent
    radius: Theme.radius(Style.space(24))
    color: "transparent"
    Rectangle { visible: Theme.wire; anchors.fill: parent; color: "transparent"; border { width: 1; color: Theme.edge("transparent", false, false, row.resultTone) } }
    Rectangle {
      objectName: "rowResultWash"
      visible: !Theme.wire
      anchors.fill: parent
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Util.alpha(row.resultTone, 0.3) }
        GradientStop { position: 1; color: Util.alpha(row.resultTone, 0.05) }
      }
    }
    Rectangle {
      id: track
      objectName: "rowResultTrack"
      visible: row.timed
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Style.space(24); rightMargin: Style.space(24); bottomMargin: Style.space(4) }
      height: Style.space(3); radius: Theme.radius(height / 2); color: Util.alpha(row.resultTone, 0.22)
    }
    Rectangle {
      objectName: "rowResultLine"
      visible: row.timed
      anchors { left: track.left; bottom: track.bottom }
      // A dot at the least, and nothing when the time is up.
      width: row.otok.cardLeft > 0 ? Math.max(height, track.width * row.otok.cardLeft) : 0
      height: track.height; radius: Theme.radius(height / 2); color: row.resultTone
    }
    // Thirty steps a second are enough, and only while the line is seen.
    Timer { interval: 33; repeat: true; running: row.timed && row.live && row.otok.leftAt > 0; onTriggered: row.otok.leftStep() }
    // A list of Karlo's events: the line is cut by how many of each kind there are.
    Row {
      id: cut
      objectName: "karloLine"
      visible: row.karlos
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Style.space(24); rightMargin: Style.space(24); bottomMargin: Style.space(4) }
      height: Style.space(3)
      spacing: Style.space(2)
      Repeater {
        model: row.karloKinds
        Rectangle {
          required property var modelData
          width: (cut.width - cut.spacing * (row.karloKinds.length - 1)) * modelData.n / row.jobs.length
          height: parent.height; radius: Theme.radius(height / 2); color: row.otok.kindTone(modelData.kind)
        }
      }
    }
  }

  Rectangle {
    anchors.fill: parent
    anchors.margins: Style.space(4)
    radius: Theme.radius(Math.min(height / 2, Style.space(20)))
    color: Theme.fill(Theme.fg(0.07))
    border.width: Theme.edgeWidth(0, false)
    border.color: Theme.edge("transparent", true, false)
    visible: row.clickable && !row.overview && !row.big  // all of a big one is not a button
    opacity: row.hovered ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
  }

  Item {
    id: top
    visible: !row.ownCard
    width: parent.width
    height: Math.max(Style.space(row.replying ? 40 : 48), texts.implicitHeight + Style.space(row.replying ? 10 : 18))

    // Under the buttons, so they take their own clicks.
    MouseArea {
      anchors.fill: parent
      cursorShape: row.clickable && !row.overview && !row.big ? Qt.PointingHandCursor : Qt.ArrowCursor
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: function(e) {
        if (!row.clickable) return
        if (row.kind === "sum") row.otok.toggleAll("", false)
        else if (row.group) { if (e.button === Qt.LeftButton) row.toggleOlder() }
        else if (e.button === Qt.LeftButton) row.otok.openJob(row.job)
        else if (row.pr) row.otok.seenPr(row.job)
        else if (row.alert) row.otok.settle(row.job, false)
      }
    }
    Row {
      id: faces
      x: row.inset
      anchors.verticalCenter: parent.verticalCenter
      spacing: -Style.space(12)
      Repeater {
        id: rowFaces
        model: row.ownCard ? [] : row.group ? row.otok.toolFaces(row.jobs) : row.jobs.slice(0, 3)
        // Claude in T3 Code: the face of Claude, and a small T3 in its corner (of the last face, the others lie under the next).
        Item {
          id: slot
          required property var modelData
          required property int index
          width: face.width; height: face.height
          Face {
            id: face
            objectName: "rowFace"
            covered: slot.index < rowFaces.count - 1 ? -faces.spacing : 0
            readonly property bool gemini: slot.modelData.group === "Gemini"
            avatar: slot.modelData.avatar || ""
            worker: slot.modelData.worker === true
            mark: row.result ? (row.kind === "mainok" ? "done" : "error") : ""
            markTone: row.resultTone
            live: row.live
            sign: row.kind === "prconf" ? "\u{F0026}" : row.pr ? "\u{F04C2}" : gemini ? "✦" : "✻"
            appIcon: !row.pr && !gemini ? row.otok.appIcon(slot.modelData) : ""
            ink: row.kind === "prnew" ? row.prInk : row.kind === "prconf" ? row.otok.ink(Theme.urgent) : row.pr ? Commons.Color.popups.text : gemini ? "#74A8C7" : "#D97757"
          }
          Image {
            objectName: "rowBadge"
            readonly property string icon: row.pr || face.covered > 0 || slot.modelData.avatar ? "" : slot.modelData.app === "t3" ? row.otok.t3Icon || "" : ""
            visible: icon !== ""
            x: face.width - width + Style.space(3); y: face.height - height + Style.space(3)
            width: Style.space(15); height: width
            source: icon
            sourceSize: Qt.size(width * 2, height * 2)
            mipmap: true
          }
        }
      }
    }
    Column {
      id: texts
      anchors { left: faces.right; leftMargin: Style.space(11); right: end.left; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
      spacing: Style.space(1)
      Plain {
        id: title
        objectName: "rowTitle"
        width: parent.width
        opacity: row.step(0)
        transform: Enter {}
        font.pixelSize: Style.font.body
        font.bold: true
        wrapMode: Text.Wrap
        maximumLineCount: 2
        color: row.overview ? row.otok.ink(row.tint) : Commons.Color.popups.text
        text: {
          var o = row.otok
          if (row.kind === "sum") return o.sumTitle(row.jobs)
          if (row.group) return o.olderTitle(row.jobs)
          if (row.job.title) return row.job.title
          if (row.alert) return o.alertTitle(row.job)
          // One alone is only its name: that it works or is done says the ring or the check at the end (Damir, 12.12.2026.).
          if (row.kind === "start" && row.many) return o.startTitle(row.jobs)
          return row.job.name || ""
        }
      }
      Plain {
        id: line
        objectName: "rowLine"
        // Not twice: a question of Claude is all it says.
        visible: !row.runs && (!row.askShown || !!row.job.where || row.ask.replace(/\s+/g, " ").indexOf(String(row.job.text || "").replace(/…$/, "")) !== 0)
        width: parent.width
        opacity: row.step(1)
        transform: Enter { n: 1 }
        font.pixelSize: Style.font.bodySmall
        color: row.otok.dim(0.8)
        wrapMode: Text.Wrap
        maximumLineCount: row.group || row.permTop ? 1 : row.big && !row.overview ? 3 : 2
        text: row.ownCard ? "" : row.group ? row.otok.olderLine(row.jobs) : row.many || row.kind === "sum" ? row.otok.names(row.jobs) : row.kind === "done" && row.big ? row.otok.doneAbout(row.job) : row.big || row.askShown ? row.job.where || row.job.text
            : row.kind === "start" ? row.otok.startText(row.job, 40) : row.job.text
      }
    }
    Row {
      id: end
      anchors { right: parent.right; rightMargin: Style.space(row.overview ? 5 : 12); verticalCenter: parent.verticalCenter }
      spacing: Style.space(4)
      visible: !row.overview || row.busy || row.group
      // The buttons of a permission (1.89.0): in the header of the card, round, so the command below them has the room. In the
      // overview they stay under the command, with the two that put it aside.
      Item {
        id: permSlot
        visible: row.permTop
        width: visible ? decision.implicitWidth : 0
        height: Style.space(B.SIZE)
        anchors.verticalCenter: parent.verticalCenter
      }
      // A Claude that works: how full its conversation is, where it is in its plan and what it does, in the place of the time (1.72.0).
      // The time is in the bubble under the mouse.
      Doing {
        id: doing
        otok: row.otok
        prefix: "row"
        gap: Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        shown: row.kind === "work" && !row.many && !row.overview && D.isClaude(row.job)
        steps: D.stepsOf(row.job)
        agents: D.agentsOf(row.job)
        live: row.live
        sign: D.signOf(row.job)
        load: D.loadOf(row.job)
        tipText: row.doingTip
        HoverHandler { id: doingHover }
      }
      Plain {
        objectName: "rowAction"
        readonly property real ran: row.kind === "work" || row.kind === "prwait" ? Math.max(0, row.otok.now - row.job.since) : 0
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideNone
        color: row.alert || row.kind === "prfail" ? row.otok.ink(row.tint) : ran > row.otok.longMs ? row.otok.ink(Theme.warning) : row.otok.dim(0.6)
        // That it is sending or sent says the mark beside it (a ring, then a check); the eye is for looking at what failed.
        readonly property bool eye: row.kind === "error" ? !row.big : row.kind === "prfail"
        text: row.busy || row.talked ? ""
            : row.group ? (row.otok.olderOpen ? "Sakrij" : "Pokaži")
            : row.kind === "need" ? (row.big || row.replying || row.typing ? "" : row.answerable ? "Odgovori" : row.openText) : eye ? "\u{F0208}"
            : (row.kind === "work" && !doing.any) || row.kind === "prwait" ? row.otok.duration(ran)
            : ""
        font.pixelSize: eye ? Style.font.title : Style.font.bodySmall
        Accessible.name: eye ? "Pogledaj" : text
        visible: text !== ""
        // "Odgovori" is a small button like those in the overview, not underlined words.
        leftPadding: answerIt.enabled ? Style.space(10) : 0
        rightPadding: leftPadding
        Rectangle {
          z: -1
          visible: answerIt.enabled
          anchors { fill: parent; topMargin: -Style.space(4); bottomMargin: -Style.space(4) }
          radius: Theme.radius(height / 2)
          color: Theme.fill(Theme.fg(answerIt.containsMouse ? 0.16 : 0.03))
          border { width: 1; color: Theme.edge(Theme.stroke(0.16), answerIt.containsMouse, false) }
          Behavior on color { ColorAnimation { duration: Style.duration(140) } }
        }
        MouseArea {
          id: answerIt
          objectName: row.group ? "olderToggle" : "rowReply"
          anchors { fill: parent; margins: -Style.space(4) }
          enabled: row.kind === "need" && !row.busy
          hoverEnabled: enabled
          cursorShape: Qt.PointingHandCursor
          onClicked: if (row.group) row.toggleOlder(); else row.otok.startReply(row.job)
        }
      }
      // Its mark; under the mouse, what can be done to it, in the same place.
      Rectangle {
        id: slot
        readonly property bool offers: row.act !== "" && (row.hovered || row.pinnedHere)
        width: Style.space(26); height: width; radius: Theme.radius(width / 2)
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.fill(Theme.fg(row.acting ? 0.14 : 0))
        border.width: Theme.wire && row.acting ? 1 : 0
        border.color: Theme.edge("transparent", true, false)
        Behavior on color { ColorAnimation { duration: Style.duration(140) } }
        Item {
          anchors.fill: parent
          opacity: slot.offers ? 0 : 1
          Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
          Gauge { objectName: "rowGauge"; visible: row.kind === "limit" || row.kind === "prwait"; pct: row.kind === "prwait" ? 28 : row.otok.limitShown(row.job); tint: row.kind === "prwait" ? Theme.warning : row.tint; anchors.centerIn: parent }
          Ring { objectName: "rowRing"; visible: row.kind !== "limit" && row.kind !== "prwait" && row.kind !== "prnew" && row.kind !== "prconf" && !row.result; kind: row.sending ? "start" : row.went ? "done" : ({ work: "start", prnew: "done", prdone: "done", prfail: "error", mainok: "done", mainfail: "error", sum: row.asksToo ? "need" : "done" })[row.kind] || row.kind; tint: row.tint; live: row.live; anchors.centerIn: parent }
        }
        // What a click on the mark does, in words, only while the mouse is on it; it lies over the row.
        Tip {
          open: mark.containsMouse && row.act !== ""
          anchors { right: parent.left; rightMargin: Style.space(6); verticalCenter: parent.verticalCenter }
          text: row.act
        }
        Plain {
          anchors.centerIn: parent
          opacity: slot.offers ? 1 : 0
          Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
          elide: Text.ElideNone
          font.pixelSize: Style.font.title
          color: row.pinnedHere ? Theme.accent : Commons.Color.popups.text
          text: row.alert ? "\u{F0150}" : row.pinnedHere ? "\u{F0403}" : "\u{F0931}"  // clock, pin, pin outline
        }
        MouseArea {
          id: mark
          anchors.fill: parent
          enabled: row.act !== ""
          hoverEnabled: enabled
          cursorShape: Qt.PointingHandCursor
          onClicked: if (row.alert) row.otok.snooze(row.job); else row.otok.pin(row.job)
        }
      }
    }
  }

  // A new task or a comment of Linear's, or several of them (1.80.0).
  LinearCard {
    id: lcard
    objectName: "linearCardItem"
    visible: row.linearAny
    otok: row.otok
    jobs: row.linearAny ? row.jobs : []
    inset: row.inset
    live: row.live
    width: parent.width
  }

  // One event of Karlo (1.79.0): who and what, the title of the pull request, how big, and for an approved one the checks and a conflict.
  Item {
    id: kcard
    objectName: "karloCard"
    visible: row.karlo
    width: parent.width
    height: Math.max(Style.space(48), ktext.implicitHeight) + Style.space(28)
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.PointingHandCursor
      onClicked: row.otok.openJob(row.job)
    }
    KarloFace { x: row.inset; y: Style.space(14); otok: row.otok; job: row.karlo ? row.job : ({}) }
    Column {
      id: ktext
      x: row.inset + Style.space(48) + Style.space(13); y: Style.space(14)
      width: parent.width - x - row.inset
      spacing: Style.space(2)
      Plain { objectName: "karloTitle"; width: parent.width; font.pixelSize: Style.font.body; font.bold: true; text: row.karlo ? String(row.job.title || "") : "" }
      Plain { objectName: "karloLine"; width: parent.width; font.pixelSize: Style.font.bodySmall; color: row.otok.dim(0.8); text: row.karlo ? String(row.job.text || "") : "" }
      Row {
        objectName: "karloStats"
        visible: row.karlo && (row.job.adds > 0 || row.job.dels > 0 || row.job.files > 0)
        topPadding: Style.space(8)
        spacing: Style.space(10)
        Plain { objectName: "karloAdds"; visible: row.karlo && (row.job.adds > 0 || row.job.dels > 0); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: Theme.adds; text: "+" + (row.karlo ? row.job.adds : 0) }
        Plain { objectName: "karloDels"; visible: row.karlo && (row.job.adds > 0 || row.job.dels > 0); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: Theme.dels; text: "\u2212" + (row.karlo ? row.job.dels : 0) }
        Plain {
          objectName: "karloFiles"
          visible: row.karlo && row.job.files > 0
          elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: row.otok.dim(0.7)
          text: row.karlo ? row.job.files + " " + row.otok.plural(row.job.files, "datoteka", "datoteke", "datoteka") : ""
        }
      }
      Row {
        objectName: "karloChecks"
        visible: row.karloChecks.length > 0
        topPadding: Style.space(6)
        spacing: Style.space(14)
        Repeater {
          model: row.karloChecks
          Row {
            required property var modelData
            spacing: Style.space(5)
            Plain { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: modelData.tone; text: modelData.glyph }
            Plain { objectName: "karloCheck"; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: modelData.tone; text: modelData.text }
          }
        }
      }
    }
  }

  // Several of Karlo's events at once: how many and of which kind, then up to three, each a line that opens its own pull request.
  Item {
    id: klist
    objectName: "karloList"
    visible: row.karlos
    width: parent.width
    readonly property int shownMost: 3
    height: klines.y + klines.height + (row.jobs.length > shownMost ? Style.space(22) : 0) + Style.space(12)
    KarloFace { x: row.inset; y: Style.space(14); otok: row.otok; job: row.karlos ? row.job : ({}) }
    Column {
      x: row.inset + Style.space(48) + Style.space(13); y: Style.space(14) + (Style.space(48) - height) / 2
      width: parent.width - x - row.inset
      spacing: Style.space(2)
      Plain { objectName: "karloTitle"; width: parent.width; font.pixelSize: Style.font.body; font.bold: true; text: row.karlos ? "Karlo: " + row.jobs.length + " " + row.otok.plural(row.jobs.length, "događaj", "događaja", "događaja") : "" }
      Plain {
        objectName: "karloSub"
        width: parent.width
        font.pixelSize: Style.font.bodySmall
        color: row.otok.dim(0.8)
        // The first three kinds; more of them would not fit the line.
        text: row.karloKinds.slice(0, 3).map(function(e) { return e.n + " " + row.karloWord(e.kind, e.n) }).join(", ") + (row.karloKinds.length > 3 ? ", \u2026" : "")
      }
    }
    Column {
      id: klines
      x: row.inset; y: Style.space(14) + Style.space(48) + Style.space(8)
      width: parent.width - 2 * row.inset
      Repeater {
        model: row.karlos ? row.jobs.slice(0, klist.shownMost) : []
        Item {
          id: pick
          required property var modelData
          objectName: "karloPick"
          width: parent.width; height: Style.space(38)
          Rectangle {
            anchors { fill: parent; topMargin: Style.space(1); bottomMargin: Style.space(1) }
            radius: Theme.radius(Style.space(12))
            color: Theme.fill(Theme.fg(0.07))
            border.width: Theme.edgeWidth(0, false)
            border.color: Theme.edge("transparent", true, false)
            opacity: pickMouse.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
          }
          KindDot { id: dot; x: Style.space(4); anchors.verticalCenter: parent.verticalCenter; otok: row.otok; kind: pick.modelData.kind }
          Row {
            anchors { left: dot.right; leftMargin: Style.space(11); right: parent.right; rightMargin: Style.space(4); verticalCenter: parent.verticalCenter }
            spacing: Style.space(7)
            Plain { id: num; objectName: "karloNumber"; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; font.bold: true; text: "#" + pick.modelData.number }
            Plain { width: parent.width - num.width - parent.spacing; font.pixelSize: Style.font.bodySmall; color: row.otok.dim(0.8); text: String(pick.modelData.text || "") }
          }
          MouseArea {
            id: pickMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.otok.openJob(pick.modelData)
          }
        }
      }
    }
    Plain {
      objectName: "karloMore"
      visible: row.karlos && row.jobs.length > klist.shownMost
      x: 0; y: klines.y + klines.height; width: parent.width; height: Style.space(22)
      horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
      font.pixelSize: Style.font.bodySmall
      color: row.otok.dim(0.6)
      text: "još " + (row.jobs.length - klist.shownMost)
    }
  }

  // The answers: offered ones as buttons, or a few words; then whether it went.
  Column {
    id: extra
    visible: row.showExtra
    opacity: row.step(2)
    transform: Enter { n: 2 }
    anchors { top: top.bottom; left: parent.left; leftMargin: row.overview ? Style.space(50) : row.inset; right: parent.right; rightMargin: row.overview ? Style.space(9) : row.inset }
    spacing: Style.space(row.replying ? 4 : 6)
    Runout { visible: row.runs; otok: row.otok; forecast: row.job.forecast || ({}) }
    // Which question it is and the way back, in the corner of the question (it has no height of its own).
    Item {
      id: stepper
      objectName: "stepper"
      z: 1
      width: parent.width
      height: 1
      visible: !!row.v && row.replying && !row.busy && !row.typing && (row.v.count > 1 || row.v.back)
      Row {
        id: steps
        anchors.right: parent.right
        spacing: Style.space(4)
        Chip { objectName: "back"; visible: !!row.v && row.v.back; glyph: "\u{F0141}"; tip: "Natrag"; tipRight: true; height: Style.space(B.INLINE); onClicked: row.otok.backward(row.job) }
        Plain {
          objectName: "count"
          visible: !!row.v && !row.v.review && row.v.count > 1
          anchors.verticalCenter: parent.verticalCenter
          elide: Text.ElideNone
          font.pixelSize: Style.font.caption
          color: row.otok.dim(0.65)
          text: row.v ? (row.v.step + 1) + " / " + row.v.count : ""
        }
      }
    }
    Plain {
      id: askText
      objectName: "rowAsk"
      visible: row.askShown
      rightPadding: stepper.visible ? steps.width + Style.space(8) : 0
      width: parent.width
      font.pixelSize: Style.font.subtitle
      wrapMode: Text.Wrap
      maximumLineCount: row.overview && !row.replying ? 3 : 40
      bottomPadding: Style.space(more.visible || row.replying ? 0 : 4)
      text: row.ask
      HoverHandler { id: askHover }
    }
    // What Claude wants to run or write, verbatim: not through plain() or Markdown, so what is read is what is allowed.
    // What is not whole only shows its start, the last line faded.
    Rectangle {
      id: code
      objectName: "permBlock"
      readonly property real pad: Style.space(10)
      visible: !!row.perm && row.perm.text !== "" && (row.big || row.replying)
      width: parent.width
      height: words.implicitHeight + (peek.visible ? peek.height : 0) + (marks.visible ? marks.implicitHeight + Style.space(2) : 0) + (changes.visible ? changes.height + Style.space(4) : 0) + 2 * pad
      radius: Theme.radius(Style.space(10))
      color: Theme.fill(Util.alpha("#000000", 0.3))
      border { width: Theme.hem; color: Theme.hemColor }
      Code {
        id: words
        objectName: "permCode"
        x: code.pad; y: code.pad
        width: parent.width - 2 * code.pad
        // What is whole is drawn as the rows Python cut (permProbe checked that none wraps); the rest is only a start.
        text: !row.perm ? "" : row.whole ? (row.perm.rows || []).join("\n") : row.perm.text
        maximumLineCount: row.whole ? 1000 : 3
      }
      // The line after the three, dim: there is more of it.
      Item {
        id: peek
        visible: !row.whole && words.truncated
        x: code.pad; y: words.y + words.implicitHeight
        width: words.width
        height: words.implicitHeight / 3
        clip: true
        opacity: 0.4
        Code { y: -words.implicitHeight; width: parent.width; text: words.text }
      }
      Plain {
        id: marks
        objectName: "permLines"
        visible: !!row.perm && row.perm.lines !== ""
        x: code.pad; y: words.y + words.implicitHeight + (peek.visible ? peek.height : 0) + Style.space(2)
        font.pixelSize: Style.font.caption
        color: row.otok.dim(0.7)
        text: row.perm ? row.perm.lines : ""
      }
      // The change of a file: a row for each, what goes red and what comes green, as Python cut them (Service.permOk checked that none wraps again).
      // Only what is whole is drawn; the kind of a row is its data, never read from its text.
      Column {
        id: changes
        objectName: "permDiff"
        visible: row.whole && (row.perm.diff || []).length > 0
        x: 0; y: words.y + words.implicitHeight + (marks.visible ? marks.implicitHeight + Style.space(2) : 0) + Style.space(4)
        width: code.width
        Repeater {
          model: changes.visible ? row.perm.diff : []
          Rectangle {
            id: change
            required property var modelData
            objectName: "diffRow"
            readonly property string kind: modelData.k
            readonly property color tint: kind === "-" ? Theme.diffOld : kind === "+" ? Theme.diffNew : "transparent"
            width: parent.width
            height: diffLine.implicitHeight
            color: Theme.fill(kind === "-" || kind === "+" ? Util.alpha(tint, 0.24) : "transparent")
            Rectangle { objectName: "diffLineMark"; visible: Theme.wire && change.tint.a > 0; width: 2; height: parent.height; color: change.tint }
            Code {
              id: diffLine
              objectName: "diffText"
              x: code.pad
              width: words.width
              opacity: change.kind === "…" ? 0.6 : 1
              text: " " + (row.otok.permRow(change.modelData) || " ").slice(1)  // the sign has its own column, drawn over its space
            }
            Code {
              objectName: "diffSign"
              x: code.pad
              width: diffLine.width
              font.bold: true
              color: change.kind === "-" ? Theme.diffOldInk : change.kind === "+" ? Theme.diffNewInk : Commons.Color.popups.text
              opacity: diffLine.opacity
              text: (row.otok.permRow(change.modelData) || " ").charAt(0)
            }
          }
        }
      }
    }
    Plain {
      id: more
      objectName: "rowSaid"
      bottomPadding: Style.space(4)
      visible: row.big && !row.overview && row.kind !== "need" && row.said !== "" && row.said !== row.job.text
      width: parent.width
      font.pixelSize: Style.font.bodySmall
      color: row.otok.dim(row.ask !== "" ? 0.65 : 0.85)
      wrapMode: Text.Wrap
      maximumLineCount: 14
      text: row.said
    }
    Column {
      width: parent.width
      spacing: Style.space(3)
      visible: row.replying && !row.typing && !row.perm
      Repeater {
        model: row.replying && !row.typing && !row.perm ? (row.own ? [row.picked] : row.v && row.v.own !== "" ? row.options.concat([row.v.own]) : row.options) : []
        Answer {
          objectName: "answer"
          required property var modelData
          required index
          width: parent.width
          text: modelData
          note: row.own ? "" : row.notes[index] || ""
          best: !row.own && row.best === index
          checkable: !row.own && !!row.v && (row.v.q.multi || index >= row.options.length)
          checked: !row.own && !!row.v && (row.otok.ticked(row.job, modelData) || modelData === row.v.own)
          number: index >= row.options.length ? "\u270E" : row.otok.keys && !row.own ? index + 1 : ""  // after the offered ones: his own words
          tint: row.tint
          filledInk: row.otok.filledInk
          from: main.width
          arrives: row.arrives()
          enabled: !row.busy
          picked: row.busy && modelData === row.picked
          onClicked: row.otok.click(row.job, modelData)
        }
      }
      // Before sending, what he answered to each question: the question small, the answer under it.
      Repeater {
        model: row.v && row.v.review && !row.busy ? row.v.rows : []
        Rectangle {
          required property var modelData
          objectName: "review"
          width: parent.width
          height: said.implicitHeight + Style.space(14)
          radius: Theme.radius(Style.space(10))
          color: Theme.fill(Theme.fg(0.06))
          border { width: Theme.hem; color: Theme.hemColor }
          Column {
            id: said
            x: Style.space(10); y: Style.space(7)
            width: parent.width - 2 * x
            Plain { width: parent.width; font.pixelSize: Style.font.caption; color: row.otok.dim(0.7); wrapMode: Text.Wrap; maximumLineCount: 3; text: modelData.ask }
            Plain { objectName: "reviewAnswer"; width: parent.width; font.pixelSize: Style.font.bodySmall; wrapMode: Text.Wrap; maximumLineCount: 6; text: modelData.text }
          }
        }
      }
      // Not answers: as a row of their own under them, signs with their words in the bubble; with several answers or
      // questions the green one goes on, and takes the rest of the row.
      Row {
        id: others
        visible: !row.own
        topPadding: Style.space(2)
        width: parent.width
        spacing: Style.space(B.GAP)
        enabled: !row.busy
        Chip { id: ownWords; objectName: "ownWords"; visible: !(row.v && row.v.review); glyph: "\u{F03EB}"; hue: Theme.own; text: "Drugo\u2026"; tipLeft: true; number: row.otok.keys ? row.options.length + 1 : ""; onClicked: row.otok.startTyping(row.job) }
        Chip { id: openChat; glyph: "\u{F03CC}"; hue: Theme.open; text: row.openText; tipLeft: !ownWords.visible; onClicked: row.otok.openJob(row.job) }
        Chip {
          objectName: "forward"
          visible: !!row.v
          enabled: !!row.v && row.v.can
          width: others.width - openChat.width - others.spacing - (ownWords.visible ? ownWords.width + others.spacing : 0)
          tint: Theme.green; glow: 1; ink: row.otok.filledInk
          number: row.otok.keys ? "\u21B5" : ""
          text: row.v ? row.v.label : ""
          onClicked: if (Date.now() - row.otok.movedAt > 400) row.otok.forward(row.job)  // not a second click meant for the card before
        }
      }
    }
    // Allow, refuse, or see it in Claude. What cannot be shown as it is has no green one.
    Row {
      id: decision
      objectName: "permButtons"
      visible: row.decides
      parent: row.permTop ? permSlot : extra
      topPadding: row.permTop ? 0 : Style.space(2)
      spacing: Style.space(B.GAP)
      enabled: !row.busy
      PermAnswer { objectName: "permAllow"; visible: row.options.indexOf(text) >= 0; text: row.otok.permOptions[0]; glyph: "\u{F012C}"; tint: Theme.green; number: row.otok.keys ? "1" : ""; picked: row.busy && row.picked === text; onClicked: row.otok.click(row.job, text) }
      PermAnswer { objectName: "permRefuse"; text: row.otok.permOptions[1]; glyph: "\u{F0156}"; tint: Theme.refuse; number: row.otok.keys ? "2" : ""; picked: row.busy && row.picked === text; onClicked: row.otok.click(row.job, text) }
      Chip { glyph: "\u{F03CC}"; hue: Theme.open; number: row.otok.keys ? "3" : ""; text: row.openText; tipBelow: row.permTop; tipRight: row.permTop; onClicked: row.otok.openJob(row.job) }
      Chip { visible: row.overview; glyph: "\u{F04B2}"; tip: "Za 10 min"; onClicked: row.otok.snooze(row.job) }
      Chip { visible: row.overview; glyph: "\u{F012C}"; tip: "Pročitano"; ink: row.otok.dim(0.7); onClicked: row.otok.settle(row.job, false) }
    }
    Field {
      visible: row.typing
      lit: true
      tint: row.tint
      TextInput {
        id: field
        anchors { fill: parent; leftMargin: Style.space(12); rightMargin: Style.space(12) }
        verticalAlignment: TextInput.AlignVCenter
        font.family: Style.font.family
        font.pixelSize: Style.font.bodySmall
        color: Commons.Color.popups.text
        selectionColor: Util.alpha(row.tint, 0.4)
        clip: true
        maximumLength: 2000
        readOnly: row.sending
        // Focus comes with the keyboard the island takes for typing.
        onVisibleChanged: { if (visible) { text = ""; forceActiveFocus() } }
        onActiveFocusChanged: row.otok.keyed = activeFocus
        onTextChanged: if (row.typing) row.otok.typed = text
        Keys.onReturnPressed: if (row.v) row.otok.ownWords(row.job, text); else row.otok.answer(row.to, text)
        Keys.onEnterPressed: if (row.v) row.otok.ownWords(row.job, text); else row.otok.answer(row.to, text)
        Keys.onEscapePressed: row.otok.leaveField(text)
        Plain {
          anchors.verticalCenter: parent.verticalCenter
          visible: field.text === ""
          font.pixelSize: Style.font.bodySmall
          color: Theme.sheer ? Theme.fg(0.55) : row.otok.dim(0.65)
          text: row.v ? "Odgovor, Enter potvrđuje, Esc odustaje" : "Odgovor, Enter šalje, Esc odustaje"
        }
      }
    }
    // The one thing to do here. For a question it turns into the answers.
    Row {
      id: buttons
      visible: row.big && !row.group && !row.decides && !row.replying && !row.typing && !row.busy && !row.talked
      spacing: Style.space(B.GAP)
      Rectangle {
        id: main
        objectName: "rowMain"
        readonly property bool strong: row.alert
        readonly property color ink: !strong ? Commons.Color.popups.text : Theme.wire ? row.tint : row.otok.filledInk
        // In the overview every question's buttons start on one line, whatever its first one says (Damir 7.12.2026.).
        width: Math.max(mainRow.implicitWidth + Style.space(26), row.overview && row.kind === "need" ? widest.implicitWidth + Style.space(26) : 0)
        height: Style.space(B.SIZE)
        Row {
          id: widest  // the longest it says, measured like mainRow
          visible: false
          spacing: Style.space(7)
          Plain { elide: Text.ElideNone; font.pixelSize: Style.font.body; text: "\u{F0365}" }
          Plain { elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; font.bold: true; text: "Otvori T3 Code" }
        }
        radius: Theme.radius(height / 2)
        color: Theme.fill(strong ? (mainMouse.containsMouse ? Qt.lighter(row.tint, 1.15) : row.tint) : Theme.fg(mainMouse.containsMouse ? 0.16 : 0.09))
        border.width: Theme.edgeWidth(0, false)
        border.color: Theme.edge("transparent", mainMouse.containsMouse, false, strong ? row.tint : "")
        scale: mainMouse.pressed ? 0.96 : 1
        Behavior on color { ColorAnimation { duration: Style.duration(140) } }
        Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
        Row {
          id: mainRow
          anchors.centerIn: parent
          spacing: Style.space(7)
          Plain {
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideNone
            font.pixelSize: Style.font.body
            color: main.ink
            text: row.kind === "need" || row.talks ? "\u{F0365}" : row.kind === "error" ? "\u{F05D6}" : "\u{F0054}"
            // It leans towards the words under the mouse.
            transform: Translate { x: mainMouse.containsMouse ? Style.space(2) : 0; Behavior on x { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } } }
          }
          Plain {
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideNone
            font.pixelSize: Style.font.bodySmall
            font.bold: main.strong
            color: main.ink
            text: row.talks ? "Odgovori" : row.kind === "need" ? (row.answerable ? "Odgovori" : row.openText) : row.kind === "error" ? "Pogledaj" : row.openText
          }
        }
        MouseArea {
          id: mainMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: if (row.kind === "need" || row.talks) row.otok.startReply(row.to); else row.otok.openJob(row.job)
        }
      }
      Chip { visible: row.talks; glyph: "\u{F03CC}"; hue: Theme.open; text: row.openText; onClicked: row.otok.openJob(row.job) }
      Chip {
        visible: row.kind === "done" && !row.many && row.said !== ""
        glyph: "\u{F018F}"; done: copied.running  // the copy sign, then a check that draws itself
        tip: copied.running ? "Kopirano" : row.talks ? "Kopiraj" : "Kopiraj sažetak"
        onClicked: { row.otok.copy(row.job); copied.restart() }
        Timer { id: copied; interval: 2000 }
      }
      Chip { visible: row.overview; glyph: "\u{F04B2}"; tip: "Za 10 min"; onClicked: row.otok.snooze(row.job) }
      Chip { visible: row.overview; glyph: "\u{F012C}"; tip: "Pročitano"; ink: row.otok.dim(0.7); onClicked: row.otok.settle(row.job, false) }
    }
    Plain {
      visible: row.reply !== "" && !row.busy
      width: parent.width
      font.pixelSize: Style.font.bodySmall
      color: row.otok.ink(Theme.urgent)
      text: "Nije poslano: " + row.reply
    }
  }
  // What a question's job said (Amp's description, for one) is not drawn for good: while the mouse is on the question
  // the island draws it in a bubble under the card (Island.qml), and this only tells which words.
  // The words of what Claude does, with the time that is not on the row (1.72.0); in the bubble under the card, as the question's.
  readonly property string doingTip: !doing.any ? "" : [D.stepTip(D.stepsOf(job)), D.loadTip(D.loadOf(job), otok.percent), otok.duration(Math.max(0, otok.now - job.since))].filter(Boolean).join(" · ")
  readonly property string askHint: live && askHover.hovered && big && !overview && kind === "need" && said !== job.text ? said
      : live && doingHover.hovered && doing.any ? doingTip : ""
}
