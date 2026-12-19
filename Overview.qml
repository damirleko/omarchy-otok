import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "Notes.js" as N
import "Timeline.js" as TL
import "Activities.js" as AC

// Overview card (1.70.0): on top, over both sides, a card for each thing that goes on (the recording, the music, the agents
// that work, the reminders); under them, on the left, who asks, the open pull requests and the quick notes; on the right
// Amp's places (only while Amp works), one line of the day (jobs done and notifications, newest first, with the agents
// that have no card) and the limits as widgets (1.73.0: a big card for the active Claude, small ones for the rest; the notes are
// cards too, in an area as high). Both sides are as wide. The quick icons are in the foot. A part with nothing
// in it is not shown.
Item {
  id: view
  required property var otok
  required property var rows  // who asks, then who works; they stand still while typing an answer
  required property var fresh  // id -> a row with what is new in it
  required property int more
  required property bool live
  readonly property var asks: rows.filter(function(r) { return r.kind !== "work" })
  readonly property var works: rows.filter(function(r) { return r.kind === "work" })
  readonly property color soft: otok.dim(0.65)
  // What goes on now (1.70.0). The row of cards stands still while a note or an answer is typed and while the mouse is on a
  // question of an agent (the buttons of the question must not run away); when that is over it takes what there is at once.
  property bool musicOld: false  // a song paused for long when the overview opened is no activity
  readonly property bool musicPlays: !!otok.music && otok.music.isPlaying === true
  onMusicPlaysChanged: if (musicPlays) musicOld = false  // once it plays it is an activity again, whatever it was
  readonly property bool musicOn: !!otok.music && (otok.music.isPlaying === true || !musicOld)
  readonly property var actsNow: AC.collect({
    rec: otok.film.rec > 0, music: musicOn, reminders: otok.film.reminders,
    works: works.map(function(r) { var j = (fresh[r.id] || r).jobs[0] || {}; return { id: r.id, app: j.app } }) })
  property var acts: []
  property var hotAsks: ({})
  readonly property bool still: otok.typingKey !== "" || Object.keys(hotAsks).length > 0
  function askHot(id, on) {
    if (!!hotAsks[id] === on) return
    var next = Object.assign({}, hotAsks)
    if (on) next[id] = true; else delete next[id]
    hotAsks = next
  }
  function takeActs() { if (!still && AC.key(actsNow) !== AC.key(acts)) acts = actsNow }
  onActsNowChanged: takeActs()
  onStillChanged: { takeActs(); if (!still && fontLate) { fontLate = false; Qt.callLater(measureLeft) } }
  // The agents that have a card are not in the line of the day.
  readonly property var carded: AC.carded(acts)
  readonly property real bandH: strip.height
  readonly property real pad: Style.space(18)
  // A long list shows this many rows and scrolls the rest in the same place, with no "Još" row
  // (Damir, 14.12.2026.; the row went 15.12.2026.).
  readonly property int prMost: 5
  readonly property int notesMost: 5  // quick notes in their area; the fourth and the fifth come with the wheel
  // A note that was not there before (new, or one given back) comes first in the list; one that comes at the end (the file gives the fifth back after a tick) is not new: the list goes to its top so it is seen. The
  // same notes read again, or one ticked off, leave a scrolled list where it is.
  property var jotIds: []  // the ids of the last reading; a plain value, not a binding, so it still has the old ones in the handler
  function jotsRead() {
    var now = (otok.jots || []).map(function(n) { return n.id }), had = jotIds
    jotIds = now
    var firstKnown = now.findIndex(function(id) { return had.indexOf(id) >= 0 })
    if (firstKnown < 0 ? now.length > 0 : firstKnown > 0) jotList.contentY = 0  // an unknown one ahead of the known ones: it is new, at the top
  }
  Connections { target: view.otok; function onJotsChanged() { view.jotsRead() } }
  readonly property int jotCount: (otok.jots || []).length
  // The notifications of today in groups (Notes.qml); none, or no notes at all in a test, is no part.
  // Without the repeats of what the island follows (Service.isEcho), once it knows what that is.
  readonly property var noteList: otok.notes && otok.hideEchoes ? otok.notes.history.filter(function(n) { return !otok.isEcho(n) }) : null
  readonly property var noteGroups: !otok.notes ? [] : noteList ? N.groups(noteList) : otok.notes.groups
  readonly property bool hasAmp: view.otok.ampOrbs.length > 0 || view.otok.ampRunner.length > 0
  readonly property var mainLimits: view.otok.limits.filter(function(l) { return view.otok.isMainLimit(l) })
  readonly property var otherLimits: view.otok.limits.filter(function(l) { return !view.otok.isMainLimit(l) })
  readonly property var mainLimitGroups: {
    var groups = [], byKey = {}
    mainLimits.forEach(function(l) {
      var id = String(l.accountId || l.account || "")
      if (!byKey[id]) {
        byKey[id] = {
          id: id,
          account: String(l.account || ""),
          accountFull: String(l.accountFull || l.account || ""),
          plan: String(l.plan || ""),
          active: l.active !== false,
          paused: l.paused === true,
          statusText: String(l.statusText || (l.paused === true ? "pauzirano" : "")),
          limits: []
        }
        groups.push(byKey[id])
      }
      byKey[id].limits.push(l)
    })
    return groups
  }
  property bool moreLimits: false
  // The cards (1.73.0): the active Claude is the big one, every other account and group of limits a small one. The small cards past
  // the room of the area (3 beside the big one, 6 in two columns without it) wait behind the open row, as bars.
  readonly property var noGroup: ({ name: "", info: "", limits: [] })
  function cardGroup(g) { return { name: g.accountFull || g.account || "Claude", info: accountTip(g), limits: g.limits } }
  readonly property var bigRaw: mainLimitGroups.find(function(g) { return g.active }) || null
  readonly property var bigGroup: bigRaw ? cardGroup(bigRaw) : null
  readonly property var miniGroups: {
    var out = mainLimitGroups.filter(function(g) { return g !== bigRaw }).map(cardGroup), at = {}
    otherLimits.forEach(function(l) {
      var name = String(l.group || "").replace("Claude Google", "Google")
      if (at[name] === undefined) { at[name] = out.length; out.push({ name: name, info: "", limits: [] }) }
      out[at[name]].limits.push(l)
    })
    return out
  }
  readonly property int miniRoom: bigGroup ? 3 : 6
  readonly property var shownMinis: miniGroups.slice(0, miniRoom)
  readonly property var restMinis: miniGroups.slice(miniRoom)
  readonly property var restLimits: restMinis.reduce(function(all, g) { return all.concat(g.limits) }, [])
  readonly property string otherLimitNames: restMinis.map(function(g) { return g.name }).join(" · ")
  readonly property int otherMinRest: {
    var min = -1
    restLimits.forEach(function(l) {
      if (l.stale === true) return
      var r = view.otok.limitLeft(l)
      if (min < 0 || r < min) min = r
    })
    return min
  }
  readonly property int otherShown: otherMinRest >= 0 ? (view.otok.limitsUsed ? 100 - otherMinRest : otherMinRest) : -1
  implicitHeight: bandH + Math.max(people.implicitHeight, facts.implicitHeight) + foot.height

  component Small: Plain { font.pixelSize: Style.font.bodySmall }
  function limitLabel(l) { return otok.limitLabel(l) }
  function limitRowLabel(l) {
    if (l.rowLabel) return l.rowLabel
    if (l.group === "Claude Fable") return "Fable"
    return l.short === "5h" ? "5 h" : "Tj."
  }
  function accountTip(g) {
    var parts = []
    if (g.accountFull || g.account) parts.push(g.accountFull || g.account)
    if (g.plan) parts.push(g.plan)
    parts.push(g.paused ? (g.statusText || "pauzirano") : (g.active ? "aktivan" : "neaktivan"))
    return parts.join(" · ")
  }
  function prRepo(p) {
    if (p && p.repo) return p.repo
    var parts = String((p && p.url) || "").split("/")
    return parts.length > 4 ? parts[4] : ""
  }
  function doneIcon(j) {
    if (!j) return ""
    if (j.app === "orca") return view.otok.orcaIcon || ""
    return view.otok.appIcon(j) || ""
  }
  function doneGlyph(j) {
    if (!j) return "\u{F05E1}"
    if (j.app === "orca") return "O"
    if (j.app === "amp") return "\u{F0415}"
    if (j.app === "terminal") return "\u{F018D}"
    if (j.app === "claude" || j.app === "t3") return "✻"
    return "\u{F05E1}"
  }
  // A note is kept with Enter; the field stays, empty, for the next one.
  function keep(text) {
    if (String(text).trim() === "") return
    if (offered) { offered = false; view.otok.jotDrop() }  // the words that came back leave the queue (they come back if the write fails again)
    view.otok.jot(text)
    blank()
    offerJot()
  }
  // A note that could not be saved is offered in the field of the overview that is open, and only when the field is empty and
  // the keyboard is free. It stays in the queue of the service until it is sent again or Damir empties the field (`offered`).
  property bool open: true
  property bool offered: false
  property bool blanking: false
  property int lostSeen: 0
  function blank() { blanking = true; jotInput.text = ""; blanking = false; offered = false }
  function offerJot() {
    var lost = otok.jotLost
    if (otok.keys === true && otok.replyKey !== "") return  // the keyboard belongs to the question (SUPER + P): its numbers must not go into a note
    if (!open || !settled || !lost || lost.length === 0 || jotInput.text !== "" || (otok.typingKey !== "" && otok.typingKey !== "jot")) return
    otok.startJot()
    jotInput.text = lost[0]
    offered = true
  }
  onOpenChanged: if (open) offerJot()
  onSettledChanged: if (settled) offerJot()  // not before the heights are counted: typing freezes them
  Connections {
    target: view.otok
    function onJotLostChanged() {
      var n = (view.otok.jotLost || []).length
      var grew = n > view.lostSeen
      view.lostSeen = n
      if (grew) view.offerJot()
    }
  }
  // "danas 22:40", "jučer 18:10" or "12.12. 9:05" from "2026-12-14 22:40".
  function jotWhen(at) {
    var m = String(at || "").match(/^(\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d)$/)
    if (!m) return ""
    var day = new Date(+m[1], +m[2] - 1, +m[3]).getTime(), today = view.otok.dayStart || new Date().setHours(0, 0, 0, 0)
    var time = m[4] + ":" + m[5]
    return day === today ? "danas " + time : day === today - 86400000 ? "jučer " + time : (+m[3]) + "." + (+m[2]) + ". " + time
  }
  function toolMeta(id) {
    if (id === "claude-new") return { name: "quickClaudeNew", image: view.otok.claudeIcon, glyph: "✻", tip: "Nova Claude sesija", plus: true }
    if (id === "claude") return { name: "quickClaude", image: view.otok.claudeIcon, glyph: "✻", tip: "Claude Desktop", plus: false }
    if (id === "github") return { name: "quickGithub", image: view.otok.githubIcon, glyph: "\u{F02A4}", tip: "GitHub Desktop", plus: false }
    if (id === "orca") return { name: "quickOrca", image: view.otok.orcaIcon, glyph: "O", tip: "Orca", plus: false }
    if (id === "amp") return { name: "quickAmp", image: view.otok.ampIcon, glyph: "\u{F0415}", tip: "Amp", plus: false }
    if (id === "t3") return { name: "quickT3", image: view.otok.t3Icon, glyph: "T3", tip: "T3 Code", plus: false }
    return null
  }

  component Rule: Item {  // a thin line, short of both sides
    width: parent ? parent.width : 0
    height: 1
    Hair { x: view.pad; width: parent.width - 2 * x }
  }
  component Tile: Rectangle { radius: Style.space(18); color: Util.alpha(Commons.Color.popups.text, 0.06) }
  // The colors of the signs of the parts (Damir, 15.12.2026.: the sign says the part, its words are in the tip). Fixed colors in a
  // pair for each theme, the yellow and the blue from the theme itself; only the PR purple is new.
  readonly property bool lightTheme: Commons.Color.background.hslLightness > 0.5
  readonly property var signInk: ({
    work: lightTheme ? "#C4552F" : "#D97757", done: lightTheme ? "#2F8A3C" : "#7FD18B", jot: otok.ink(Commons.Color.warning),
    prs: lightTheme ? "#6D4AC8" : "#A78BFA", notes: lightTheme ? "#C25A00" : "#F0A35E", limits: otok.ink(Commons.Color.accent)
  })
  component Head: Item {
    id: head
    property string text
    property string end
    property string sign
    property color tint: view.soft  // the color of the sign
    property string shape: ""  // Amp's icon in place of the sign: "orb" or "cube"
    property var jobs: []  // the icon is the first one's
    property string iconName: ""
    // A part with a sign of its own has no title: the sign says what it is, and its words are in the tip and for the reader of the screen.
    readonly property bool signOnly: shape === "" && sign !== ""
    width: parent.width
    height: Style.space(26)
    Accessible.role: Accessible.Heading
    Accessible.name: text
    Small {
      id: signed
      objectName: "headSign"
      width: head.signOnly ? Style.space(22) : Style.space(20)
      anchors.verticalCenter: parent.verticalCenter
      font.pixelSize: head.signOnly ? Style.space(18) : Style.font.bodySmall
      text: parent.sign
      color: head.signOnly ? head.tint : view.soft
      elide: Text.ElideNone
      Accessible.ignored: true  // the Head says its name, the glyph is only a picture
      HoverHandler { id: headAim; enabled: head.signOnly }
      Tip {
        objectName: "headTip"
        open: headAim.hovered
        anchors { left: parent.right; leftMargin: Style.space(4); verticalCenter: parent.verticalCenter }
        text: head.text
      }
    }
    AmpIcon {
      objectName: parent.iconName
      visible: parent.shape !== ""
      anchors.verticalCenter: signed.verticalCenter
      width: Style.space(13)
      shape: parent.shape || "orb"
      thread: parent.jobs.length ? parent.jobs[0].chat || "" : ""
    }
    Small { visible: !head.signOnly; anchors { left: signed.right; verticalCenter: parent.verticalCenter } text: parent.text; font.bold: true }
    Small { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: parent.end; color: view.soft }
  }
  // A part of the right column, with a line over it unless it is the first.
  component Part: Item {
    property bool first: false
    default property alias inside: body.data
    width: parent.width
    implicitHeight: body.implicitHeight + Style.space(10)
    Hair { objectName: "partRule"; visible: !parent.first; x: view.pad; y: Style.space(9); width: parent.width - 2 * x }
    Column { id: body; x: view.pad + Style.space(2); y: Style.space(10); width: parent.width - 2 * x; topPadding: Style.space(11); bottomPadding: Style.space(10) }
  }
  // The ring of a note: an empty ring in the yellow of the notes (dim), a check in it and the full color while the mouse is on it.
  // Its place to click is 28 x 28 whatever the ring is.
  component JotTick: Item {
    id: tick
    objectName: "jotTick"
    readonly property bool hovered: tickMouse.containsMouse
    signal clicked()
    width: Style.space(28); height: Style.space(28)
    Accessible.name: "Gotovo"  // only the name for the reader of the screen; the word is drawn in the card
    Rectangle {
      id: jotRing
      objectName: "jotRing"
      anchors.centerIn: parent
      width: Style.space(22); height: width; radius: width / 2
      color: "transparent"
      border.width: Style.space(2.5)
      border.color: Util.alpha(view.signInk.jot, tick.hovered ? 1 : 0.62)
      Behavior on border.color { ColorAnimation { duration: Style.duration(120) } }
      Plain {
        id: jotCheck
        objectName: "jotCheck"
        anchors.centerIn: parent
        elide: Text.ElideNone
        font.pixelSize: Style.font.body
        color: view.signInk.jot
        opacity: tick.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
        text: "\u{F012C}"
      }
    }
    MouseArea { id: tickMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tick.clicked() }
  }
  // One quick note as a card like the cards of the limits (1.74.0). The newest is the big card (202 x 126, the yellow of the notes,
  // bold words in up to four lines, the ring below); the others are small (38, gray, the ring where the ring of a limit is, one
  // line). While the mouse is on a card, when it was written is in it (dim), and "Gotovo" in its place while the mouse is on the
  // ring; a small card gives that room to the date only then, so its words are never short for nothing. A note that does not
  // fit (measured at the whole width, so the date alone does not count) has a bubble with all its words.
  component JotRow: Item {
    id: jotRow
    property var note: null
    property bool big: false
    objectName: "jotRow"
    width: parent ? parent.width : 0
    height: Style.space(big ? 126 : 38)
    z: jotAim.hovered ? 20 : 0  // its bubble over the cards under it
    readonly property string said: jotRow.note ? view.jotWhen(jotRow.note.at) : ""
    readonly property real dateRoom: Math.max(whenText.implicitWidth, doneText.implicitWidth) + Style.space(8)
    readonly property real textX: big ? Style.space(12) : Style.space(47)
    readonly property real textFull: width - textX - Style.space(big ? 12 : 11)  // the room of the words with no date
    HoverHandler { id: jotAim }
    Rectangle {
      id: jotTile
      objectName: "jotTile"
      anchors.fill: parent
      radius: Style.space(jotRow.big ? 16 : 14)
      color: jotRow.big ? Util.alpha(Commons.Color.warning, 0.11) : Util.alpha(Commons.Color.popups.text, 0.07)
      border.width: 1
      border.color: jotRow.big ? Util.alpha(Commons.Color.warning, 0.36) : Util.alpha(Commons.Color.popups.text, 0.12)
    }
    Plain {
      id: jotText
      objectName: "jotText"
      x: jotRow.textX
      y: jotRow.big ? Style.space(11) : (parent.height - height) / 2
      width: jotRow.big ? jotRow.textFull : jotRow.textFull - (jotAim.hovered ? jotRow.dateRoom : 0)
      font.pixelSize: Style.font.body
      font.bold: jotRow.big
      wrapMode: jotRow.big ? Text.Wrap : Text.NoWrap
      maximumLineCount: jotRow.big ? 4 : 1
      text: jotRow.note ? jotRow.note.text : ""
    }
    // The same words at the whole width, not drawn: they say whether the card needs its bubble.
    Plain {
      id: jotMeasure
      visible: false
      width: jotRow.textFull
      font: jotText.font
      wrapMode: jotText.wrapMode
      maximumLineCount: jotText.maximumLineCount
      text: jotText.text
    }
    Small {
      id: whenText
      objectName: "jotWhen"
      anchors { right: parent.right; rightMargin: Style.space(jotRow.big ? 12 : 11); verticalCenter: tickChip.verticalCenter }
      elide: Text.ElideNone
      color: view.soft
      opacity: jotAim.hovered && !tickChip.hovered ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
      text: jotRow.said
    }
    Small {
      id: doneText
      objectName: "jotDone"
      anchors { right: parent.right; rightMargin: Style.space(jotRow.big ? 12 : 11); verticalCenter: tickChip.verticalCenter }
      elide: Text.ElideNone
      color: view.signInk.done
      opacity: tickChip.hovered ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
      text: "Gotovo"
    }
    // Its words are said by the bubble of the overview (jotTip), under the area of the notes, so no note is covered.
    readonly property bool wide: jotAim.hovered && jotMeasure.truncated
    onWideChanged: view.jotHot = wide ? jotRow : (view.jotHot === jotRow ? null : view.jotHot)
    Component.onDestruction: if (view.jotHot === jotRow) view.jotHot = null
    JotTick {
      id: tickChip
      x: jotRow.big ? Style.space(9) : Style.space(10)
      y: jotRow.big ? parent.height - height - Style.space(8) : (parent.height - height) / 2
      onClicked: if (jotRow.note) view.otok.tick(jotRow.note)
    }
  }
  // One line there; it can be clicked. Supports an optional 16x16 app badge or a compact muted tag (e.g. repo).
  component Entry: Item {
    id: entry
    property string head: ""
    property real headWidth: 0
    property string badgeImage: ""
    property string badgeGlyph: ""
    property string badgeCorner: ""  // a small picture in the corner of the badge (T3 on the face of Claude)
    property string tag: ""
    property string text
    property string end
    property color endColor: view.soft
    property int lines: 2  // a list of the same rows keeps them one line high
    property string tip: ""  // the end is then a sign, and these are its words, said while the mouse is on it
    property int count: 0  // steps of a job: a small pill before the end, from 2
    property bool small: false  // a step under a job: smaller words
    property bool lit: false  // the row is open: the highlight stays
    property real reserve: 0  // room at the right that something else draws in (a sign, a cross), always kept
    property real badgeSize: Style.space(16)
    property real badgeY: Style.space(3)
    property real badgeRadius: Style.space(4)
    property real textTop: Style.space(4)  // where the words start; a row taller than its words lowers them to the middle
    property color headColor: view.soft
    property bool headBold: false
    readonly property bool hasBadge: badgeImage !== "" || badgeGlyph !== ""
    readonly property bool hasTag: tag !== ""
    readonly property bool hasCount: count > 1
    readonly property real size: small ? Style.font.caption : Style.font.bodySmall
    signal clicked()
    signal rightClicked()  // as on a row of the card: what it tells is seen
    signal moved()  // the mouse moved on it
    readonly property bool hovered: entryMouse.containsMouse
    width: parent.width
    height: Math.max(entryText.implicitHeight, hasBadge ? Style.space(16) : 0) + Style.space(8)
    Rectangle {
      anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
      radius: Style.space(9)
      color: Util.alpha(Commons.Color.popups.text, 0.07)
      opacity: entryMouse.containsMouse || entry.lit ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }
    Small { id: entryHead; width: entry.headWidth; y: entry.textTop; text: entry.head; color: entry.headColor; font.bold: entry.headBold; font.pixelSize: entry.size }
    Item {
      id: entryBadge
      objectName: "entryIcon"
      visible: entry.hasBadge
      anchors.left: entryHead.right
      anchors.leftMargin: entry.hasBadge ? Style.space(6) : 0
      y: entry.badgeY
      width: entry.hasBadge ? entry.badgeSize : 0
      height: entry.badgeSize
      readonly property bool pictured: entry.badgeImage !== "" && badgePic.status === Image.Ready
      ClippingRectangle {
        objectName: "entryIconClip"
        anchors.fill: parent
        visible: entryBadge.pictured
        radius: entry.badgeRadius
        color: "transparent"
        Image { id: badgePic; anchors.fill: parent; source: entry.badgeImage; fillMode: Image.PreserveAspectCrop; mipmap: true }
      }
      Small {
        anchors.centerIn: parent
        visible: !entryBadge.pictured && entry.badgeGlyph !== ""
        elide: Text.ElideNone
        font.pixelSize: Style.font.caption
        color: view.soft
        text: entry.badgeGlyph
      }
      Image {
        objectName: "entryCorner"
        visible: entry.badgeCorner !== ""
        x: parent.width - width + Style.space(2); y: parent.height - height + Style.space(2)
        width: Style.space(9); height: width
        source: entry.badgeCorner
        sourceSize: Qt.size(width * 2, height * 2)
        mipmap: true
      }
    }
    Rectangle {
      id: entryTag
      objectName: "entryTag"
      visible: entry.hasTag
      anchors.left: entry.hasBadge ? entryBadge.right : entryHead.right
      anchors.leftMargin: entry.hasTag ? Style.space(6) : 0
      y: entry.textTop - Style.space(1)
      width: entry.hasTag ? Math.min(tagLabel.implicitWidth + Style.space(8), Style.space(96)) : 0
      height: Style.space(16)
      radius: Style.space(4)
      color: Util.alpha(Commons.Color.popups.text, 0.07)
      Plain {
        id: tagLabel
        anchors { left: parent.left; right: parent.right; leftMargin: Style.space(4); rightMargin: Style.space(4); verticalCenter: parent.verticalCenter }
        font.pixelSize: Style.font.caption
        color: view.soft
        text: entry.tag
      }
    }
    Small {
      id: entryText
      objectName: "entryText"
      anchors {
        left: entry.hasTag ? entryTag.right : entry.hasBadge ? entryBadge.right : entryHead.right
        leftMargin: Style.space(8)
        right: entry.hasCount ? entryCount.left : entryEnd.left
        rightMargin: (entry.hasCount || entry.end !== "" ? Style.space(8) : 0) + (entry.hasCount ? 0 : entry.reserve)
      }
      y: entry.textTop
      wrapMode: Text.Wrap
      maximumLineCount: entry.lines
      text: entry.text
      font.pixelSize: entry.size
    }
    Rectangle {
      id: entryCount
      objectName: "entryCount"
      visible: entry.hasCount
      anchors { right: entryEnd.left; rightMargin: entry.end !== "" ? Style.space(8) : 0 }
      y: entry.textTop
      width: Math.max(Style.space(20), countLabel.implicitWidth + Style.space(10))
      height: Style.space(16)
      radius: height / 2
      color: Util.alpha(Commons.Color.popups.text, 0.1)
      Plain { id: countLabel; anchors.centerIn: parent; font.pixelSize: Style.font.caption; color: view.soft; text: entry.count }
    }
    Small {
      id: entryEnd
      anchors.right: parent.right
      y: entry.textTop
      elide: Text.ElideNone
      text: entry.end
      color: entry.endColor
      font.pixelSize: entry.tip !== "" ? Style.font.title : entry.size
      Accessible.name: entry.tip !== "" ? entry.tip : entry.end
    }
    Tip {
      open: entry.tip !== "" && entryMouse.containsMouse && entryMouse.mouseX >= entryEnd.x - Style.space(8)
      anchors { right: entryEnd.left; rightMargin: Style.space(6); verticalCenter: entryEnd.verticalCenter }
      text: entry.tip
    }
    MouseArea { id: entryMouse; anchors.fill: parent; hoverEnabled: true; onPositionChanged: function(m) { if (view.mouseMoved(entryMouse, m)) entry.moved() }  cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: function(e) { if (e.button === Qt.RightButton) entry.rightClicked(); else entry.clicked() } }
  }
  // One row of the line of the day (1.69.0): the time, a dot on the line, the face and the words in one line, whatever
  // else is in the bubble on the mouse. `kind`: "agent" (now: a blue dot and a ring that turns, yellow after 30 min), "job" (a
  // green ring; a count of steps) or "note" (a small orange dot; a cross under the mouse, in room kept for it, so
  // nothing moves). Several notifications of one group are one row, and the bubble says how many.
  component TLine: Entry {
    id: tline
    property string kind: "job"
    property bool first: false
    property bool last: false
    property real lineTo: height  // how far the line goes down: past the steps of an open job
    property bool long: false  // an agent that works for long
    property bool belowTip: false  // the tip of the cross opens under it (the row is high in a list that clips)
    property var forget: []  // ids a note takes away with it
    readonly property bool on: hovered || cross.hovered
    readonly property real dotX: Style.space(46)
    readonly property real dotY: Style.space(13)
    readonly property color dotInk: kind === "agent" ? Commons.Color.accent : kind === "note" ? view.signInk.notes : view.signInk.done
    height: Style.space(27)
    headWidth: Style.space(54)
    badgeSize: Style.space(20)
    badgeY: dotY - badgeSize / 2  // the icon, the dot and the ring are on one line, that of the words
    badgeRadius: Style.space(5)  // as the app icons: one box and one corner for every picture on the line
    textTop: Style.space(6)
    lines: 1
    reserve: kind === "job" ? 0 : Style.space(30)
    headColor: kind === "agent" ? Commons.Color.accent : view.soft
    headBold: kind === "agent"
    Rectangle {
      objectName: "tlLine"
      x: tline.dotX
      y: tline.first ? tline.dotY : 0
      width: 1
      height: Math.max(0, (tline.last ? tline.dotY : tline.lineTo) - y)
      color: Util.alpha(Commons.Color.popups.text, 0.2)
    }
    Rectangle {  // the glow round the dot of an agent
      visible: tline.kind === "agent"
      x: tline.dotX - width / 2; y: tline.dotY - height / 2
      width: Style.space(19); height: width; radius: width / 2
      color: Util.alpha(Commons.Color.accent, 0.25)
    }
    Rectangle {
      objectName: "tlDot"
      x: tline.dotX - width / 2; y: tline.dotY - height / 2
      width: tline.kind === "note" ? Style.space(7) : Style.space(11); height: width; radius: width / 2
      color: tline.kind === "job" ? Qt.rgba(0, 0, 0, 0) : tline.dotInk
      border.width: tline.kind === "job" ? Style.space(2) : 0
      border.color: tline.dotInk
    }
    Ring {
      objectName: "tlRing"
      visible: tline.kind === "agent"
      x: tline.width - width; y: tline.dotY - height / 2
      width: Style.space(16)
      kind: "start"
      tint: tline.long ? Commons.Color.warning : Commons.Color.accent
      live: view.live
    }
    Chip {
      id: cross
      objectName: "noteForget"
      visible: tline.kind === "note"
      anchors.right: parent.right
      y: (tline.height - height) / 2
      height: Style.space(24)
      enabled: tline.on  // not a click where it cannot be seen
      opacity: tline.on ? 1 : 0
      glyph: "\u{F0156}"
      tip: "Obriši"
      tipRight: true
      tipBelow: tline.belowTip
      onClicked: view.otok.notes.forget(tline.forget)
    }
  }
  // What the line of the day holds, by kind (the item says only which one it is, the data is read live by its id).
  component TimelineRow: Item {
    id: tl
    required property string rid
    required property int index
    readonly property var modelData: keyedTl.row(rid) || ({ kind: "pause", id: rid })
    readonly property string kind: modelData.kind
    objectName: kind === "job" ? "doneJob" : kind === "note" ? "noteEntry" : kind === "agent" ? "workRow" : kind === "pause" ? "tlPause" : "tlMore"
    readonly property bool counted: kind !== "pause" && kind !== "more"
    readonly property bool leads: kind === "more"  // it stands before the rows (a pause never does)
    readonly property bool first: index === 0
    readonly property bool last: index === view.tlItems.length - 1
    readonly property var list: parent && parent.parent && parent.parent.parent && parent.parent.parent.contentY !== undefined ? parent.parent.parent : null
    readonly property var agent: kind === "agent" ? view.agentRow(modelData.agent) : null
    readonly property var work: agent ? (view.fresh[agent.id] || agent).jobs[0] : null
    readonly property var job: kind === "job" ? view.jobById(modelData.id) : null
    readonly property var group: kind === "note" ? view.groupById(modelData.id) : null
    readonly property var newest: group ? group.notes[0] : null
    readonly property var steps: job ? (job.steps || [job]) : []
    readonly property bool many: steps.length > 1
    readonly property bool open: many && view.jobOpen === modelData.id
    readonly property real baseHeight: kind === "pause" ? Style.space(24) : kind === "more" ? Style.space(20) : Style.space(27)  // closed
    readonly property real ran: work ? Math.max(0, view.otok.now - work.since) : 0
    readonly property bool shown: !!(work || job || newest)
    readonly property string timeText: kind === "agent" ? "sada" : job ? Qt.formatTime(new Date(job.at), "HH:mm") : newest ? Qt.formatTime(new Date(newest.at), "HH:mm") : ""
    readonly property string words: view.tlWords(modelData)
    // What the row does not write, in the bubble on the mouse: how long an agent works and what it said last; what a job
    // took and said; what a notification says, and how many there are in its group.
    readonly property string tipText: {
      if (work) return [view.otok.duration(ran), work.said].filter(Boolean).join(" · ")
      if (job) return view.doneTipText(job)
      if (!newest) return ""
      var body = String(newest.body || "").replace(/\s+/g, " ")
      return [body, group.notes.length > 1 ? N.notices(group.notes.length) : ""].filter(Boolean).join(" · ") || newest.app || ""
    }
    readonly property string picture: work ? (work.avatar ? Qt.resolvedUrl("assets/" + work.avatar + ".png") : view.doneIcon(work)) : job ? view.doneIcon(job) : group ? group.icon || "" : ""
    readonly property string corner: work ? view.otok.appBadge(work) : job ? view.otok.appBadge(job) : ""
    readonly property string glyph: work ? view.doneGlyph(work) : job ? view.doneGlyph(job) : "\u{F009A}"
    // The row is not rebuilt when a job says something new, so a bubble that is open says the new words.
    onTipTextChanged: if (view.tipRow === line && tipText) view.tipText = tipText
    // Where it stands with every row closed, which is how the rows lie once it is the one open.
    function closedY() {
      var y = 0, kids = parent.children
      for (var i = 0; i < kids.length && kids[i] !== tl; i++) if (kids[i].baseHeight !== undefined) y += kids[i].baseHeight
      return y
    }
    width: parent ? parent.width : 0
    height: baseHeight + (open ? stepsBox.height : 0)
    TLine {
      id: line
      visible: tl.counted && tl.shown
      kind: tl.kind
      first: tl.first
      last: tl.last && !tl.open
      lineTo: tl.height
      long: tl.ran > view.otok.longMs
      belowTip: tl.list !== null && tl.y - tl.list.contentY < tl.list.height / 2
      forget: tl.group ? tl.group.notes.map(function(n) { return n.id }) : []
      head: tl.timeText
      badgeImage: tl.picture
      badgeGlyph: tl.glyph
      badgeCorner: tl.corner
      text: tl.words
      count: tl.steps.length
      lit: tl.open
      onHoveredChanged: view.tipHover(line, tl.tipText)
      onMoved: view.tipMove(line, tl.tipText)
      Component.onDestruction: view.tipOff(line)
      onClicked: {
        view.tipOff(line)
        if (tl.kind === "agent") { view.otok.openJob(tl.work); return }
        if (tl.kind === "note") { view.otok.noteOpen(tl.group); return }
        if (!tl.many) { view.otok.openJob(tl.job); return }
        view.jobOpen = tl.open ? "" : tl.modelData.id
        // The open job goes to the top of the list, where there is something to scroll.
        if (tl.open) Qt.callLater(function() { if (tl.list && tl.list.most > 0) tl.list.contentY = Math.min(tl.list.most, tl.closedY()) })
      }
    }
    Item {  // a quiet of 3 h or more: a dashed piece of the line and how long
      visible: tl.kind === "pause"
      width: parent.width; height: tl.baseHeight
      Repeater {
        model: Math.floor(tl.baseHeight / Style.space(6))
        Rectangle { x: Style.space(46); y: index * Style.space(6) + Style.space(1.5); width: 1; height: Style.space(3); color: Util.alpha(Commons.Color.popups.text, 0.3) }
      }
      Small { x: Style.space(60); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.caption; text: tl.modelData.text || ""; color: view.soft }
    }
    Item {  // the agents that are not shown
      visible: tl.kind === "more"
      width: parent.width; height: tl.baseHeight
      Rectangle { x: Style.space(46); width: 1; height: parent.height; color: Util.alpha(Commons.Color.popups.text, 0.2) }
      Small { x: Style.space(60); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; text: "+" + (tl.modelData.n || 0); color: view.soft }
    }
    Item {
      id: stepsBox
      objectName: "doneSteps"
      visible: tl.open
      x: Style.space(60)
      y: line.height
      width: parent.width - x
      height: stepsCol.height + Style.space(4)
      Column {
        id: stepsCol
        width: parent.width
        Repeater {
          model: tl.open ? tl.steps : []
          Entry {
            id: stepRow
            required property var modelData
            small: true
            lines: 1
            head: Qt.formatTime(new Date(modelData.at), "HH:mm")
            headWidth: Style.space(32)
            text: modelData.text || modelData.name
            onHoveredChanged: view.tipHover(stepRow, view.doneTipText(modelData))
            onMoved: view.tipMove(stepRow, view.doneTipText(modelData))
            Component.onDestruction: view.tipOff(stepRow)
            onClicked: { view.tipOff(stepRow); view.otok.openJob(modelData) }
          }
        }
      }
    }
  }
  // Rows of a part that scroll in their own place: as tall as its first `rows` rows, the rest under the wheel, the
  // bottom fading while there is more. The card does not grow with the list.
  component ScrollList: Flickable {
    id: list
    property var model: []
    property Component row: null
    property int rows: 5
    property int keep: 0
    property real fixed: 0  // a height of its own, whatever the rows are (the notes: the area is as high as the limits)
    property real gap: 0  // between the rows
    property bool fades: true  // the notes show a whole row at the bottom, the track says there is more
    property int grow: 0  // with fewer than 3 rows the list may grow to this many rows, or the open one would not show
    readonly property real out: Style.space(6)  // the rows' hover reaches this far past both sides, so the clip leaves it
    x: -out
    width: parent ? parent.width + 2 * out : 0
    // A row may have a baseHeight (it is closed): the list is as tall as its first rows closed, an open one scrolls. A row
    // that is `counted: false` (a pause in the line of the day) is no row of the `rows`, but has its height when it lies
    // between two that are; "+N" (`leads`) has its height also as the first, or it would push the last row out of the list.
    // `keep` rows of the first one's height are the least it is, so it does not shrink under
    // something typed beside it.
    // The height of the first `count` rows (and the pauses between them), by the rules above.
    function heightOf(count) {
      var h = 0, n = 0, first = 0, kids = col.children
      for (var i = 0; i < kids.length; i++) {
        if (!kids[i].visible || kids[i].height <= 0) continue
        var b = kids[i].baseHeight !== undefined ? kids[i].baseHeight : kids[i].height
        if (kids[i].counted === false) { if ((n > 0 || kids[i].leads === true) && n < count) h += b; continue }
        if (n < count) h += b
        if (n === 0) first = b
        n++
      }
      h = Math.max(h, keep * first)
      return grow > 0 && n < 3 ? Math.max(h, Math.min(contentHeight, grow * first)) : h
    }
    height: fixed > 0 ? fixed : heightOf(rows)
    contentHeight: col.implicitHeight
    // Clipped only while there is more under the wheel: with all rows in view the tips of their buttons are whole.
    clip: most > 0
    // The wheel is handled below: what this list cannot take goes on to the overview's own scroll.
    interactive: false
    readonly property real most: Math.max(0, contentHeight - height)
    readonly property bool more: contentY < most - 1
    signal wheeled()  // Damir scrolled it
    function firstHeight() {
      var kids = col.children
      for (var i = 0; i < kids.length; i++) if (kids[i].visible && kids[i].height > 0) return kids[i].baseHeight !== undefined ? kids[i].baseHeight : kids[i].height
      return 0
    }
    function keepIn() { if (contentY > most) contentY = most; if (contentY < 0) contentY = 0 }
    // A list that is scrolled keeps what is in view where it is when rows come or go above it (a model that says
    // when it changes its rows: KeyedModel); at the top a new row comes in at the top.
    property Item pinned: null
    property real pinnedAt: 0
    function pin() {
      pinned = null
      if (contentY <= 0) return
      var kids = col.children
      for (var i = 0; i < kids.length; i++) {
        var k = kids[i]
        if (!k.visible || k.height <= 0 || k.y + k.height <= contentY) continue
        pinned = k; pinnedAt = k.y - contentY
        return
      }
    }
    function unpin() {
      if (!pinned) return
      col.forceLayout()
      var at = pinned.y - pinnedAt
      contentY = Math.max(0, Math.min(most, at))
      pinned = null
    }
    Connections {
      target: list.model && list.model.aboutToSync !== undefined ? list.model : null
      function onAboutToSync() { list.pin() }
      function onSynced() { list.unpin() }
    }
    onHeightChanged: keepIn()
    onContentHeightChanged: keepIn()
    // Over the rows, but it takes no clicks and no hover, so those still reach the rows. A WheelHandler here got
    // no wheel in the real shell (only in tests), so a MouseArea it is (Damir, 15.12.2026.: "scrol ne radi").
    MouseArea {
      objectName: "listWheel"
      parent: list
      anchors.fill: parent
      acceptedButtons: Qt.NoButton
      onWheel: function(e) {
        var dy = e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y / 2
        var next = Math.max(0, Math.min(list.most, list.contentY - dy))
        e.accepted = next !== list.contentY
        if (e.accepted) { list.contentY = next; list.wheeled() }
      }
    }
    Column { id: col; x: list.out; width: list.width - 2 * list.out; spacing: list.gap; Repeater { model: list.model; delegate: list.row } }
    // A thin track on the right says how much more there is and where in it the list stands.
    Rectangle {
      objectName: "listTrack"
      parent: list
      visible: list.most > 0
      x: list.width - width - Style.space(1)
      width: Style.space(2); radius: width / 2
      height: list.height
      color: Util.alpha(Commons.Color.popups.text, 0.08)
      Rectangle {
        objectName: "listThumb"
        width: parent.width; radius: width / 2
        height: Math.max(Style.space(12), parent.height * list.height / Math.max(1, list.contentHeight))
        y: list.most > 0 ? (parent.height - height) * list.contentY / list.most : 0
        color: Util.alpha(Commons.Color.popups.text, 0.35)
      }
    }
    layer.enabled: list.more && list.fades  // the bottom fades while there is more
    layer.effect: BottomFade { fade: Style.space(18) }
  }

  // Minimal Option A limit bar: short label on left, percent (or red locked capsule) on right, thin 5 px bar below.
  // Renew / blocked / paused details show only in hover Tip. Color always follows actual remaining (limitLeft).
  component LimitBar: Column {
    id: limit
    objectName: "limitBar"
    required property var modelData
    property bool compact: false
    readonly property bool stale: modelData.stale === true
    readonly property bool blocked: modelData.blocked === true
    readonly property bool muted: stale || blocked
    readonly property int rest: view.otok.limitLeft(modelData)
    readonly property int shown: view.otok.limitShown(modelData)
    readonly property bool locked: rest === 0 && !stale
    readonly property color tone: muted ? view.soft : view.otok.limitTint(rest)
    readonly property bool low: rest <= 20 && !muted
    readonly property bool runs: !muted && view.otok.runsOut(modelData)  // it will not last until it is renewed (1.66.0)
    readonly property string hoverTip: {
      if (modelData.paused === true || stale) return "Pauzirano"
      if (blocked) return modelData.blockedUntil ? ("Čeka tjedni limit · " + modelData.blockedUntil) : "Čeka tjedni limit"
      if (runs) return String(modelData.forecast.tip || "")
      var r = view.otok.renewsIn(modelData)
      return r ? ("\u{F0150} Obnova za " + r) : ""
    }
    width: parent.width
    spacing: Style.space(4)
    Beat { id: beat; objectName: "limitBeat"; beating: limit.rest <= 5 && limit.rest > 0 && !limit.muted && limit.visible }
    Item {
      id: head
      width: parent.width
      height: Math.max(named.implicitHeight, lockedPill.visible ? lockedPill.height : Style.space(16))
      z: aim.hovered ? 20 : 0
      Small {
        id: named
        objectName: "limitName"
        anchors.verticalCenter: parent.verticalCenter
        font.bold: true
        elide: Text.ElideRight
        width: Math.max(0, parent.width - (lockedPill.visible ? lockedPill.width : pctText.implicitWidth) - (runsText.visible ? runsText.implicitWidth + Style.space(8) : 0) - Style.space(6))
        color: limit.muted ? view.soft : Commons.Color.popups.text
        text: limit.compact ? view.limitRowLabel(limit.modelData) : view.limitLabel(limit.modelData)
      }
      Rectangle {
        id: lockedPill
        objectName: "limitLockedPill"
        visible: limit.locked
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        height: Style.space(18)
        width: lockedRow.implicitWidth + Style.space(10)
        radius: height / 2
        color: Util.alpha(Commons.Color.urgent, 0.18)
        border.width: 1
        border.color: Util.alpha(Commons.Color.urgent, 0.45)
        Row {
          id: lockedRow
          anchors.centerIn: parent
          spacing: Style.space(4)
          Small { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; text: "\u{F033E}"; color: view.otok.ink(Commons.Color.urgent) }
          Small { objectName: "limitLockedPct"; anchors.verticalCenter: parent.verticalCenter; font.bold: true; elide: Text.ElideNone; text: view.otok.percent(limit.shown); color: view.otok.ink(Commons.Color.urgent) }
        }
      }
      // When it runs out, before the percent: the triangle says it, the time or the day when (F, 1.66.0).
      Small {
        id: runsText
        objectName: "limitForecast"
        visible: limit.runs && !limit.locked
        anchors { right: pctText.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
        font.bold: true
        elide: Text.ElideNone
        text: limit.runs ? "\u25B2 " + modelData.forecast.text : ""
        color: view.otok.ink(Commons.Color.urgent)
      }
      Small {
        id: pctText
        objectName: "limitPct"
        visible: !limit.locked
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        opacity: 1 - 0.4 * beat.value
        font.bold: true
        elide: Text.ElideNone
        text: view.otok.percent(limit.shown)
        color: limit.muted ? view.soft : limit.low ? view.otok.ink(limit.tone) : view.otok.dim(0.95)
      }
      HoverHandler { id: aim }
      Tip {
        objectName: "limitTip"
        open: aim.hovered && text !== ""
        anchors { bottom: parent.top; bottomMargin: Style.space(4); horizontalCenter: parent.horizontalCenter }
        text: limit.hoverTip
      }
    }
    Rectangle {
      id: track
      width: parent.width
      height: Style.space(5)
      radius: height / 2
      color: Util.alpha(Commons.Color.popups.text, 0.12)
      Rectangle {
        id: fillBar
        objectName: "limitFill"
        height: parent.height
        radius: parent.radius
        width: limit.shown > 0 ? Math.max(height, parent.width * limit.shown / 100) : 0
        color: limit.muted ? Util.alpha(Commons.Color.popups.text, 0.28) : limit.tone
        Behavior on width { enabled: !Style.reduceMotion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
      }
      // A soft glow under the bar while it beats.
      Rectangle {
        visible: beat.value > 0
        x: -Style.space(2); y: -Style.space(2)
        width: Math.max(parent.height, parent.width * limit.shown / 100) + Style.space(4); height: parent.height + Style.space(4); radius: height / 2
        color: "transparent"
        border { width: Style.space(2); color: Util.alpha(limit.tone, 0.45 * beat.value) }
      }
    }
  }

  ActivityStrip { id: strip; objectName: "strip"; view: view; otok: view.otok; width: parent.width }
  Column {
    id: people
    y: view.bandH
    objectName: "peopleColumn"
    width: parent.width - facts.width
    move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: keyedAsks.moving ? Style.duration(220) : 0; easing.type: Easing.OutCubic }
      NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    KeyedModel { id: keyedAsks; source: view.asks }
    Repeater {
      id: askRows
      model: keyedAsks
      Column {
        id: ask
        required property string rid
        required property int index
        readonly property var modelData: keyedAsks.row(rid) || ({ id: rid, kind: "need", jobs: [{}] })
        readonly property real wanted: asking.wanted + 2 * asking.x
        width: people.width
        topPadding: Style.space(index ? 0 : view.bandH ? 10 : 8)
        Item {
          objectName: "askRow"
          width: parent.width
          height: asking.height
          HoverHandler { onHoveredChanged: view.askHot(ask.rid, hovered) }
          Component.onDestruction: view.askHot(ask.rid, false)
          // Under the cards its right edge and the gap are those of a card.
          Tile { objectName: "askTile"; radius: Style.space(view.bandH ? 16 : 18); x: Style.space(10); width: parent.width - x - Style.space(view.bandH ? 5 : 10); height: parent.height; color: Util.alpha(view.otok.waitColor, 0.12) }
          IslandRow { id: asking; x: Style.space(9); width: parent.width - 2 * x; otok: view.otok; live: view.live; kind: ask.modelData.kind; older: ask.modelData.group === true; jobs: (view.fresh[ask.modelData.id] || ask.modelData).jobs; big: true; overview: true }
        }
        Item { width: 1; height: Style.space(8) }
        Rule {}
      }
    }
    Part {
      id: prsPart
      objectName: "prsPart"
      visible: view.otok.openPrs.length > 0 || view.prsFrozen > 0
      height: view.prsFrozen >= 0 ? view.prsFrozen : implicitHeight
      clip: view.prsFrozen >= 0
      opacity: view.otok.openPrs.length > 0 ? 1 : 0
      first: true  // what is above it (asks, film, music) ends in a rule of its own
      Head { sign: "\u{F04C2}"; tint: view.signInk.prs; text: "Otvoreni PR-ovi" }
      ScrollList {
        objectName: "prsList"
        id: prsList
        rows: view.prShown
        keep: Math.min(view.prShown, view.otok.openPrs.length)  // never an empty row
        model: view.otok.openPrs
        row: Entry {
          required property var modelData
          head: "#" + modelData.url.split("/").pop()
          headWidth: Style.space(36)
          readonly property string author: modelData.author || ""  // empty for Damir's own
          tag: author || view.prRepo(modelData)
          lines: 1
          text: modelData.text
          readonly property bool draft: modelData.draft === true && modelData.kind !== "prfail" && modelData.kind !== "prwait"
          readonly property string checks: ({ prfail: "Provjere su pale", prwait: "Provjere traju", prdone: "Provjere su prošle" })[modelData.kind] || "bez provjera"
          end: draft ? "\u{F4DD}" : ({ prfail: "\u{F015A}", prwait: "\u{F0150}", prdone: "\u{F05E1}" })[modelData.kind] || "\u{F09DE}"
          readonly property string tipText: (author ? view.prRepo(modelData) + " · " : "") + (modelData.draft === true ? "nacrt · " : "") + checks.toLowerCase()
          tip: author ? tipText : tipText.charAt(0).toUpperCase() + tipText.slice(1)
          endColor: modelData.kind === "prfail" && !author && !view.seenHere[modelData.url] ? view.otok.ink(Commons.Color.urgent) : !draft && modelData.kind === "prdone" ? view.otok.ink(Commons.Color.accent) : view.soft
          onClicked: view.otok.openPr(modelData)
          onRightClicked: { view.otok.seenPr(modelData); var s = Object.assign({}, view.seenHere); s[modelData.url] = true; view.seenHere = s }
        }
      }
    }
    // What is over in the higher column goes here, so the bottom parts of the two sides (Zapiši, Limiti) begin at the same height.
    Item { width: 1; height: view.leftGapH }
    // A quick note into ~/Work/inbox.md, and the newest open ones under it; a check ticks one off (Damir, 14.12.2026.).
    Part {
      id: jotPart
      first: !prsPart.visible
      objectName: "jotPart"
      // The pen and the field in one row of 26; the notes are cards in an area as high as the limits, whatever their number.
      Item {
        width: parent.width
        height: Style.space(26)
        Head { width: Style.space(24); sign: "\u{F03EB}"; tint: view.signInk.jot; text: "Zapiši" }
        Field {
          id: jotField
          objectName: "jotField"
          x: Style.space(28)
          width: parent.width - x
          height: Style.space(26)
          lit: view.otok.typingKey === "jot"
          TextInput {
            id: jotInput
            objectName: "jotInput"
            anchors { fill: parent; leftMargin: Style.space(12); rightMargin: Style.space(12) }
            verticalAlignment: TextInput.AlignVCenter
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(Commons.Color.accent, 0.4)
            clip: true
            maximumLength: 500
            readonly property bool mine: view.otok.typingKey === "jot"
            // Focus comes with the keyboard the island takes for typing.
            // Given up (Esc, or 30 s without a key): the words go, as in the field of an answer.
            onMineChanged: if (mine) forceActiveFocus(); else { focus = false; view.blank() }
            onTextChanged: {
              if (mine) view.otok.typed = text
              if (text === "" && view.offered && !view.blanking) { view.offered = false; view.otok.jotDrop() }  // Damir emptied the words that came back
            }
            Keys.onReturnPressed: view.keep(text)
            Keys.onEnterPressed: view.keep(text)
            // Esc gives up the words first; in an empty field it closes the island.
            Keys.onEscapePressed: view.otok.leaveField(text)
            Plain {
              anchors.verticalCenter: parent.verticalCenter
              visible: jotInput.text === ""
              font.pixelSize: Style.font.bodySmall
              color: view.soft
              text: "Ideja ili zadatak, Enter sprema"
            }
          }
          MouseArea { anchors.fill: parent; visible: !jotInput.mine; cursorShape: Qt.IBeamCursor; onClicked: view.otok.startJot() }
        }
      }
      Item { width: 1; height: Style.space(4) }
      // The area of the notes is as high as the limits: the newest note is the big card (the whole width when it is alone), the
      // others are small cards beside it; the fourth of them comes with the wheel, the big one stays.
      Item {
        id: jotArea
        objectName: "jotArea"
        width: parent.width
        height: Style.space(126)
        Repeater {
          model: view.jotCount > 0 ? 1 : 0
          JotRow {
            big: true
            note: (view.otok.jots || [])[0] || null
            width: view.jotCount > 1 ? Style.space(202) : jotArea.width
          }
        }
        Item {
          x: Style.space(210)
          width: parent.width - x
          height: Style.space(126)
          visible: view.jotCount > 1
          ScrollList {
            id: jotList
            objectName: "jotList"
            fixed: Style.space(126)
            gap: Style.space(6)
            fades: false
            model: (view.otok.jots || []).slice(1, view.notesMost)
            row: JotRow { required property var modelData; note: modelData }
          }
        }
      }
    }
  }
  // Between the two sides.
  Hair { x: people.width; y: view.bandH + Style.space(view.bandH ? 12 : 18); width: 1; height: view.height - foot.height - Style.space(6) - y }

  // Both sides are as wide, and a question that needs more widens both.
  property real leftWidth: leftMin
  // 470 each (1.70.0); a question widens both, to 520 at most.
  readonly property real leftMin: Style.space(470)
  readonly property real leftMost: Style.space(520)
  function measureLeft() {
    var most = 0
    for (var i = 0; i < askRows.count; i++) if (askRows.itemAt(i)) most = Math.max(most, askRows.itemAt(i).wanted)
    leftWidth = Math.max(leftMin, Math.min(leftMost, Math.ceil(most)))
  }
  FontMetrics { id: plainFont; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; onFontChanged: view.fontCame() }
  FontMetrics { id: boldFont; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true }
  // The width of the question is counted again once, when the font is there; not while a note is typed or the mouse is on a
  // question (the sides must not move under it), then when that is over.
  property bool fontLate: false
  function fontCame() { if (still) fontLate = true; else Qt.callLater(measureLeft) }

  readonly property real factsWidth: leftWidth
  property var seenHere: ({})  // PRs right-clicked as seen while it is open

  // The line of the day: agents, then jobs and notifications. The rows are rebuilt only when the line changes (a key
  // of what is drawn), not at each reading; a row reads what it shows from the live data by its id.
  readonly property var tlNow: TL.build(works.filter(function(r) { return carded.indexOf(r.id) < 0 }).map(function(r) { return r.id }), TL.merge(otok.doneToday, noteGroups), more)
  readonly property string tlKey: TL.key(tlNow)
  readonly property var tlItems: JSON.parse(tlKey)
  // The rows are kept by their id: a new reading changes what a row says, not the row (and not its bubble).
  KeyedModel { id: keyedTl; source: view.tlItems }
  readonly property int tlAgents: tlItems.filter(function(i) { return i.kind === "agent" }).length
  readonly property int tlEvents: tlItems.filter(function(i) { return i.kind === "job" || i.kind === "note" }).length
  readonly property int tlRows: TL.rowLimit(tlAgents, tlEvents, bandH > 0)
  // The words of a row, by kind (the row draws them; a title longer than the row ends in "…").
  function tlWords(it) {
    if (it.kind === "agent") {
      var r = agentRow(it.agent), w = r ? (fresh[r.id] || r).jobs[0] : null
      if (!w) return ""
      return (w.avatar || w.worker) && w.name && w.text ? w.name + ": " + w.text : w.text || w.name || ""
    }
    if (it.kind === "job") { var j = jobById(it.id); return j ? j.text || j.name || "" : "" }
    if (it.kind === "note") { var g = groupById(it.id), n = g ? g.notes[0] : null; return n ? n.summary || n.app || "Obavijest" : "" }
    return ""
  }
  function agentRow(id) { return works.find(function(r) { return r.id === id }) || null }
  function jobById(id) { return otok.doneToday.find(function(j) { return jobId(j) === id }) || null }
  function groupById(id) { return noteGroups.find(function(g) { return "note:" + g.key === id }) || null }

  // What the left side shows in the room the right one leaves (1.69.0): the open PRs past the fifth (the notes have an area of their
  // own since 1.73.0). Counted when it opens, and kept while it is open, so the field of a note does not run away under the
  // fingers: counted again only until two counts agree (the PRs come a moment after it opens) and nothing is typed.
  // 1.69.1: the bottom parts (Zapiši, Limiti) begin at the same height, the height of the higher top part (music, asks,
  // PRs; Amp, the line of the day). The PRs past the fifth and the rows of the line past the eighth fill what the lower
  // side lacks to it, as many as there are and fit; what is left is a gap over the bottom part. What comes after the
  // count (the music, an agent) may only take rows away (late), never add: the window does not grow for rows and the
  // side that is taller than the other is never cut.
  property int prShown: prMost
  property int tlExtra: 0
  property real leftGapH: 0
  property real rightGapH: 0
  // What the settled count gave: a later count may give less (no room), never more, and gives it back when the room returns.
  property int prCap: 0
  property int tlCap: 0
  property bool settled: false
  property bool prsCounted: false  // the PRs have been seen by a settled count; those that come later are counted once
  readonly property bool typingNote: otok.typingKey === "jot"
  readonly property bool aligned: limitsPart.visible && jotPart.visible
  // Room for the PR rows that are over: a row that lacks a few pixels is let in.
  readonly property real prSlack: Style.space(6)
  function fitRows(spare, each, most) { return each > 0 ? Math.max(0, Math.min(most, Math.floor((spare + prSlack) / each))) : 0 }
  // Rows of the line past the ones shown that fit in `room` (pauses between them have their height).
  function fitLine(room, most) {
    var k = 0, base = tlList.heightOf(tlRows)
    while (k < most && tlList.heightOf(tlRows + k + 1) - base <= room) k++
    return k
  }
  // Counted after the layout is composed (the heights of both sides change), not at the moment the PRs come: the left
  // side does not yet have them then. Settled when a second count gives the same; `late` is a count after that.
  function count(late) {
    var n = otok.openPrs.length, first = prsList.firstHeight()
    var prs = prMost, line = 0, leftBase = 0, rightBase = 0, lineHad = 0, common = 0, leftTop = 0, rightTop = 0, top = 0, extra = 0
    var spare = facts.implicitHeight - people.implicitHeight + (n > prMost ? (prShown - prMost) * first : 0)
    if (aligned) {
      // Tops without the rows that are over, and the common height of the bottoms.
      leftBase = people.implicitHeight - jotPart.implicitHeight - leftGapH - (n > prMost ? (prShown - prMost) * first : 0)
      lineHad = tlList.heightOf(tlRows + tlExtra) - tlList.heightOf(tlRows)
      rightBase = facts.implicitHeight - limitsPart.implicitHeight - rightGapH - lineHad
      common = Math.max(leftBase, rightBase)
      if (n > prMost && first > 0) prs += fitRows(common - leftBase, first, n - prMost)
      line = fitLine(common - rightBase, tlAgents + tlEvents - tlRows)
      if (late) { prs = Math.min(prs, prCap); line = Math.min(line, tlCap) }
      leftTop = leftBase + (prs - prMost) * (n > prMost ? first : 0)
      rightTop = rightBase + tlList.heightOf(tlRows + line) - tlList.heightOf(tlRows)
      top = Math.max(leftTop, rightTop)
      if (Math.abs(top - leftTop - leftGapH) > 0.5) leftGapH = Math.max(0, top - leftTop)
      if (Math.abs(top - rightTop - rightGapH) > 0.5) rightGapH = Math.max(0, top - rightTop)
    } else {
      leftGapH = 0
      rightGapH = 0
      if (n > prMost && first > 0) {
        extra = fitRows(spare, first, n - prMost)
        prs += extra
        spare -= extra * first
      }
      if (late) prs = Math.min(prs, prCap)
    }
    var same = prs === prShown && line === tlExtra
    prShown = prs
    tlExtra = line
    return same
  }
  function settle() {
    if (settled || typingNote) return
    settled = count(false)
    if (settled) { prCap = prShown; tlCap = tlExtra }
    if (settled && otok.openPrs.length > 0) prsCounted = true
  }
  function settleLater() { if (!settled) Qt.callLater(settle) }
  // After it settled, a change of the top parts (the music above the PRs, an agent, the limits gone) takes rows away only
  // for lack of room (and gives them back, up to the settled count), and the gaps follow (measured by heights, not by
  // the y of the parts, which runs through values while a row moves), unless a note is typed (then nothing moves; it is counted when he is done).
  function trimLater() { if (settled && !typingNote) Qt.callLater(trim) }
  function trim() { if (settled && !typingNote) count(true) }
  Connections {
    target: view.otok
    function onOpenPrsChanged() {
      if (view.settled && !view.prsCounted && !view.typingNote && view.otok.openPrs.length > 0) view.settled = false
      view.settleLater()
    }
  }
  Connections { target: people; function onImplicitHeightChanged() { view.settleLater() } }
  Connections { target: facts; function onImplicitHeightChanged() { view.settleLater() } }
  Connections { target: people; function onImplicitHeightChanged() { view.trimLater() } }
  Connections { target: facts; function onImplicitHeightChanged() { view.trimLater() } }
  onAlignedChanged: trimLater()
  // While a note is typed the PR part keeps the height it had, and takes the one it should have when that is over.
  property real prsFrozen: -1
  onTypingNoteChanged: {
    prsFrozen = typingNote ? (prsPart.visible ? prsPart.height : 0) : -1
    if (typingNote) return
    if (settled && !prsCounted && otok.openPrs.length > 0) settled = false  // the PRs came while typing
    settleLater()
    trimLater()  // what came while typing: the gaps follow now
  }
  Component.onCompleted: {
    jotIds = (otok.jots || []).map(function(n) { return n.id })
    musicOld = !!otok.music && otok.music.isPlaying !== true && AC.pausedOld(otok.musicPausedAt || 0, Date.now())
    acts = actsNow
    lostSeen = (otok.jotLost || []).length
    Qt.callLater(measureLeft)
    settleLater()
  }
  readonly property real wanted: leftWidth + factsWidth

  Column {
    id: facts
    objectName: "factsColumn"
    x: people.width
    y: view.bandH
    width: view.factsWidth
    Part {
      objectName: "ampPart"
      visible: view.hasAmp
      first: true
      Row {
        width: parent.width
        spacing: Style.space(24)
        Column {
          id: orbsSide
          width: Style.space(108)
          z: orbsFleet.hot ? 1 : 0
          Head { shape: "orb"; iconName: "orbsIcon"; jobs: view.otok.ampOrbs; text: "Orbovi"; end: view.otok.ampOrbs.length + "/" + view.otok.orbsMost }
          Fleet { id: orbsFleet; bound: facts; otok: view.otok; jobs: view.otok.ampOrbs; slots: view.otok.orbsMost; shape: "orb"; meter: true; live: view.live; freeTip: "Slobodan orb" }
        }
        Column {
          width: parent.width - orbsSide.width - parent.spacing
          z: runnerFleet.hot ? 1 : 0
          Head { shape: "cube"; iconName: "runnerIcon"; jobs: view.otok.ampRunner; text: "Runner"; end: view.otok.ampRunner.length }
          Fleet { id: runnerFleet; bound: facts; otok: view.otok; jobs: view.otok.ampRunner; slots: 1; shape: "cube"; size: Style.space(30); live: view.live }
        }
      }
    }
    // The line of the day (1.69.0): agents that work ("sada"), jobs done and notifications, newest first; a quiet of
    // 3 h or more is a row of its own. Nothing to show, no part.
    Part {
      id: tlPart
      objectName: "timelinePart"
      visible: view.tlItems.length > 0
      first: !view.hasAmp
      Item {
        width: parent.width
        height: Style.space(26)
        z: clearNotes.hovered ? 20 : 0
        Head { sign: "\u{F02DA}"; tint: Commons.Color.popups.text; text: "Danas" }
        Chip {
          id: clearNotes
          objectName: "clearNotes"
          visible: view.noteGroups.length > 0
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          height: Style.space(24)
          glyph: "\u{F0A7A}"  // a bin: takes away the notifications, never the jobs
          tip: "Obriši obavijesti"
          tipRight: true
          onClicked: view.otok.notes.clear()
        }
      }
      ScrollList {
        id: tlList
        objectName: "timelineList"
        rows: view.tlRows + view.tlExtra
        grow: 5
        onWheeled: { view.tipHold = true; view.tipOff(null) }
        model: keyedTl
        row: TimelineRow {}
      }
    }
    Item { width: 1; height: view.rightGapH }
    Part {
      id: limitsPart
      objectName: "limitsPart"
      visible: view.otok.limits.length > 0
      first: !view.hasAmp && view.tlItems.length === 0
      Item {
        width: parent.width
        height: Style.space(26)
        z: modeToggle.hovered ? 20 : 0
        Head { sign: "\u{F04C5}"; tint: view.signInk.limits; text: "Limiti" }
        Chip {
          id: modeToggle
          objectName: "limitsModeToggle"
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          height: Style.space(24)
          glyph: "\u200B"  // round chip; custom Shape avoids font-glyph fallback
          tip: view.otok.limitsUsed ? "Prikaz: potrošeno" : "Prikaz: ostalo"
          tipRight: true
          tint: Commons.Color.accent
          glow: view.otok.limitsUsed ? 0.25 : 0
          border.color: view.otok.limitsUsed ? Util.alpha(Commons.Color.accent, 0.45) : Util.alpha(Commons.Color.popups.text, 0.16)
          onClicked: view.otok.toggleLimitsMode()
          Shape {
            id: swapIcon
            objectName: "limitsSwapIcon"
            anchors.centerIn: parent
            width: Style.space(14); height: width
            preferredRendererType: Shape.CurveRenderer
            rotation: view.otok.limitsUsed ? 180 : 0
            Behavior on rotation { enabled: !Style.reduceMotion; NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
            readonly property color stroke: view.otok.limitsUsed ? view.otok.ink(Commons.Color.accent) : Commons.Color.popups.text
            ShapePath {
              strokeColor: swapIcon.stroke; strokeWidth: Style.space(1.4); fillColor: "transparent"
              capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
              startX: Style.space(2.2); startY: Style.space(4.5)
              PathLine { x: Style.space(11.8); y: Style.space(4.5) }
              PathMove { x: Style.space(9.2); y: Style.space(2.2) }
              PathLine { x: Style.space(11.8); y: Style.space(4.5) }
              PathLine { x: Style.space(9.2); y: Style.space(6.8) }
            }
            ShapePath {
              strokeColor: swapIcon.stroke; strokeWidth: Style.space(1.4); fillColor: "transparent"
              capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
              startX: Style.space(11.8); startY: Style.space(9.5)
              PathLine { x: Style.space(2.2); y: Style.space(9.5) }
              PathMove { x: Style.space(4.8); y: Style.space(7.2) }
              PathLine { x: Style.space(2.2); y: Style.space(9.5) }
              PathLine { x: Style.space(4.8); y: Style.space(11.8) }
            }
          }
        }
      }
      Item { width: 1; height: Style.space(4) }
      // The area of the cards is as high as that of the notes, whatever is in it: the big card beside up to three small ones, or
      // up to six small ones in two columns.
      Item {
        id: limitsArea
        objectName: "limitsArea"
        width: parent.width
        height: Style.space(126)
        Repeater {
          model: view.bigGroup ? 1 : 0
          LimitCard {
            otok: view.otok
            big: true
            group: view.bigGroup || view.noGroup
            within: view
            width: Style.space(202)
            onScreen: view.visible
          }
        }
        Grid {
          id: miniGrid
          x: view.bigGroup ? Style.space(210) : 0
          width: parent.width - x
          columns: view.bigGroup ? 1 : 2
          rowSpacing: Style.space(6)
          columnSpacing: Style.space(6)
          Repeater {
            model: view.shownMinis.length
            LimitCard {
              required property int index
              otok: view.otok
              group: view.shownMinis[index] || view.noGroup
              within: view
              width: (miniGrid.width - (miniGrid.columns - 1) * miniGrid.columnSpacing) / miniGrid.columns
              onScreen: view.visible
            }
          }
        }
      }
      Column {
        id: limitRows
        width: parent.width
        spacing: Style.space(8)
        topPadding: Style.space(8)
        visible: view.restLimits.length > 0
        Item {
          id: moreLimitsRow
          objectName: "moreLimitsRow"
          visible: view.restLimits.length > 0
          width: parent.width
          height: moreLabel.implicitHeight + Style.space(8)
          Rectangle {
            anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
            radius: Style.space(9)
            color: Util.alpha(Commons.Color.popups.text, 0.07)
            opacity: moreMouse.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
          }
          Small {
            id: moreArrow
            width: Style.space(16)
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideNone
            text: view.moreLimits ? "\u{F0140}" : "\u{F0142}"
            color: view.soft
          }
          Small {
            id: moreLabel
            anchors { left: moreArrow.right; leftMargin: Style.space(4); right: moreRest.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
            text: view.otherLimitNames
            color: view.soft
          }
          Small {
            id: moreRest
            objectName: "moreLimitsRest"
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            elide: Text.ElideNone
            text: view.otherShown >= 0 ? view.otok.percent(view.otherShown) : String(view.restLimits.length)
            color: view.otherMinRest >= 0 && view.otherMinRest <= 20 ? view.otok.ink(view.otok.limitTint(view.otherMinRest)) : view.soft
          }
          MouseArea {
            id: moreMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: view.moreLimits = !view.moreLimits
          }
        }
        Column {
          id: otherLimitsCol
          objectName: "otherLimitsCol"
          visible: view.restLimits.length > 0 && view.moreLimits
          width: parent.width
          spacing: Style.space(8)
          Repeater {
            objectName: "otherLimitsRepeater"
            model: otherLimitsCol.visible ? view.restLimits : []
            LimitBar { compact: false }
          }
        }
      }
    }
  }

  // The whole words of a note that does not fit: one bubble for all the notes, under their area and inside the card; where
  // that leaves no room (the foot), above the field. It never lies over another note, and is over every rule.
  property var jotHot: null
  Tip {
    objectName: "jotTip"
    who: view.jotHot
    open: view.jotHot !== null
    text: view.jotHot && view.jotHot.note ? view.jotHot.note.text : ""
    lines: 4
    maxWidth: Math.min(Style.space(280), jotField.width)
    // Under the area of the notes and over the card; else above the field; else (no room for either) in the right column, level with its note and
    // as far up as it must go to be all inside the card.
    readonly property bool aside: {
      if (!view.jotHot) return false
      var below = jotArea.mapToItem(view, 0, jotArea.height).y + Style.space(3)
      return below + height > view.height - foot.height && jotField.mapToItem(view, 0, 0).y - height - Style.space(3) < 0
    }
    x: !view.jotHot ? 0 : aside ? Math.min(facts.x + view.pad, view.width - view.pad - width) : jotField.mapToItem(view, 0, 0).x
    y: {
      if (!view.jotHot) return 0
      if (aside) return Math.max(0, Math.min(view.jotHot.mapToItem(view, 0, 0).y, view.height - height - Style.space(3)))
      var below = jotArea.mapToItem(view, 0, jotArea.height).y + Style.space(3)
      return below + height <= view.height - foot.height ? below : jotField.mapToItem(view, 0, 0).y - height - Style.space(3)
    }
  }

  // What a row does not write: how long a job or a step of "Danas gotovo" took and what it said last, and when a
  // notification came, in a bubble on the mouse. A list clips what is in it, so the bubble is
  // the overview's own: over the row (under it only when there is no room above), inside the card. It goes when the mouse
  // leaves, the list scrolls or the row goes, and comes back only when the mouse moves again. A new reading that changes
  // the rows does not take it: a row built under a still mouse brings it back.
  property var tipRow: null
  property string tipText: ""
  property real tipX: 0
  property real tipY: 0
  property real tipH: 0
  property bool tipHold: false
  function tipOn(row, text) {
    if (!text) { tipOff(row); return }
    var p = row.mapToItem(view, 0, 0)
    tipRow = row; tipText = text; tipX = p.x + Style.space(40); tipY = p.y; tipH = row.height
  }
  function tipOff(row) { if (!row || tipRow === row) { tipRow = null; tipText = "" } }
  function tipHover(row, text) { if (row.hovered) { if (!tipHold) tipOn(row, text) } else tipOff(row) }
  function tipMove(row, text) { tipHold = false; tipOn(row, text) }
  // A row that moves under a still mouse is no move of the mouse (the bubble stays away after a scroll), whichever row it is.
  property point mouseAt: Qt.point(-1, -1)
  function mouseMoved(area, m) {
    var g = area.mapToGlobal(m.x, m.y)
    if (g.x === mouseAt.x && g.y === mouseAt.y) return false
    mouseAt = g
    return true
  }
  function doneTipText(j) { return [j.ms > 0 ? otok.duration(j.ms) : "", j.said].filter(Boolean).join(" · ") }
  Tip {
    objectName: "rowTip"
    who: view.tipRow
    open: view.tipRow !== null
    text: view.tipText
    // The bubble of a card says more; that of "+N" has a line for each of those that wait.
    lines: !view.tipRow ? 4 : view.tipRow.tipLines > 0 ? view.tipRow.tipLines : view.tipRow.cardTip === true ? 6 : 4
    maxWidth: Math.min(Style.space(280), view.width - 2 * view.pad)
    x: Math.max(view.pad, Math.min(view.tipX, view.width - view.pad - width))
    y: view.tipY - height - Style.space(3) < 0 ? view.tipY + view.tipH + Style.space(3) : view.tipY - height - Style.space(3)
  }

  // The job that is open in "Danas gotovo" (by id, so a new reading does not close it); at most one.
  property string jobOpen: ""
  function jobId(j) { return j.id || "at:" + j.at }
  Connections {
    target: view.otok
    function onDoneTodayChanged() {
      var open = view.jobOpen
      if (open !== "" && !view.otok.doneToday.some(function(j) { return view.jobId(j) === open && (j.steps || []).length > 1 })) view.jobOpen = ""
    }
  }

  Item {
    id: foot
    anchors.bottom: parent.bottom
    width: parent.width
    height: Style.space(48)
    Rule {}
    // The quick icons: only installed and currently running tools; the row is not there when there are none.
    Row {
      id: quickRow
      objectName: "quickRow"
      x: view.pad; anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(8)
      Repeater {
        objectName: "quickRepeater"
        model: (view.otok.activeTools || []).filter(function(id) { return view.toolMeta(id) !== null })
        Chip {
          required property string modelData
          required property int index
          readonly property var meta: view.toolMeta(modelData)
          objectName: meta.name
          height: Style.space(28)
          image: meta.image
          glyph: meta.glyph
          tip: meta.tip
          tipLeft: index === 0
          tipBelow: false
          onClicked: view.otok.quick(modelData)
          Rectangle {  // a plus on the logo: a new session
            visible: parent.meta.plus && parent.pictured
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: -Style.space(1) }
            width: Style.space(12); height: width; radius: width / 2
            color: Commons.Color.accent
            Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.caption; font.bold: true; color: view.otok.filledInk; text: "+" }
          }
        }
      }
    }
    Row {
      anchors { right: parent.right; rightMargin: view.pad; verticalCenter: parent.verticalCenter }
      spacing: Style.space(6)
      Chip {
        visible: view.otok.wait.length > 0
        glyph: "\u{F012D}"
        tip: "Sve pročitano"
        onClicked: view.otok.settleAll()
      }
      Chip {
        id: hush
        objectName: "hush"
        glyph: "\u{F0594}"  // a moon, lit while it is on
        tip: view.otok.hushed ? "Isključi Ne ometaj" : "Ne ometaj"
        tint: Commons.Color.accent
        glow: view.otok.hushed ? 0.3 : 0
        onClicked: view.otok.toggleQuiet()
      }
      Chip {
        visible: !!view.otok.clock
        glyph: "\u{F0954}"
        tip: "Promijeni sat"
        tipRight: true
        onClicked: view.otok.clock.cycleFormat()
      }
    }
  }
}
