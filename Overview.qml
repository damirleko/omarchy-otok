import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "Notes.js" as N

// Overview card: on the left active tools, who asks and who works, the quick notes and the open pull
// requests (15.12.2026., moved from the right); on the right notifications and AI limits. A part with
// nothing in it is not shown.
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
  readonly property real pad: Style.space(18)
  // A long list shows this many rows and scrolls the rest in the same place, with no "Još" row
  // (Damir, 14.12.2026.; the row went 15.12.2026.).
  readonly property int doneMost: 5
  readonly property int prMost: 5
  readonly property int notesMost: 5
  // The notifications of today in groups (Notes.qml); none, or no notes at all in a test, is no part.
  // Without the repeats of what the island follows (Service.isEcho), once it knows what that is.
  readonly property var noteList: otok.notes && otok.hideEchoes ? otok.notes.history.filter(function(n) { return !otok.isEcho(n) }) : null
  readonly property var noteGroups: !otok.notes ? [] : noteList ? N.groups(noteList) : otok.notes.groups
  readonly property bool hasAmp: view.otok.ampOrbs.length > 0 || view.otok.ampRunner.length > 0
  readonly property bool hasRight: hasAmp || view.otok.limits.length > 0
  // With few on the left, what was done goes there too, so the right side is not the tall one.
  readonly property bool roomy: hasRight && !otok.film.some && !asks.length && works.length < 3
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
  readonly property string otherLimitNames: {
    var names = []
    otherLimits.forEach(function(l) {
      var g = String(l.group || "").replace("Claude Google", "Google")
      if (g && names.indexOf(g) < 0) names.push(g)
    })
    return names.join(" · ")
  }
  readonly property int otherMinRest: {
    var min = -1
    otherLimits.forEach(function(l) {
      if (l.stale === true) return
      var r = view.otok.limitLeft(l)
      if (min < 0 || r < min) min = r
    })
    return min
  }
  readonly property int otherShown: otherMinRest >= 0 ? (view.otok.limitsUsed ? 100 - otherMinRest : otherMinRest) : -1
  implicitHeight: Math.max(people.implicitHeight, facts.implicitHeight) + foot.height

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
    if (j.app === "claude") return "✻"
    return "\u{F05E1}"
  }
  // A note is kept with Enter; the field stays, empty, for the next one.
  function keep(text) {
    if (String(text).trim() === "") return
    view.otok.jot(text)
    jotInput.text = ""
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
        ink: view.otok.filledInk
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
  // One quick note: its words, when, and a check that ticks it off.
  component JotRow: Item {
    id: jotRow
    property var note: null
    objectName: "jotRow"
    width: parent ? parent.width : 0
    height: Math.max(jotText.implicitHeight + jotWhen.implicitHeight, Style.space(24)) + Style.space(10)
    Small { id: jotText; y: Style.space(5); width: parent.width - tickChip.width - Style.space(10); text: jotRow.note ? jotRow.note.text : "" }
    Small { id: jotWhen; anchors.top: jotText.bottom; text: jotRow.note ? view.jotWhen(jotRow.note.at) : ""; color: view.soft; font.pixelSize: Style.font.caption }
    Chip {
      id: tickChip
      objectName: "jotTick"
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      glyph: "\u{F012C}"
      tip: "Gotovo"
      tipRight: true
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
    property string tag: ""
    property string text
    property string end
    property color endColor: view.soft
    property int lines: 2  // a list of the same rows keeps them one line high
    property string tip: ""  // the end is then a sign, and these are its words, said while the mouse is on it
    property int count: 0  // steps of a job: a small pill before the end, from 2
    property bool small: false  // a step under a job: smaller words
    property bool lit: false  // the row is open: the highlight stays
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
    Small { id: entryHead; width: entry.headWidth; y: Style.space(4); text: entry.head; color: view.soft; font.pixelSize: entry.size }
    Item {
      id: entryBadge
      objectName: "entryIcon"
      visible: entry.hasBadge
      anchors.left: entryHead.right
      anchors.leftMargin: entry.hasBadge ? Style.space(6) : 0
      y: Style.space(3)
      width: entry.hasBadge ? Style.space(16) : 0
      height: Style.space(16)
      readonly property bool pictured: entry.badgeImage !== "" && badgePic.status === Image.Ready
      ClippingRectangle {
        anchors.fill: parent
        visible: entryBadge.pictured
        radius: Style.space(4)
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
    }
    Rectangle {
      id: entryTag
      objectName: "entryTag"
      visible: entry.hasTag
      anchors.left: entry.hasBadge ? entryBadge.right : entryHead.right
      anchors.leftMargin: entry.hasTag ? Style.space(6) : 0
      y: Style.space(3)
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
      anchors {
        left: entry.hasTag ? entryTag.right : entry.hasBadge ? entryBadge.right : entryHead.right
        leftMargin: Style.space(8)
        right: entry.hasCount ? entryCount.left : entryEnd.left
        rightMargin: entry.hasCount || entry.end !== "" ? Style.space(8) : 0
      }
      y: Style.space(4)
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
      y: Style.space(4)
      width: Math.max(Style.space(20), countLabel.implicitWidth + Style.space(10))
      height: Style.space(16)
      radius: height / 2
      color: Util.alpha(Commons.Color.popups.text, 0.1)
      Plain { id: countLabel; anchors.centerIn: parent; font.pixelSize: Style.font.caption; color: view.soft; text: entry.count }
    }
    Small {
      id: entryEnd
      anchors.right: parent.right
      y: Style.space(4)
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
      ink: view.otok.filledInk  // on a tip the color of the text
    }
    MouseArea { id: entryMouse; anchors.fill: parent; hoverEnabled: true; onPositionChanged: function(m) { if (view.mouseMoved(entryMouse, m)) entry.moved() }  cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: function(e) { if (e.button === Qt.RightButton) entry.rightClicked(); else entry.clicked() } }
  }
  // A group of notifications in the history: the app's icon, "Signal · Marko", and its newest words in one line. A group
  // of more is a pile: one or two edges peek out under its card (Damir, 17.12.2026., sketch C). Under the mouse × shows
  // at the right, in room kept for it, so nothing moves, and the bubble says when and how many; a click opens it and
  // takes it away.
  component NoteEntry: Item {
    id: note
    objectName: "noteEntry"
    required property var modelData
    readonly property var newest: modelData.notes[0]
    readonly property bool on: noteMouse.containsMouse || cross.hovered
    readonly property bool hovered: noteMouse.containsMouse && !cross.hovered  // × has a tip of its own
    readonly property string when: Qt.formatTime(new Date(newest.at), "HH:mm")
    readonly property int many: modelData.notes.length
    readonly property int edges: Math.min(2, many - 1)
    readonly property real edge: Style.space(5)  // how far each edge peeks out
    readonly property real cardHeight: Math.max(noteWords.implicitHeight, Style.space(26)) + Style.space(10)
    readonly property string tip: many > 1 ? when + " · " + many + " obavijesti" : when
    onHoveredChanged: view.tipHover(note, tip)
    Component.onDestruction: view.tipOff(note)
    // The list it is in (a ScrollList: the row's column, its content item, the list), or null.
    readonly property var list: parent && parent.parent && parent.parent.parent && parent.parent.parent.contentY !== undefined ? parent.parent.parent : null
    width: parent.width
    height: cardHeight + edges * edge + (edges > 0 ? Style.space(4) : 0)
    // The pile: under the card, the bottom of one or two cards like it, each narrower and fainter. The card is glass, so
    // each edge is cut to the strip that shows; drawn whole, it would shine through the card above it.
    Repeater {
      model: note.edges
      Item {
        objectName: "noteEdge"
        readonly property int deep: index + 1
        clip: true
        x: -Style.space(6) + deep * Style.space(10)
        y: note.cardHeight + (deep - 1) * note.edge
        width: note.width + Style.space(12) - 2 * deep * Style.space(10)
        height: note.edge
        Rectangle {
          y: -(note.cardHeight + (deep - 1) * note.edge)
          width: parent.width
          height: note.cardHeight + deep * note.edge
          radius: Style.space(12)
          color: Util.alpha(Commons.Color.popups.text, 0.11 - 0.035 * deep)
        }
      }
    }
    Rectangle {
      visible: note.edges > 0
      x: -Style.space(6); width: note.width + Style.space(12); height: note.cardHeight
      radius: Style.space(12)
      color: Util.alpha(Commons.Color.popups.text, 0.05)
    }
    Rectangle {
      x: -Style.space(6); width: note.width + Style.space(12); height: note.cardHeight
      radius: Style.space(12)
      color: Util.alpha(Commons.Color.popups.text, 0.07)
      opacity: note.on ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }
    MouseArea {
      id: noteMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: view.otok.noteOpen(note.modelData)
      onPositionChanged: function(m) { if (view.mouseMoved(noteMouse, m)) view.tipMove(note, note.tip) }
    }
    Face {
      id: noteFace
      y: Style.space(5)
      width: Style.space(26)
      appIcon: note.modelData.icon || ""
      sign: "\u{F009A}"
      ink: view.soft
    }
    Column {
      id: noteWords
      anchors { left: noteFace.right; leftMargin: Style.space(10); right: parent.right; rightMargin: Style.space(40) }
      y: Style.space(5)
      Small {
        width: parent.width
        font.bold: true
        text: [note.newest.app, note.newest.summary !== note.newest.app ? note.newest.summary : ""].filter(Boolean).join(" · ") || "Obavijest"
      }
      Small { width: parent.width; visible: text !== ""; color: view.soft; text: String(note.newest.body || "").replace(/\s+/g, " ") }
    }
    Chip {
      id: cross
      objectName: "noteForget"
      anchors.right: parent.right
      y: (note.cardHeight - height) / 2  // on the card, not on the pile under it
      height: Style.space(26)
      enabled: note.on  // not a click where it cannot be seen
      opacity: note.on ? 1 : 0
      glyph: "\u{F0156}"
      tip: "Obriši"
      tipRight: true
      // In a list that scrolls the tip would be cut at its top, so in the upper half it opens below.
      tipBelow: note.list !== null && note.y - note.list.contentY < note.list.height / 2
      onClicked: view.otok.notes.forget(note.modelData.notes.map(function(n) { return n.id }))
    }
  }
  // Rows of a part that scroll in their own place: as tall as its first `rows` rows, the rest under the wheel, the
  // bottom fading while there is more. The card does not grow with the list.
  component ScrollList: Flickable {
    id: list
    property var model: []
    property Component row: null
    property int rows: 5
    property int grow: 0  // with fewer than 3 rows the list may grow to this many rows, or the open one would not show
    readonly property real out: Style.space(6)  // the rows' hover reaches this far past both sides, so the clip leaves it
    x: -out
    width: parent ? parent.width + 2 * out : 0
    // A row may have a baseHeight (it is closed): the list is as tall as its first rows closed, an open one scrolls.
    height: {
      var h = 0, n = 0, all = 0, first = 0, kids = col.children
      for (var i = 0; i < kids.length; i++) {
        if (!kids[i].visible || kids[i].height <= 0) continue
        var b = kids[i].baseHeight !== undefined ? kids[i].baseHeight : kids[i].height
        if (n < rows) h += b
        if (n === 0) first = b
        n++
      }
      return grow > 0 && n < 3 ? Math.max(h, Math.min(contentHeight, grow * first)) : h
    }
    contentHeight: col.implicitHeight
    // Clipped only while there is more under the wheel: with all rows in view the tips of their buttons are whole.
    clip: most > 0
    // The wheel is handled below: what this list cannot take goes on to the overview's own scroll.
    interactive: false
    readonly property real most: Math.max(0, contentHeight - height)
    readonly property bool more: contentY < most - 1
    signal wheeled()  // Damir scrolled it
    function keepIn() { if (contentY > most) contentY = most; if (contentY < 0) contentY = 0 }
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
    Column { id: col; x: list.out; width: list.width - 2 * list.out; Repeater { model: list.model; delegate: list.row } }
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
    layer.enabled: list.more  // the bottom fades while there is more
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
        ink: view.otok.filledInk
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

  Column {
    id: people
    width: parent.width - facts.width
    move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: (keyedAsks.moving || keyedWorks.moving) ? Style.duration(220) : 0; easing.type: Easing.OutCubic }
      NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    // Quick actions: only installed and currently running tools. Hidden completely when empty.
    Item {
      id: quickBar
      objectName: "quickBar"
      z: 5
      readonly property var tools: (view.otok.activeTools || []).filter(function(id) { return view.toolMeta(id) !== null })
      visible: tools.length > 0
      width: parent.width
      height: visible ? Style.space(42) : 0
      Row {
        objectName: "quickRow"
        x: view.pad; anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(8)
        Repeater {
          objectName: "quickRepeater"
          model: quickBar.tools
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
            tipBelow: true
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
    }
    Column {
      visible: view.otok.film.some
      width: parent.width
      topPadding: Style.space(5)
      LiveRows { x: Style.space(9); width: parent.width - 2 * x; otok: view.otok }
      Item { width: 1; height: Style.space(5) }
      Rule {}
    }
    Column {
      visible: !!view.otok.music
      width: parent.width
      Music { otok: view.otok; width: parent.width; inset: view.pad }
      Rule {}
    }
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
        topPadding: Style.space(index ? 0 : 8)
        Item {
          width: parent.width
          height: asking.height
          Tile { x: Style.space(10); width: parent.width - 2 * x; height: parent.height; color: Util.alpha(view.otok.waitColor, 0.12) }
          IslandRow { id: asking; x: Style.space(9); width: parent.width - 2 * x; otok: view.otok; live: view.live; kind: ask.modelData.kind; older: ask.modelData.group === true; jobs: (view.fresh[ask.modelData.id] || ask.modelData).jobs; big: true; overview: true }
        }
        Item { width: 1; height: Style.space(8) }
        Rule {}
      }
    }
    Column {
      width: parent.width
      z: 1  // the tip of a row lies over the part under it
      topPadding: Style.space(view.asks.length ? 6 : quickBar.visible ? 8 : 21)
      bottomPadding: Style.space(6)
      visible: view.works.length > 0 || !view.asks.length || view.more > 0  // a third question is only in "još"
      Item { objectName: "workHead"; visible: view.works.length > 0; x: view.pad + Style.space(2); width: parent.width - 2 * x; height: visible ? Style.space(26) : 0; Head { sign: "\u{F0493}"; tint: view.signInk.work; text: "Radi sada" } }
      Item { objectName: "idleWorkRow"; visible: !view.works.length && !view.asks.length; x: view.pad + Style.space(2); width: parent.width - 2 * x; height: visible ? Style.space(26) : 0; Head { sign: "\u{F0594}"; tint: view.signInk.work; text: "Miruje" } }
      move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: keyedWorks.moving ? Style.duration(220) : 0; easing.type: Easing.OutCubic }
        NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      KeyedModel { id: keyedWorks; source: view.works }
      Repeater {
        id: workRows
        model: keyedWorks
        Item {
          id: work
          objectName: "workRow"
          required property string rid
          readonly property var modelData: keyedWorks.row(rid) || ({ id: rid, jobs: [{ since: 0 }] })
          readonly property var job: (view.fresh[modelData.id] || modelData).jobs[0]
          readonly property real ran: Math.max(0, view.otok.now - job.since)
          readonly property real wanted: workFace.x + workFace.width + Style.space(11) + Math.max(who.implicitWidth + Style.space(8 + 14 + 6) + time.implicitWidth, about.implicitWidth) + view.pad
          width: people.width
          height: Style.space(42)
          z: said.visible ? 1 : 0  // over the next row until the tip is gone
          Rectangle {
            anchors { fill: parent; leftMargin: Style.space(10); rightMargin: Style.space(10); topMargin: Style.space(2); bottomMargin: Style.space(2) }
            radius: Style.space(14)
            color: Util.alpha(Commons.Color.popups.text, workMouse.containsMouse ? 0.08 : 0)
            Behavior on color { ColorAnimation { duration: Style.duration(160) } }
          }
          Face { id: workFace; x: view.pad; y: Style.space(6); avatar: work.job.avatar || ""; worker: work.job.worker === true; appIcon: view.otok.appIcon(work.job) }
          Column {
            id: words
            anchors { left: workFace.right; leftMargin: Style.space(11); right: parent.right; rightMargin: view.pad; verticalCenter: parent.verticalCenter }
            spacing: Style.space(1)
            Item {
              width: parent.width
              height: who.implicitHeight
              Plain { id: who; anchors { left: parent.left; right: turning.left; rightMargin: Style.space(8) } font.pixelSize: Style.font.body; font.bold: true; text: work.job.name }
              Ring { id: turning; kind: "start"; tint: Commons.Color.accent; live: view.live; width: Style.space(14); anchors { right: time.left; rightMargin: Style.space(6); verticalCenter: parent.verticalCenter } }
              Small { id: time; anchors { right: parent.right; verticalCenter: parent.verticalCenter } elide: Text.ElideNone; text: view.otok.duration(work.ran); color: work.ran > view.otok.longMs ? view.otok.ink(Commons.Color.warning) : view.soft }
            }
            Small { id: about; objectName: "workAbout"; width: parent.width; text: work.job.text || ""; visible: text !== ""; color: view.soft }
          }
          MouseArea { id: workMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: view.otok.openJob(work.job) }
          // What it said last is only here, under the row and over what follows.
          Tip { id: said; objectName: "workTip"; open: workMouse.containsMouse; x: words.x; y: parent.height; maxWidth: parent.width - x - view.pad; text: work.job.said || ""; ink: view.otok.filledInk }
        }
      }
      Small { visible: view.more > 0; x: view.pad + Style.space(41); height: Style.space(20); text: "+" + view.more; color: view.soft }
    }
    Loader {
      id: peopleDone
      objectName: "peopleDone"
      property bool firstPart: false
      width: parent.width; active: view.roomy; visible: active; sourceComponent: doneToday
      Binding { target: peopleDone.item; property: "first"; value: peopleDone.firstPart; when: peopleDone.item !== null }
    }
    // A quick note into ~/Work/inbox.md, and the newest open ones under it; a check ticks one off (Damir, 14.12.2026.).
    Part {
      id: jotPart
      objectName: "jotPart"
      Head { sign: "\u{F03EB}"; tint: view.signInk.jot; text: "Zapiši" }
      Field {
        id: jotField
        objectName: "jotField"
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
          onMineChanged: if (mine) forceActiveFocus(); else { focus = false; text = "" }
          onTextChanged: if (mine) view.otok.typed = text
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
      Item { width: 1; height: Style.space(4) }
      Repeater {
        objectName: "jotRepeater"
        model: (view.otok.jots || []).slice(0, 3)
        JotRow { required property var modelData; note: modelData }
      }
    }
    Part {
      id: prsPart
      objectName: "prsPart"
      visible: view.otok.openPrs.length > 0
      first: false
      Head { sign: "\u{F04C2}"; tint: view.signInk.prs; text: "Otvoreni PR-ovi" }
      ScrollList {
        objectName: "prsList"
        rows: view.prMost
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
  }
  // The 4th and 5th note fill what the right side leaves free under the left one; they never make the card
  // taller, so with no room they are not there (Damir, 14.12.2026., skica A). With the open PRs under
  // Zapiši (15.12.2026.) the left side ends in them, so there is no free place and the two are not there.
  Column {
    id: jotMore
    objectName: "jotMore"
    readonly property var notes: (view.otok.jots || []).slice(3, 5)
    readonly property real room: prsPart.visible ? 0 : facts.implicitHeight - people.implicitHeight
    x: view.pad + Style.space(2)
    y: people.implicitHeight - Style.space(10)
    width: people.width - 2 * x
    JotRow { id: jot4; note: jotMore.notes[0] || null; visible: note !== null && height <= jotMore.room }
    JotRow { note: jotMore.notes[1] || null; visible: jot4.visible && note !== null && jot4.height + height <= jotMore.room }
  }
  // Between the two sides.
  Hair { x: people.width; y: Style.space(18); width: 1; height: view.height - foot.height - Style.space(24) }

  // Both sides grow with their words, so titles and limits are whole, within bounds.
  property real leftWidth: leftMin
  readonly property real leftMin: Style.space(420)
  readonly property real leftMost: Style.space(520)
  readonly property real factsMin: Style.space(420)
  readonly property real factsMost: Style.space(520)
  function measureLeft() {
    var most = 0
    ;[askRows, workRows].forEach(function(r) { for (var i = 0; i < r.count; i++) if (r.itemAt(i)) most = Math.max(most, r.itemAt(i).wanted) })
    leftWidth = Math.max(leftMin, Math.min(leftMost, Math.ceil(most)))
  }
  FontMetrics { id: plainFont; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
  FontMetrics { id: boldFont; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true }
  function limitWidth(l) {
    var mark = otok.runsOut(l) ? boldFont.advanceWidth("\u25B2 " + l.forecast.text) + Style.space(8) : 0
    return boldFont.advanceWidth(limitLabel(l)) + Style.space(24) + boldFont.advanceWidth(otok.percent(100)) + mark + Style.space(20)
  }
  readonly property real factsNeed: {
    var most = 0
    // The notifications are what the right side has in words now (the open PRs went left, 15.12.2026.): face, words and ×.
    noteGroups.slice(0, notesMost).forEach(function(g) {
      var n = g.notes[0]
      var name = [n.app, n.summary !== n.app ? n.summary : ""].filter(Boolean).join(" · ") || "Obavijest"
      most = Math.max(most, Style.space(26 + 10 + 40) + boldFont.advanceWidth(name))
    })
    // "Danas gotovo" in this column (not roomy): time, icon and the whole title, so no title breaks in two.
    if (!roomy) otok.doneToday.forEach(function(j) {
      most = Math.max(most, Style.space(36 + 6 + 16 + 8) + plainFont.advanceWidth(j.text || j.name || ""))
    })
    otok.limits.forEach(function(l) { most = Math.max(most, limitWidth(l)) })
    if (mainLimits.length > 0 && otherLimits.length > 0) {
      let rightText = otherShown >= 0 ? otok.percent(otherShown) : String(otherLimits.length)
      most = Math.max(most, Style.space(16 + 4 + 12) + plainFont.advanceWidth(otherLimitNames) + plainFont.advanceWidth(rightText))
    }
    return Math.ceil(most + 2 * (pad + Style.space(2)) + Style.space(4))
  }
  property real factsWidth: factsMin
  property var seenHere: ({})  // PRs right-clicked as seen while it is open
  Component.onCompleted: {
    factsWidth = Math.max(factsMin, Math.min(factsMost, factsNeed))
    Qt.callLater(measureLeft)
  }
  readonly property real wanted: leftWidth + factsWidth

  Column {
    id: facts
    x: people.width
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
    Loader {
      id: factsDone
      objectName: "factsDone"
      property bool firstPart: !view.hasAmp
      width: parent.width; active: !view.roomy; visible: active; sourceComponent: doneToday
      Binding { target: factsDone.item; property: "first"; value: factsDone.firstPart; when: factsDone.item !== null }
    }
    // The notifications of today (3A): under "Danas gotovo", the same head and rows as there, × under the mouse.
    Part {
      objectName: "notesPart"
      visible: view.noteGroups.length > 0
      first: !view.hasAmp && view.roomy
      Item {
        width: parent.width
        height: Style.space(26)
        z: clearNotes.hovered ? 20 : 0
        Head { sign: "\u{F009A}"; tint: view.signInk.notes; text: "Obavijesti" }
        Chip {
          id: clearNotes
          objectName: "clearNotes"
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          height: Style.space(24)
          glyph: "\u{F0A7A}"  // a bin
          tip: "Obriši sve"
          tipRight: true
          onClicked: view.otok.notes.clear()
        }
      }
      ScrollList {
        objectName: "notesList"
        rows: view.notesMost
        onWheeled: { view.tipHold = true; view.tipOff(null) }
        model: view.noteGroups
        row: NoteEntry {}
      }
    }
    Part {
      objectName: "limitsPart"
      visible: view.otok.limits.length > 0
      first: !view.hasAmp && view.roomy && view.noteGroups.length === 0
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
      Column {
        id: limitRows
        width: parent.width
        spacing: Style.space(8)
        topPadding: Style.space(4)
        // Main Claude limits grouped into subtle cards per account.
        Repeater {
          objectName: "accountCardsRepeater"
          model: view.mainLimitGroups
          Rectangle {
            id: card
            objectName: "accountCard"
            required property var modelData
            readonly property bool showHeader: view.mainLimitGroups.length > 1 || modelData.account !== ""
            readonly property bool compactTwo: modelData.paused === true && modelData.limits.length === 2
            width: parent.width
            implicitHeight: cardBody.implicitHeight + Style.space(20)
            radius: Style.space(12)
            color: Util.alpha(Commons.Color.popups.text, 0.045)
            border.width: 1
            border.color: Util.alpha(Commons.Color.popups.text, 0.08)
            Column {
              id: cardBody
              anchors { left: parent.left; right: parent.right; top: parent.top; margins: Style.space(10) }
              spacing: Style.space(8)
              Item {
                id: accHead
                objectName: "accountHeader"
                visible: card.showHeader
                width: parent.width
                height: visible ? Style.space(16) : 0
                z: accAim.hovered ? 20 : 0
                Row {
                  anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                  spacing: Style.space(6)
                  Rectangle {
                    objectName: "accountDot"
                    anchors.verticalCenter: parent.verticalCenter
                    width: Style.space(7); height: width; radius: width / 2
                    color: card.modelData.active && !card.modelData.paused ? Commons.Color.accent : "transparent"
                    border.width: card.modelData.active && !card.modelData.paused ? 0 : Style.space(1.4)
                    border.color: view.soft
                  }
                  Small {
                    objectName: "accountName"
                    anchors.verticalCenter: parent.verticalCenter
                    font.bold: true
                    color: card.modelData.paused ? view.soft : Commons.Color.popups.text
                    text: card.modelData.accountFull || card.modelData.account || "Claude"
                  }
                }
                Small {
                  objectName: "accountPausedIcon"
                  visible: card.modelData.paused
                  anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                  elide: Text.ElideNone
                  color: view.soft
                  text: "\u{F03E4}"
                }
                HoverHandler { id: accAim }
                Tip {
                  objectName: "accountTip"
                  open: accAim.hovered && text !== ""
                  anchors { bottom: parent.top; bottomMargin: Style.space(4); left: parent.left }
                  text: view.accountTip(card.modelData)
                  ink: view.otok.filledInk
                }
              }
              Column {
                visible: !card.compactTwo
                width: parent.width
                spacing: Style.space(8)
                Repeater {
                  model: card.compactTwo ? [] : card.modelData.limits
                  LimitBar { compact: true }
                }
              }
              Row {
                objectName: "pausedCompactRow"
                visible: card.compactTwo
                width: parent.width
                spacing: Style.space(10)
                Repeater {
                  model: card.compactTwo ? card.modelData.limits : []
                  LimitBar { compact: true; width: (parent.width - Style.space(10)) / 2 }
                }
              }
            }
          }
        }
        // Fallback when there are no Claude limits: show active providers directly.
        Repeater {
          model: view.mainLimits.length === 0 ? view.otherLimits : []
          LimitBar { compact: false }
        }
        Item {
          id: moreLimitsRow
          objectName: "moreLimitsRow"
          visible: view.mainLimits.length > 0 && view.otherLimits.length > 0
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
            text: view.otherShown >= 0 ? view.otok.percent(view.otherShown) : String(view.otherLimits.length)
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
          visible: view.mainLimits.length > 0 && view.otherLimits.length > 0 && view.moreLimits
          width: parent.width
          spacing: Style.space(8)
          Repeater {
            objectName: "otherLimitsRepeater"
            model: otherLimitsCol.visible ? view.otherLimits : []
            LimitBar { compact: false }
          }
        }
      }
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
    open: view.tipRow !== null
    text: view.tipText
    lines: 4
    maxWidth: Math.min(Style.space(280), view.width - 2 * view.pad)
    ink: view.otok.filledInk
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

  Component {
    id: doneToday
    Part {
      Head { sign: "\u{F05E1}"; tint: view.signInk.done; text: "Danas gotovo" }
      Small { visible: !view.otok.doneToday.length; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F05E1}"; color: Util.alpha(Commons.Color.popups.text, 0.3) }
      ScrollList {
        id: doneList
        objectName: "doneList"
        rows: view.doneMost
        grow: view.doneMost
        onWheeled: { view.tipHold = true; view.tipOff(null) }
        model: view.otok.doneToday
        row: Item {
          id: job
          objectName: "doneJob"
          required property var modelData
          readonly property var steps: modelData.steps || [modelData]
          readonly property bool many: steps.length > 1
          readonly property bool open: many && view.jobOpen === view.jobId(modelData)
          readonly property real baseHeight: jobRow.height  // closed, as the list counts it
          // Where it stands with every row closed, which is how the rows lie once it is the one open.
          function closedY() {
            var y = 0, kids = parent.children
            for (var i = 0; i < kids.length && kids[i] !== job; i++) if (kids[i].baseHeight !== undefined) y += kids[i].baseHeight
            return y
          }
          width: parent.width
          height: jobRow.height + (open ? stepsBox.height : 0)
          Entry {
            id: jobRow
            head: Qt.formatTime(new Date(job.modelData.at), "HH:mm")
            headWidth: Style.space(36)
            badgeImage: view.doneIcon(job.modelData)
            badgeGlyph: view.doneGlyph(job.modelData)
            text: job.modelData.text || job.modelData.name
            lines: 1
            count: job.steps.length
            lit: job.open
            onHoveredChanged: view.tipHover(jobRow, view.doneTipText(job.modelData))
            onMoved: view.tipMove(jobRow, view.doneTipText(job.modelData))
            Component.onDestruction: view.tipOff(jobRow)
            onClicked: {
              view.tipOff(jobRow)
              if (!job.many) { view.otok.openJob(job.modelData); return }
              view.jobOpen = job.open ? "" : view.jobId(job.modelData)
              // The open job goes to the top of the list, where there is something to scroll.
              if (job.open) Qt.callLater(function() { if (doneList.most > 0) doneList.contentY = Math.min(doneList.most, job.closedY()) })
            }
          }
          Item {
            id: stepsBox
            objectName: "doneSteps"
            visible: job.open
            x: Style.space(8)
            y: jobRow.height
            width: parent.width - x
            height: stepsCol.height + Style.space(4)
            Rectangle { x: 0; y: Style.space(2); width: Style.space(1); height: stepsCol.height; color: Util.alpha(Commons.Color.popups.text, 0.2) }
            Column {
              id: stepsCol
              x: Style.space(10)
              width: parent.width - x
              Repeater {
                model: job.open ? job.steps : []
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
      }
    }
  }

  Item {
    id: foot
    anchors.bottom: parent.bottom
    width: parent.width
    height: Style.space(48)
    Rule {}
    Chip {
      id: hush
      objectName: "hush"
      x: view.pad
      anchors.verticalCenter: parent.verticalCenter
      glyph: "\u{F0594}"  // a moon, lit while it is on
      tipLeft: true
      tip: view.otok.hushed ? "Isključi Ne ometaj" : "Ne ometaj"
      tint: Commons.Color.accent
      glow: view.otok.hushed ? 0.3 : 0
      onClicked: view.otok.toggleQuiet()
    }
    Chip {
      visible: !!view.otok.clock
      anchors { left: hush.right; leftMargin: Style.space(6); verticalCenter: parent.verticalCenter }
      glyph: "\u{F0954}"
      tip: "Promijeni sat"
      onClicked: view.otok.clock.cycleFormat()
    }
    Chip {
      visible: view.otok.wait.length > 0
      anchors { right: parent.right; rightMargin: view.pad; verticalCenter: parent.verticalCenter }
      glyph: "\u{F012D}"
      tip: "Sve pročitano"
      tipRight: true
      onClicked: view.otok.settleAll()
    }
  }
}
