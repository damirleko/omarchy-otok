import QtQuick
import QtQuick.Shapes
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// Overview card: on the left active tools, who asks and who works; on the right what was done today,
// open pull requests and AI limits. A part with nothing in it is not shown.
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
  readonly property int doneMost: 4
  readonly property int doneMax: 12
  readonly property int prMost: 3
  property bool moreDone: false
  property bool moreNotes: false
  readonly property int notesMost: 3
  readonly property int notesMax: 12
  // The notifications of today in groups (Notes.qml); none, or no notes at all in a test, is no part.
  readonly property var noteGroups: otok.notes ? otok.notes.groups : []
  property bool morePrs: false
  readonly property bool hasAmp: view.otok.ampOrbs.length > 0 || view.otok.ampRunner.length > 0
  readonly property bool hasRight: hasAmp || view.otok.openPrs.length > 0 || view.otok.limits.length > 0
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
  function appName(app) { return { claude: "Claude", amp: "Amp", orca: "Orca", terminal: "Terminal" }[app] || app }
  // One sign a folder: changes not committed and a branch that waits are one folder (pending.py).
  readonly property var waitDirs: {
    var out = [], by = {};
    (view.otok.waitFolders || []).forEach(function(w) {
      var d = by[w.path]
      if (!d) { d = by[w.path] = { path: w.path, dir: w.dir, repo: w.repo, branch: w.branch, count: 0, ahead: false, since: 0 }; out.push(d) }
      if (w.kind === "dirty") d.count = w.count
      else d.ahead = true
      d.since = Math.max(d.since, w.since || 0)
    })
    return out
  }
  function waitTip(d) {
    var parts = [d.dir]
    if (d.ahead) parts.push(d.branch)
    if (d.count > 0) parts.push(d.count + (d.count % 10 === 1 && d.count % 100 !== 11 ? " izmjena" : " izmjene"))
    if (d.since > 0) parts.push(view.otok.duration(Math.max(0, view.otok.now - d.since)))
    return parts.join(" · ")
  }
  // Known projects have their own sign, the others a folder.
  function repoGlyph(name) {
    var n = String(name || "").toLowerCase()
    if (n.indexOf("otok") >= 0) return "\u{F104F}"
    if (n.indexOf("horvind") >= 0) return "\u{F0247}"
    if (n.indexOf("multiforge") >= 0) return "\u{F089B}"
    if (n.indexOf("business") >= 0) return "\u{F00D6}"
    if (n.indexOf("skladiste") >= 0) return "\u{F03D6}"
    if (n.indexOf("orca") >= 0) return "\u{F003C}"
    return "\u{F024B}"
  }
  function toolMeta(id) {
    if (id === "claude-new") return { name: "quickClaudeNew", image: view.otok.claudeIcon, glyph: "✻", tip: "Nova Claude sesija", plus: true }
    if (id === "claude") return { name: "quickClaude", image: view.otok.claudeIcon, glyph: "✻", tip: "Claude Desktop", plus: false }
    if (id === "github") return { name: "quickGithub", image: view.otok.githubIcon, glyph: "\u{F02A4}", tip: "GitHub Desktop", plus: false }
    if (id === "orca") return { name: "quickOrca", image: view.otok.orcaIcon, glyph: "O", tip: "Orca", plus: false }
    if (id === "amp") return { name: "quickAmp", image: view.otok.ampIcon, glyph: "\u{F0415}", tip: "Amp", plus: false }
    return null
  }

  readonly property color hair: Util.alpha(Commons.Color.popups.text, 0.1)
  component Rule: Item {  // a thin line, short of both sides
    width: parent ? parent.width : 0
    height: 1
    Rectangle { x: view.pad; width: parent.width - 2 * x; height: 1; color: view.hair }
  }
  // A rounded square with a sign or a logo and a small mark on its corner (a number or a sign), its words said while
  // the mouse is on it: the island's icons with badges (Damir, 14.12.2026.: "kao što macOS radi").
  component SignTile: Item {
    id: tile
    property string glyph: ""
    property string image: ""
    property string badge: ""
    property color badgeColor: Commons.Color.accent
    property string tip: ""
    property bool tipLeft: false
    signal clicked()
    width: Style.space(36); height: width
    Rectangle {
      anchors.fill: parent
      radius: Style.space(10)
      color: Util.alpha(Commons.Color.popups.text, tileMouse.containsMouse ? 0.14 : 0.08)
      Image {
        id: logo
        anchors.centerIn: parent
        width: Style.space(20); height: width
        source: tile.image
        sourceSize: Qt.size(width * 2, height * 2)
        visible: tile.image !== "" && status === Image.Ready
        smooth: true
      }
      Plain {
        anchors.centerIn: parent
        visible: !logo.visible
        elide: Text.ElideNone
        font.pixelSize: Style.font.title
        text: tile.glyph
      }
    }
    Rectangle {
      objectName: "tileBadge"
      visible: tile.badge !== ""
      anchors { right: parent.right; top: parent.top; rightMargin: -Style.space(5); topMargin: -Style.space(5) }
      width: Math.max(height, badgeText.implicitWidth + Style.space(8)); height: Style.space(16)
      radius: height / 2
      color: tile.badgeColor
      border { width: 2; color: Commons.Color.popups.background }
      Plain { id: badgeText; anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.caption; font.bold: true; color: view.otok.filledInk; text: tile.badge }
    }
    MouseArea { id: tileMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tile.clicked() }
    Tip {
      open: tileMouse.containsMouse
      anchors { top: parent.bottom; topMargin: Style.space(4) }
      x: tile.tipLeft ? 0 : (tile.width - width) / 2
      text: tile.tip
      ink: view.otok.filledInk
    }
  }
  component Tile: Rectangle { radius: Style.space(18); color: Util.alpha(Commons.Color.popups.text, 0.06) }
  component Head: Item {
    property string text
    property string end
    property string sign
    property string shape: ""  // Amp's icon in place of the sign: "orb" or "cube"
    property var jobs: []  // the icon is the first one's
    property string iconName: ""
    width: parent.width
    height: Style.space(26)
    Small { id: signed; width: Style.space(20); anchors.verticalCenter: parent.verticalCenter; text: parent.sign; color: view.soft; elide: Text.ElideNone }
    AmpIcon {
      objectName: parent.iconName
      visible: parent.shape !== ""
      anchors.verticalCenter: signed.verticalCenter
      width: Style.space(13)
      shape: parent.shape || "orb"
      thread: parent.jobs.length ? parent.jobs[0].chat || "" : ""
    }
    Small { anchors { left: signed.right; verticalCenter: parent.verticalCenter } text: parent.text; font.bold: true }
    Small { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: parent.end; color: view.soft }
  }
  // A part of the right column, with a line over it unless it is the first.
  component Part: Item {
    property bool first: false
    default property alias inside: body.data
    width: parent.width
    implicitHeight: body.implicitHeight + Style.space(10)
    Rectangle { objectName: "partRule"; visible: !parent.first; x: view.pad; y: Style.space(9); width: parent.width - 2 * x; height: 1; color: view.hair }
    Column { id: body; x: view.pad + Style.space(2); y: Style.space(10); width: parent.width - 2 * x; topPadding: Style.space(11); bottomPadding: Style.space(10) }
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
    readonly property bool hasBadge: badgeImage !== "" || badgeGlyph !== ""
    readonly property bool hasTag: tag !== ""
    signal clicked()
    signal rightClicked()  // as on a row of the card: what it tells is seen
    width: parent.width
    height: Math.max(entryText.implicitHeight, hasBadge ? Style.space(16) : 0) + Style.space(8)
    Rectangle {
      anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
      radius: Style.space(9)
      color: Util.alpha(Commons.Color.popups.text, 0.07)
      opacity: entryMouse.containsMouse ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }
    Small { id: entryHead; width: entry.headWidth; y: Style.space(4); text: entry.head; color: view.soft }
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
        right: entryEnd.left
        rightMargin: Style.space(8)
      }
      y: Style.space(4)
      wrapMode: Text.Wrap
      maximumLineCount: entry.lines
      text: entry.text
    }
    Small {
      id: entryEnd
      anchors.right: parent.right
      y: Style.space(4)
      elide: Text.ElideNone
      text: entry.end
      color: entry.endColor
      font.pixelSize: entry.tip !== "" ? Style.font.title : Style.font.bodySmall
      Accessible.name: entry.tip !== "" ? entry.tip : entry.end
    }
    Tip {
      open: entry.tip !== "" && entryMouse.containsMouse && entryMouse.mouseX >= entryEnd.x - Style.space(8)
      anchors { right: entryEnd.left; rightMargin: Style.space(6); verticalCenter: entryEnd.verticalCenter }
      text: entry.tip
      ink: view.otok.filledInk  // on a tip the color of the text
    }
    MouseArea { id: entryMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: function(e) { if (e.button === Qt.RightButton) entry.rightClicked(); else entry.clicked() } }
  }
  // A group of notifications in the history: the app's icon, "Signal · Marko · 3", its newest words in one line, and
  // when. Under the mouse the time turns into × in the same place, so nothing moves; a click opens it and takes it away.
  component NoteEntry: Item {
    id: note
    objectName: "noteEntry"
    required property var modelData
    readonly property var newest: modelData.notes[0]
    readonly property bool on: noteMouse.containsMouse || cross.hovered
    width: parent.width
    height: Math.max(noteWords.implicitHeight, Style.space(26)) + Style.space(10)
    Rectangle {
      anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
      radius: Style.space(12)
      color: Util.alpha(Commons.Color.popups.text, 0.07)
      opacity: note.on ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }
    MouseArea { id: noteMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: view.otok.noteOpen(note.modelData) }
    Face {
      id: noteFace
      y: Style.space(5)
      width: Style.space(26)
      cut: view.otok.capsule
      appIcon: note.modelData.icon || ""
      sign: "\u{F009A}"
      ink: view.soft
    }
    Column {
      id: noteWords
      anchors { left: noteFace.right; leftMargin: Style.space(10); right: parent.right; rightMargin: Style.space(40) }
      y: Style.space(5)
      Row {
        width: parent.width
        spacing: Style.space(5)
        Small {
          id: noteName
          width: Math.min(implicitWidth, parent.width - (noteMany.visible ? noteMany.implicitWidth + parent.spacing : 0))
          font.bold: true
          text: [note.newest.app, note.newest.summary !== note.newest.app ? note.newest.summary : ""].filter(Boolean).join(" · ") || "Obavijest"
        }
        Small { id: noteMany; objectName: "noteMany"; visible: note.modelData.notes.length > 1; elide: Text.ElideNone; color: view.soft; text: "· " + note.modelData.notes.length }
      }
      Small { width: parent.width; visible: text !== ""; color: view.soft; text: String(note.newest.body || "").replace(/\s+/g, " ") }
    }
    Small {
      anchors { right: parent.right; top: noteWords.top }
      visible: !note.on
      elide: Text.ElideNone
      color: view.soft
      text: Qt.formatTime(new Date(note.newest.at), "HH:mm")
    }
    Chip {
      id: cross
      objectName: "noteForget"
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      height: Style.space(26)
      enabled: note.on  // not a click where it cannot be seen
      opacity: note.on ? 1 : 0
      glyph: "\u{F0156}"
      tip: "Obriši"
      tipRight: true
      onClicked: view.otok.notes.forget(note.modelData.notes.map(function(n) { return n.id }))
    }
  }
  // Minimal expand/collapse row for lists ("› Još N" / "⌄ Manje").
  component ExpandRow: Item {
    id: exp
    property bool expanded: false
    property int extraCount: 0
    signal toggled()
    width: parent.width
    height: expLabel.implicitHeight + Style.space(8)
    Rectangle {
      anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
      radius: Style.space(9)
      color: Util.alpha(Commons.Color.popups.text, 0.07)
      opacity: expMouse.containsMouse ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }
    Small {
      id: expArrow
      width: Style.space(16)
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideNone
      text: exp.expanded ? "\u{F0140}" : "\u{F0142}"
      color: view.soft
    }
    Small {
      id: expLabel
      anchors { left: expArrow.right; leftMargin: Style.space(4); verticalCenter: parent.verticalCenter }
      text: exp.expanded ? "Manje" : ("Još " + exp.extraCount)
      color: view.soft
    }
    MouseArea { id: expMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: exp.toggled() }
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
    readonly property string hoverTip: {
      if (modelData.paused === true || stale) return "Pauzirano"
      if (blocked) return modelData.blockedUntil ? ("Čeka tjedni limit · " + modelData.blockedUntil) : "Čeka tjedni limit"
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
        width: Math.max(0, parent.width - (lockedPill.visible ? lockedPill.width : pctText.implicitWidth) - Style.space(6))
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
          IslandRow { id: asking; x: Style.space(9); width: parent.width - 2 * x; otok: view.otok; live: view.live; kind: ask.modelData.kind; jobs: (view.fresh[ask.modelData.id] || ask.modelData).jobs; big: true; overview: true }
        }
        Item { width: 1; height: Style.space(8) }
        Rule {}
      }
    }
    Column {
      width: parent.width
      topPadding: Style.space(view.asks.length ? 6 : quickBar.visible ? 8 : 21)
      bottomPadding: Style.space(6)
      visible: view.works.length > 0 || !view.asks.length || view.more > 0  // a third question is only in "još"
      Item { objectName: "workHead"; visible: view.works.length > 0; x: view.pad + Style.space(2); width: parent.width - 2 * x; height: visible ? Style.space(26) : 0; Head { sign: "\u{F0493}"; text: "Radi sada" } }
      Row {
        objectName: "idleWorkRow"
        visible: !view.works.length && !view.asks.length
        x: view.pad + Style.space(2)
        height: visible ? Style.space(28) : 0
        spacing: Style.space(8)
        Small { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.body; text: "\u{F0594}"; color: view.soft }
        Small { anchors.verticalCenter: parent.verticalCenter; text: "Miruje"; color: view.soft }
      }
      move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: keyedWorks.moving ? Style.duration(220) : 0; easing.type: Easing.OutCubic }
        NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      KeyedModel { id: keyedWorks; source: view.works }
      Repeater {
        id: workRows
        model: keyedWorks
        Item {
          id: work
          required property string rid
          readonly property var modelData: keyedWorks.row(rid) || ({ id: rid, jobs: [{ since: 0 }] })
          readonly property var job: (view.fresh[modelData.id] || modelData).jobs[0]
          readonly property real ran: Math.max(0, view.otok.now - job.since)
          readonly property real wanted: workFace.x + workFace.width + Style.space(11) + Math.max(who.implicitWidth + Style.space(8 + 14 + 6) + time.implicitWidth, about.implicitWidth) + view.pad
          width: people.width
          height: words.implicitHeight + Style.space(12)
          Rectangle {
            anchors { fill: parent; leftMargin: Style.space(10); rightMargin: Style.space(10); topMargin: Style.space(2); bottomMargin: Style.space(2) }
            radius: Style.space(18)
            color: Util.alpha(Commons.Color.popups.text, workMouse.containsMouse ? 0.08 : 0)
            Behavior on color { ColorAnimation { duration: Style.duration(160) } }
          }
          Face { id: workFace; cut: view.otok.capsule; x: view.pad; y: Style.space(6); avatar: work.job.avatar || ""; worker: work.job.worker === true; appIcon: view.otok.appIcon(work.job) }
          Column {
            id: words
            anchors { left: workFace.right; leftMargin: Style.space(11); right: parent.right; rightMargin: view.pad }
            y: Style.space(6)
            spacing: Style.space(1)
            Item {
              width: parent.width
              height: who.implicitHeight
              Plain { id: who; anchors { left: parent.left; right: turning.left; rightMargin: Style.space(8) } font.pixelSize: Style.font.body; font.bold: true; text: work.job.name }
              Ring { id: turning; kind: "start"; tint: Commons.Color.accent; live: view.live; width: Style.space(14); anchors { right: time.left; rightMargin: Style.space(6); verticalCenter: parent.verticalCenter } }
              Small { id: time; anchors { right: parent.right; verticalCenter: parent.verticalCenter } elide: Text.ElideNone; text: view.otok.duration(work.ran); color: work.ran > view.otok.longMs ? view.otok.ink(Commons.Color.warning) : view.soft }
            }
            Small { id: about; width: parent.width; text: work.job.text; visible: text !== ""; wrapMode: Text.Wrap; maximumLineCount: 2 }
            Small { width: parent.width; text: work.job.said || ""; visible: text !== ""; color: view.soft; wrapMode: Text.Wrap; maximumLineCount: view.rows.length > 2 ? 2 : 3 }
          }
          MouseArea { id: workMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: view.otok.openJob(work.job) }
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
  }
  // What waits and the day in numbers fill what the right side leaves free under the left one, as signs; they never
  // make the card taller, so with no room they are not there (Damir, 14.12.2026.: less text, more signs).
  Column {
    id: spare
    objectName: "spare"
    y: people.implicitHeight
    width: people.width
    readonly property real room: facts.implicitHeight - people.implicitHeight
    Part {
      id: waitPart
      objectName: "waitPart"
      visible: view.waitDirs.length > 0 && implicitHeight <= spare.room
      Head { sign: "\u{F051F}"; end: view.waitDirs.length }
      Flow {
        width: parent.width
        spacing: Style.space(10)
        topPadding: Style.space(6)
        Repeater {
          objectName: "waitRepeater"
          model: view.waitDirs.slice(0, 12)
          SignTile {
            required property var modelData
            required property int index
            objectName: "waitTile"
            glyph: view.repoGlyph(modelData.repo || modelData.dir)
            badge: modelData.count > 0 ? String(modelData.count) : "\u{F062C}"
            badgeColor: modelData.count > 0 ? Commons.Color.urgent : Commons.Color.warning
            tip: view.waitTip(modelData)
            tipLeft: index === 0
            onClicked: view.otok.openFolder(modelData)
          }
        }
      }
    }
    Part {
      id: dayPart
      objectName: "dayPart"
      visible: (view.otok.doneCount || 0) > 0 && implicitHeight <= spare.room - (waitPart.visible ? waitPart.implicitHeight : 0)
      Head { sign: "\u{F0128}"; end: view.otok.doneCount || "" }
      Item {
        width: parent.width
        height: Style.space(46)
        Row {
          id: agents
          anchors.bottom: parent.bottom
          spacing: Style.space(10)
          Repeater {
            objectName: "tallyRepeater"
            model: (view.otok.tallyToday || []).slice(0, 4)
            SignTile {
              required property var modelData
              required property int index
              objectName: "tallyTile"
              image: view.doneIcon({ app: modelData.app })
              glyph: view.doneGlyph({ app: modelData.app })
              badge: String(modelData.n)
              badgeColor: Util.alpha(Commons.Color.popups.text, 0.3)
              tip: view.appName(modelData.app) + " · " + modelData.n
              tipLeft: index === 0
            }
          }
        }
        Item {
          id: spark
          objectName: "limitSpark"
          readonly property var points: view.otok.limitDay || []
          visible: points.length > 0
          anchors { left: agents.right; leftMargin: Style.space(16); right: parent.right; bottom: parent.bottom }
          height: Style.space(36)
          // Left of it the day starts, right of it the day ends; it grows through the day.
          function at(p) { return Math.max(0, Math.min(1, (p[0] - view.otok.dayStart) / 86400000)) * width }
          function level(p) { var v = view.otok.limitsUsed ? p[1] : 100 - p[1]; return (1 - Math.max(0, Math.min(100, v)) / 100) * (height - 4) + 2 }
          Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
              strokeColor: Commons.Color.accent
              strokeWidth: 2
              fillColor: "transparent"
              capStyle: ShapePath.RoundCap
              joinStyle: ShapePath.RoundJoin
              PathPolyline { path: spark.points.map(function(p) { return Qt.point(spark.at(p), spark.level(p)) }) }
            }
          }
          Rectangle {
            readonly property var last: spark.points.length ? spark.points[spark.points.length - 1] : [0, 0]
            x: spark.at(last) - width / 2; y: spark.level(last) - height / 2
            width: Style.space(6); height: width; radius: width / 2
            color: Commons.Color.accent
          }
          MouseArea { id: sparkMouse; anchors.fill: parent; hoverEnabled: true }
          Tip {
            open: sparkMouse.containsMouse
            anchors { right: parent.right; bottom: parent.top; bottomMargin: Style.space(4) }
            text: spark.points.length ? "Claude 5 h · " + (view.otok.limitsUsed ? "potrošeno " : "ostalo ")
                  + view.otok.percent(view.otok.limitsUsed ? spark.points[spark.points.length - 1][1] : 100 - spark.points[spark.points.length - 1][1]) : ""
          }
        }
      }
    }
  }
  // Between the two sides.
  Rectangle { x: people.width; y: Style.space(18); width: 1; height: view.height - foot.height - Style.space(24); color: view.hair }

  // Both sides grow with their words, so titles and limits are whole, within bounds.
  property real leftWidth: leftMin
  readonly property real leftMin: Style.space(420)
  readonly property real leftMost: Style.space(520)
  readonly property real factsMin: Style.space(300)
  readonly property real factsMost: Style.space(460)
  function measureLeft() {
    var most = 0
    ;[askRows, workRows].forEach(function(r) { for (var i = 0; i < r.count; i++) if (r.itemAt(i)) most = Math.max(most, r.itemAt(i).wanted) })
    leftWidth = Math.max(leftMin, Math.min(leftMost, Math.ceil(most)))
  }
  FontMetrics { id: plainFont; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
  FontMetrics { id: captionFont; font.family: Style.font.family; font.pixelSize: Style.font.caption }
  FontMetrics { id: boldFont; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true }
  FontMetrics { id: signFont; font.family: Style.font.family; font.pixelSize: Style.font.title }
  function limitWidth(l) {
    return boldFont.advanceWidth(limitLabel(l)) + Style.space(24) + boldFont.advanceWidth(otok.percent(100)) + Style.space(20)
  }
  readonly property real factsNeed: {
    var row = Style.space(36 + 8 + 8), most = 0
    var sign = Math.max.apply(null, ["\u{F015A}", "\u{F0150}", "\u{F05E1}", "\u{F4DD}", "\u{F09DE}"].map(function(s) { return signFont.advanceWidth(s) }))
    otok.openPrs.slice(0, prMost).forEach(function(p) {
      var repo = prRepo(p)
      var tagW = repo ? Math.min(captionFont.advanceWidth(repo) + Style.space(8), Style.space(96)) + Style.space(6) : 0
      most = Math.max(most, row + tagW + plainFont.advanceWidth(p.text || "") + sign)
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
        Head { sign: "\u{F009A}"; text: "Obavijesti" }
        Small {
          objectName: "notesCount"
          anchors { right: clearNotes.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
          elide: Text.ElideNone
          color: view.soft
          text: view.otok.notes ? view.otok.notes.history.length : ""
        }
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
      Repeater {
        objectName: "notesRepeater"
        model: view.noteGroups.slice(0, view.moreNotes ? view.notesMax : view.notesMost)
        NoteEntry {}
      }
      ExpandRow {
        objectName: "moreNotesRow"
        visible: view.noteGroups.length > view.notesMost
        expanded: view.moreNotes
        extraCount: Math.max(0, Math.min(view.noteGroups.length, view.notesMax) - view.notesMost)
        onToggled: view.moreNotes = !view.moreNotes
      }
    }
    Part {
      objectName: "prsPart"
      visible: view.otok.openPrs.length > 0
      first: !view.hasAmp && view.roomy && view.noteGroups.length === 0
      Head { sign: "\u{F04C2}"; text: "Otvoreni PR-ovi"; end: view.otok.openPrs.length }
      Repeater {
        objectName: "prsRepeater"
        model: view.morePrs ? view.otok.openPrs : view.otok.openPrs.slice(0, view.prMost)
        Entry {
          required property var modelData
          head: "#" + modelData.url.split("/").pop()
          headWidth: Style.space(36)
          tag: view.prRepo(modelData)
          lines: 1
          text: modelData.text
          readonly property bool draft: modelData.draft === true && modelData.kind !== "prfail" && modelData.kind !== "prwait"
          readonly property string checks: ({ prfail: "Provjere su pale", prwait: "Provjere traju", prdone: "Provjere su prošle" })[modelData.kind] || "bez provjera"
          end: draft ? "\u{F4DD}" : ({ prfail: "\u{F015A}", prwait: "\u{F0150}", prdone: "\u{F05E1}" })[modelData.kind] || "\u{F09DE}"
          tip: modelData.draft === true ? "Nacrt · " + checks.toLowerCase() : checks.charAt(0).toUpperCase() + checks.slice(1)
          endColor: modelData.kind === "prfail" && !view.seenHere[modelData.url] ? view.otok.ink(Commons.Color.urgent) : !draft && modelData.kind === "prdone" ? view.otok.ink(Commons.Color.accent) : view.soft
          onClicked: view.otok.openPr(modelData)
          onRightClicked: { view.otok.seenPr(modelData); var s = Object.assign({}, view.seenHere); s[modelData.url] = true; view.seenHere = s }
        }
      }
      ExpandRow {
        objectName: "morePrsRow"
        visible: view.otok.openPrs.length > view.prMost
        expanded: view.morePrs
        extraCount: Math.max(0, view.otok.openPrs.length - view.prMost)
        onToggled: view.morePrs = !view.morePrs
      }
    }
    Part {
      objectName: "limitsPart"
      visible: view.otok.limits.length > 0
      first: !view.hasAmp && view.roomy && view.otok.openPrs.length === 0 && view.noteGroups.length === 0
      Item {
        width: parent.width
        height: Style.space(26)
        z: modeToggle.hovered ? 20 : 0
        Head { sign: "\u{F04C5}"; text: "Limiti" }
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
                    text: card.modelData.account || "Claude"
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

  Component {
    id: doneToday
    Part {
      Head { sign: "\u{F05E1}"; text: "Danas gotovo"; end: view.otok.doneCount || view.otok.doneToday.length || "" }
      Small { visible: !view.otok.doneToday.length; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F05E1}"; color: Util.alpha(Commons.Color.popups.text, 0.3) }
      Repeater {
        objectName: "doneRepeater"
        model: view.otok.doneToday.slice(0, view.moreDone ? view.doneMax : view.doneMost)
        Entry {
          required property var modelData
          head: Qt.formatTime(new Date(modelData.at), "HH:mm")
          headWidth: Style.space(36)
          badgeImage: view.doneIcon(modelData)
          badgeGlyph: view.doneGlyph(modelData)
          text: modelData.text || modelData.name
          end: view.otok.duration(modelData.ms || 0)
          onClicked: view.otok.openJob(modelData)
        }
      }
      ExpandRow {
        objectName: "moreDoneRow"
        visible: view.otok.doneToday.length > view.doneMost
        expanded: view.moreDone
        extraCount: Math.max(0, Math.min(view.otok.doneToday.length, view.doneMax) - view.doneMost)
        onToggled: view.moreDone = !view.moreDone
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
