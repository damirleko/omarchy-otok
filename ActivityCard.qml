import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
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
// The card of the music (1.77.0) is 100 high: above the cover, the words and five dashes that follow the sound (Wave.qml), under them
// the three buttons in a row of their own; its ground is the color of the cover that goes from the left, smoothly, into the dark (grey, or
// none: the theme's, as before).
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
  readonly property var coverHue: twoRows && otok.sound ? otok.sound.hue : null
  // The ground of the music with a cover: { from, mid, to } (Wave.js), the words read on it at least 4.5 to 1.
  readonly property var wash: coverHue ? W.wash(coverHue, Commons.Color.popups.background, text1, 0.72) : null

  MusicInfo { id: song; otok: card.otok; active: card.view.live && card.view.visible && card.act.kind === "music" }

  // What it is read from, live; null when it is over.
  readonly property var row: act.kind === "agent" ? view.agentRow(act.rid) : null
  readonly property var job: row ? (view.fresh[row.id] || row).jobs[0] || null : null
  readonly property var rem: act.kind === "reminder" ? otok.film.reminders.find(function(r) { return r.timer === card.act.timer }) || null : null
  readonly property var player: act.kind === "music" ? song.player : null
  readonly property bool going: act.kind === "rec" ? otok.film.rec > 0 : act.kind === "music" ? !!player : act.kind === "agent" ? !!job : !!rem
  readonly property bool ended: !going

  // A very long title would push the time out of the bubble (6 lines): its end is cut.
  function tipTitle(t) { return t.length > 110 ? t.slice(0, 109) + "\u2026" : t }
  function pictureOf(j) { return j.avatar ? Qt.resolvedUrl("assets/" + j.avatar + ".png") : view.doneIcon(j) }
  // What the card says now, as plain values; `held` is the last of them, for a card whose activity is over.
  readonly property var fresh: !going || (act.kind === "rec" && !(otok.film.rec > 0)) ? null : act.kind === "music" ? ({
      title: player.trackTitle || "", datum: player.trackArtist || player.identity || "", art: song.art, who: "",
      track: song.timed ? song.position / song.length : -1, paused: player.isPlaying !== true, busy: false, long: false, hue: coverHue || Commons.Color.accent,
      tip: tipTitle(player.trackTitle || "") + "\n" + [player.trackArtist, player.identity].filter(Boolean).join(" · ")
        + (song.timed ? "\n" + song.clock(song.position) + " / " + song.clock(song.length) : "") + (player.isPlaying !== true ? " · pauzirano" : "") })
    : act.kind === "agent" ? ({
      title: job.name || "", datum: job.text || "", art: "", who: pictureOf(job), avatar: job.avatar || "", worker: job.worker === true,
      icon: view.doneIcon(job), track: -1, paused: false, busy: true, long: otok.now - job.since > otok.longMs, hue: Commons.Color.accent, job: job,
      doing: D.signOf(job), steps: D.stepsOf(job), load: D.loadOf(job), badge: view.otok.appBadge(job),
      tip: [D.stepTip(D.stepsOf(job)), D.loadTip(D.loadOf(job), otok.percent), otok.duration(Math.max(0, otok.now - job.since)), job.said].filter(Boolean).join(" · ") })
    : act.kind === "rec" ? ({
      title: otok.film.recTime, datum: "", art: "", who: "", track: -1, paused: false, busy: true, long: false, hue: Commons.Color.urgent, tip: "" })
    : ({
      title: rem.label || "", datum: Qt.formatTime(new Date(rem.at), "HH:mm"), art: "", who: "", track: otok.film.part(rem) / 100, paused: false,
      busy: false, long: false, hue: Commons.Color.accent,
      tip: (rem.label || "") + (otok.film.until ? "\nza " + otok.film.until(rem) : "") })
  property var held: ({ title: "", datum: "", art: "", who: "", track: -1, paused: false, busy: false, long: false, hue: Commons.Color.accent, doing: "", steps: null, load: 0, badge: "", tip: "" })
  onFreshChanged: if (fresh) held = fresh
  Component.onCompleted: if (fresh) held = fresh
  readonly property var d: fresh || held
  // The bubble is the overview's own (a card clips what is in it): the name of the button while the mouse is on it, else
  // what the card says.
  readonly property string endTip: stopKey.hovered ? stopKey.tip : dropKey.hovered ? dropKey.tip : ""
  readonly property string tipText: endTip || d.tip
  readonly property bool hovered: aim.hovered
  readonly property bool cardTip: true  // its bubble may have 6 lines (the others 4)

  radius: Style.space(16)
  color: wash ? wash.to : Util.alpha(d.hue, d.art || d.who ? 0.1 : 0.2)
  // The music with a cover: one color that goes from the left into the dark, nothing else under the words.
  Rectangle {
    objectName: "cardGradient"
    visible: !!card.wash
    anchors.fill: parent
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: card.wash ? card.wash.from : "transparent" }
      GradientStop { position: W.WASH_MID; color: card.wash ? card.wash.mid : "transparent" }
      GradientStop { position: 1; color: card.wash ? card.wash.to : "transparent" }
    }
  }
  // The others: the colors of the cover or of the face, the picture in 3 by 2 points, drawn out smoothly over the card.
  Image { objectName: "cardWash"; visible: !card.wash; anchors.fill: parent; source: card.wash ? "" : card.d.art || card.d.who; fillMode: Image.Stretch; smooth: true; sourceSize.width: 3; sourceSize.height: 2 }
  // Dimmed so the words read on any cover, a white one or a black one: a little less while it plays than while it is paused.
  Rectangle { visible: !card.wash; anchors.fill: parent; color: Util.alpha(Commons.Color.popups.background, card.light ? (card.d.paused ? 0.92 : 0.86) : card.d.paused ? 0.84 : 0.72) }
  Rectangle { visible: !card.wash; anchors.fill: parent; color: Util.alpha(card.text1, 0.06) }

  HoverHandler { id: aim }
  onHoveredChanged: view.tipHover(card, tipText)
  onTipTextChanged: {
    if (view.tipRow === card) { if (tipText) view.tipText = tipText; else view.tipOff(card) }
    else if (hovered && tipText) view.tipHover(card, tipText)
  }
  Component.onDestruction: view.tipOff(card)
  // A click on an agent does what a click on its row of the line did.
  MouseArea {
    objectName: "cardOpen"
    anchors.fill: parent
    enabled: card.act.kind === "agent" && !card.ended
    cursorShape: Qt.PointingHandCursor
    onClicked: { card.view.tipOff(card); card.otok.openJob(card.d.job) }
  }

  // What is above the buttons of the music: the cover, the words and the dashes are centered in it; for the others it is the whole card.
  Item { id: upper; width: parent.width; height: card.twoRows ? Style.space(64) : card.height }
  Item {
    id: icon
    objectName: "cardIcon"
    x: Style.space(10)
    anchors.verticalCenter: upper.verticalCenter
    width: Style.space(44); height: width
    Face {
      visible: card.act.kind === "agent"
      width: parent.width
      radius: Style.space(11)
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
      radius: Style.space(11)
      color: Util.alpha(card.text1, 0.1)
      Image { id: cover; objectName: "cardCover"; anchors.fill: parent; source: card.d.art; sourceSize.width: 128; sourceSize.height: 128; fillMode: Image.PreserveAspectCrop; asynchronous: true }
      Plain { anchors.centerIn: parent; visible: card.act.kind === "music" && cover.status !== Image.Ready; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F075A}" }
      Rectangle { anchors.centerIn: parent; visible: card.act.kind === "rec"; width: Style.space(14); height: width; radius: width / 2; color: Commons.Color.urgent }
      Gauge { anchors.centerIn: parent; visible: card.act.kind === "reminder"; width: Style.space(26); height: width; tint: Commons.Color.accent; pct: card.rem ? card.otok.film.part(card.rem) : 0 }
    }
  }
  Column {
    anchors { left: icon.right; leftMargin: Style.space(12); right: card.twoRows ? dashes.left : ends.left; rightMargin: Style.space(12); verticalCenter: upper.verticalCenter }
    spacing: Style.space(1)
    // A long name goes into a second line (the artist is then in the bubble); an agent's stays one line.
    Plain { id: name; objectName: "cardTitle"; width: parent.width; font.pixelSize: Style.font.body; font.bold: true; text: card.d.title; wrapMode: card.act.kind === "agent" ? Text.NoWrap : Text.Wrap; maximumLineCount: card.act.kind === "agent" ? 1 : 2 }
    Plain { objectName: "cardDatum"; visible: text !== "" && name.lineCount < 2; width: parent.width; font.pixelSize: Style.font.bodySmall; color: card.otok.dim(0.85); text: card.d.datum }
  }
  Wave {
    id: dashes
    objectName: "cardWave"
    visible: card.twoRows && !card.ended
    anchors { right: parent.right; rightMargin: Style.space(14); verticalCenter: upper.verticalCenter }
    sound: card.otok.sound || null
    seen: visible && card.view.live && card.view.visible
    // the lightest of what is under it: the ground there is not one color
    ground: card.wash ? [W.washAt(card.wash, x / card.width), W.washAt(card.wash, (x + width) / card.width)] : Commons.Color.popups.background
    fallback: card.text1
    most: Style.space(30); dash: Style.space(4); gap: Style.space(3)
  }
  Row {
    id: keys
    objectName: "cardKeys"
    visible: card.twoRows && !card.ended
    anchors.horizontalCenter: parent.horizontalCenter
    y: upper.height + (card.height - Style.space(3) - upper.height - height) / 2
    spacing: Style.space(26)
    MusicKey { objectName: "cardPrev"; text: "\u{F04AE}"; can: !!card.player && card.player.canGoPrevious === true; onClicked: card.player.previous() }
    MusicKey { objectName: "cardPlay"; text: card.player && card.player.isPlaying ? "\u{F03E4}" : "\u{F040A}"; can: !!card.player && card.player.canTogglePlaying === true; onClicked: card.player.togglePlaying() }
    MusicKey { objectName: "cardNext"; text: "\u{F04AD}"; can: !!card.player && card.player.canGoNext === true; onClicked: card.player.next() }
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
      shown: !card.ended && card.act.kind === "agent"
      steps: card.d.steps
      sign: card.d.doing || ""
      load: card.d.load || 0
    }
    Chip { id: stopKey; objectName: "cardStop"; bubble: false; visible: !card.ended && card.act.kind === "rec"; height: Style.space(28); glyph: "\u{F04DB}"; tip: "Zaustavi"; tint: Commons.Color.urgent; glow: 1; ink: card.otok.filledInk; onClicked: card.otok.stopFilm() }
    Chip { id: dropKey; objectName: "cardDrop"; bubble: false; visible: !card.ended && card.act.kind === "reminder"; height: Style.space(28); glyph: "\u{F0156}"; tip: "Obriši"; onClicked: card.otok.dropReminder(card.rem) }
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
      width: parent.width * Math.max(0, Math.min(1, card.d.track)); height: parent.height; radius: height / 2
      color: card.act.kind === "reminder" ? card.otok.ink(Commons.Color.accent) : Util.alpha(card.text1, card.d.paused ? 0.6 : 0.9)
    }
    // With the steps of a plan: a part for each, the done ones full, the present one with the light, the rest faint.
    Row {
      objectName: "cardSteps"
      visible: !card.ended && !!card.d.steps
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
          radius: height / 2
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
      visible: !card.ended && !!card.d.steps && card.d.steps.of > card.cutMost
      anchors.fill: parent
      radius: height / 2
      clip: true
      color: Util.alpha(card.text1, 0.14)
      Rectangle {
        objectName: "cardStepFill"
        width: card.d.steps ? parent.width * Math.min(1, card.d.steps.n / card.d.steps.of) : 0
        height: parent.height
        radius: height / 2
        color: Util.alpha(piece.tone, 0.9)
      }
    }
    Rectangle {
      id: piece
      objectName: "cardLight"
      readonly property color tone: card.otok.ink(card.act.kind === "rec" ? Commons.Color.urgent : card.d.long ? Commons.Color.warning : Commons.Color.accent)
      visible: card.d.busy && !card.ended && !card.d.steps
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
