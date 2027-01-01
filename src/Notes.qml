import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import "Notes.js" as N

// The island receives the notifications of the system itself (Damir, 14.12.2026., stavka 292, opcija A), once Omarchy's
// own are off in shell.json (disabledPlugins: omarchy.notifications). Until then it takes none: two servers in one
// shell would show each twice. It keeps what came today, the last 50, also over a restart of the shell.
// Service.qml decides when a card opens; this only receives, keeps and answers the senders.
Item {
  id: box
  property bool demo: false  // made-up notifications are neither saved nor sent anywhere
  // Omarchy's notifications are off, so the bus is ours (read from shell.json, never written).
  property bool owns: false
  property var history: []  // newest first: { id, app, entry, icon, summary, body, actions, urgency, at, group }
  property var refs: ({})  // id -> the live Notification, while its sender still has it
  property int seed: 0
  property double now: Date.now()
  readonly property var groups: N.groups(history)
  signal came(var note)  // a new one
  signal changed(var note)  // the sender replaced it (replaces_id): the same id, new words
  signal gone(string id)  // the sender withdrew it
  signal forgot(var ids)  // Damir removed them

  FileView {
    id: config
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    preload: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: box.owns = N.ownsNotifications(text())
    onLoadFailed: box.owns = false
  }
  // Only while the bus is ours, so a test or Omarchy's own server is never in its way.
  Loader {
    active: box.owns
    sourceComponent: NotificationServer {
      keepOnReload: false
      imageSupported: true
      actionsSupported: true
      bodyMarkupSupported: false  // words only: the card has no place for markup
      bodyHyperlinksSupported: false
      persistenceSupported: true  // the history keeps them after the card goes
      onNotification: function(notification) { box.receive(notification) }
    }
  }

  // ---- the history, today's and 50 at most, in ~/.cache/otok/notes.json

  FileView {
    id: store
    path: Quickshell.env("HOME") + "/.cache/otok/notes.json"
    preload: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      var kept = N.load(text(), Date.now())
      kept.forEach(function(n) { if (!n.icon) n.icon = box.iconFor(n) })
      // What came while the file was read stays on top.
      box.history = N.retain(box.history.concat(kept.filter(function(n) { return !box.history.some(function(h) { return h.id === n.id }) })), Date.now())
    }
  }
  Timer { id: saving; interval: 800; onTriggered: if (!box.demo) store.setText(N.save(box.history)) }
  // At midnight yesterday's go (Damir: only today's), every night: the interval follows `now`. A computer that slept
  // through midnight may wake with the timer late, so the overview and the file are filtered too (prune).
  readonly property alias midnight: midnight
  Timer {
    id: midnight
    running: true
    repeat: true
    interval: Math.max(1000, N.nextDay(box.now) - box.now + 1000)
    onTriggered: box.keep(null)
  }
  // Only today's, if any of yesterday's is still there.
  function prune() {
    var day = N.dayStart(Date.now())
    if (history.some(function(n) { return n.at < day })) keep(null)
    else now = Date.now()
  }

  function keep(note) {
    var t = Date.now()
    var list = note ? [note].concat(history.filter(function(n) { return n.id !== note.id })) : history
    var kept = N.retain(list, t)
    // What falls out lets go of its sender too.
    history.forEach(function(n) { if (!kept.some(function(k) { return k.id === n.id })) box.release(n.id, false) })
    history = kept
    now = t
    saving.restart()
  }

  // ---- receiving

  // The icon of the app: its own, its desktop entry's, its name's, or else the picture it sent.
  function iconFor(n) {
    var slug = String(n.app || "").toLowerCase().replace(/[^a-z0-9._-]+/g, "-")
    var c = [n.appIcon, n.entry, n.app, slug, n.image]
    for (var i = 0; i < c.length; i++) {
      var s = String(c[i] || "")
      if (!s) continue
      if (s.indexOf("file://") === 0 || s.indexOf("image://") === 0) return s
      if (s.charAt(0) === "/") return "file://" + s
      if (!/^[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}$/.test(s)) continue
      var p = Quickshell.iconPath(s, true)
      if (p) return p
    }
    return ""
  }
  function make(n, id) {
    var s = N.snapshot(n)
    s.id = id
    s.at = Date.now()
    s.icon = iconFor(s)
    s.group = N.groupKey(s)
    if (demo) s.demo = true  // made up: gone with the demo
    return s
  }
  function receive(n) {
    if (!n) return null
    // notify.sh: what the island itself already said.
    if (N.isOwn(n.hints)) { try { n.dismiss() } catch (e) {} return null }
    seed += 1
    var id = "n" + Date.now().toString(36) + seed.toString(36)
    var note = make(n, id)
    // Otherwise the object is destroyed when this handler returns.
    if (n.tracked !== undefined) n.tracked = true
    var r = Object.assign({}, refs); r[id] = n; refs = r
    watch(n, id)
    if (!note.transient) keep(note)
    came(note)
    return note
  }
  // A sender replacing its notification changes this object; once after the whole change, not once per field.
  function watch(n, id) {
    if (n.closed && n.closed.connect) n.closed.connect(function() {
      if (box.refs[id] !== n) return  // we let go of it ourselves
      box.forgetRef(id)
      box.gone(id)
    })
    var queued = false
    var refresh = function() {
      queued = false
      if (box.refs[id] !== n) return
      // Replaced is new again: the history takes it at the top, with the time it came now.
      var note = box.make(n, id)
      if (!note.transient) box.keep(note)
      box.changed(note)
    }
    var schedule = function() { if (!queued) { queued = true; Qt.callLater(refresh) } }
    ;["summaryChanged", "bodyChanged", "appNameChanged", "appIconChanged", "imageChanged", "urgencyChanged", "actionsChanged", "hintsChanged"].forEach(function(s) {
      if (n[s] && n[s].connect) n[s].connect(schedule)
    })
  }
  function forgetRef(id) { var r = Object.assign({}, refs); delete r[id]; refs = r }
  // Let go of the sender's object: dismissed tells it so, otherwise it only is no longer kept.
  function release(id, dismissed) {
    var n = refs[id]
    if (!n) return
    forgetRef(id)  // before: its close signal may come at once
    try { if (dismissed) n.dismiss(); else n.tracked = false } catch (e) {}
  }

  // ---- what Damir does with one

  // A button of the sender. True if the sender still had it.
  function invoke(id, action) {
    var n = refs[id]
    if (!n || !n.actions) return false
    for (var i = 0; i < n.actions.length; i++) {
      var found = n.actions[i]
      if (String(found.identifier) !== action) continue
      // The server closes one that is not resident after an action: that is not the sender withdrawing it.
      if (n.resident !== true) forgetRef(id)
      try { found.invoke() } catch (e) { return false }
      return true
    }
    return false
  }
  // Omarchy's command, as its Util.execArgv runs it: the words as they are, detached, never a shell string.
  function run(argv) {
    Quickshell.execDetached(["env", "-u", "MALLOC_CONF", "bash", "-lc", 'exec "$@"', "bash"].concat(argv))
  }
  // A click on it: Omarchy's --exec command first, then the sender's own click, or else its window.
  function open(note) {
    if (!note) return
    if (note.exec) { run(note.exec); return }
    if (invoke(note.id, "default") || demo) return
    var app = note.entry || note.app
    if (app) Quickshell.execDetached(["omarchy-hyprland-focus-app", N.escapeRe(app)])
  }
  // Its card went by itself: the sender hears it expired, as from Omarchy (notify-send -w waits for that).
  function expire(id) {
    var n = refs[id]
    if (!n) return
    forgetRef(id)
    try { n.expire() } catch (e) {}
  }
  // Gone from the history (× on its row, or Obriši sve), and from its sender; one that was never kept (transient) too.
  function forget(ids) {
    ids.forEach(function(id) { box.release(id, true) })
    history = history.filter(function(n) { return ids.indexOf(n.id) < 0 })
    saving.restart()
    forgot(ids)
  }
  function clear() { forget(history.map(function(n) { return n.id })) }
}
