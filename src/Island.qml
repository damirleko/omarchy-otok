import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import "theme"
import "Buttons.js" as B
import "Notes.js" as N
import "Running.js" as R
import "Wave.js" as W

// The open island. Each screen has one, and it shows on the screen Damir works on (otok.at). The window is
// always there: making and destroying one for every event may be what froze the bar (Pregled, 7.12.2026.).
// The clock always stays (Damir, 6.12.2026.): the
// island drips from its capsule and goes back into it (Drop.qml). Without the clock's capsule, or
// with animations off, it fades in and out.
PanelWindow {
  id: win
  required property var otok
  required property var modelData  // its screen
  readonly property bool wanted: !!otok.shown && otok.at === modelData.name
  property bool up: false  // open, or on its way there or back
  property bool out: false  // open shape (true) or start/end shape
  // Kept while closing, so the rows do not vanish before the island does.
  property var rows: []
  property var fresh: ({})  // id -> the same row with what is new in it, so that its item can stay
  property int more: 0
  property bool listed: false  // the rows are of the list of all
  property bool kaps: false  // what a left click opened: separate drops, not the card (Drops.qml)
  property bool all: false  // the overview
  property bool before: false  // the recording and reminders
  property bool trailing: false  // the trail by the clock (TrailCard.qml)
  property bool noting: false  // a notification of the system (NoteCard.qml)
  property var noteGroup: null  // kept while closing, as the rows are
  // What goes on now, of the card of the mouse on the small island (1.124.0): those that work and their pull requests are not
  // rows but one drawing under them (Lines.qml, Orbits.qml or Climb.qml). Kept while closing, as the rows are.
  property var lineRows: []
  // Whether rows stand over that drawing. Said by fill() before the lines: `rows` is not yet what it will be then.
  property bool underRows: false
  readonly property var running: R.model(lineRows, otok.openPrs,
    otok.musicPlays ? { title: String(otok.music.trackTitle || ""), artist: String(otok.music.trackArtist || ""), art: W.artOf(otok.music) } : null)
  // When a line of that drawing was last somewhere else: a click on it waits, the answers of a question above do not.
  property double linesMovedAt: 0
  function linesMoved() { linesMovedAt = Date.now() }
  function linesSettled() { return Date.now() - Math.max(otok.movedAt, linesMovedAt) > 400 }
  function holdRunning(key) {
    var i = running.items.find(function(i) { return i.id === key })
    if (i && i.job && linesSettled()) otok.pin(i.job)
  }
  // `key` is a line of the drawing or its pull request.
  function openRunning(key) {
    var i = running.items.find(function(i) { return i.id === key || !!i.pr && i.pr.key === key })
    if (!i || !linesSettled()) return
    otok.openJob(i.pr && (i.pr.key === key || !i.job) ? i.pr.job : i.job)
  }
  readonly property bool micUp: up && pill.sign === "mic"
  onMicUpChanged: otok.micDrawn(win, micUp)
  Component.onDestruction: if (micUp && otok) otok.micDrawn(win, false)
  property var mini: null  // the clock's capsule on this screen
  property bool drips: false  // it comes out of the clock's capsule
  property real flow: 0  // how far: 0 in the capsule, 800 the card
  property point spout: Qt.point(0, 0)
  function findSpout() { if (drips && mini && mini.withClock) spout = mini.spout() }  // the capsule stretches meanwhile
  onFlowChanged: { findSpout(); if (flow === 0) shrinkFace = null }
  property bool drawn: false  // laid out, so from now on it moves
  readonly property string lead: rows.length ? rows[0].kind : ""
  readonly property bool asks: lead === "need" || lead === "error" || (lead === "sum" && rows[0].jobs[0].ms === undefined)
  readonly property bool urgentNote: noting && !!noteGroup && noteGroup.urgent === true
  readonly property bool alarm: asks || urgentNote || lead === "prfail" || lead === "mainfail" || (lead === "limit" && rows[0].jobs[0].critical === true)
  readonly property color tone: asks ? otok.waitColor : Theme.urgent
  // The card is glass (Service.cardGround): Hyprland blurs what is behind it, within its shape (ignore_alpha of damir-otok
  // in hyprland.lua). Only while it is open: blur all the time costs 5 W. Under 0.5 there would be no blur.
  readonly property color ground: otok.cardGround
  readonly property color rim: Theme.rim

  // Nothing to blur behind the opaque card of "Omarchy", and no glass edge may show past its corners.
  readonly property Item blurItem: win.up && !win.kaps && !Theme.flat ? behind : null
  readonly property Region blurred: Region {
    item: win.blurItem
    Region { regions: win.up && !Theme.flat && dropsBox.item ? dropsBox.item.blurRegions : [] }
  }
  BackgroundEffect.blurRegion: win.blurred
  // While it flies the blur goes with it.
  readonly property rect back: flight.item ? flight.item.box : Qt.rect(pill.x, pill.y, pill.width, pill.height)
  Item { id: behind; x: win.back.x; width: win.back.width; height: win.back.y + win.back.height }

  screen: modelData
  // Not over fullscreen, which then goes to the screen directly.
  // An urgent notification shows over fullscreen too (5A, as Omarchy's).
  readonly property bool present: !otok.locked && (!otok.full(Hyprland.monitorFor(modelData)) || (wanted && otok.shown.k === "urgent"))
  // Applied a turn later (1.102.1): Quickshell deletes a hidden layer window only later, and a window hidden and shown in one
  // turn never asked for its blur again. The latest value is taken.
  property bool shownWindow: false
  function showWindow() { shownWindow = present }
  onPresentChanged: Qt.callLater(showWindow)
  Component.onCompleted: showWindow()
  visible: shownWindow
  color: "transparent"
  anchors { top: true; left: true; right: true }
  // As high as its screen, so a long card is cut only there; the empty part lets clicks through (mask),
  // unless a click there closes the island.
  implicitHeight: modelData.height
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  // The keyboard only while Damir types an answer here. Exclusive: OnDemand gives it straight
  // back to the window under the mouse (tried 6.12.2026.). It ends with Enter, Esc, the island
  // closing, the mouse away from an empty field, or a while without typing (Service.qml).
  readonly property bool typing: (otok.typingKey !== "" || otok.keys) && wanted
  WlrLayershell.keyboardFocus: typing ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
  onTypingChanged: if (!typing) otok.keyed = false
  WlrLayershell.namespace: "damir-otok"
  // A drop that comes by itself does not take clicks yet.
  readonly property bool solid: out && (!drips || flow > 640 || !otok.soft)
  mask: Region {
    item: win.solid && !win.kaps ? pill : null
    Region { regions: win.kaps && win.solid && dropsBox.item ? dropsBox.item.clickRegions : [] }
    Region { item: win.otok.catching ? beside : null }
  }

  // Its time is up and nobody looked: the card flies to the picture by the clock (Service.flight) instead of going back.
  readonly property bool flying: !!otok.flight && otok.flight.at === modelData.name
  onFlyingChanged: if (!flying && !wanted && up) up = false  // landed, or cut short: the next card comes from under the clock
  function findHome() {
    mini = otok.miniOn(modelData.name)
    drips = !!mini && !kaps && !Style.reduceMotion && !otok.covered && mini.spout().y < pill.openY  // no bar over fullscreen
    findSpout()
  }
  // Not under Damir's hands: new rows would empty the field he types in.
  function refill() { if (wanted && otok.typingKey === "" && (otok.shown.k === "alert" || otok.browsing)) fill() }
  property var filled: null  // what the rows are of
  // The card of a question that comes by itself is brief (1.123.0): the mouse on it, or a field he types in, shows all.
  readonly property bool alerting: !!filled && filled.k === "alert"
  property bool pointed: false  // the mouse is on the card
  readonly property bool reading: alerting && (pointed || otok.typingKey !== "")
  // How high it was when the mouse came: the wider card of a long question is never lower, or the mouse could fall off
  // its edge, and it would close and open without end.
  property real calmHeight: 0
  onRowsChanged: { calmHeight = 0; if (seenRest.running || (whole && alerting)) seenRest.restart() }
  function take() { if (!wanted || filled === otok.shown) return false; fill(); return true }
  function identify(r) { r.id = r.kind.indexOf("linear") === 0 ? "linear" : r.group ? "older" + (r.big ? "!" : "") : r.kind + (r.big ? "!" : "") + r.jobs.map(function(j) { return j.key }).join() }
  // The one place that cuts a list of rows. What is new comes under the question with its answers open, never between the
  // mouse and its buttons; then the first `most`, the question that is open (in its place) and every permission, whatever `most` says.
  function shape(l, most) {
    if (otok.replyKey !== "" && rows.some(function(r) { return !r.group && r.jobs[0].key === otok.replyKey })) {
      var was = rows.map(function(r) { return r.id })
      var pos = function(r) { var i = was.indexOf(r.id); return i < 0 ? was.length : i }
      l = l.map(function(r, i) { return [pos(r), i, r] }).sort(function(a, b) { return a[0] - b[0] || a[1] - b[1] }).map(function(x) { return x[2] })
    }
    return l.filter(function(r, i) { return i < most || !!r.jobs[0].perm || (!r.group && r.jobs[0].key === otok.replyKey) })
  }
  // In a list of rows of all kinds: a group counts by its jobs, any other row for one; a job in a group that is open counts once.
  function leftOver(every, shown) {
    var counted = {}
    shown.forEach(function(r) { r.jobs.forEach(function(j) { counted[j.key] = true }) })
    return every.filter(function(r) { return shown.indexOf(r) < 0 }).reduce(function(n, r) {
      var fresh = r.jobs.filter(function(j) { return !counted[j.key] })
      r.jobs.forEach(function(j) { counted[j.key] = true })
      return n + (r.group ? fresh.length : r.jobs.length === 1 && fresh.length === 0 ? 0 : 1)
    }, 0)
  }
  // The rows of a card of pull-request news. Damir's keep a row each (a new pull request, or one that got a conflict, has its button).
  // Karlo's (1.79.0): one pull request is one event, the last state of it; one event is a card of its own, more of them are one list.
  function prRows(jobs) {
    var isKarlo = function(j) { return String(j.kind).indexOf("karlo") === 0 }
    var latest = {}
    jobs.filter(isKarlo).forEach(function(j) { var o = latest[j.url]; if (!o || !(o.made > j.made)) latest[j.url] = j })
    var karlos = Object.keys(latest).map(function(u) { return latest[u] }).sort(function(a, b) { return (b.made || 0) - (a.made || 0) })
    var own = jobs.filter(function(j) { return !isKarlo(j) }).map(function(j) { return { kind: j.kind, jobs: [j], big: j.kind === "prnew" || j.kind === "prconf" } })
    if (!karlos.length) return own
    var card = { kind: karlos.length > 1 ? "karlolist" : karlos[0].kind, jobs: karlos }
    var fails = own.filter(function(r) { return r.kind === "prfail" || r.kind === "mainfail" })
    return fails.concat([card], own.filter(function(r) { return fails.indexOf(r) < 0 }))
  }
  // The rows of a card of Linear's: one task is one event, the newest of it (the jobs come newest first, the trail's too); one event is a card of its own,
  // more of them are one card with a line for each. The row keeps one id, so that a new event comes into the card that is open (LinearCard.qml).
  function linearRows(jobs) {
    var seen = {}
    var list = jobs.filter(function(j) { if (seen[j.ident]) return false; seen[j.ident] = true; return true })
    return [{ kind: list.length > 1 ? "linearlist" : list[0].kind, jobs: list }]
  }
  // The overview is made only when its rows are in place (1.107.0): made under the mouse with none, it would take the
  // agents for ones that have just come, and hold them back.
  property bool laying: false
  function fill() {
    var s = otok.shown
    if (!s) return
    var same = filled === s, l, failed = function(r) { return r.kind === "prfail" || r.kind === "mainfail" }
    filled = s
    if (!otok.shrinking) shrinkFace = null
    listed = s.k === "list"
    before = s.k === "live"
    noting = s.k === "note" || s.k === "urgent"
    trailing = s.k === "trail"
    if (noting) noteGroup = s.jobs[0]
    kaps = listed && !otok.looking
    var drawn = []
    if (all !== (s.k === "all")) { laying = true; rows = []; all = !all; rowsShown = 0 }  // the new words come in as it changes its width
    if (all) {
      var every = otok.askRows({}).concat(otok.busy.concat(otok.helpers).map(function(j) { return { kind: "work", jobs: [j] } }))
      every.forEach(identify)
      var asks = every.filter(function(r) { return r.kind !== "work" })
      asks = shape(asks, otok.olderOpen ? asks.length : 2)
      // The card has room for three that work, with the questions too; more of them only while there are no questions.
      var works = every.filter(function(r) { return r.kind === "work" }).slice(0, Math.max(3, 4 - asks.length))
      l = asks.concat(works)
      more = leftOver(every, l)
    } else {
      if (kaps || before || noting || trailing) l = []
      else if (listed) l = otok.listRows()
      else if (s.k === "alert") l = otok.askRows({ big: true })
      else if (s.k === "linear") l = linearRows(s.jobs)
      else if (s.k === "limit" || s.k === "pr") {
        l = prRows(s.jobs)
        l = l.filter(failed).concat(l.filter(function(r) { return !failed(r) }))  // a failure leads, and the card is red
      }
      else l = [{ kind: s.k, jobs: s.jobs }]
      if (listed && otok.looking) {
        var isLine = function(r) { return r.kind === "work" || r.kind === "prwait" || r.kind === "prfail" }
        drawn = l.filter(isLine)
        l = l.filter(function(r) { return !isLine(r) })
      }
      l.forEach(identify)
      var most = listed ? 8 : 3, every = l
      if (listed || s.k === "alert") {
        l = shape(l, s.k === "alert" && otok.olderOpen ? l.length : most)  // "Pokaži" is asked for: all of them
        more = leftOver(every, l)
      } else {
        more = Math.max(0, l.length - most)
        l = l.slice(0, most)
      }
    }
    underRows = l.length > 0
    lineRows = drawn
    // The same rows with news in them stay as they are, also under the mouse.
    var f = {}
    l.forEach(function(r) { f[r.id] = r })
    if (!same || l.length !== rows.length || l.some(function(r, i) { return r.id !== win.rows[i].id })) {
      // A row that moved up under the mouse takes no click at once.
      if (rows.length && l.length && l[0].id !== rows[0].id) { otok.moved(); scroll.contentY = 0 }
      // Nor does a permission further down that changed its place: its buttons are always there.
      else if (l.some(function(r, i) { return !!r.jobs[0].perm && rows.some(function(o, k) { return o.id === r.id && k !== i }) })) otok.moved()
      else if (!rows.length) scroll.contentY = 0
      fresh = ({}); rows = l
    } else fresh = f
    laying = false
    if (otok.peeking && !rows.some(function(r) { return r.jobs.some(function(j) { return j.key === otok.peekJob.key }) })) otok.unpeek()
  }
  // The words of the question under the mouse, said by its row; only that row can take them away.
  property string hintRow: ""
  property string hintText: ""
  function hint(id, text) {
    if (text !== "") { hintRow = id; hintText = text }
    else if (hintRow === id) { hintRow = ""; hintText = "" }
  }
  Connections {
    target: win.otok
    function onShownChanged() {
      // New words in a card that shrinks stay off the ball: they join it quietly, and come if the card comes back.
      if (win.take() && win.out && !shrinkAway.running) { win.arrive(); if (pour.running) win.drip() }  // a click hurries a drop on its way
      if (win.whole) win.otok.cardWhole()  // new words in the card that is up
    }
    function onWaitChanged() { Qt.callLater(win.refill) }
    function onActiveChanged() { Qt.callLater(win.refill) }
    function onHelpingChanged() { Qt.callLater(win.refill) }
    function onPrsChanged() { Qt.callLater(win.refill) }
    function onTypingKeyChanged() { Qt.callLater(win.refill) }
    function onOlderOpenChanged() { Qt.callLater(win.refill) }
    function onReplyKeyChanged() { Qt.callLater(win.refill) }
  }
  onWantedChanged: {
    if (wanted) {
      gone.stop()
      take()  // before it arrives: its color is of its rows
      if (up) { rehome(); drawn = true; if (out) arrive(); else out = true; return }
      findHome()
      up = true
      grow.restart()
    } else if (up) goHome()
  }
  // The clock may have come or gone meanwhile.
  function rehome() {
    var dripped = drips
    findHome()
    if (dripped !== drips) { pour.stop(); drain.stop(); flow = drips && out ? 800 : 0 }
  }
  function goHome() {
    if (flying) { out = false; return }  // the words fade, and the flight takes the card
    var whole = !drips || flow >= 800
    rehome()
    if (!out || (!drips && !whole)) { up = false; return }  // no card yet that could go
    out = false
    gone.interval = drips ? drain.duration + 80 : Style.duration(120) + 20
    gone.restart()
  }
  // Its rows are laid out, and the window is there (fullscreen may just have ended), before the shape starts to move.
  Timer { id: grow; interval: 50; onTriggered: if (win.backingWindowVisible) { win.drawn = true; win.out = true } }
  onBackingWindowVisibleChanged: if (backingWindowVisible && up && wanted) grow.restart()
  Timer { id: gone; onTriggered: win.up = false }

  // Out and back, from wherever it is.
  NumberAnimation { id: pour; target: win; property: "flow"; to: 800 }
  NumberAnimation { id: drain; target: win; property: "flow"; to: 0 }
  readonly property real pace: otok.soft ? 1.4 : 0.55  // ms for each step of `flow`
  function drip() {
    pour.stop()
    drain.stop()
    if (!drips || flying) return
    if (out) {
      pour.duration = (800 - flow) * pace
      pour.start()
    } else {
      drain.duration = flow * pace * 0.9  // home a little faster
      drain.start()
    }
  }

  // Its card shrinks (Service.shrinking): the words go, the card goes back to a ball, the ball shows a check for a moment, then
  // the island is told and it goes home as any card does (goHome).
  readonly property bool shrinking: wanted && otok.shrinking
  property var shrinkFace: null  // the logo, from the start until the ball is home
  property real shrinkLife: 0
  property point shrinkFrom  // where the card had the logo
  onShrinkingChanged: {
    if (shrinking) {
      if (!drips || !out) { otok.shrunk(); return }
      var n = noteGroup.notes[0]
      shrinkFace = { avatar: "", worker: false, appIcon: n.icon || "", mark: "\u{F009A}", amp: null }
      var face = noteCard.item && noteCard.item.firstFace
      shrinkFrom = face ? face.mapToItem(null, face.width / 2, face.height / 2) : Qt.point(win.width / 2, pill.y)
      shrinkLife = 0
      pour.stop(); drain.stop(); leave.stop()
      shrinkAway.restart()
    } else if (shrinkAway.running) {
      shrinkAway.stop()
      if (wanted && otok.shown) { shrinkFace = null; arrive(); drip() }  // he went away again: the card comes back
    }
  }
  SequentialAnimation {
    id: shrinkAway
    ParallelAnimation {
      NumberAnimation { target: win; property: "rowsShown"; to: 0; duration: Style.duration(180) }
      NumberAnimation { target: win; property: "flow"; to: 440; duration: Style.duration(620); easing.type: Easing.InOutCubic }
    }
    NumberAnimation { target: win; property: "shrinkLife"; from: 0; to: 800; duration: Style.duration(800) }
    ScriptAction { script: win.otok.shrunk() }
  }

  property real rowsShown: 0
  property real come: 1  // an event's lines, one after the other
  property int dry: 0  // the words wait until the drop is wide enough
  component Fade: NumberAnimation { target: win; property: "rowsShown"; easing.type: Easing.OutCubic }
  ParallelAnimation {
    id: leave
    SequentialAnimation {
      PropertyAction { target: win; property: "come"; value: win.otok.soft ? 0 : 1 }
      PauseAnimation { duration: win.dry }
      NumberAnimation { target: win; property: "come"; to: 1; duration: Style.duration(win.otok.soft ? 560 : 0) }
    }
    SequentialAnimation {
      PauseAnimation { duration: Style.duration(win.dry || 60) }
      Fade { to: 1; duration: Style.duration(win.dry ? 120 : 180) }
    }
  }
  Fade { id: comeHome; to: 0; duration: Style.duration(90) }
  function arrive() {
    comeHome.stop()
    wash.stop()
    dry = drips ? Math.max(0, 720 - flow) * pace : 0
    leave.restart()
    if (otok.soft && alarm && !Style.reduceMotion) wash.restart()
  }
  onOutChanged: {
    if (out) arrive(); else { leave.stop(); wash.stop(); comeHome.start() }
    drip()
  }
  onDrawnChanged: if (drawn) Qt.callLater(otok.opened)
  // Open to the end: from now on the time of the card runs (Service.cardWhole).
  readonly property bool whole: wanted && out && (!drips || flow >= 800)
  onWholeChanged: if (whole) otok.cardWhole()
  // A question held for its window (1.123.0) that stood on this card was seen: it brings no card of its own later. Only
  // rows that are in view, and only after they had the time to be read in.
  Timer { id: seenRest; interval: 500; running: win.whole && win.alerting; onTriggered: win.saw() }
  function saw() {
    if (!whole || !alerting) return
    var jobs = []
    for (var i = 0; i < list.count; i++) {
      var r = list.itemAt(i)
      if (r && (r.kind === "need" || r.kind === "error") && !r.older && rowsColumn.y + r.y >= scroll.contentY - 1
          && rowsColumn.y + r.y + r.height <= scroll.contentY + pill.openHeight + 1) jobs = jobs.concat(r.jobs)
    }
    otok.sawAsks(jobs)
  }

  Drop {
    id: drop
    objectName: "cardDrop"
    readonly property real part: card(at)
    at: win.drips ? win.flow : 0
    x: mix(win.spout.x, win.width / 2, part)
    rootY: win.spout.y
    cardY: pill.y + 0.5
    half: (pill.width - 1) / 2
    tall: pill.height - 1
    // Full as the capsule while it hangs on it, glass once it is a ball. The dark capsule of "Staklo" is under ignore_alpha,
    // so there the drop is the card's glass from the start: it would be sharp behind until it is a ball.
    readonly property real thin: Math.max(0, Math.min(1, (at - 300) / 200))
    function blend(a, b) { return Qt.rgba(mix(a.r, b.r, thin), mix(a.g, b.g, thin), mix(a.b, b.b, thin), mix(a.a, b.a, thin)) }
    fill: Theme.sheer ? win.ground : blend(win.otok.capsule, win.ground)
    edge: blend(Theme.edged ? win.rim : win.otok.capsule, win.rim)
  }

  // These drops only leave the small island and come back: they stay its color, without a line.
  FilmDrop {
    fill: win.otok.capsule
    at: win.otok.filmAt === win.modelData.name ? win.otok.filmFlow : 0
    blinks: visible && win.otok.filmBlinks
    x: win.otok.filmSpout.x
    rootY: win.otok.filmSpout.y
    edge: Theme.edged ? win.rim : win.otok.capsule
  }

  // The logo and the check in the ball of a card that shrinks (1.112.0), over the card's own drop while that is a ball.
  AgentDrop {
    objectName: "shrinkMark"
    fill: win.otok.capsule
    edge: Theme.edged ? win.rim : win.otok.capsule
    at: win.shrinkFace && win.flow <= 500 ? Math.min(440, win.flow) : 0
    life: win.shrinkLife
    done: true
    d: win.shrinkFace
    x: win.spout.x
    rootY: win.spout.y
  }

  // Who started or finished: a drop with its logo (AgentDrop.qml).
  AgentDrop {
    fill: win.otok.capsule
    at: win.otok.dropAt === win.modelData.name ? win.otok.dropFlow : 0
    life: win.otok.dropLife
    done: win.otok.dropKind === "done"
    next: win.otok.dropNext
    many: win.otok.dropCount > 1 ? win.otok.dropFaces : []
    count: win.otok.dropCount
    manyFrom: win.otok.dropManyFrom
    d: win.otok.dropFace
    x: win.otok.dropSpout.x
    rootY: win.otok.dropSpout.y
    edge: Theme.edged ? win.rim : win.otok.capsule
  }

  // The microphone or camera began to be used (UseDrop.qml), and who uses it (UseTip.qml).
  UseDrop {
    fill: win.otok.capsule
    at: win.otok.useAt === win.modelData.name ? win.otok.useFlow : 0
    rings: visible && win.otok.useRings
    mic: win.otok.useMic; cam: win.otok.useCam
    micColor: win.otok.micColor; camColor: win.otok.camColor
    x: win.otok.useSpout.x
    rootY: win.otok.useSpout.y
    edge: Theme.edged ? win.rim : win.otok.capsule
  }
  UseTip { otok: win.otok; screenName: win.modelData.name }
  // A source of the island's data does not answer (otok 1.67.0): what, and since when, under the capsule.
  BlindTip { otok: win.otok; screenName: win.modelData.name }

  // The keyboard while no field has it (Service.qml, "by keyboard").
  Item {
    focus: true
    readonly property bool mine: win.typing && (win.otok.typingKey === "" || win.otok.typingKey === "settings")
    onMineChanged: if (mine) forceActiveFocus()
    Keys.onPressed: function(e) {
      if (win.typing && win.otok.settingsKey(e)) { e.accepted = true; return }
      if (e.key === Qt.Key_Escape && win.typing) { e.accepted = true; win.otok.giveUp(); return }
      if (!mine || e.isAutoRepeat) return
      var n = "123456".indexOf(e.text)
      if (e.text !== "" && n >= 0) win.otok.pick(n + 1)
      // Several questions or answers: Enter is "Dalje" or "Pošalji".
      else if (win.otok.asked && !win.otok.isNote && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) win.otok.enterKey()
      // A notification's card by keyboard (SUPER + CTRL + comma): Enter opens it, Delete closes it.
      else if (win.otok.isNote && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) win.otok.noteKey("open")
      else if (win.otok.isNote && e.key === Qt.Key_Delete) win.otok.noteKey("close")
      else return
      e.accepted = true
    }
  }

  // Everything under the bar, while a click beside the card closes it (Service.catching). The bar keeps its clicks.
  // No hover: only the card holds the island (hovered).
  MouseArea {
    id: beside
    y: Style.bar.sizeHorizontal
    width: win.width
    height: win.height - y
    // Over the card on another screen: that one is unseen but still lies there, rows and all.
    z: win.wanted ? 0 : 1
    enabled: win.otok.catching
    acceptedButtons: Qt.AllButtons
    onClicked: win.otok.clickedBeside()
  }

  Rectangle {
    id: pill
    objectName: "islandPill"
    // The drop draws the card until it is whole.
    readonly property bool wet: win.drips && win.flow < 800
    // A question with much to read: a wider card, so that it stays low (Damir, 7.12.2026.).
    readonly property bool wordy: win.rows.some(function(r) {
      var j = r.jobs[0]
      return r === win.rows[0] && r.big === true && r.kind === "need" && [j.ask || "", j.said || ""].concat(j.options || [], j.notes || []).join("").length > 450
    })
    // LHub's cards without words, the headset's (1.108.0) and the microphone's (1.109.0): a picture and a sign need no more.
    readonly property string sign: win.noting && !!win.noteGroup && !win.noteGroup.sum && !!win.noteGroup.notes[0] ? N.sign(win.noteGroup.notes[0]) : ""
    // A card is always 400 wide (600 for a long question), whatever its words: a long title takes a second line and
    // never widens it (Damir, 15.12.2026.; this replaces the card that grew to its rows, 9.12.).
    // The drawing of those that work is wider (1.124.0), but only alone: under a question or a permission the card stays as it
    // is, or its buttons would move under the mouse when a job starts.
    readonly property real rowsWidth: Style.space(sign ? 250 : wordy && (!win.alerting || win.reading) ? 600 : win.running.items.length && !win.underRows ? 540 : 400)
    // A card that gets wider or narrower moves what is in it: no click at once.
    onRowsWidthChanged: if (win.up) win.otok.moved()
    readonly property real openWidth: win.all ? (overview.item ? overview.item.wanted : Style.space(720)) : rowsWidth
    readonly property real openY: Style.bar.sizeHorizontal + Style.space(6)
    // Never past the bottom of the screen: what does not fit is scrolled.
    readonly property real mostHeight: Math.min(win.height, win.modelData.height) - openY - Style.space(24)
    readonly property real openHeight: Math.max(Style.space(48), win.reading ? win.calmHeight : 0, Math.min(win.all ? overview.height : rowsColumn.implicitHeight, mostHeight))
    readonly property int fade: Style.duration(win.out ? 180 : 120)

    x: Math.round((win.width - width) / 2)
    y: openY - (win.out || win.drips ? 0 : Style.space(6))
    width: openWidth
    height: openHeight
    radius: Theme.radius(Style.space(24))
    scale: win.out || win.drips ? 1 : 0.97
    opacity: win.up && (win.out || win.drips) ? 1 : 0
    visible: !win.kaps
    clip: true
    color: wet || win.flying ? "transparent" : win.ground
    border.width: wet || win.flying ? 0 : 1
    border.color: win.rim

    // Moves only between its shapes, never while it is being laid out.
    readonly property bool moving: win.drawn
    component Morph: NumberAnimation { duration: pill.fade; easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    Behavior on y { enabled: pill.moving; Morph {} }
    // Its size springs: calmly for an event, quicker for what Damir does himself.
    component Spring: SpringAnimation { spring: win.otok.soft ? 3 : 5; damping: win.otok.soft ? 0.3 : 0.38; epsilon: 0.25 }  // the same two as BarWidget.qml
    Behavior on width { enabled: pill.moving && !Style.reduceMotion; Spring {} }
    // While the top of the overview slides (1.107.0) the height follows it as it is: a spring behind it would cut the bottom.
    Behavior on height { enabled: pill.moving && !Style.reduceMotion && !(overview.item && overview.item.sliding); Spring {} }
    Behavior on scale { enabled: pill.moving; Morph {} }
    Behavior on opacity { enabled: pill.moving; Morph {} }

    // A click on an empty place of the card is the card's, not one beside it.
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    // An urgent notification: a thin red line around the card, until it is closed (5A). The color of an error.
    Rectangle {
      objectName: "urgentLine"
      anchors.fill: parent
      z: 5
      radius: pill.radius
      color: "transparent"
      border { width: Style.space(2); color: Theme.urgent }
      visible: win.urgentNote && !pill.wet
    }
    // The color goes through once when something needs Damir or failed.
    Rectangle {
      id: wave
      property real part: 1
      x: 1; y: 1
      width: Math.max(0, pill.width - 2) * part; height: pill.height - 2
      radius: Math.max(0, pill.radius - 1)
      color: win.tone
      visible: wash.running
    }
    SequentialAnimation {
      id: wash
      PropertyAction { target: wave; property: "part"; value: 0 }
      PauseAnimation { duration: win.dry ? win.dry + 80 : 0 }
      PropertyAction { target: wave; property: "opacity"; value: 0.25 }
      NumberAnimation { target: wave; property: "part"; from: 0; to: 1; duration: Style.duration(400); easing.type: Easing.OutCubic }
      NumberAnimation { target: wave; property: "opacity"; to: 0; duration: Style.duration(500); easing.type: Easing.OutCubic }
    }

    Flickable {
      id: scroll
      anchors.fill: parent
      contentWidth: width
      contentHeight: win.all ? overview.height : rowsColumn.implicitHeight
      readonly property bool over: contentHeight > pill.mostHeight + 1
      interactive: over
      onContentYChanged: if (win.whole && win.alerting) seenRest.restart()
      boundsBehavior: Flickable.StopAtBounds
      onContentHeightChanged: returnToBounds()
      // Nothing is drawn under the two buttons that stay in view (stuck).
      layer.enabled: stuck.visible
      layer.effect: BottomFade { fade: Style.space(34); gone: Style.space(40) }
    Loader {
      id: overview
      active: win.all && win.up && !win.laying
      x: Math.round((scroll.width - width) / 2)
      width: item ? item.wanted : Style.space(720)
      opacity: win.rowsShown
      sourceComponent: Overview { otok: win.otok; rows: win.rows; fresh: win.fresh; more: win.more; live: win.up; open: win.wanted && win.all; revealed: win.rowsShown > 0 }
    }
    Column {
      visible: !win.all
      id: rowsColumn
      x: Math.round((scroll.width - width) / 2)
      width: pill.rowsWidth
      opacity: win.rowsShown
      // Away from the round corners, unless it is one line.
      readonly property bool tall: win.rows.length !== 1 || win.rows[0].big === true
      topPadding: Style.space(tall ? 5 : 0)
      bottomPadding: topPadding
      Loader { active: win.before; visible: active; width: parent.width; sourceComponent: LiveRows { otok: win.otok; inset: Style.space(16) } }
      // A notification of the system: a new one of its conversation or one withdrawn is a new `shown`, so the same card
      // takes new words (Service.qml).
      Loader {
        id: noteCard
        active: win.noting && !!win.noteGroup && win.up
        visible: active
        width: parent.width
        sourceComponent: pill.sign === "headset" ? headsetCard : pill.sign === "mic" ? micCard : wordCard
        Component { id: wordCard; NoteCard { otok: win.otok; group: win.noteGroup } }
        Component { id: headsetCard; HeadsetCard { otok: win.otok; group: win.noteGroup } }
        Component { id: micCard; MicCard { otok: win.otok; group: win.noteGroup } }
      }
      Loader { id: trailCard; active: win.trailing && win.up; visible: active; width: parent.width; sourceComponent: TrailCard { otok: win.otok } }
      // Rows that stay slide to their new place; only a new one fades in (Pomocnik 9.12.2026., Apple's HIG).
      move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: keyedRows.moving ? Style.duration(220) : 0; easing.type: Easing.OutCubic }
        // A row still fading in when the card widens is moved, and that stops its fade: this ends it whole.
        // Always on for that, also at the first opening; only rows that change places slide.
        NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      KeyedModel { id: keyedRows; source: win.all ? [] : win.rows }
      Repeater {
        id: list
        model: keyedRows
        IslandRow {
          required property string rid
          readonly property var modelData: keyedRows.row(rid) || ({ id: rid, kind: "work", jobs: [{}] })
          width: rowsColumn.width
          alone: win.rows.length === 1
          inset: Style.space(16)  // in one line with the limits, and the same in every card (Dizajner 9.12.2026.)
          otok: win.otok; live: win.up; come: win.come
          kind: modelData.kind; big: modelData.big === true; older: modelData.group === true
          jobs: (win.fresh[modelData.id] || modelData).jobs
          brief: win.alerting && kind === "need" && !older
          reading: win.reading
          onAskHintChanged: win.hint(rid, askHint)
          Component.onDestruction: win.hint(rid, "")
        }
      }
      // The drawing of those that work, in the look chosen in the settings; one that is not known is Linije.
      Loader {
        id: drawing
        readonly property bool live: win.up && win.wanted && win.out
        onYChanged: if (active) win.linesMoved()  // what is over the lines grew or shrank
        onLoaded: win.linesMoved()  // another look puts everything elsewhere: no click at once
        active: win.running.items.length > 0 && win.up
        visible: active
        width: parent.width
        readonly property bool atTop: y <= rowsColumn.topPadding + 0.5
        readonly property bool atBottom: y + height >= rowsColumn.implicitHeight - rowsColumn.bottomPadding - 0.5
        sourceComponent: win.otok.cardLook === "orbits" ? orbitsLook : win.otok.cardLook === "climb" ? climbLook : linesLook
        Component { id: linesLook; Lines { otok: win.otok; model: win.running; live: drawing.live } }
        Component { id: orbitsLook; Orbits { otok: win.otok; model: win.running; live: drawing.live } }
        Component { id: climbLook; Climb { otok: win.otok; model: win.running; live: drawing.live; atTop: drawing.atTop; atBottom: drawing.atBottom; bleed: rowsColumn.topPadding } }
      }
      Connections {
        target: drawing.item
        function onOpen(key) { win.openRunning(key) }
        function onHold(key) { win.holdRunning(key) }
        function onShifted() { win.linesMoved() }
      }
      Plain {
        visible: win.more > 0
        width: parent.width
        height: Style.space(22)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: Style.font.bodySmall
        color: win.otok.dim(0.6)
        text: "+" + win.more
      }
      // In the list of all: clear every question and error at once.
      Item {
        // The lines over it grow and shrink with their bubble: as long as a line that moved, it takes no click. A stamp of its
        // own, or the lines would take none as their bubble opens.
        property double movedAt: 0
        onYChanged: movedAt = Date.now()
        visible: win.listed && win.otok.wait.length > 1 && (!win.otok.looking || !!win.otok.lookJob)
        width: parent.width
        height: Style.space(34)
        Chip { objectName: "allRead"; anchors.centerIn: parent; glyph: "\u{F012D}"; tip: "Sve pročitano"; onClicked: if (Date.now() - parent.movedAt > 400) win.otok.settleAll() }
      }
      // What the job under the mouse said last. Always as high, so nothing jumps from row to row.
      Item {
        visible: win.otok.peeking
        width: parent.width
        height: Style.space(84)
        Hair { x: Style.space(16); width: parent.width - 2 * x }
        Plain { id: lastWord; x: Style.space(16); y: Style.space(9); elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; color: win.otok.dim(0.65); text: "\u{F0757}"; Accessible.name: "Zadnja poruka" }  // a quote mark
        Dots { visible: !!win.otok.peekJob && !win.otok.peekJob.said; x: Style.space(16); y: lastWord.y + lastWord.implicitHeight + Style.space(8) }  // nothing said yet
        Plain {
          id: said
          anchors { top: lastWord.bottom; topMargin: Style.space(2) }
          x: Style.space(16)
          width: parent.width - 2 * x
          font.pixelSize: Style.font.bodySmall
          color: win.otok.dim(0.9)
          wrapMode: Text.Wrap
          maximumLineCount: 3
          text: win.otok.peekJob ? win.otok.peekJob.said || "" : ""
          Behavior on text {
            enabled: win.otok.peeking
            SequentialAnimation {
              NumberAnimation { target: said; property: "opacity"; to: 0; duration: Style.duration(100) }
              PropertyAction {}
              NumberAnimation { target: said; property: "opacity"; to: 1; duration: Style.duration(140) }
            }
          }
        }
      }
    }
    }
    // A long question: its two buttons stay in view while they are further down, over a fade that
    // says there is more.
    Column {
      id: stuck
      readonly property var first: list.count ? list.itemAt(0) : null
      readonly property var job: win.rows.length ? win.rows[0].jobs[0] : null
      readonly property var view: job ? win.otok.view(job) : null
      visible: scroll.over && !win.all && !!first && !!job && win.otok.replyKey === job.key && win.otok.typingKey === ""
          && scroll.contentY + scroll.height < first.y + first.height - Style.space(8)
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 1 }
      Item {
        width: parent.width; height: Style.space(40)
        Row {
          id: stuckRow
          x: Style.space(16); y: Style.space(4); spacing: Style.space(B.GAP)
          Chip { id: stuckOwn; visible: !(stuck.job && stuck.job.perm) && !(stuck.view && stuck.view.review); glyph: "\u{F03EB}"; hue: Theme.own; text: "Drugo\u2026"; tipLeft: true; number: win.otok.keys && stuck.job ? (stuck.job.options || []).length + 1 : ""; onClicked: { win.otok.startTyping(stuck.job); toEnd.restart() } }
          Chip { id: stuckOpen; glyph: "\u{F03CC}"; hue: Theme.open; text: stuck.job ? win.otok.openLabel(stuck.job, false) : ""; tipLeft: !stuckOwn.visible; number: stuck.job && stuck.job.perm && win.otok.keys ? win.otok.permOptions.length + 1 : ""; onClicked: win.otok.openJob(stuck.job) }
          Chip { objectName: "stuckForward"; visible: !!stuck.view; enabled: !!stuck.view && stuck.view.can; width: stuckRow.parent.width - 2 * stuckRow.x - stuckOpen.width - stuckRow.spacing - (stuckOwn.visible ? stuckOwn.width + stuckRow.spacing : 0); tint: Theme.green; glow: 1; ink: win.otok.filledInk; number: win.otok.keys ? "\u21B5" : ""; text: stuck.view ? stuck.view.label : ""; onClicked: if (Date.now() - win.otok.movedAt > 400) win.otok.forward(stuck.job) }
        }
      }
    }
    // The field for his own words is at the end.
    Timer { id: toEnd; interval: 300; onTriggered: scroll.contentY = Math.max(0, scroll.contentHeight - scroll.height) }
    // Where in a long card one is.
    Rectangle {
      visible: scroll.over
      anchors { right: parent.right; rightMargin: Style.space(5) }
      width: Style.space(3)
      radius: Theme.radius(width / 2)
      y: Style.space(20) + scroll.visibleArea.yPosition * (pill.height - Style.space(40))
      height: scroll.visibleArea.heightRatio * (pill.height - Style.space(40))
      color: Theme.fg(0.35)
    }
    HoverHandler {
      // The mouse may be there since before the island closed and opened again: then only its move tells.
      function tell() { if (win.wanted) win.otok.hovered = hovered && win.out }
      onHoveredChanged: {
        if (hovered) win.calmHeight = pill.openHeight  // before it grows
        win.pointed = hovered
        tell()
      }
      onPointChanged: if (hovered) tell()
    }
  }
  // Over `beside`, so a click between two drops is one beside the island.
  Loader {
    id: dropsBox
    active: win.kaps && win.up
    width: win.width
    height: win.height
    sourceComponent: Drops {
      otok: win.otok
      open: win.wanted && win.out
      wanted: win.wanted
      firstY: pill.openY
      mostHeight: pill.mostHeight
      spout: {
        var at = win.mini && win.mini.withClock ? win.mini.spout() : null
        return at && at.y < pill.openY ? at : Qt.point(win.width / 2, pill.openY)
      }
      onHoverChanged: function(hovered) { if (win.wanted) win.otok.hovered = hovered && win.out }
      onOpenAll: win.otok.toggleAll(win.modelData.name)  // not "on the small island": the mouse is not there
    }
  }
  Loader {
    id: flight
    active: win.flying && win.up
    sourceComponent: TrailFlight {
      otok: win.otok
      mini: win.mini
      from: Qt.rect(pill.x, pill.y, pill.width, pill.height)
    }
  }
  // While the card is becoming the ball, its logo slides from its place in the card to the middle, never gone; from the
  // ball on, shrinkMark has it.
  MiniFace {
    objectName: "shrinkLogo"
    readonly property real g: Math.pow(drop.card(win.flow), 2)  // ahead of the card's edge, so it is seen to slide
    visible: !!win.shrinkFace && win.flow > 500 && win.flow < 800 && win.shrinking
    d: win.shrinkFace
    cut: win.otok.capsule
    color: "transparent"
    scale: drop.mix(1, Style.space(30) / Style.space(22), g)  // the card's face is 30, this logo 22
    x: drop.mix(drop.x, win.shrinkFrom.x, g) - width / 2
    y: drop.mix(win.spout.y + Style.spaceReal(34), win.shrinkFrom.y, g) - height / 2
  }

  // Under the whole card, not in a row: nothing of the card is covered, the card keeps its size and the mouse never
  // lands on it (the mask is the card). It stays above the bottom of the screen.
  Tip {
    id: hintTip
    objectName: "hintTip"
    readonly property real room: win.height - y - Style.space(12)
    open: win.up && win.hintText !== ""
    text: win.hintText
    lines: Math.max(1, Math.min(10, Math.floor(room / Style.space(19))))
    maxWidth: pill.width
    x: pill.x
    y: pill.y + pill.height + Style.space(4)
  }
  // The details of the row of the trail under the mouse, beside the card (1.106.0).
  TrailTip {
    id: trailTip
    objectName: "trailTip"
    readonly property var card: trailCard.item
    otok: win.otok
    row: win.wanted && card ? card.overRow : null
    open: row !== null
    who: row ? row.id + "|" + row.kind + "|" + row.made : ""
    cardX: pill.x
    cardWidth: pill.width
    rowY: card ? pill.y + trailCard.y - scroll.contentY + card.overY : 0
    screenWidth: win.width
    screenHeight: win.height
  }
  onUpChanged: {
    if (up) return
    out = false
    ;[grow, gone, wash, leave, comeHome, pour, drain].forEach(function(a) { a.stop() })
    flow = 0
    rowsShown = 0
    drawn = false
  }
}
