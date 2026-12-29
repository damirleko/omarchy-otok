import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Doing.js" as D
import "Wave.js" as W

// One activity on top of the big overview (1.70.0), as a card 64 high: the picture or the cover, the name, one fact,
// and on the right what can be done (the buttons of the song, the end of the recording, deleting a reminder). The ground
// is drawn from the colors of the cover or of the face, only from three by two points of it, so no detail of it shows.
// A line at the bottom: full where the end is known (the song, a reminder), else a light that goes along the edge.
// The card is tied to its activity (`act`): new data changes what it says, not the card. What ended while the row stood
// still keeps what it said, without the buttons (they would do nothing). An agent that is Claude has on the right the sign of what
// it does now (writes, a command, looks, tests) and, when its plan has steps, "3 / 6", and the line under the words is divided
// by the steps (1.71.0); before them, in yellow, how full its conversation is, from 80 % (1.72.0). watch.py reads all of it from
// its transcript, never what is in a command or a file (Doing.qml). Claude in T3 Code has a small T3 in the corner of its face.
// While tests run (1.78.0) the card says "testovi" with a flask, the line under it fills by how long the past runs of the same command took (and
// never gets to the end), and the result stands 6 s from when the card first saw it: the line full and green with a check, or red with a cross.
// After Damir's merge (1.78.0) the checks on main are a card of their own: "#530 u mainu", "provjere", "4/6", and a purple line that fills by done / total.
// Helper agents that work (1.78.0): "2/4" in the place of the steps, a part of the line for each (a ring for one, with what it does).
// The card of the music (1.77.0) is 100 high: above the cover, the words and five dashes that follow the sound (Wave.qml), under them
// the three buttons in a row of their own; its ground is the color of the cover that goes from the left, smoothly, into the dark (grey, or
// none: the theme's, as before).
// Alone it is over both columns (1.91.0), 86 high, in one row: the cover 66, the words, the three buttons (play in a light circle) and a long wave of the last 2 s of the sound.
ClippingRectangle {
  id: card
  required property var view
  required property var otok
  required property var act
  property real go: 0.5  // where the light is, 0 to 1 (one clock for all the cards, see ActivityStrip)
  readonly property int cutMost: 12  // a plan of more steps is one filled line, not pieces
  readonly property bool narrow: width < Style.space(330)
  readonly property bool light: view.lightTheme
  readonly property color text1: Commons.Color.popups.text
  readonly property bool twoRows: act.kind === "music"
  property bool wide: false  // the music alone, over both columns (1.91.0)
  readonly property real wideKeysAt: 0.458  // the middle of the play button, as a part of the width
  readonly property real wideWaveAt: 0.554  // where the long wave begins
  readonly property var coverHue: twoRows && otok.sound ? otok.sound.hue : null
  // The ground of the music with a cover: { from, mid, to } (Wave.js), the words read on it at least 4.5 to 1.
  readonly property var wash: coverHue ? W.wash(coverHue, Theme.ground, text1, 0.72) : null

  MusicInfo { id: song; otok: card.otok; active: card.view.live && card.view.visible && card.act.kind === "music" }

  // What it is read from, live; null when it is over.
  readonly property var row: act.kind === "agent" ? view.agentRow(act.rid) : null
  readonly property var job: row ? (view.fresh[row.id] || row).jobs[0] || null : null
  readonly property var rem: act.kind === "reminder" ? otok.film.reminders.find(function(r) { return r.timer === card.act.timer }) || null : null
  readonly property var player: act.kind === "music" ? song.player : null
  // The checks on main after Damir's merge (1.78.0), read live from the service; null when they are over.
  readonly property var merge: act.kind === "main" ? otok.mains.find(function(m) { return m.key === card.act.mkey }) || null : null
  readonly property color purple: view.signInk.prs
  readonly property int mergeTotal: merge ? Math.max(0, Math.floor(Number(merge.total)) || 0) : 0
  readonly property int mergeDone: merge ? Math.min(mergeTotal, Math.max(0, Math.floor(Number(merge.done)) || 0)) : 0
  readonly property bool going: act.kind === "rec" ? otok.film.rec > 0 : act.kind === "music" ? !!player : act.kind === "agent" ? !!job : act.kind === "main" ? !!merge : !!rem
  readonly property bool ended: !going

  // Tests that run and their result (1.78.0). The result is the card's own: it stands RESULT_MS from the first sight, though watch.py takes it away
  // sooner, and the same `at` is never shown twice.
  // `otok.now` runs only while the overview is looked at, so when the card opens it may be old: then the real time is the time.
  function clock() { var real = Date.now(); return real - otok.now > 1500 ? real : otok.now }
  readonly property var testing: job ? D.testingOf(job) : null
  readonly property bool testRun: !ended && !!testing
  readonly property real testFill: testing ? D.testFill((clock() - testing.since) / 1000, testing.expect) : 0
  property var res: null
  property double resAt: -1
  property double resSeen: 0
  readonly property bool resOn: !ended && res !== null
  readonly property bool resOk: res !== null && res.ok === true
  readonly property color resTone: otok.ink(resOk ? Theme.green : Theme.urgent)
  readonly property var agents: job ? D.agentsOf(job) : null
  readonly property bool testLine: testRun && !resOn && testing.expect > 0
  readonly property bool partsOn: !ended && !resOn && !testLine && !!agents && agents.n > 1
  readonly property bool stepsOn: !ended && !resOn && !testLine && !partsOn && !!d.steps
  function syncResult() {
    var j = job
    if (!j) return
    if (j.testing) { res = null; return }
    var r = j.result
    if (r && typeof r.at === "number" && r.at !== resAt) { res = r; resAt = r.at; resSeen = clock() }
    if (res !== null && clock() - resSeen >= D.RESULT_MS) res = null
  }
  onJobChanged: syncResult()
  Connections { target: card.otok; function onNowChanged() { card.syncResult() } }

  // A very long title would push the time out of the bubble (6 lines): its end is cut.
  function tipTitle(t) { return t.length > 110 ? t.slice(0, 109) + "\u2026" : t }
  function pictureOf(j) { return j.avatar ? Qt.resolvedUrl("assets/" + j.avatar + ".png") : view.doneIcon(j) }
  // What the card says now, as plain values; `held` is the last of them, for a card whose activity is over.
  readonly property var fresh: !going || (act.kind === "rec" && !(otok.film.rec > 0)) ? null : act.kind === "music" ? ({
      title: player.trackTitle || "", datum: player.trackArtist || player.identity || "", art: song.art, who: "",
      track: song.timed ? song.position / song.length : -1, paused: player.isPlaying !== true, busy: false, long: false, hue: coverHue || Theme.accent,
      tip: tipTitle(player.trackTitle || "") + "\n" + [player.trackArtist, player.identity].filter(Boolean).join(" · ")
        + (song.timed ? "\n" + song.clock(song.position) + " / " + song.clock(song.length) : "") + (player.isPlaying !== true ? " · pauzirano" : "") })
    : act.kind === "agent" ? ({
      title: job.text || job.name || "", datum: "", art: "", who: pictureOf(job), avatar: job.avatar || "", worker: job.worker === true,
      icon: view.doneIcon(job), track: -1, paused: false, busy: true, long: otok.now - job.since > otok.longMs, hue: Theme.accent, job: job,
      doing: D.signOf(job), steps: D.stepsOf(job), agents: D.agentsOf(job), load: D.loadOf(job), badge: view.otok.appBadge(job),
      tip: [job.text ? job.name : "", D.stepTip(D.stepsOf(job)), D.loadTip(D.loadOf(job), otok.percent), otok.duration(Math.max(0, otok.now - job.since)), job.said].filter(Boolean).join(" · ") })
    : act.kind === "main" ? ({
      title: "#" + merge.number + " u mainu", datum: "provjere", art: "", who: "", track: mergeDone / Math.max(1, mergeTotal), paused: false, busy: false, long: false,
      hue: purple, count: mergeDone + "/" + mergeTotal, merge: merge,
      tip: "#" + merge.number + " u mainu" + (merge.title ? ": " + merge.title : "") + "\n" + mergeDone + " od " + mergeTotal + " provjera" })
    : act.kind === "rec" ? ({
      title: otok.film.recTime, datum: "", art: "", who: "", track: -1, paused: false, busy: true, long: false, hue: Theme.urgent, tip: "" })
    : ({
      title: rem.label || "", datum: Qt.formatTime(new Date(rem.at), "HH:mm"), art: "", who: "", track: otok.film.part(rem) / 100, paused: false,
      busy: false, long: false, hue: Theme.accent,
      tip: (rem.label || "") + (otok.film.until ? "\nza " + otok.film.until(rem) : "") })
  property var held: ({ title: "", datum: "", art: "", who: "", track: -1, paused: false, busy: false, long: false, hue: Theme.accent, doing: "", steps: null, agents: null, load: 0, badge: "", tip: "" })
  onFreshChanged: if (fresh) held = fresh
  Component.onCompleted: { if (fresh) held = fresh; syncResult() }
  readonly property var d: fresh || held
  // What stands in the second line: the result, else that tests run, else the helpers, else what the agent said.
  readonly property string datumText: ended ? d.datum : resOn ? String(res.text || "") : testRun ? "testovi" : agents ? D.agentsWords(agents) || d.datum : d.datum
  readonly property var taskBadge: card.act.kind === "agent" && !card.ended && card.job && card.view && card.view.taskForJob ? card.view.taskForJob(card.job) : null
  // The bubble is the overview's own (a card clips what is in it): the name of the button while the mouse is on it, else
  // what the card says.
  readonly property string endTip: stopKey.hovered ? stopKey.tip : dropKey.hovered ? dropKey.tip : agentTaskChip.hovered ? agentTaskChip.tip : ""
  readonly property string cardTipText: act.kind === "agent" && name.truncated && d.title !== "" && String(d.tip || "").indexOf(d.title) < 0
    ? d.title + (d.tip ? "\n" + d.tip : "") : d.tip
  readonly property string tipText: endTip || cardTipText
  readonly property bool hovered: aim.hovered
  readonly property bool cardTip: true  // its bubble may have 6 lines (the others 4)

  radius: Theme.radius(Style.space(16))
  color: Theme.fill(wash ? wash.to : Util.alpha(d.hue, d.art || d.who ? 0.1 : 0.2))
  // The music with a cover: one color that goes from the left into the dark, nothing else under the words.
  Rectangle {
    objectName: "cardGradient"
    visible: !!card.wash && !Theme.wire
    anchors.fill: parent
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: card.wash ? card.wash.from : "transparent" }
      GradientStop { position: W.WASH_MID; color: card.wash ? card.wash.mid : "transparent" }
      GradientStop { position: 1; color: card.wash ? card.wash.to : "transparent" }
    }
  }
  // The others: the colors of the cover or of the face, the picture in 3 by 2 points, drawn out smoothly over the card.
  Image { objectName: "cardWash"; visible: !card.wash && !Theme.wire; anchors.fill: parent; source: card.wash ? "" : card.d.art || card.d.who; fillMode: Image.Stretch; smooth: true; sourceSize.width: 3; sourceSize.height: 2 }
  // Dimmed so the words read on any cover, a white one or a black one: a little less while it plays than while it is paused.
  Rectangle { visible: !card.wash && !Theme.wire; anchors.fill: parent; color: Util.alpha(Theme.ground, card.light ? (card.d.paused ? 0.92 : 0.86) : card.d.paused ? 0.84 : 0.72) }
  Rectangle { visible: !card.wash && !Theme.wire; anchors.fill: parent; color: Util.alpha(card.text1, 0.06) }

  // The result of tests: a wash of green or red over the ground, under the icon and the words.
  Rectangle {
    objectName: "cardResultWash"
    visible: card.resOn && !Theme.wire
    anchors.fill: parent
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: Util.alpha(card.resTone, 0.3) }
      GradientStop { position: 1; color: Util.alpha(card.resTone, 0.05) }
    }
  }
  HoverHandler { id: aim }
  onHoveredChanged: view.tipHover(card, tipText)
  onTipTextChanged: {
    if (view.tipRow === card) { if (tipText) view.tipText = tipText; else view.tipOff(card) }
    else if (hovered && tipText) view.tipHover(card, tipText)
  }
  Component.onDestruction: view.tipOff(card)
  // A click on an agent does what a click on its row of the line did; on the checks of main it opens the pull request.
  MouseArea {
    objectName: "cardOpen"
    anchors.fill: parent
    enabled: (card.act.kind === "agent" || card.act.kind === "main") && !card.ended
    cursorShape: Qt.PointingHandCursor
    onClicked: { card.view.tipOff(card); if (card.act.kind === "main") card.otok.openPr(card.d.merge); else card.otok.openJob(card.d.job) }
  }

  // What is above the buttons of the music: the cover, the words and the dashes are centered in it; for the others it is the whole card.
  Item { id: upper; width: parent.width; height: card.twoRows && !card.wide ? Style.space(64) : card.height }
  // Over both columns: a soft light of the cover's color round the cover, and a thin edge round the card (1.91.0).
  Repeater {
    model: card.wide && !Theme.wire ? 4 : 0
    Rectangle {
      required property int index
      readonly property real out: Style.space(3) * (index + 1)
      x: icon.x - out; y: icon.y - out; width: icon.width + 2 * out; height: width; radius: Theme.radius(Style.space(14) + out)
      color: Util.alpha(card.d.hue || card.text1, 0.07)
    }
  }
  Rectangle {
    objectName: "cardRim"
    visible: card.wide || Theme.hem > 0
    anchors.fill: parent
    radius: card.radius
    color: "transparent"
    border { width: 1; color: Theme.edge(Util.alpha(card.text1, 0.12), card.hovered, false, card.resOn ? card.resTone : card.d.hue || "") }
  }
  Item {
    id: icon
    objectName: "cardIcon"
    x: Style.space(10)
    anchors.verticalCenter: upper.verticalCenter
    width: Style.space(card.wide ? 66 : 44); height: width
    Face {
      visible: card.act.kind === "agent"
      width: parent.width
      radius: Theme.radius(Style.space(11))
      avatar: card.d.avatar || ""
      worker: card.d.worker === true
      appIcon: card.d.icon || ""
    }
    // Claude in T3 Code: the face of Claude, and a small T3 in its corner.
    Image {
      objectName: "cardBadge"
      visible: card.act.kind === "agent" && !!card.d.badge
      x: parent.width - width + Style.space(3); y: parent.height - height + Style.space(3)
      width: Style.space(20); height: width
      source: card.d.badge || ""
      sourceSize: Qt.size(width * 2, height * 2)
      mipmap: true
    }
    ClippingRectangle {
      visible: card.act.kind !== "agent"
      anchors.fill: parent
      radius: Theme.radius(Style.space(card.wide ? 14 : 11))
      color: Theme.fill(card.act.kind === "main" ? Util.alpha(card.purple, 0.2) : Util.alpha(card.text1, 0.1))
      Image { id: cover; objectName: "cardCover"; anchors.fill: parent; source: card.d.art; sourceSize.width: 128; sourceSize.height: 128; fillMode: Image.PreserveAspectCrop; asynchronous: true }
      Plain { anchors.centerIn: parent; visible: card.act.kind === "music" && cover.status !== Image.Ready; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F075A}" }
      Rectangle { anchors.centerIn: parent; visible: card.act.kind === "rec"; width: Style.space(14); height: width; radius: Theme.dot(width); color: Theme.urgent }
      Plain { anchors.centerIn: parent; visible: card.act.kind === "main"; elide: Text.ElideNone; font.pixelSize: Style.font.title * 1.2; color: card.text1; text: "\u{F062C}" }
      Gauge { anchors.centerIn: parent; visible: card.act.kind === "reminder"; width: Style.space(26); height: width; tint: Theme.accent; pct: card.rem ? card.otok.film.part(card.rem) : 0 }
      // A line of its own: a border of the clipping rectangle would move what is in it.
      Rectangle { visible: Theme.wire; anchors.fill: parent; color: "transparent"; border { width: 1; color: Theme.edge("transparent", false, false, card.act.kind === "main" ? card.purple : "") } }
    }
  }
  Column {
    id: textCol
    anchors { left: icon.right; leftMargin: Style.space(12); right: card.wide ? keys.left : card.twoRows ? dashes.left : ends.left; rightMargin: Style.space(12); verticalCenter: upper.verticalCenter }
    spacing: Style.space(1)
    // A long name goes into a second line (the artist is then in the bubble); an agent's stays one line.
    Plain {
      id: name
      objectName: "cardTitle"
      width: agentTaskChip.visible ? Math.min(implicitWidth, Math.max(0, parent.width - agentTaskChip.width - Style.space(10))) : parent.width
      font.pixelSize: card.wide ? Style.font.subtitle : Style.font.body
      font.bold: true
      text: card.d.title
      wrapMode: card.act.kind === "agent" ? Text.NoWrap : Text.Wrap
      maximumLineCount: card.act.kind === "agent" ? 1 : 2
    }
    Row {
      width: parent.width
      spacing: Style.space(6)
      Plain {
        id: flask
        objectName: "cardTestMark"
        visible: card.testRun && !card.resOn && name.lineCount < 2
        font.pixelSize: Style.font.bodySmall
        elide: Text.ElideNone
        color: card.otok.ink(Theme.green)
        text: D.MARKS.test.glyph
      }
      Plain { objectName: "cardDatum"; visible: text !== "" && name.lineCount < 2; width: parent.width - (flask.visible ? flask.width + parent.spacing : 0); font.pixelSize: card.wide ? Style.font.body : Style.font.bodySmall; color: card.otok.dim(0.85); text: card.datumText }
    }
  }
  LinearChip {
    id: agentTaskChip
    objectName: "agentTaskChip"
    otok: card.otok
    task: card.taskBadge
    x: textCol.x + name.width + Style.space(10)
    y: textCol.y + name.y + (name.height - height) / 2
    onClicked: { card.view.tipOff(card); card.view.openTaskDetail(card.taskBadge) }
  }
  Wave {
    id: dashes
    objectName: "cardWave"
    visible: card.twoRows && !card.wide && !card.ended
    anchors { right: parent.right; rightMargin: Style.space(14); verticalCenter: upper.verticalCenter }
    sound: card.otok.sound || null
    seen: visible && card.view.live && card.view.visible
    // the lightest of what is under it: the ground there is not one color
    ground: card.wash ? [W.washAt(card.wash, x / card.width), W.washAt(card.wash, (x + width) / card.width)] : Theme.ground
    fallback: card.text1
    most: Style.space(30); dash: Style.space(4); gap: Style.space(3)
  }
  Wave {
    id: longWave
    objectName: "cardLongWave"
    visible: card.wide && !card.ended
    x: card.width * card.wideWaveAt
    width: card.width - x - Style.space(26)
    anchors.verticalCenter: parent.verticalCenter
    sound: card.otok.sound || null
    seen: visible && card.view.live && card.view.visible
    ground: card.wash ? [W.washAt(card.wash, x / card.width), W.washAt(card.wash, (x + width) / card.width)] : Theme.ground
    fallback: card.text1
    bars: 50
    most: Style.space(42); dash: Style.space(4); gap: (width - bars * dash) / (bars - 1)
  }
  Row {
    id: keys
    objectName: "cardKeys"
    visible: card.twoRows && !card.ended
    x: card.wide ? card.width * card.wideKeysAt - width / 2 : (card.width - width) / 2
    y: card.wide ? (card.height - height) / 2 : upper.height + (card.height - Style.space(3) - upper.height - height) / 2
    spacing: Style.space(card.wide ? 30 : 26)
    MusicKey { objectName: "cardPrev"; font.pixelSize: card.wide ? Style.font.title * 1.5 : Style.font.title; text: "\u{F04AE}"; can: !!card.player && card.player.canGoPrevious === true; onClicked: card.player.previous() }
    MusicKey {
      id: playKey
      objectName: "cardPlay"; text: card.player && card.player.isPlaying ? "\u{F03E4}" : "\u{F040A}"; can: !!card.player && card.player.canTogglePlaying === true; onClicked: card.player.togglePlaying()
      // Over both columns the play button is dark in a light circle (1.91.0).
      color: card.wide && !Theme.wire ? Theme.ground : card.text1
      font.pixelSize: card.wide ? Style.font.title * 1.3 : Style.font.title
      opacity: !can ? 0.35 : card.wide ? 1 : hovered ? 1 : 0.8
      Rectangle { objectName: "cardPlayDisc"; z: -1; visible: card.wide; anchors.centerIn: parent; width: Style.space(38); height: width; radius: Theme.radius(width / 2); color: Theme.fill(card.text1); border.width: Theme.edgeWidth(0, false); border.color: Theme.edge("transparent", playKey.hovered, false) }
    }
    MusicKey { objectName: "cardNext"; font.pixelSize: card.wide ? Style.font.title * 1.5 : Style.font.title; text: "\u{F04AD}"; can: !!card.player && card.player.canGoNext === true; onClicked: card.player.next() }
  }
  Row {
    id: ends
    objectName: "cardEnds"
    anchors { right: parent.right; rightMargin: Style.space(14); verticalCenter: parent.verticalCenter }
    spacing: Style.space(card.narrow ? 14 : 22)
    Doing {
      otok: card.otok
      prefix: "card"
      gap: ends.spacing
      anchors.verticalCenter: parent.verticalCenter
      shown: !card.ended && card.act.kind === "agent" && !card.resOn
      steps: card.d.steps
      agents: card.d.agents
      quiet: card.testRun
      live: card.view.live && card.view.visible
      sign: card.d.doing || ""
      load: card.d.load || 0
    }
    Plain { objectName: "cardMainCount"; visible: card.act.kind === "main" && !card.ended; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.title; font.bold: true; text: card.d.count || "" }
    Chip { id: stopKey; objectName: "cardStop"; bubble: false; visible: !card.ended && card.act.kind === "rec"; glyph: "\u{F04DB}"; tip: "Zaustavi"; tint: Theme.urgent; glow: 1; ink: card.otok.filledInk; onClicked: { card.view.takeByHand(card.act.id); card.otok.stopFilm() } }
    Chip { id: dropKey; objectName: "cardDrop"; bubble: false; visible: !card.ended && card.act.kind === "reminder"; glyph: "\u{F0156}"; tip: "Obriši"; onClicked: { card.view.takeByHand(card.act.id); card.otok.dropReminder(card.rem) } }
  }
  // The result of tests: the mark on the right (its wash is under the words, above).
  Ring {
    objectName: "cardResultMark"
    visible: card.resOn
    anchors { right: parent.right; rightMargin: Style.space(18); verticalCenter: parent.verticalCenter }
    width: Style.space(26)
    kind: card.resOk ? "done" : "error"
    cross: true
    tint: card.resTone
    live: card.view.live && card.view.visible
  }
  // The line under the words. A track only where the end is known (the song, a reminder); who works and the recording have
  // none: a light, faded at both ends, that goes along the edge (with reduced motion it stands in the middle).
  Item {
    objectName: "cardEdge"
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    height: Style.space(3)
    Rectangle { objectName: "cardTrack"; visible: card.d.track >= 0; anchors.fill: parent; color: Util.alpha(card.text1, 0.14) }
    Rectangle {
      objectName: "cardFill"
      visible: card.d.track >= 0
      width: parent.width * Math.max(0, Math.min(1, card.d.track)); height: parent.height; radius: Theme.radius(height / 2)
      color: card.act.kind === "reminder" ? card.otok.ink(Theme.accent) : card.act.kind === "main" ? card.purple : Util.alpha(card.text1, card.d.paused ? 0.6 : 0.9)
    }
    // The result of tests: the line full, green or red.
    Rectangle { objectName: "cardResultLine"; visible: card.resOn; anchors.fill: parent; radius: Theme.radius(height / 2); color: card.resTone }
    // Tests with a known time: a line that fills as the past runs did and never gets to the end.
    Rectangle { objectName: "cardTest"; visible: card.testLine; anchors.fill: parent; color: Util.alpha(card.text1, 0.14) }
    Rectangle {
      objectName: "cardTestFill"
      visible: card.testLine
      width: parent.width * card.testFill; height: parent.height; radius: Theme.radius(height / 2)
      color: card.otok.ink(Theme.green)
    }
    // Helpers: a part of the line for each, the ended ones full (a plan of more than cutMost is one filled line).
    Row {
      objectName: "cardParts"
      visible: card.partsOn && card.agents.n <= card.cutMost
      anchors.fill: parent
      spacing: Style.space(2)
      Repeater {
        model: card.partsOn && card.agents.n <= card.cutMost ? card.agents.n : 0
        Rectangle {
          required property int index
          objectName: "cardPart"
          readonly property string state: card.agents && index < card.agents.done ? "done" : "next"
          width: (parent.width - parent.spacing * (parent.children.length - 2)) / Math.max(1, card.agents ? card.agents.n : 1)
          height: parent.height
          radius: Theme.radius(height / 2)
          color: state === "done" ? Util.alpha(piece.tone, 0.9) : Util.alpha(card.text1, 0.14)
        }
      }
    }
    Rectangle {
      objectName: "cardPartBar"
      visible: card.partsOn && card.agents.n > card.cutMost
      anchors.fill: parent
      radius: Theme.radius(height / 2)
      color: Util.alpha(card.text1, 0.14)
      Rectangle {
        width: card.agents ? parent.width * Math.min(1, card.agents.done / card.agents.n) : 0
        height: parent.height
        radius: Theme.radius(height / 2)
        color: Util.alpha(piece.tone, 0.9)
      }
    }
    // With the steps of a plan: a part for each, the done ones full, the present one with the light, the rest faint.
    Row {
      objectName: "cardSteps"
      visible: card.stepsOn
      anchors.fill: parent
      spacing: Style.space(2)
      Repeater {
        model: card.d.steps && card.d.steps.of <= card.cutMost ? card.d.steps.of : 0
        Rectangle {
          id: part
          required property int index
          objectName: "cardStep"
          readonly property string state: card.d.steps ? (index + 1 < card.d.steps.n ? "done" : index + 1 === card.d.steps.n ? "now" : "next") : "next"
          width: (parent.width - parent.spacing * (parent.children.length - 2)) / Math.max(1, card.d.steps ? card.d.steps.of : 1)
          height: parent.height
          radius: Theme.radius(height / 2)
          clip: true
          color: state === "next" ? Util.alpha(card.text1, 0.14) : Util.alpha(piece.tone, state === "done" ? 0.9 : 0.45)
          Rectangle {
            objectName: part.state === "now" ? "cardStepLight" : ""
            visible: part.state === "now"
            width: parent.width * 0.6; height: parent.height
            x: (parent.width + width) * card.go - width
            gradient: Gradient {
              orientation: Gradient.Horizontal
              GradientStop { position: 0; color: Util.alpha(piece.tone, 0) }
              GradientStop { position: 0.5; color: piece.tone }
              GradientStop { position: 1; color: Util.alpha(piece.tone, 0) }
            }
          }
        }
      }
    }
    // Over cutMost steps the pieces would be dust: one line, filled as far as the plan is.
    Rectangle {
      objectName: "cardStepBar"
      visible: card.stepsOn && card.d.steps.of > card.cutMost
      anchors.fill: parent
      radius: Theme.radius(height / 2)
      clip: true
      color: Util.alpha(card.text1, 0.14)
      Rectangle {
        objectName: "cardStepFill"
        width: card.d.steps ? parent.width * Math.min(1, card.d.steps.n / card.d.steps.of) : 0
        height: parent.height
        radius: Theme.radius(height / 2)
        color: Util.alpha(piece.tone, 0.9)
      }
    }
    Rectangle {
      id: piece
      objectName: "cardLight"
      readonly property color tone: card.otok.ink(card.act.kind === "rec" ? Theme.urgent : card.d.long ? Theme.warning : Theme.accent)
      visible: card.d.busy && !card.ended && !card.resOn && !card.testLine && !card.partsOn && !card.d.steps
      width: parent.width * 0.6; height: parent.height
      x: (parent.width + width) * card.go - width
      gradient: Gradient {
        orientation: Gradient.Horizontal
        GradientStop { position: 0; color: Util.alpha(piece.tone, 0) }
        GradientStop { position: 0.5; color: piece.tone }
        GradientStop { position: 1; color: Util.alpha(piece.tone, 0) }
      }
    }
  }
}
