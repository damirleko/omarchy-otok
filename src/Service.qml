import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Wayland
import qs.Commons
import "theme"
import "Notes.js" as N
import "Bar.js" as Bar
import "Activities.js" as AC
import "LinearInk.js" as LI

// What the island shows and when. One copy for all monitors: watch.py reports what
// happens in Orca, Island.qml draws the open island, BarWidget.qml the small one.
Item {
  id: root
  property var shell: null
  property var manifest: null

  // Text less strong than the rest, and text in a color. In a light theme both are darker, or they are too weak to read.
  readonly property bool light: Theme.light
  // Words on a button filled with a color: dark on a dark theme, white on a light one, the same everywhere.
  // Solid: the popup background carries the theme's see-through (background-alpha).
  readonly property color filledInk: light ? "#FFFFFF" : Theme.solid
  function dim(part) { return Theme.fg(light ? Math.max(0.9, part) : Theme.words(part)) }
  function ink(color) { return Theme.ink(color) }

  // Red-yellow "needs Damir", the same as the ✻ of damir.claude-sesije.
  readonly property color attention: Theme.attention
  // The microphone and camera in use (Damir, 13.12.2026.); on a light theme darker, at least 3:1 on the capsule.
  readonly property color micColor: Theme.mic
  readonly property color camColor: Theme.done
  // A notification of the system: an ordinary one 8 s, an urgent one until it is closed (Damir, 14.12.2026.).
  readonly property var holdMs: ({ start: 6000, pr: 7000, limit: 8000, note: 8000, alert: 10000, sum: 10000, list: 10000, live: 10000, all: 15000, trail: 12000, linear: 12000, urgent: 86400000 })
  readonly property var rank: ({ start: 1, pr: 3, limit: 4, note: 4.5, alert: 5, sum: 5, list: 6, live: 6, all: 6, trail: 6, linear: 3, urgent: 7 })

  property var active: []
  property var wait: []       // needs Damir, until he clicks it or answers in Orca
  // Sessions that have answered but whose helper agents still work (1.78.0, watch.py `helping`): only the big overview has a card for them.
  property var helping: []
  property var shown: null    // { k, jobs } while the island is open
  property var pending: ({})  // k -> { jobs, at }
  property var buffer: []
  property var told: ({})     // keys that already had a notification
  property double since: 0
  property int hold: 0
  property bool hovered: false
  property double pausedAt: 0  // since when the mouse holds what is shown (0: it does not)
  property bool demo: false
  readonly property bool waitIsError: wait.length > 0 && wait.every(function(j) { return j.kind === "error" })
  readonly property color waitColor: waitIsError ? Theme.urgent : attention

  function plural(n, one, few, many) { return N.plural(n, one, few, many) }
  function needText(n) { return n + " te " + plural(n, "treba", "trebaju", "treba") }
  function doneTitle(jobs) {
    var n = jobs.length
    return n > 1 ? n + " " + plural(n, "posao je gotov", "posla su gotova", "poslova je gotovo") : jobs[0].name + " je gotov"
  }
  function startTitle(jobs) {
    var n = jobs.length
    return n > 1 ? n + " " + plural(n, "posao je počeo", "posla su počela", "poslova je počelo") : jobs[0].name + " je počeo"
  }
  function alertTitle(j) { return j.perm ? "Claude traži dozvolu" : j.name + (j.kind === "error" ? " je zapeo" : " te pita") }

  // ---- the second line of an event (sketch B, Damir, 6.12.2026.): short, and never Damir's own message

  // Cut at the first comma or full stop after a few words, or else after a whole word.
  function brief(text, most) {
    var t = String(text || "").trim()
    if (t.length <= most) return t
    var part = t.slice(0, most + 1).match(/^(?:(.{12,}?)[,;:]|(.{8,}?[^\s\d.]{4})\.)\s/)  // not "6." or "npr."
    if (part) return part[1] || part[2]
    var cut = t.slice(0, most), end = cut.lastIndexOf(" ")
    return (end > 8 ? cut.slice(0, end) : cut.slice(0, most - 1)).replace(/[\s,.;:–-]+$/, "") + "…"
  }
  function about(j) { return j.topic !== undefined ? j.topic : j.text }
  function names(jobs) {
    var l = jobs.map(function(j) { return j.name }).filter(function(n, i, all) { return all.indexOf(n) === i })
    // Four names do not fit the card: two and how many more (Dizajner 9.12.2026.).
    return l.length > 3 ? l.slice(0, 2).join(", ") + " i još " + (l.length - 2) : l.length > 1 ? l.slice(0, -1).join(", ") + " i " + l[l.length - 1] : l[0]
  }
  function startText(j, most) { return brief(about(j), most) || "Radi na tvojoj poruci" }
  // What was done, when its last message is under it.
  function doneAbout(j) { var t = brief(about(j), 30); return (t ? t + " · " : "") + duration(j.ms || 0) + (j.facts ? "\n" + j.facts : "") }
  // "Kopiraj sažetak" on that card.
  function copyText(j) { return [doneTitle([j]), doneAbout(j), j.said].filter(Boolean).join("\n") }
  function copy(j) { if (!demo) Quickshell.execDetached(["wl-copy", "--", copyText(j)]) }
  function copyBranch(branch) {
    var b = String(branch || "").trim()
    if (!b) return false
    if (!demo) Quickshell.execDetached(["wl-copy", "--", b])
    return true
  }
  // Claude Desktop, Claude Code, GitHub Desktop, Amp and Orca wear their app's icon; fallback path if not in theme.
  readonly property string claudeIcon: Quickshell.iconPath("claude-desktop", true) || "file:///usr/share/icons/hicolor/256x256/apps/claude-desktop.png"
  readonly property string githubIcon: Quickshell.iconPath("github-desktop", true) || "file:///usr/share/icons/hicolor/256x256/apps/github-desktop.png"
  readonly property string t3Icon: Quickshell.iconPath("t3code", true) || "file:///usr/share/icons/hicolor/256x256/apps/t3code.png"
  readonly property string ampIcon: Quickshell.iconPath("amp-desktop", true) || "file:///usr/share/icons/hicolor/256x256/apps/amp-desktop.png"
  // Claude in T3 Code wears the icon of Claude (the pill has no T3); its card and row have a small T3 in the corner (appBadge).
  function isClaude(j) { return j.app === "claude" || j.app === "terminal" || j.app === "t3" || j.name === "Claude Code" }
  function appIcon(j) { return j.avatar ? "" : j.app === "amp" ? ampIcon : isClaude(j) ? claudeIcon : "" }
  function appBadge(j) { return j.app === "t3" ? t3Icon : "" }
  readonly property string orcaIcon: Quickshell.iconPath("orca-ide", true) || Quickshell.iconPath("orca", true) || ("file://" + Quickshell.env("HOME") + "/.local/share/icons/orca-ide.png")

  // ---- quick actions and active tools (only installed & running)

  property var installedTools: ({})
  property bool orcaUp: false
  property var demoTools: null  // optional array of tool ids in demo/test mode
  function openAppIds() {
    var ids = []
    var wl = ToplevelManager.toplevels && ToplevelManager.toplevels.values ? ToplevelManager.toplevels.values : []
    for (var i = 0; i < wl.length; i++) if (wl[i] && wl[i].appId) ids.push(String(wl[i].appId))
    var hl = Hyprland.toplevels && Hyprland.toplevels.values ? Hyprland.toplevels.values : []
    for (var j = 0; j < hl.length; j++) {
      var o = hl[j] && hl[j].lastIpcObject
      if (o && o["class"]) ids.push(String(o["class"]))
    }
    return ids
  }
  readonly property var activeTools: {
    if (demoTools !== null) return demoTools
    var inst = installedTools || ({})
    var ids = openAppIds()
    var hasWin = function(re) { return ids.some(function(id) { return re.test(id) }) }
    var out = []
    if (inst.claude === true && (hasWin(/^com\.anthropic\.Claude$/i) || active.some(function(a) { return a.app === "claude" }))) {
      out.push("claude-new", "claude")
    }
    if (inst.github === true && hasWin(/^GitHub Desktop$|^github-desktop$/i)) {
      out.push("github")
    }
    if (inst.orca === true && (orcaUp || hasWin(/^orca(-ide)?$/i) || active.some(function(a) { return a.app === "orca" }))) {
      out.push("orca")
    }
    if (inst.amp === true && (hasWin(/(^|[.-])amp($|[.-])/i) || active.some(function(a) { return a.app === "amp" }))) {
      out.push("amp")
    }
    if (inst.t3 === true && (hasWin(/^com\.t3tools\.T3Code$/i) || active.some(function(a) { return a.app === "t3" }))) {
      out.push("t3")
    }
    return out
  }

  readonly property int orbsMost: Math.max(2, ampOrbs.length)
  // Where an Amp thread works (exec, from watch.py): in an orb, or on the local runner. A Space ("space") is neither.
  readonly property var ampOrbs: active.filter(function(a) { return a.app === "amp" && a.exec === "orb" })
  readonly property var ampRunner: active.filter(function(a) { return a.app === "amp" && a.exec === "runner" })
  // What an icon at the top of the overview does, and then it closes.
  function quick(what) {
    if (!demo) {
      var cmd = what === "claude-new" ? ["bash", script("claude-window.sh"), "new"]
        : what === "claude" ? ["bash", script("claude-window.sh"), "focus"]
        : what === "github" ? ["bash", script("github-window.sh"), "focus"]
        : what === "orca" ? ["bash", script("orca-window.sh"), "focus"]
        : what === "amp" ? ["bash", script("amp-window.sh"), "focus"]
        : what === "t3" ? ["bash", script("t3-window.sh"), "focus"]
        : null
      if (cmd) Quickshell.execDetached(cmd)
    }
    close()
  }
  function doneText(j) {
    var time = " · " + duration(j.ms || 0), most = 40 - time.length
    var said = String(j.said || "").replace(/^[\s\u2000-\u2BFF\uD800-\uDFFF\uFE0F]+/, "").match(/^(.{8,}?[^\s\d.]{4})[.!?](\s|$)/)
    return (said && said[1].length <= most ? said[1] : brief(about(j), most) || "Odgovor je u chatu") + time
  }
  // One way to write how long, everywhere in the island: 40 s, 12 min, 1 h 5 min, 1 d 10 h, 6 d.
  function duration(ms) {
    var m = Math.floor(ms / 60000), h = Math.floor(m / 60), d = Math.floor(h / 24)
    return m < 1 ? Math.max(1, Math.round(ms / 1000)) + " s" : m < 60 ? m + " min"
      : h < 24 ? h + " h" + (m % 60 ? " " + m % 60 + " min" : "")
      : h < 48 ? d + " d" + (h % 24 ? " " + h % 24 + " h" : "") : Math.round(ms / 86400000) + " d"
  }
  // One way to name a limit and say how it stands, in the card and in the overview.
  function isMainLimit(l) { return l.provider === "claude" || l.group === "Claude" || l.group === "Claude Fable" }
  // It will not last until it is renewed (news.py, Forecast): its row says when, and the card of the limit draws the way there.
  function runsOut(l) { return !!l && !!l.forecast && String(l.forecast.text || "") !== "" }
  function percent(n) { return n + "\u202F%" }
  function limitLabel(l) {
    var g = String(l.group || "").replace("Claude Google", "Google").replace("Claude Fable", "Fable")
    var u = l.rowLabel ? (l.rowLabel === "Tj." ? "tj." : l.rowLabel) : (l.short === "5h" ? "5 h" : "tj.")
    return g === u ? g : (g + " " + u)
  }
  // Display mode for limits: "left" (Ostalo) or "used" (Potrošeno). Color always uses actual remaining (limitLeft).
  property string limitsMode: "left"
  property bool prefsReady: false
  property bool limitsModeTouched: false
  readonly property bool limitsUsed: limitsMode === "used"
  function limitLeft(l) { return Math.max(0, 100 - l.pct) }
  function limitShown(l) { return limitsUsed ? Math.max(0, Math.min(100, l.pct)) : limitLeft(l) }
  function toggleLimitsMode() {
    limitsModeTouched = true
    limitsMode = limitsUsed ? "left" : "used"
    if (!demo) {
      savePrefs()
      sendLimitsMode()
    }
    return limitsMode
  }
  // The upper lists of the overview: "cards" is the big card with small ones, "rows" is one line for each (since 1.81.0: "Redci"), "board" a column for each
  // state (1.84.0: "Ploča", Linear's tasks only). The pull requests, Linear's tasks and the day each have their own choice; anything else that is read is "cards". A click before prefs.json is read waits (`savePending`), so the file
  // is never written with the defaults over what was saved.
  property string prsView: "cards"
  property string linearView: "cards"
  property string todayView: "cards"
  property bool prsViewTouched: false
  property bool linearViewTouched: false
  // Otok 1.80.0: which of the two lists the upper left part shows (the pull requests or Linear's tasks); anything else that is read is "prs".
  property string listKind: "prs"
  property bool listKindTouched: false
  function setList(kind) {
    var k = kind === "linear" ? "linear" : "prs"
    if (k === listKind) return listKind
    listKindTouched = true
    listKind = k
    savePrefs()
    return listKind
  }
  property bool todayViewTouched: false
  // Otok 1.86.0: the view of the limits, chosen in the gauge: "cards" (the big and the small ones), "rows" or "rings".
  property string limitsView: "cards"
  property bool limitsViewTouched: false
  // Otok 1.87.0: what the place of the quick notes shows, chosen in its pen: "notes", "shots" (the screenshots), "clips" (the clipboard),
  // "timer" or "none" (the place is gone, the list beside it takes the room).
  property string jotView: "notes"
  property bool jotViewTouched: false
  property bool savePending: false
  // 1.103.0: the theme of the island (theme/Theme.qml), chosen in the settings of the overview; one for all monitors.
  property string themeName: "otok"
  property bool themeTouched: false
  onThemeNameChanged: Theme.name = themeName
  function setTheme(name) {
    themeTouched = true
    themeName = Theme.known(name)
    if (typingKey === "settings") idle.restart()  // a choice is a sign of life: the keyboard and the overview stay
    savePrefs()
    return themeName
  }
  // 1.125.0: the look of the card the mouse on the small island opens, chosen in the settings; Lines unless said otherwise.
  property string cardLook: "lines"
  property bool cardLookTouched: false
  function cardLookName(v) { return v === "orbits" || v === "climb" ? v : "lines" }
  function setCardLook(name) {
    cardLookTouched = true
    cardLook = cardLookName(name)
    if (typingKey === "settings") idle.restart()
    savePrefs()
    return cardLook
  }
  // 1.126.0: how the pill draws the checks of a pull request (CheckMark.qml): the sign of the PR that fills up unless said otherwise.
  property string checkLook: "sign"
  property bool checkLookTouched: false
  function checkLookName(v) { return v === "dots" || v === "train" ? v : "sign" }
  function setCheckLook(name) {
    checkLookTouched = true
    checkLook = checkLookName(name)
    if (typingKey === "settings") idle.restart()
    savePrefs()
    return checkLook
  }
  function viewName(v, linear) { return v === "rows" ? "rows" : linear === true && v === "board" ? "board" : "cards" }
  function limitsViewName(v) { return v === "rows" || v === "rings" ? v : "cards" }
  function jotViewName(v) { return ["shots", "clips", "timer", "none"].indexOf(v) >= 0 ? v : "notes" }
  // Otok 1.81.0: the view of one list, chosen in the icon of the list ("prs" or "linear"); the other list keeps its own. "limits" is chosen the same way (1.86.0).
  function setView(list, name) {
    if (list === "jot") {
      jotViewTouched = true
      jotView = jotViewName(name)
      savePrefs()
      return jotView
    }
    if (list === "limits") {
      limitsViewTouched = true
      limitsView = limitsViewName(name)
      savePrefs()
      return limitsView
    }
    var v = viewName(name, list === "linear")
    if (list === "linear") { linearViewTouched = true; linearView = v }
    else { prsViewTouched = true; prsView = v }
    savePrefs()
    return list === "linear" ? linearView : prsView
  }
  function toggleTodayView() {
    todayViewTouched = true
    todayView = todayView === "rows" ? "cards" : "rows"
    savePrefs()
    return todayView
  }
  function savePrefs() {
    if (demo) return
    if (!prefsReady) { savePending = true; return }
    prefsFile.setText(JSON.stringify(Object.assign({ limitsMode: limitsMode, quiet: hushed, prsView: prsView, linearView: linearView, todayView: todayView }, listKind === "linear" ? { listKind: listKind } : {}, limitsView !== "cards" ? { limitsView: limitsView } : {}, jotView !== "notes" ? { jotView: jotView } : {}, themeName !== "otok" ? { theme: themeName } : {}, cardLook !== "lines" ? { cardLook: cardLook } : {}, checkLook !== "sign" ? { checkLook: checkLook } : {})))
  }
  function sendLimitsMode() {
    if (news.running && (prefsReady || limitsModeTouched)) news.write("mode " + limitsMode + "\n")
  }
  function flushPrefs() { if (savePending) { savePending = false; savePrefs() } }
  property alias prefs: prefsFile
  FileView {
    id: prefsFile
    path: Quickshell.env("HOME") + "/.cache/otok/prefs.json"
    preload: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      root.prefsReady = true
      try {
        var d = JSON.parse(text())
        if (d && d.quiet === true && !root.hushTouched) root.hushed = true
        if (d && !root.limitsModeTouched && (d.limitsMode === "left" || d.limitsMode === "used")) {
          root.limitsMode = d.limitsMode
          root.sendLimitsMode()
        }
        if (d && !root.prsViewTouched) root.prsView = root.viewName(d.prsView)
        // Linear's list had no choice of its own before 1.81.0: it shared the one of the PRs, which stays its starting point.
        if (d && !root.linearViewTouched) root.linearView = root.viewName(d.linearView !== undefined ? d.linearView : d.prsView, d.linearView !== undefined)
        if (d && !root.todayViewTouched) root.todayView = root.viewName(d.todayView)
        if (d && !root.limitsViewTouched) root.limitsView = root.limitsViewName(d.limitsView)
        if (d && !root.jotViewTouched) root.jotView = root.jotViewName(d.jotView)
        if (d && !root.themeTouched) root.themeName = Theme.known(d.theme)
        if (d && !root.cardLookTouched) root.cardLook = root.cardLookName(d.cardLook)
        if (d && !root.checkLookTouched) root.checkLook = root.checkLookName(d.checkLook)
        if (d && !root.listKindTouched) root.listKind = d.listKind === "linear" ? "linear" : "prs"
      } catch (e) {}
      root.flushPrefs()
    }
    onLoadFailed: { root.prefsReady = true; root.flushPrefs() }
  }

  // ---- the other things the place of the quick notes can show (1.87.0)

  // The screenshots: the five newest in the folder that Omarchy saves them in, watched (no polling) only while they are shown.
  function shotsDirFrom(omasnap, omarchy, home) {
    var d = String(omasnap || "") || String(omarchy || "") || String(home || "") + "/Pictures/Screenshots"
    return d.length > 1 ? d.replace(/\/+$/, "") : d
  }
  property string shotsDir: shotsDirFrom(Quickshell.env("OMASNAP_SCREENSHOT_DIR"), Quickshell.env("OMARCHY_SCREENSHOT_DIR"), Quickshell.env("HOME"))
  property var shots: []  // { path, at }, the newest first
  FolderListModel {
    id: shotsFolder
    folder: !root.demo && root.jotView === "shots" ? "file://" + root.shotsDir : ""
    showDirs: false
    nameFilters: ["*.png", "*.jpg", "*.jpeg", "*.webp"]
    sortField: FolderListModel.Time
    onCountChanged: shotsRead.restart()
    onRowsInserted: shotsRead.restart()
    onRowsRemoved: shotsRead.restart()
    onStatusChanged: shotsRead.restart()
  }
  Timer {
    id: shotsRead
    interval: 150  // a new shot is written in a moment: read once it is there
    onTriggered: {
      var out = []
      if (root.jotView === "shots")
        for (var i = 0; i < shotsFolder.count && out.length < 5; i++)
          out.push({ path: String(shotsFolder.get(i, "filePath")), at: Number(shotsFolder.get(i, "fileModified")) || 0 })
      out.sort(function(a, b) { return b.at - a.at })
      root.shots = out
    }
  }
  function copyShot(path) {
    var kind = /\.jpe?g$/i.test(path) ? "image/jpeg" : /\.webp$/i.test(path) ? "image/webp" : "image/png"
    if (!demo) Quickshell.execDetached(["bash", "-c", "wl-copy --type " + kind + " < \"$1\"", "_", path])
  }
  function openShot(path) { if (!demo) Quickshell.execDetached(["xdg-open", path]) }

  // The clipboard: the last five texts, only in memory, never on disk nor in a log (clip.py says nothing for a password or
  // an image). wl-paste watches only while the clipboard is the shown thing, and what it gave goes when it stops.
  property var clips: []  // { text, at }, the newest first
  function takeClip(line) {
    var c
    try { c = JSON.parse(line) } catch (e) { return }  // never a warning: it could hold the text
    if (!c || typeof c.text !== "string" || c.text === "") return
    clips = [{ text: c.text, at: Date.now() }].concat(clips.filter(function(o) { return o.text !== c.text })).slice(0, 5)
  }
  function copyClip(text) { if (!demo && text) Quickshell.execDetached(["wl-copy", "--", String(text)]) }
  Process {
    id: clipWatch
    command: ["wl-paste", "--type", "text", "--watch", "python3", "-I", root.script("clip.py")]
    // The wait is in the binding: `running = true` set by hand would end the binding.
    running: !root.demo && root.jotView === "clips" && !clipAgain.running
    onRunningChanged: if (!running) root.clips = []
    stdout: SplitParser { onRead: function(line) { root.takeClip(line) } }
    onExited: if (!root.demo && root.jotView === "clips") clipAgain.restart()
  }
  Timer { id: clipAgain; interval: 5000 }
  onJotViewChanged: clipAgain.stop()

  // The timer: counts while the overview is closed too, and tells at the end by a notification (the island receives it
  // when it owns the notifications, else Omarchy shows it). timerEnd is 0 while paused, and timerLeft holds what is left.
  property double timerTotal: 0
  property double timerEnd: 0
  property double timerLeft: 0
  readonly property bool timerOn: timerTotal > 0
  readonly property bool timerPaused: timerOn && timerEnd === 0
  property bool demoTimer: false  // the running timer is a made-up one (IPC demo)
  function startTimer(minutes) {
    var m = Number(minutes)
    if (!(m > 0) || m > 999) return false
    demoTimer = false
    timerTotal = Math.round(m * 60000)
    timerLeft = 0
    timerEnd = Date.now() + timerTotal
    return true
  }
  function pauseTimer() {
    if (!timerOn) return
    if (timerEnd > 0) { timerLeft = Math.max(0, timerEnd - Date.now()); timerEnd = 0 }
    else { timerEnd = Date.now() + timerLeft; timerLeft = 0 }
  }
  function closeTimer() { timerTotal = 0; timerEnd = 0; timerLeft = 0; demoTimer = false }
  function timerWords(ms) { var m = ms / 60000; return (m === Math.round(m) ? String(m) : m.toFixed(1).replace(".", ",")) + " min" }
  function timerRang() {
    if (!timerOn) return
    var total = timerTotal
    closeTimer()
    if (!demo) Quickshell.execDetached(["notify-send", "-a", "Otok", "-i", "alarm-symbolic", "-u", "critical", "--", "Štoperica", timerWords(total) + " je prošlo"])
  }
  // Once a second while it counts: also right after a suspend, when a single long timer would come late.
  Timer {
    id: timerBell
    running: root.timerEnd > 0
    interval: 1000
    repeat: true
    onTriggered: if (Date.now() >= root.timerEnd) root.timerRang()
  }

  // How long until a limit is whole again.
  function renewsIn(l) {
    var s = (l.resetsAt || 0) - now / 1000
    return !l.resetsAt ? l.resets || "" : s <= 0 ? "" : duration(Math.max(60, s) * 1000)
  }
  readonly property string waitText: wait.length ? needText(wait.length) : ""
  // Working now; one that asks in the middle of its turn counts as the question only.
  readonly property var helpers: helping.filter(function(h) {
    return !root.active.some(function(a) { return a.key === h.key }) && !root.wait.some(function(q) { return q.key.indexOf(h.key + ":") === 0 })
  })
  readonly property var busy: active.filter(function(a) { return !root.wait.some(function(q) { return q.key.indexOf(a.key + ":") === 0 }) })

  // ---- what plays (Damir, 7.12.2026.): the one that plays now, or else the one that played last, paused

  readonly property var playing: Mpris.players.values.find(function(p) { return p.isPlaying && !!p.trackTitle && String(p.dbusName).indexOf("playerctld") < 0 }) || null
  property var played: null
  onPlayingChanged: if (playing) played = playing
  property var demoMusic: null
  readonly property var music: demo ? demoMusic : playing || (played && Mpris.players.values.indexOf(played) >= 0 && played.trackTitle ? played : null)
  // Since when the song is paused, kept while the island runs (1.70.0): the card of the big overview is not shown for a song paused
  // for more than 10 minutes. 0: it plays, or there is none. After a restart of the bar a paused one counts from the start.
  // Another player or another song in the pause (someone is looking for what to play) starts the 10 minutes again.
  property double musicPausedAt: 0
  readonly property bool musicPlays: !!music && music.isPlaying === true
  // The song counts for the list only while it plays or was paused for no more than 10 minutes (the rule is AC.pausedOld).
  // Whether the open list has the song, kept while it is open: from its opening (musicListed) and from a song that starts under it.
  // The close, the click and what the island draws all go by this, so an old pause that was no part of the list cannot hold it open.
  property bool musicHeld: false
  // So does the timer, once it counted while the list is up: a pause from its drop does not take it away.
  property bool timerHeld: false
  onTimerEndChanged: if (timerEnd > 0 && shown) timerHeld = true
  onTimerOnChanged: closeEmpty()
  function musicListed() { return !!music && !AC.pausedOld(musicPausedAt, Date.now()) }
  function notePause(anew) {
    var plays = !!music && music.isPlaying === true
    musicPausedAt = !music || plays ? 0 : anew === true || musicPausedAt <= 0 ? Date.now() : musicPausedAt
  }
  onMusicChanged: { notePause(true); closeEmpty() }  // a list of only the music is over with it
  onMusicPlaysChanged: {
    notePause()
    if (musicPlays && shown) musicHeld = true
    if (musicPlays) { musicLull.stop(); musicTail = true } else if (musicTail) musicLull.restart()
  }
  // The rhythm of the music (1.77.0): the cover left of the clock and five dashes right of it, while it plays and nobody works, nobody asks
  // and nothing just ended (BarWidget.qml). It stays 2 s after the end, so a pause or the gap between two songs does not make the capsule shrink
  // and stretch again. One meter for the whole island (Sound.qml); it measures only while a dash is seen.
  property bool musicTail: false
  readonly property bool musicPill: musicPlays || musicTail
  Timer { id: musicLull; interval: 2000; onTriggered: root.musicTail = false }
  Sound { id: sound; player: root.music; plays: root.musicPlays; allowed: !root.unwatched && !Style.reduceMotion }
  readonly property alias sound: sound
  Connections { target: root.music; function onTrackTitleChanged() { root.notePause(true) } }
  Component.onCompleted: { notePause(); Theme.name = themeName }  // the singleton may hold the choice of an earlier one

  // ---- the screen recording and reminders, before the clock (sketch B, Damir, 7.12.2026.)

  // While the screen is recorded nothing opens by itself and the small island does not stretch: it would be in the film.
  readonly property alias film: film
  Live { id: film; demo: root.demo; awake: !root.locked; script: root.script("live.py"); onSomeChanged: root.closeEmpty() }
  readonly property bool filming: film.rec > 0
  // It starts with a drop (FilmDrop.qml) on the screen Damir works on, which is in the film if that screen is.
  // The dot and the time come into the small island as the drop goes back in.
  property real filmFlow: 0  // as Drop.at
  property string filmAt: ""
  property point filmSpout: Qt.point(0, 0)
  property bool filmHidden: false
  readonly property bool filmBlinks: filmRest.running
  onFilmingChanged: {
    if (filming) endFlight(false)
    if (!filming) { filmBack(); later(0); return }  // Ne ometaj may stay on: what a recording held opens now
    useBack()
    var name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    // Not for one that has run for long, when the bar starts anew.
    if (Style.reduceMotion || covered || calendar || !miniOn(name) || Date.now() - film.rec > 5000
        || islands.instances.some(function(i) { return i.up })) return
    filmOut.stop()
    if (filmAt !== name) filmFlow = 0
    filmAt = name
    filmHidden = true
    filmIn.duration = (440 - filmFlow) * 1.4  // from where the last one was on its way back
    filmIn.start()
  }
  function filmBack() {
    if (!filmHidden || filmOut.running) return
    filmIn.stop()
    filmRest.stop()
    filmOut.duration = filmFlow * 1.26
    filmOut.start()
  }
  onFilmFlowChanged: {
    if (filmOut.running && filmFlow < 130) filmHidden = false
    // Near the start of the capsule, where the dot will be, but past its round end. Once the capsule grows for the dot it stays.
    var m = filmHidden ? miniOn(filmAt) : null
    if (m) { var b = m.box(); filmSpout = Qt.point(b.x + Style.space(42), b.y + b.height - 0.5) }
  }
  NumberAnimation { id: filmIn; target: root; property: "filmFlow"; to: 440; onFinished: filmRest.start() }
  Timer { id: filmRest; interval: 1200; onTriggered: root.filmBack() }
  NumberAnimation { id: filmOut; target: root; property: "filmFlow"; to: 0; onFinished: root.filmHidden = false }
  // ---- the microphone and camera in use (sketch A, Damir, 13.12.2026.): the sign stays in the capsule (LiveFace.qml);
  // when it begins, a drop brings it out once (UseDrop.qml), and the mouse on it says who (UseTip.qml).
  property real useFlow: 0  // as Drop.at
  property string useAt: ""
  property point useSpout: Qt.point(0, 0)
  property bool useMic: false
  property bool useCam: false
  readonly property bool useRings: useRest.running
  Connections {
    target: film
    function onStarted(mic, cam) {
      var name = root.dropScreen()
      if (name === "" || root.covered || root.calendar || root.filming || root.dropping || islands.instances.some(function(i) { return i.up })) return
      useOut.stop(); useIn.stop(); useRest.stop()
      root.useFlow = 0
      root.useMic = mic; root.useCam = cam
      root.useAt = name
      useIn.start()
    }
  }
  function useBack() {
    if (useFlow <= 0 || useOut.running) return
    useIn.stop()
    useRest.stop()
    useOut.duration = useFlow * 1.26
    useOut.start()
  }
  onUseFlowChanged: {
    var m = useFlow > 0 ? miniOn(useAt) : null
    if (m) { var b = m.box(); useSpout = Qt.point(b.x + Style.space(42), b.y + b.height - 0.5) }
  }
  NumberAnimation { id: useIn; target: root; property: "useFlow"; to: 440; duration: root.dropIn; onFinished: useRest.start() }
  Timer { id: useRest; interval: 600; onTriggered: root.useBack() }
  NumberAnimation { id: useOut; target: root; property: "useFlow"; to: 0 }
  property string useTipAt: ""
  property point useTipSpot: Qt.point(0, 0)
  function useTip(name, on, box) {
    if (on) { useTipSpot = Qt.point(box.x, box.y + box.height); useTipAt = name }
    else if (useTipAt === name) useTipAt = ""
  }
  // The small island there, if it is around the clock.
  function miniOn(name) { return minis.find(function(m) { return m.withClock && m.screenName === name }) || null }

  // ---- who started and who finished (Damir, 12.12.2026.): a drop with the agent's logo, without words (AgentDrop.qml).
  // It comes out of the capsule, the logo moves in it, it goes back in. It takes the place of the start card and of the
  // stretched mark for what is done; without animations, or without a capsule with the clock, those stay as they were.
  readonly property real dropIn: 616  // ms: the way out, as the recording's drop
  readonly property real dropStay: 1400
  readonly property real dropOut: 554
  readonly property real dropPass: 2300  // ms it hangs when it hands over to the next job (1.112.0)
  property real dropHang: dropStay
  property var dropNext: null  // the face of the job it hands over to, {pr: true} for the pull request it made, or null
  property var dropNextJob: null  // that job, to give its start back if the drop turns into one of several done
  property var dropFaces: []  // of the jobs done together, at most three (AgentDrop.qml)
  property int dropCount: 0  // and how many they are
  property real dropManyFrom: 0  // ms it had hung when the second one came
  property real dropT: 0  // ms since it began
  property bool dropping: false
  property string dropAt: ""
  property string dropKind: ""  // start or done
  property var dropFace: null
  property point dropSpout: Qt.point(0, 0)
  readonly property real dropFlow: dropT < dropIn ? 440 * dropT / dropIn : dropT < dropIn + dropHang ? 440 : Math.max(0, 440 * (1 - (dropT - dropIn - dropHang) / dropOut))  // as Drop.at
  readonly property real dropLife: Math.max(0, Math.min(dropHang, dropT - dropIn))  // ms it has hung free
  // The screen Damir works on, if the drop may come out of its capsule.
  function dropScreen() {
    var m = Hyprland.focusedMonitor
    return !Style.reduceMotion && m && miniOn(m.name) ? m.name : ""
  }
  function drop(job, kind, name) {
    useBack()
    dropFace = faceOfDrop(job)
    dropFaces = [dropFace]
    dropKeys = [job.key]
    dropCount = 1
    dropManyFrom = 0
    dropNextJob = null
    // A pull request made in this very job (watch.py, only on a "done"): the drop turns into its sign, instead of handing over.
    dropNext = kind === "done" && job.made > 0 ? { pr: true } : null
    dropHang = dropNext ? dropPass : dropStay
    dropKind = kind
    if (kind === "done") doneAt = Date.now()
    dropAt = name
    dropping = true
    dropRun(0)
  }
  function faceOfDrop(job) {
    // An Amp thread in an Orb or on a Runner comes as its own icon (AmpIcon.qml).
    var shape = job.app !== "amp" || !job.chat ? "" : job.exec === "orb" ? "orb" : job.exec === "runner" ? "cube" : ""
    return { avatar: job.avatar, worker: job.worker === true, appIcon: appIcon(job), amp: shape ? { id: job.chat, shape: shape } : null }
  }
  // One drop for the end of one job and the start of another (1.112.0): the start of another job waits, or comes while the drop
  // of what is done is still on its way or has just hung out (before its check and the short rest are over). It leaves `p`.
  readonly property real dropMerged: 1750  // ms of hanging after which the two of a handover are one (AgentDrop.joined)
  readonly property real dropPassBy: 1000  // ms of hanging after which the next one is its own drop
  function handOver(p) {
    if (!p.start || dropNext || dropCount > 1 || dropT >= dropIn + dropPassBy) return
    var next = p.start.jobs.find(function(j) { return dropKeys.indexOf(j.key) < 0 })
    if (!next) return
    var left = p.start.jobs.filter(function(j) { return j !== next })
    if (left.length) p.start = { jobs: left, at: p.start.at }; else delete p.start
    dropNext = faceOfDrop(next)
    dropNextJob = next
    dropHang = dropPass
    dropRun(dropT)
  }
  // More jobs done while they can still join it (waiting, or before the check of the first one and its short rest are over):
  // one drop with their number (1.112.0; Damir, this replaces one after another for those done at once). A start it was to hand
  // over to waits again, as its own drop.
  property var dropKeys: []  // the jobs of the drop that is out
  function together(p, at) {
    if (!p.done || dropT >= dropIn + dropManyFrom + dropPassBy) return
    var more = p.done.jobs.filter(function(j) { return dropKeys.indexOf(j.key) < 0 })
    delete p.done
    if (!more.length) return
    // Who is done among these has no start left to show.
    var start = (dropNextJob ? [dropNextJob] : []).concat(p.start ? p.start.jobs : [])
      .filter(function(j) { return !more.some(function(m) { return m.key === j.key }) })
    if (start.length) p.start = { jobs: start, at: dropNextJob ? at : p.start.at }; else delete p.start
    dropNext = dropNextJob = null
    if (dropCount === 1) dropManyFrom = Math.max(0, dropT - dropIn)
    dropKeys = dropKeys.concat(more.map(function(j) { return j.key }))
    dropCount += more.length
    dropFaces = dropFaces.concat(more.map(faceOfDrop)).slice(0, 3)
    dropHang = dropManyFrom + dropPass
    dropRun(dropT)
  }
  function dropRun(from) {
    dropAnim.stop()
    dropT = from
    dropAnim.from = from
    dropAnim.duration = Style.duration(dropIn + dropHang + dropOut - from)
    dropAnim.to = dropIn + dropHang + dropOut
    dropAnim.start()
  }
  // Something opens over it, or the calendar: it goes back from where it is.
  function dropAbort() {
    if (!dropping || dropT >= dropIn + dropHang) return
    // Cut off before the two became one: the start was not seen, so it waits again.
    // Not one that is done meanwhile and waits: its start would come after its end.
    var done = pending.done ? pending.done.jobs : []
    if (dropNextJob && dropT < dropIn + dropMerged && !done.some(function(j) { return j.key === dropNextJob.key })) {
      var p = Object.assign({}, pending)
      p.start = { jobs: [dropNextJob].concat(p.start ? p.start.jobs : []), at: Date.now() }
      pending = p
    }
    dropNextJob = null
    dropRun(dropIn + dropHang + dropOut * (1 - dropFlow / 440))
  }
  NumberAnimation { id: dropAnim; target: root; property: "dropT"; onFinished: root.dropping = false }
  onDroppingChanged: if (!dropping) pump()
  // Who starts comes into the capsule only after its drop went back into it: the drop first, then its face slides in
  // left of the clock (Damir, 14.12.2026.). A start that will not drop (no animations, Ne ometaj, a card open, which
  // may be held for long) holds nothing.
  readonly property bool startComing: (dropping && (dropKind === "start" || (!!dropNext && !dropNext.pr))) || (!!pending.start && !shown && !Style.reduceMotion && !quiet)
  // The capsule may stretch meanwhile, so the drop follows it.
  onDropTChanged: {
    var m = dropping ? miniOn(dropAt) : null
    if (m) dropSpout = m.spout()
  }
  // The small island never stops a recording, only the button in the card does.
  function stopFilm() { close(); film.stop() }
  function dropReminder(r) { if (shown && shown.k === "live" && !filming && film.reminders.length < 2) close(); film.drop(r) }
  function toggleLive(screenName, there) {
    if (shown && shown.k === "live") { close(); return }
    if (!film.some || covered || calendar) return
    if (typingKey !== "") stopTyping()
    openFor("live", screenName, there)
  }

  // ---- what the island cannot see (otok 1.67.0)

  // A source that does not answer shows a small red dot beside the clock; the mouse on it says what and since when (BlindTip.qml).
  // watch.py and news.py tell since when each of theirs fails (health); how long counts is decided here.
  readonly property int blindAfter: 120000  // ms: what is blind for this long is shown; GitHub, the limits and the renewal say their own time
  readonly property int blindRestarts: 3  // watch.py or news.py started again this many times in blindWindow
  readonly property int blindWindow: 600000
  property var watchHealth: ({})  // from watch.py: orca, amp -> since when (ms)
  property var newsHealth: ({})  // from news.py: prs, limits, renew -> {since: ms, after: s}
  property double watchDownAt: 0  // since when watch.py is not running (0: it runs)
  property double newsDownAt: 0
  property var watchExits: []  // when it ended, within blindWindow
  property var newsExits: []
  property double blindNow: Date.now()
  function exited(times) { var n = Date.now(); return times.filter(function(t) { return n - t < blindWindow }).concat([n]) }
  // A restart on purpose (demo) is not a failure: it does not count among the exits.
  function watchExited(deliberate) { watchDownAt = Date.now(); if (!deliberate) watchExits = exited(watchExits) }
  function newsExited() { newsDownAt = Date.now(); newsExits = exited(newsExits) }
  // What is blind at `now`: [{key, text, since}], the oldest first. A closed Orca is not blind (Damir, 6.12.2026.).
  function blindList(now) {
    var out = []
    var add = function(key, text, since) { out.push({ key: key, text: text, since: since }) }
    var late = function(since, after) { return since > 0 && now - since >= after }
    // Restarted often, and the last time not yet blindAfter ago: a process that runs that long is back.
    var restarted = function(times) { var recent = times.filter(function(t) { return now - t < blindWindow }); return recent.length >= blindRestarts && now - recent[recent.length - 1] < blindAfter ? recent[0] : 0 }
    var watchSince = late(watchDownAt, blindAfter) ? watchDownAt : restarted(watchExits)
    if (watchSince) add("watch", "Ne vidim Orcu: watch.py stao", watchSince)
    if (orcaUp && late(watchHealth.orca || 0, blindAfter)) add("orca", "Orca: ne odgovara", watchHealth.orca)
    if (late(watchHealth.amp || 0, blindAfter)) add("amp", "Amp: CLI pada", watchHealth.amp)
    var newsSince = late(newsDownAt, blindAfter) ? newsDownAt : restarted(newsExits)
    if (newsSince) add("news", "Limiti i PR-ovi: news.py stao", newsSince)
    var h = newsHealth || ({})
    var told = { prs: "GitHub: ne odgovara", limits: "Limiti Claudea: nisu osvježeni", renew: "Claude Pro: obnova tokena pala" }
    // Why the limits are blind, as Omarchy words it in usageStatusText.
    var limitsWhy = { "Limits paused": "Limiti Claudea: token istekao, pokreni Claude Code", "Sign-in expired": "Limiti Claudea: prijava istekla" }
    if (h.limits && limitsWhy[h.limits.why]) told.limits = limitsWhy[h.limits.why]
    Object.keys(told).forEach(function(k) { if (h[k] && late(h[k].since || 0, (h[k].after || 0) * 1000)) add(k, told[k], h[k].since) })
    return out.sort(function(a, b) { return a.since - b.since })
  }
  function blindLine(b) { return b.text + " u " + Qt.formatDateTime(new Date(b.since), "HH:mm") }
  // A locked screen shows nothing (and watch.py asks nobody then).
  readonly property var blind: locked ? [] : blindList(blindNow)
  Timer { interval: 30000; repeat: true; triggeredOnStart: true; running: !root.locked; onTriggered: root.blindNow = Date.now() }
  property string blindTipAt: ""
  property point blindTipSpot: Qt.point(0, 0)  // the left end of the capsule, under it
  function blindTip(name, on, box) {
    if (on && blind.length) { blindTipSpot = Qt.point(box.x, box.y + box.height); blindTipAt = name }
    else if (blindTipAt === name) blindTipAt = ""
  }
  onBlindChanged: if (!blind.length) blindTipAt = ""

  // ---- limits and pull requests (news.py)

  property var limits: []
  property var prs: []  // failed ones not looked at, then those whose checks run
  property var mains: []  // merged ones whose checks on main run (1.78.0): { key, number, repo, title, url, done, total, since }, a card in the big overview only
  property var openPrs: []  // every open one, Karlo's too, for the overview
  property var lastNews: ({})
  property var linearTasks: []  // Linear's tasks (1.80.0), as news.py reads them: [{ id, number, title, url, team, state, stateName, priority, updated, pr: { url, kind } | null }]
  property real linearAt: 0  // ms since 1970 of the last good reading (0: never)
  // Why the last reading of Linear did not work (news.py): "" (it did), "nokey" (no key stored, or the keyring is locked), "refused" (Linear refused the key), "limited" (too many
  // questions) or "network" (no connection). Anything else that is read is "network".
  property string linearWhy: ""
  property bool openKnown: false  // the last news came with the list of open pull requests
  // 1.126.0: a pull request whose checks have just passed stays in the pill, green, for a moment. Only news.py says so (`passed`,
  // once it believes it): one that was closed, merged, or is not known (GitHub does not answer) only goes.
  property var passedPr: null
  property int passedMs: 2500
  Timer { id: passedRest; interval: root.passedMs; onTriggered: root.passedPr = null }
  // The pull request the pill draws: a failed one first, then the one that just passed, then the first of the list.
  readonly property var checkPr: prs.length && prs[0].kind === "prfail" ? prs[0] : passedPr || prs[0] || null
  function takeNews(n) {
    // The list first: queue may show a card at once, and it is judged by the list its own news came with.
    openKnown = Array.isArray(n.open)
    // Every news says the lists again: one with the same content is not a new list, or whatever shows it is made anew.
    var open = (n.open || []).slice(0, 40)
    if (JSON.stringify(open) !== JSON.stringify(openPrs)) openPrs = open
    queue(n.events)
    if (Array.isArray(n.trail)) setTrail(n.trail)
    var lim = (n.limits || []).slice(0, 24)
    if (JSON.stringify(lim) !== JSON.stringify(limits)) limits = lim
    var checks = (n.prs || []).slice(0, 20)
    // Green only for one the pill was showing, and before the new list, so that it does not go and come back.
    var passed = Array.isArray(n.passed) ? n.passed : []
    var done = prs.find(function(p) { return passed.indexOf(p.url) >= 0 })
    if (done) {
      passedPr = Object.assign({}, done, { kind: "prdone", done: done.total, failed: 0 })
      passedRest.restart()
    } else if (passedPr && checks.some(function(p) { return p.url === passedPr.url })) passedPr = null  // new checks
    if (JSON.stringify(checks) !== JSON.stringify(prs)) prs = checks
    var merged = Array.isArray(n.main) ? n.main.filter(function(m) {
      return !!m && typeof m === "object" && typeof m.key === "string" && m.key.indexOf("main:") === 0 && isFinite(m.number) && typeof m.url === "string"
    }).slice(0, 20) : []
    if (JSON.stringify(merged) !== JSON.stringify(mains)) mains = merged
    if (n.linear && typeof n.linear === "object") {
      // The same tasks again (every news carries them) are not a new list: the overview would make its cards anew and scroll to the top.
      var tasks = Array.isArray(n.linear.issues) ? n.linear.issues.filter(linearShaped).slice(0, 100) : []
      if (JSON.stringify(tasks) !== JSON.stringify(linearTasks)) linearTasks = tasks
      if (linearDetailId !== "" && !tasks.some(function(t) { return t.id === linearDetailId })) linearDetailId = ""  // gone from the list: the list comes back for good
      linearAt = isFinite(n.linear.at) ? Number(n.linear.at) : 0
      var why = n.linear.why
      linearWhy = !why ? "" : ["nokey", "refused", "limited", "network"].indexOf(why) >= 0 ? why : "network"
      var states = linearStatesOf(n.linear.states)
      if (JSON.stringify(states) !== JSON.stringify(linearStates)) linearStates = states
      linearOps = Array.isArray(n.linear.ops) ? n.linear.ops.slice(0, 40) : []
      var det = linearDetailsOf(n.linear.details)
      if (JSON.stringify(det) !== JSON.stringify(linearDetails)) linearDetails = det
      linearSettle()
    }
    closeEmpty()
  }
  function linearIdOk(s) { return typeof s === "string" && /^[A-Z][A-Z0-9]{0,9}-[0-9]{1,6}$/.test(s) }
  function linearShaped(t) {
    return !!t && typeof t === "object" && linearIdOk(t.id) && typeof t.title === "string"
  }
  // What a click on a task may open: only a task of Linear, with its own identifier in the address.
  function linearUrlOk(u) {
    return /^https:\/\/linear\.app\/[A-Za-z0-9_-]{1,64}\/issue\/[A-Z][A-Z0-9]{0,9}-[0-9]{1,6}(\/[A-Za-z0-9._~%-]{0,200})?$/.test(String(u || ""))
  }
  function linearOpenUrl(task) {
    if (!demo && task && linearUrlOk(task.url)) Quickshell.execDetached(["xdg-open", task.url])
  }
  function linearOpen(task) {
    linearOpenUrl(task)
    close()
  }

  // ---- the details of a task, opened in the overview (1.83.0)
  //
  // A click on a task shows its details where its list was; news.py reads them (`linear detail H-101`) and every news carries them (linear.details).
  property string linearDetailId: ""
  property var linearDetails: ({})  // { "H-101": { desc, comments, more, pics: [paths], picsAll, why, busy } }
  function linearDetailOpen(task) {
    if (!task || !linearIdOk(task.id)) return
    linearDetailId = task.id
    if (!demo && news.running) news.write("linear detail " + task.id + "\n")
  }
  function linearDetailClose() { linearDetailId = "" }
  // Only what news.py may say: plain words, counts, and pictures only from its own folder of Linear's pictures.
  function linearDetailsOf(d) {
    var out = {}
    if (!d || typeof d !== "object" || Array.isArray(d)) return out
    Object.keys(d).slice(0, 40).forEach(function(k) {
      var v = d[k]
      if (!linearIdOk(k) || !v || typeof v !== "object") return
      var n = function(x) { return isFinite(x) && x > 0 ? Math.min(Math.floor(Number(x)), 999) : 0 }
      out[k] = { desc: typeof v.desc === "string" ? v.desc.slice(0, 4000) : "", comments: n(v.comments), more: v.more === true,
        pics: Array.isArray(v.pics) ? v.pics.filter(function(p) { return typeof p === "string" && /^\/[A-Za-z0-9._\/-]{1,300}\/\.cache\/otok\/linear\/[0-9a-f]{32}\.(png|jpg|gif|webp)$/.test(p) && p.indexOf("..") < 0 }).slice(0, 8) : [],
        picsAll: n(v.picsAll), why: ["nokey", "refused", "limited", "network"].indexOf(v.why) >= 0 ? v.why : "", busy: v.busy === true }
    })
    return out
  }

  // ---- the state and the importance of a task, changed from the overview (1.82.0)
  //
  // A click on a choice sends `linear set {...}` to news.py (the only writer of Linear) and shows the new value at once; what Linear says (linear.ops) settles it:
  // "ok" keeps it and gives 6 s of "Vrati" (the same command with the values swapped and a new mark), anything else gives the real value back and a line of why.
  // Nothing is ever sent twice by itself.
  property var linearStates: ({})  // { team id: [{ id, name, type, color }] }, as news.py reads them (empty until it has)
  property var linearOps: []  // what news.py answered: [{ op, id, field, to, seen, result, at }]
  property bool linearDragging: false  // 1.84.0: a task is in the hand on the board, so the overview stays even when the mouse leaves it
  property var linearPend: ({})  // "H-101|state" -> { op, id, field, to, seen, phase: "wait" | "ok" | "fail", since, until, undoable, note }
  property int linearOpN: 0
  readonly property int linearUndoMs: 6000
  readonly property int linearWaitMs: 20000  // no answer by then: it did not get through
  readonly property int linearNoteMs: 6000
  readonly property var linearPrioNames: ["Bez hitnosti", "Urgent", "High", "Medium", "Low"]
  readonly property var linearFailWords: ({
    readonly: "Linear: ključ ne smije mijenjati zadatke", changed: "Linear: netko je u međuvremenu promijenio zadatak", network: "Linear: nema veze",
    refused: "Linear: ključ je odbijen", nokey: "Linear: ključ nije spremljen ili je zaključan", limited: "Linear: previše upita", failed: "Linear: promjena nije uspjela" })
  function linearStatesOf(d) {
    var out = {}
    if (!d || typeof d !== "object") return out
    Object.keys(d).slice(0, 40).forEach(function(team) {
      if (!Array.isArray(d[team]) || !linearRefOk(team)) return
      out[team] = d[team].slice(0, 20).filter(function(s) { return !!s && typeof s === "object" && linearRefOk(s.id) && typeof s.name === "string" })
        .map(function(s) { return { id: s.id, name: s.name, type: String(s.type || ""), color: String(s.color || "") } })
    })
    return out
  }
  function linearRefOk(s) { return typeof s === "string" && /^[A-Za-z0-9_-]{1,64}$/.test(s) }
  function linearValueOk(field, v) { return field === "priority" ? (typeof v === "number" && v >= 0 && v <= 4 && Math.floor(v) === v) : linearRefOk(v) }
  // The choices of a field, in the order they are offered: [{ value, type, name }]. Empty until the states are read (the strip does not open).
  function linearChoices(task, field) {
    if (field === "priority") return [1, 2, 3, 4, 0].map(function(v) { return { value: v, type: "", name: linearPrioNames[v] } })
    var list = task && typeof task.teamId === "string" ? linearStates[task.teamId] : null
    return Array.isArray(list) ? list.map(function(s) { return { value: s.id, type: s.type, name: s.name } }) : []
  }
  // A task as the overview shows it: what Linear last said, with what was just chosen on top of it (not a choice that failed).
  function linearLive(task) {
    var t = task || {}
    var out = { stateId: String(t.stateId || ""), state: String(t.state || ""), stateName: String(t.stateName || ""), priority: Number(t.priority) || 0,
      stateWait: false, prioWait: false, undo: "", note: "" }
    var st = linearPend[t.id + "|state"], pr = linearPend[t.id + "|priority"]
    var c = st && st.phase !== "fail" ? linearChoices(t, "state").find(function(x) { return x.value === st.to }) : null
    if (st && st.phase !== "fail") {
      out.stateId = st.to
      if (c) { out.state = c.type; out.stateName = c.name }
      out.stateWait = st.phase === "wait"
      if (st.phase === "ok" && st.undoable) out.undo = "state"
    }
    if (pr && pr.phase !== "fail") {
      out.priority = pr.to
      out.prioWait = pr.phase === "wait"
      if (pr.phase === "ok" && pr.undoable && out.undo === "") out.undo = "priority"
    }
    ;[st, pr].forEach(function(e) { if (e && e.phase === "fail" && out.note === "") { out.note = e.note } })
    return out
  }
  function linearSend(e) {
    if (!news.running) return false
    news.write("linear set " + JSON.stringify({ op: e.op, id: e.id, field: e.field, to: e.to, seen: e.seen }) + "\n")
    return true
  }
  function linearAsk(task, field, to, seen, undoable) {
    var now = Date.now()
    var e = { op: "o" + (++linearOpN) + "-" + now.toString(36), id: task.id, field: field, to: to, seen: seen, phase: "wait", since: now, until: 0, undoable: undoable, note: "" }
    var p = Object.assign({}, linearPend)
    p[task.id + "|" + field] = e
    linearPend = p
    if (!linearSend(e)) linearEnd(e, "network")
    return true
  }
  function linearSet(task, field, to) {
    if (demo || !task || !linearIdOk(task.id) || (field !== "state" && field !== "priority") || !linearValueOk(field, to)) return false
    var held = linearPend[task.id + "|" + field]
    if (held && held.phase === "wait") return false
    var seen = field === "state" ? linearLive(task).stateId : linearLive(task).priority
    if (to === seen || !linearValueOk(field, seen)) return false
    return linearAsk(task, field, to, seen, true)
  }
  // "Vrati": the same command the other way round, with a mark of its own.
  function linearUndo(task, field) {
    var e = task ? linearPend[task.id + "|" + field] : null
    if (demo || !e || e.phase !== "ok" || !e.undoable) return false
    return linearAsk(task, field, e.seen, e.to, false)
  }
  function linearEnd(e, result) {
    var p = Object.assign({}, linearPend), key = e.id + "|" + e.field, now = Date.now()
    if (result === "ok") p[key] = Object.assign({}, e, { phase: "ok", until: now + (e.undoable ? linearUndoMs : 1500) })
    else p[key] = Object.assign({}, e, { phase: "fail", until: now + linearNoteMs, note: linearFailWords[result] || linearFailWords.failed })
    linearPend = p
  }
  function linearSettle() {
    linearOps.forEach(function(op) {
      var e = op && typeof op === "object" ? linearPend[op.id + "|" + op.field] : null
      if (!e || e.phase !== "wait" || e.op !== op.op || op.result === "busy") return
      linearEnd(e, op.result)
    })
  }
  function linearTick() {
    var now = Date.now()
    Object.keys(linearPend).forEach(function(k) {
      var e = linearPend[k]
      if (e.phase === "wait" && now - e.since > linearWaitMs) linearEnd(e, "network")
    })
    var gone = Object.keys(linearPend).filter(function(k) { return linearPend[k].phase !== "wait" && now >= linearPend[k].until })
    if (!gone.length) return
    var p = Object.assign({}, linearPend)
    gone.forEach(function(k) { delete p[k] })
    linearPend = p
  }
  Timer { interval: 500; repeat: true; running: Object.keys(root.linearPend).length > 0; onTriggered: root.linearTick() }
  function limitTint(left) { return left <= 5 ? Theme.urgent : left <= 20 ? Theme.warning : Theme.accent }
  // Whether the open list has anything to show: who asks or works, the recording, a held timer or music. The limits are not a list (1.72.0):
  // they are the rings of the overview. A function, not a property: a handler of `music` runs before a property would be made anew.
  function listHeld() { return wait.length + busy.length > 0 || filming || (timerOn && timerHeld) || (!!music && musicHeld) }
  // ---- the trail by the clock (1.79.0): the news that nobody looked at
  //
  // news.py keeps the trail (trail.json) and sends it with every reading; here it is only asked for and shown. The one rule that keeps
  // an event from being lost: it is written to the trail the moment it arrives (queue), not when its card goes, and it leaves the trail
  // only by a click on it, on its x, or on "Sve pogledano". A card that expires, is replaced, is covered by a list, by the lock, by
  // fullscreen or by a recording, a card that waits (Ne ometaj) or is dropped as too old, and a restart of the bar all find it kept.
  // What is on a card or about to be is not counted twice (trailRows).
  // Linear's two (1.80.0) share the trail with GitHub's: a row of its own for a task ("linear:H-102", news.py writes it), counted apart (trailMostLinear).
  readonly property var linearKinds: ["linearnew", "linearcomment"]
  readonly property var trailKinds: ["karloopen", "karlomerged", "karloapproved", "karlochanges", "karloclosed", "prconf", "mainok", "mainfail"].concat(linearKinds)
  property var trail: []  // as news.py sent it: [{ id, kind, number, repo, url, title, text, made, at, avatar, ... }], newest first
  property var trailGone: ({})  // "id|kind|made" -> true: the row of that event taken away here, until news.py's own list no longer has it (its older line may still come)
  property var unsentTrail: []  // lines for news.py that wait for it, in order (as unsentPrs)
  readonly property int trailMost: 20  // rows of GitHub's
  readonly property int trailMostLinear: 10  // rows of Linear's: neither pushes the other out
  // "owner/repo#number", as news.py makes it: the job's own fields, else the address of the pull request; the owner always from the address
  // (that of a pull request, or of a page of checks on github.com).
  function trailId(j) {
    if (!j) return ""
    if (isLinear(j)) return linearIdent(j) !== "" ? "linear:" + linearIdent(j) : ""
    var u = String(j.url || "")
    var o = /^https:\/\/github\.com\/([A-Za-z0-9-]+)\/([A-Za-z0-9._-]{1,60})(?:\/|$)/.exec(u)
    var m = /^https:\/\/github\.com\/[^/\s]+\/[A-Za-z0-9._-]+\/pull\/([0-9]+)$/.exec(u)
    var n = Number(j.number) > 0 ? Number(j.number) : m ? Number(m[1]) : 0
    var r = /^[A-Za-z0-9._-]{1,60}$/.test(String(j.repo || "")) ? String(j.repo) : o ? o[2] : ""
    return n > 0 && r !== "" && o ? o[1] + "/" + r + "#" + n : ""
  }
  function trailKind(j) { return !!j && trailKinds.indexOf(j.kind) >= 0 }
  function isLinear(j) { return !!j && linearKinds.indexOf(j.kind) >= 0 }
  function linearIdent(j) { return j && linearIdOk(j.ident) ? j.ident : "" }
  // A job of Linear's as news.py makes it (LinearWatch.job); anything else is not drawn.
  function linearJobOk(j) { return !!j && typeof j === "object" && isLinear(j) && linearIdent(j) !== "" && typeof j.key === "string" && typeof j.title === "string" && linearUrlOk(j.url) }
  // One row is one event of one pull request: the pull request, what it is (kind) and when it happened (made).
  function trailKey(id, kind, made) { return id + "|" + kind + "|" + (Number(made) > 0 ? Number(made) : 0) }
  function rowKey(r) { return trailKey(r.id, r.kind, r.made) }
  function setTrail(rows) {
    var ids = {}, keep = {}
    var good = rows.filter(function(r) { return !!r && typeof r === "object" && typeof r.id === "string" && trailKind(r) })
    good.forEach(function(r) { ids[rowKey(r)] = true })
    Object.keys(trailGone).forEach(function(k) { if (ids[k]) keep[k] = true })
    trailGone = keep
    var count = { linear: 0, github: 0 }
    trail = good.filter(function(r) { return !keep[rowKey(r)] }).filter(function(r) {
      var k = isLinear(r) ? "linear" : "github"
      return ++count[k] <= (k === "linear" ? trailMostLinear : trailMost)
    })
  }
  function trailSend(line) {
    if (demo) return
    unsentTrail = unsentTrail.concat([line]).slice(-200)
    sendTrail()
  }
  function sendTrail() {
    if (!news.running) return
    unsentTrail.forEach(function(l) { news.write(l + "\n") })
    unsentTrail = []
  }
  // Every event of a kind that the trail takes is written down as it comes (news.py keeps one row for a pull request, the newest state,
  // and ignores an older event).
  function trailAdd(events) {
    (events || []).forEach(function(e) {
      var j = e && e.job
      if (!e || e.k !== "pr" || !trailKind(j)) return
      var id = trailId(j)
      if (id === "") return
      var key = trailKey(id, j.kind, j.made)
      if (trailGone[key]) { var g = Object.assign({}, trailGone); delete g[key]; trailGone = g }
      trailSend("trail add " + JSON.stringify(j))
    })
  }
  // He looked at that event (a click on its card, its row, or its line in the overview, the x of its row, "Sve pogledano"): the row goes
  // from the trail, and so does the card that waits for it (Ne ometaj, the lock, a card in front), which he has seen in the row. Exactly that
  // event: a newer one of the same pull request that was not shown to him stays (and news.py is told which event, so that it keeps it too).
  function trailDrop(id, kind, made) {
    var key = trailKey(id, kind, made)
    var same = function(j) { return !!j && trailKind(j) && trailId(j) === id && trailKey(id, j.kind, j.made) === key }
    var g = Object.assign({}, trailGone); g[key] = true; trailGone = g
    trail = trail.filter(function(r) { return rowKey(r) !== key })
    var own = function(e) { return e.k === "pr" || e.k === "linear" }
    if (buffer.some(function(e) { return own(e) && same(e.job) })) buffer = buffer.filter(function(e) { return !own(e) || !same(e.job) })
    ;["pr", "linear"].forEach(function(k) {
      if (!pending[k] || !pending[k].jobs.some(same)) return
      var p = Object.assign({}, pending), left = p[k].jobs.filter(function(j) { return !same(j) })
      if (left.length) p[k] = { jobs: left, at: p[k].at }; else delete p[k]
      pending = p
    })
    trailSend("trail seen " + id + " " + kind + " " + (Number(made) > 0 ? Number(made) : 0))
  }
  // He looked at that pull request. An event of the trail is that event; anything else (a line of the overview) is the pull request itself,
  // and then the row he can see goes too, but not a row of a newer event that waits for its card.
  function trailSeen(job) {
    var id = trailId(job)
    if (id === "") return
    var own = trailKind(job)
    if (own) trailDrop(id, job.kind, job.made)
    var seen = !!shown && shown.k === "trail" ? trail : trailRows
    var row = seen.find(function(r) { return r.id === id })
    if (row && (!own || rowKey(row) !== trailKey(id, job.kind, job.made))) trailDrop(id, row.kind, row.made)
    closeEmpty()
  }
  function trailAll() {
    // Only the rows the card shows (trailRows): an event that came a moment ago and waits for its card is not taken unseen.
    trailRows.slice().forEach(function(r) { trailDrop(r.id, r.kind, r.made) })
    closeEmpty()
  }
  // All of Linear's that the card in front shows or counts (the x of a card of several): each of its events, one line each with its kind and time, as for
  // GitHub's. Nothing else: a comment that came a moment ago and has not been on the card yet stays in the trail.
  // The tasks stay in the list and in Linear; a new comment comes as news again.
  function linearSeenAll() {
    var seen = {}, jobs = shown && shown.k === "linear" ? shown.jobs : []
    jobs.forEach(function(r) {
      var id = trailId(r), key = trailKey(id, r.kind, r.made)
      if (id === "" || seen[key]) return
      seen[key] = true
      trailDrop(id, r.kind, r.made)
    })
  }
  // What the card of Linear shows: the news that came, and with it every earlier one that nobody looked at (the trail), one for each task,
  // the newest of it, the newest task first. A row of the trail is made a job (its key is the task and the time of the event).
  function linearRowJob(r) { return Object.assign({}, r, { key: "linearrow:" + r.ident + "|" + (Number(r.made) > 0 ? Number(r.made) : 0), app: "news", critical: false, since: 0 }) }
  function linearAllJobs(fresh) {
    var best = {}
    var when = function(j) { return Number(j.made) > 0 ? Number(j.made) : 0 }
    trail.filter(isLinear).map(linearRowJob).concat(fresh).forEach(function(j) {
      var o = best[j.ident]
      if (!o || when(j) >= when(o)) best[j.ident] = j
    })
    return Object.keys(best).map(function(k) { return best[k] }).sort(function(a, b) { return when(b) - when(a) })
  }
  // The trail as the island shows it: without what is on a card now, or comes to one in a moment (not while Ne ometaj, the lock or
  // fullscreen holds it back: then it is in the trail, which is what the picture is for).
  readonly property var trailRows: {
    var hidden = {}
    var hide = function(j) { var id = trailId(j); if (id !== "" && trailKind(j)) hidden[id] = true }
    if (shown && (shown.k === "pr" || shown.k === "linear")) shown.jobs.forEach(hide)
    if (!quiet && !covered) {
      buffer.forEach(function(e) { if (e.k === "pr" || e.k === "linear") hide(e.job) })
      if (pending.pr) pending.pr.jobs.forEach(hide)
      if (pending.linear) pending.linear.jobs.forEach(hide)
    }
    return trail.filter(function(r) { return !hidden[r.id] })
  }
  // Whose picture the trail has: Karlo's when every event is his, Linear's logo when every one is Linear's, else GitHub's sign.
  function trailFace(rows) {
    var linear = rows.length > 0 && rows.every(function(r) { return String(r.kind).indexOf("linear") === 0 })
    var karlo = rows.length > 0 && rows.every(function(r) { return String(r.kind).indexOf("karlo") === 0 })
    var r = karlo ? rows.find(function(r) { return !!r.avatar }) : null
    return { avatar: r ? r.avatar : "", linear: linear }
  }
  // ---- a card whose time is up and that nobody looked at flies to the picture by the clock (1.102.0; TrailFlight.qml draws it).
  // The trail is right at once; only the pill of that screen keeps the old number until the card lands. The service ends the flight,
  // so that no window has to be there for the number to come.
  property var flight: null  // { at, count, tone, avatar, linear, card }: the screen, what stood by the clock before, and the card
  property int landed: 0     // grows with each flight that ends by itself
  property string landedAt: ""
  readonly property int flightMs: Style.duration(640)
  Timer { id: flightEnd; interval: root.flightMs; onTriggered: root.endFlight(true) }
  // Before `shown` goes: the island must know it flies.
  function flyAway() {
    var s = shown
    // A new event still being gathered melts the card into the next: a flight would be cut short at once.
    if (!lineCard || gather.running || Style.reduceMotion || covered || calendar || filming || !miniOn(at)) return
    if (!s.jobs.every(trailKind)) return  // a failed or a new pull request goes home as before: it is not in the trail
    if (!s.jobs.some(function(j) { var id = trailId(j); return trail.some(function(r) { return r.id === id }) })) return
    var rows = trailRows, face = trailFace(rows)
    // What the card's own picture is, so that the flight starts as it (TrailFlight.qml).
    var own = { karlo: s.jobs.every(function(j) { return String(j.kind).indexOf("karlo") === 0 }), pictured: !!s.jobs[0].avatar,
      main: s.jobs.length === 1 && String(s.jobs[0].kind).indexOf("main") === 0 }
    own.middle = own.main || (s.k === "linear" && s.jobs.length > 1)  // where the picture stands: main's sign and the list of Linear's
    flight = { at: at, count: rows.length, tone: rows.length ? kindTone(rows[0].kind) : "transparent", avatar: face.avatar, linear: face.linear, card: own }
    flightEnd.restart()
  }
  function endFlight(lands) {
    if (!flight) return
    var screen = flight.at
    flightEnd.stop()
    flight = null
    if (lands) { landedAt = screen; landed++ }
  }
  // The card of the trail, opened and closed by a click on the picture by the clock.
  function toggleTrail(screenName, there) {
    if (shown && shown.k === "trail") { close(); return }
    if (covered || calendar || typingKey !== "" || trailRows.length === 0) return
    openFor("trail", screenName, there)
  }
  // A row of the trail: its pull request opens and the row goes, the card stays for the others; x only takes it away.
  function trailOpen(row) {
    if (isLinear(row)) linearOpenUrl(row)
    else if (!demo && prUrlOk(row)) Quickshell.execDetached(["xdg-open", row.url])
    trailSeen(row)
  }
  // How long ago, in one unit: 12 min, 2 h, 3 d. `made` is when it happened; a conflict has only the time it was noted (`at`).
  function trailAgo(row, now) {
    var t = row.kind === "prconf" || !(row.made > 0) ? row.at : row.made
    return duration(Math.max(0, now - (t > 0 ? t : now))).replace(/^(\d+ (?:h|d)) .*$/, "$1")
  }
  // The sign and color of an event of the trail (and of Karlo's card): the kind says both.
  readonly property color prInk: Theme.pr  // the sign of a pull request that was just made, and of a merged one
  function kindTone(k) {
    return linearKinds.indexOf(k) >= 0 ? ink(Qt.color(LI.ink.card)) : k === "karlomerged" ? prInk
      : ink(k === "karloopen" ? Theme.karloOpen : k === "karloapproved" || k === "mainok" ? Theme.green
        : k === "karlochanges" || k === "prconf" || k === "mainfail" ? Theme.urgent : Theme.grey)
  }
  // A cross for what failed or was turned down (as on the card of a red main), a triangle only for a conflict.
  function kindGlyph(k) {
    return k === "linearnew" ? "\u{F0415}" : k === "linearcomment" ? "\u{F017A}" : k === "karloopen" ? "\u{F04C2}" : k === "karlomerged" ? "\u{F062D}" : k === "karloapproved" || k === "mainok" ? "\u{F012C}"
      : k === "prconf" ? "\u{F0026}" : "\u{F0156}"
  }
  // The one place that says which waiting news is too old for a card (1.79.0): a new pull request, a green main, a Linear event and a
  // Karlo's event (by `made`, the time of what happened) that waited over an hour (Ne ometaj, the lock) is no news any more.
  // A job without a time, a red main, a conflict and the rest are never too old here.
  function tooOldForCard(j, now) {
    var kind = String(j.kind || "")
    if (kind !== "prnew" && kind !== "mainok" && kind.indexOf("karlo") !== 0 && linearKinds.indexOf(kind) < 0) return false
    return j.made > 0 && now - j.made >= 3600000
  }
  // What a click may open: a pull request, or (the card of main) the page of the check that failed, which is only ever on github.com.
  function prUrlOk(job) {
    var u = String(job.url || "")
    if (/^https:\/\/github\.com\/[A-Za-z0-9-]+\/(?!\.\.?\/)[A-Za-z0-9._-]+\/pull\/[0-9]+$/.test(u)) return true
    return job.kind === "mainfail" && u.length <= 500 && /^https:\/\/github\.com\/[^\s@]*$/.test(u)
  }
  function openPr(job) {
    seenPr(job)
    trailSeen(job)
    if (!demo && prUrlOk(job)) Quickshell.execDetached(["xdg-open", job.url])
    close()
  }
  // A click on a card of Linear's, or on a line of one of several: the task opens, and only that event is looked at.
  function openLinear(job) {
    trailSeen(job)
    linearOpen(job)
  }
  // The x of the card of one event: it is looked at, and nothing is opened.
  function linearDismiss(job) {
    trailSeen(job)
    close()
  }
  // The x of the card of several: all of Linear's are looked at.
  function linearDismissAll() {
    linearSeenAll()
    close()
  }
  function seenPr(job) {
    if (job.kind !== "prfail") return
    if (!demo) { unsentPrs = unsentPrs.concat([job.url]); sendSeenPrs() }
    prs = prs.filter(function(p) { return p.key !== job.key || p.kind !== "prfail" })
    closeEmpty()
  }
  // Like unsent: a click made while news.py restarts waits for it.
  property var unsentPrs: []
  function sendSeenPrs() {
    if (!news.running) return
    unsentPrs.forEach(function(u) { news.write("seen " + u + "\n") })
    unsentPrs = []
  }
  Process {
    id: news
    command: ["python3", "-I", root.script("news.py")]
    running: true
    stdinEnabled: true
    stdout: SplitParser {
      onRead: function(line) {
        try {
          var n = JSON.parse(line)
          root.lastNews = { limits: n.limits, prs: n.prs, open: n.open }
          root.newsDownAt = 0
          if (!root.demo) { root.newsHealth = n.health || ({}); root.takeNews(n) }
        } catch (e) { console.warn("damir.otok:", e) }
      }
    }
    stderr: SplitParser { onRead: function(line) { console.warn("damir.otok:", line) } }
    onStarted: { root.sendSeenPrs(); root.sendTrail(); root.sendLimitsMode(); if (root.locked) news.write("sleep\n") }
    onExited: { root.newsExited(); newsAgain.restart() }
  }
  Timer { id: newsAgain; interval: 30000; onTriggered: news.running = true }

  // ---- what the small island says (sketch A, Damir, 6.12.2026.)

  // The first of these that there is: who needs Damir, failed checks, the pinned job, who works,
  // checks that run. The rest are small marks at its end.
  // No limits: one can stay full for days. The open island tells each once, and lists them (Damir, 7.12.2026.).
  // Its lines take turns: each who asks, each who works.
  property double minute: Date.now()
  Timer {
    interval: 60000; repeat: true; triggeredOnStart: true
    running: !root.unwatched && (root.busy.length > 0 || root.prs.length > 0)
    onTriggered: root.minute = Date.now()
  }
  property int turn: 0
  // Who is hidden in the number takes a turn too; two who are both there do not change places, and a permission holds the place (face.rotates).
  Timer { interval: 8000; repeat: true; running: root.face.rotates && !root.unwatched && !root.wide; onTriggered: root.turn++ }
  // The same face is the same tool (otok 1.62.0): Claude in the terminal, in Claude Desktop and "Claude Code" are one; Amp is one;
  // an Orca bot with its picture is its own, and so is a worker of it.
  function tool(j) {
    return j.avatar ? "bot:" + j.avatar + (j.worker === true ? ":worker" : "")
      : j.app === "amp" ? "amp" : isClaude(j) ? "claude" : "app:" + (j.app || j.name || "")
  }
  readonly property bool permWaits: wait.some(function(j) { return !!j.perm })
  function minutes(since) {
    return duration(Math.max(60000, minute - since))
  }
  function person(j, more) {
    var tone = j.kind === "need" ? attention : j.kind === "error" ? Theme.urgent : minute - j.since > longMs ? Theme.warning : Theme.accent
    var t = tool(j)
    var l = Object.assign({ id: j.key, job: j, icon: "face", avatar: j.avatar, worker: j.worker === true, name: j.name, tone: tone, appIcon: appIcon(j),
      tool: t, sign: t === "claude" || t === "amp" ? t : "" }, more)
    if (l.text === undefined) l.text = startText(j, Math.max(12, 32 - l.name.length))
    return l
  }
  function question(j) { return j.kind === "error" ? "greška: " + j.text : String(j.ask || "").replace(/\s+/g, " ") || j.text }
  function prName(p) { return "PR #" + p.url.split("/").pop() }
  readonly property var lines: {
    var pr = checkPr, prMore = prs.length - (pr && pr === prs[0] ? 1 : 0)  // the others; the one that passed is not in the list
    var by = busy.slice().sort(function(a, b) { return a.since - b.since || (a.key < b.key ? -1 : 1) })
    // list: who takes turns on the left; rest: who else works or asks, who may be beside them and who is only in the number.
    if (wait.length) return { k: "wait", alarm: wait[wait.length - 1].key, more: wait.length - 1 + by.length, time: "",
      list: wait.slice().reverse().map(function(j) { return person(j, { text: question(j) }) }), rest: by.map(function(j) { return person(j) }) }
    if (pr && pr.kind === "prfail") return { k: "pr", alarm: pr.key, more: prMore + by.length, time: "",
      list: [{ id: pr.key, job: pr, icon: "failed", name: prName(pr), text: "" }], rest: [] }
    if (pinned) return { k: "work", alarm: "", more: by.length - 1, time: minutes(pinned.since), list: [person(pinned, { pin: true })],
      rest: by.filter(function(j) { return j.key !== pinned.key }).map(function(j) { return person(j) }) }
    if (by.length) return { k: "work", alarm: "", more: by.length - 1, time: by.length > 1 ? "" : minutes(by[0].since),
      list: by.map(function(j) { return person(j) }), rest: [] }
    if (pr) return { k: "pr", alarm: "", more: prMore, time: minutes(pr.since), list: [{ id: pr.key, job: pr, icon: "checks", name: prName(pr), text: "" }], rest: [] }
    return { k: "idle", alarm: "", more: 0, time: "", list: [{ id: "idle", icon: "", name: "", text: "" }], rest: [] }
  }
  readonly property string leads: lines.k + lines.alarm
  onLeadsChanged: turn = 0
  // Something new stretches it for a while, unless the island opens for that.
  property bool live: false
  readonly property bool wide: live && !shown && !opening && !covered && !filming && (lines.k !== "idle" || !!ended)
  function stir(events) {
    if (shown || covered || calendar || filming || dropping) return  // the calendar hangs from the clock, which must not move then
    var at = lines.list.findIndex(function(l) { return events.some(function(e) { return l.id === e.job.key }) })
    if (at < 0) return
    turn = permWaits ? 0 : at  // a permission holds the place
    live = true
    calm.restart()
  }
  Timer { id: calm; interval: root.holdMs.start; onTriggered: root.live = false }
  // Who just finished is not a card (Damir, 10.12.2026.): the capsule stretches with a check and glows once (PillFace.qml).
  // The mouse on it brings the whole card (look), a click opens the chat. A pull request that ended stays a moment
  // with the card that said so.
  property var ended: null
  Timer { id: rest; interval: 1800; onTriggered: root.ended = null }
  Timer { id: nudged; interval: 7000; onTriggered: root.ended = null }
  function setEnded(k, jobs) {
    rest.stop()
    if (byHand.indexOf(k) >= 0) return  // a click on it must not take it away
    var j = jobs[jobs.length - 1]
    if (k === "pr" && j.kind === "prdone") ended = { id: "done:" + j.key, job: j, icon: "pr", name: "", text: "" }
  }
  // When the last job was done, for the light around the pill (PillGlow.qml): as a mark in the capsule or as a drop.
  property double doneAt: 0
  function nudge(jobs) {
    doneAt = Date.now()
    var j = jobs[jobs.length - 1], many = jobs.length > 1
    ended = person(j, { id: "done:" + j.key, nudge: true, name: many ? names(jobs) : j.name, text: many ? "gotovo" : "gotov · " + duration(j.ms || 0), tone: Theme.accent })
    nudged.restart()
    live = true
    calm.restart()
  }
  // What a click on the capsule opens while it says that something is done: that chat.
  readonly property var justDone: looking && lookJob && lookJob.ms !== undefined ? lookJob : face.line && face.line.nudge ? face.line.job : null
  function openDone() {
    var job = justDone
    nudged.stop(); calm.stop(); live = false; ended = null
    openJob(job)
  }
  // The small island is one full black shape without a line (A, Damir, 14.12.2026.): the color is carried by what is in it.
  // On a light theme the words are dark, so there it is the theme's own background.
  readonly property color capsule: Theme.capsule
  // The card and the overview (Theme.qml says how see-through).
  readonly property color cardGround: Theme.cardGround
  // The lines between the parts of the small island, and the little tip for the microphone (UseTip.qml).
  readonly property color edge: Theme.seam
  // What the job does, as a rhythm in the color of its state (Rhythm.qml).
  function rhythm(l, line, last) {
    if (last) return { kind: "done", tone: Theme.accent }
    if (l.k === "idle") return { kind: "", tone: "transparent" }
    if (l.k === "pr" && line.job && line.job.kind === "prdone") return { kind: "done", tone: Theme.accent }
    if (l.k === "wait" ? line.job.kind === "error" : l.alarm !== "") return { kind: "error", tone: Theme.urgent }
    if (l.k === "wait") return { kind: "ask", tone: attention }
    if (l.k === "work" && line.job && line.job.testing) return { kind: "test", tone: Theme.green }
    return { kind: "work", tone: line.tone || Theme.warning }
  }
  // One icon for each tool: on the left who is next, beside it the first of ANOTHER tool (from those who wait or work, in that order),
  // and the rest only in the number, which counts everybody who waits or works but those two. (otok 1.62.0)
  readonly property var face: {
    // While a card of Linear's is open the capsule says it: its logo before the clock, a plus (a new task) or a bubble (a comment) after it.
    if (shown && shown.k === "linear") return { line: { id: "linear", job: null, icon: "linear", name: "", text: "" }, second: null, idle: false, time: "", more: 0, rotates: false,
      rhythm: "", rhythmTone: "transparent", ci: null, look: checkLook, linear: shown.jobs[0].kind === "linearcomment" ? "linearcomment" : "linearnew" }
    var l = lines
    // Whoever just finished takes the first place, unless somebody needs Damir or a pull request failed.
    var last = l.k === "idle" ? ended : ended && ended.nudge && l.alarm === "" ? ended : null
    var pool = l.list.concat(l.rest), turns = l.list.length, line, other = null, rotates = false
    if (l.k !== "work" && l.k !== "wait") {
      line = last || l.list[turn % turns]
    } else if (last) {
      // Who works, but not the tool of who finished: one after the other.
      var others = pool.filter(function(p) { return p.tool !== last.tool })
      line = last
      other = others.length ? others[turn % others.length] : null
      rotates = others.length > 1
      pool = pool.concat([last])
    } else {
      line = l.list[turn % turns]
      other = pool.find(function(p) { return p.tool !== line.tool }) || null
      rotates = turns > 1 + (other && l.list.indexOf(other) >= 0 ? 1 : 0)
    }
    var shift = last && l.k !== "idle" ? 1 : 0, beat = rhythm(l, line, last)
    var more = l.k === "work" || l.k === "wait" ? pool.length - 1 - (other ? 1 : 0) : l.more + shift
    return { line: line, second: other, idle: l.k === "idle" && !last, time: shift ? "" : l.time, more: more, rotates: rotates && !permWaits,
      rhythm: beat.kind, rhythmTone: beat.tone,
      ci: l.k === "pr" ? null : checkPr, look: checkLook }  // ci: the checks right of the clock, unless the left side tells of them
  }

  // The calendar hangs from the clock: the island waits until it is closed.
  readonly property bool calendar: minis.some(function(m) { return m.calendarOpen })
  onCalendarChanged: { if (calendar) { filmBack(); dropAbort(); useBack(); endFlight(false) } if (calendar && shown) close(); else pump() }

  // ---- events, gathered for 0.4 s so several at once become one row

  // Something happened and the island may open for it: the small island waits for that.
  property bool opening: false
  function opened() { opening = false }
  // A closed island has no field to type in, so it must not keep the keyboard either.
  onShownChanged: {
    // A notification's card that went without a click or ×: its sender hears it expired (2), and a transient one is let go (3).
    var left = noteOn
    noteOn = shown && isNoteKind(shown.k) ? shown.jobs[0] : null  // not isNote: its binding may lag here
    if (left && !(noteOn && noteOn.key === left.key)) { if (noteStays(left)) noteBack(left); else quietLet(left.notes) }  // a summary lets go of all it counted
    if (!shown || shown.k !== "all") linearDetailId = ""  // a task's details are of the overview that is open (1.83.0)
    if (!shown || shown.k !== "all") linearDragging = false  // the board went with it (1.84.0)
    if (!shown || shown.k !== "all") settingsOpen = false  // and the settings (1.103.0)
    if (!shown) shrinking = false
    if (shown) { filmBack(); dropAbort(); useBack(); if (!looking) { live = false; calm.stop() }; return }
    leftAt = 0  // the line of a card that goes stays as it is
    pausedAt = 0
    musicHeld = false
    timerHeld = false
    olderOpen = false  // a closed card or overview opens again with the group shut
    if (ended) rest.restart()
    looking = onMini = opening = hovered = false
    lookJob = null
    replyKey = typingKey = ""
    keys = false
    talked = ""
    idle.stop()
    leftField.stop()
    unpeek()
    if (pending.done || pending.start || pending.note || pending.urgent || pending.alert || pending.sum || pending.limit || pending.pr || pending.linear) later(0)
  }
  // What waits opens a moment later, so that whoever closes this one does not close that too.
  function close() { soft = false; shown = null; hovered = false; later(0) }
  // An event comes and goes calmly; what Damir opens or closes himself does it at once.
  property bool soft: false
  // Its last row is gone.
  function closeEmpty() {
    if (shown && (shown.k === "alert" ? !wait.length : shown.k === "live" ? !film.some : isNote ? !shown.jobs[0].notes.length
        : shown.k === "trail" ? trail.length === 0
        : shown.k === "list" && !(looking ? listRows().length : listHeld()))) close()
  }
  function queue(events) {
    if (Array.isArray(events) && events.some(function(e) { return !!e && e.k === "linear" && !linearJobOk(e.job) }))
      events = events.filter(function(e) { return !e || e.k !== "linear" || linearJobOk(e.job) })
    trailAdd(events)
    // What Damir looks at just ended: its row says so, and that is enough.
    var seen = looking && lookJob ? (events || []).find(function(e) { return (e.k === "done" || e.job.kind === "prdone") && e.job.key === root.lookJob.key }) : null
    if (seen) { lookJob = seen.job; events = events.filter(function(e) { return e !== seen }) }
    if (!events || !events.length) return
    endFlight(false)  // something new: the number is right at once, and its card comes from under the clock
    opening = true
    countError(events)
    buffer = buffer.concat(events.slice(0, 50))
    gather.restart()
  }
  function take(snap) {
    queue(snap.events)
    root.active = (snap.active || []).slice(0, 50)
    root.helping = (snap.helping || []).slice(0, 50)
    root.madePrs(root.active, snap.events || [])
    root.rawWait = (snap.wait || []).slice(-50)
    // The same words in a new reading are not a change: the rows of the overview and what Damir points at stay.
    var raw = JSON.stringify(snap.done || [])
    if (raw !== root.doneRaw) { root.doneRaw = raw; root.done = snap.done || [] }
    root.snapped = true
    root.watchHealth = snap.health || ({})
    if (root.demo && snap.jots !== undefined) root.jots = snap.jots || []
    if (snap.tools) {
      if (snap.tools.installed !== undefined) root.installedTools = snap.tools.installed || ({})
      if (snap.tools.orcaUp !== undefined) root.orcaUp = snap.tools.orcaUp === true
    }
    if (snap.activeTools !== undefined) root.demoTools = snap.activeTools
    else if (root.demo) root.demoTools = null
    root.applyWait()
  }
  // A Claude made a pull request (1.71.0; watch.py counts them in a turn, once the call is answered and did not fail): GitHub is
  // asked at once, not at the next round, once for each. A session first seen with some counts too: asking is harmless.
  property var madeSeen: ({})
  property int prAsked: 0
  function madePrs(active, events) {
    var seen = Object.assign({}, madeSeen), asked = false
    // A "done" says only whether its own job made one (0: it did not, not that the session has none), so a 0 keeps the count.
    active.concat(events.filter(function(e) { return e.k === "done" && Number(e.job.made) > 0 }).map(function(e) { return e.job })).forEach(function(j) {
      var made = Number(j.made) || 0
      if (made > (seen[j.key] || 0)) asked = true
      delete seen[j.key]
      seen[j.key] = made  // what it is now, also when it goes back to 0; last in the order, so the 50 that are kept are the latest
    })
    // Kept also for the sessions that are away: one that comes back with the same count has made no new pull request.
    madeSeen = Object.keys(seen).slice(-50).reduce(function(o, k) { o[k] = seen[k]; return o }, {})
    if (!asked) return
    prAsked++
    if (!demo && news.running) news.write("poke new\n")
  }
  // As old as the newest in it, or what just came would be dropped as old with the rest.
  // A limit or a pull request that waited is said once, as it is now: the newest of each key.
  function add(p, k, jobs, at) {
    var old = p[k] || { jobs: [] }, kept = old.jobs
    if (k === "limit" || k === "pr") kept = kept.filter(function(o) { return !jobs.some(function(j) { return j.key === o.key }) })
    p[k] = { jobs: kept.concat(jobs).slice(-50), at: at }
  }
  Timer { id: gather; interval: 400; onTriggered: root.flush() }
  function flush() {
    var now = Date.now(), p = Object.assign({}, pending)
    buffer.forEach(function(e) {
      ["start", "done"].forEach(function(k) {
        if (!p[k]) return
        var left = p[k].jobs.filter(function(j) { return j.key !== e.job.key })
        if (left.length) p[k] = { jobs: left, at: p[k].at }; else delete p[k]
      })
      add(p, e.k, [e.job], now)
    })
    if (quiet) missed = missed.concat(buffer.filter(function(e) { return e.k === "done" && away(e.job) }).map(function(e) { return e.job })).slice(-50)
    if (!demo) finished = finished.concat(buffer.filter(function(e) { return e.k === "done" && away(e.job) })
      .map(function(e) { return e.job })).slice(-20)
    var events = buffer
    buffer = []
    pending = p
    notifyDone()
    pump()
    stir(events)
    if (!shown || (island && island.drawn)) opening = false
  }

  // ---- what may open now

  // The island opens for every start, also of an app whose window Damir is looking at (Damir, 7.12.2026.).
  // In that window he needs no notification. The card of what is done says it there too (Damir, 7.12.2026.).
  function frontOf(appId) {
    var name = N.program(appId)  // Orca's window is "orca-ide" (hyprctl clients, 31.12.2026.)
    return name === "orca" || name === "claude" || name === "t3" || name === "amp" ? name : "other"
  }
  readonly property string frontApp: !ToplevelManager.activeToplevel || !ToplevelManager.activeToplevel.activated ? "" : frontOf(ToplevelManager.activeToplevel.appId)
  // The class of the window in front, for the notifications (Notes.js focusSilent): "" with none, or behind the lock.
  property string frontId: locked || !ToplevelManager.activeToplevel || !ToplevelManager.activeToplevel.activated ? "" : String(ToplevelManager.activeToplevel.appId || "")
  function noteSilent(note) { return N.focusSilent(note, frontId) }
  // A group that would not open a card now: all of it from the window in front.
  function groupSilent(g) { return !g.sum && g.notes.length > 0 && g.notes.every(noteSilent) }
  readonly property int frontPid: Hyprland.activeToplevel && Hyprland.activeToplevel.lastIpcObject
      ? Hyprland.activeToplevel.lastIpcObject.pid || 0 : 0
  function away(job) {
    return demo || frontApp === "" ? true : awayFrom(frontApp, frontPid, job)
  }
  // Is the job's own window not the one in front? A terminal is looked at by its pid; T3 Code in front is as Claude Desktop in front.
  function awayFrom(front, pid, job) {
    return job.app === "terminal" ? front !== "other" || (job.pids || []).indexOf(pid) < 0 : job.app !== front
  }
  readonly property bool locked: !!shell && shell.sessionLocked === true
  // The cards and what opens by itself go by the monitor with the mouse, each pill by its own (1.124.1).
  readonly property bool covered: locked || full(Hyprland.focusedMonitor)
  function coveredOn(screen) { return locked || full(Hyprland.monitors.values.find(function(m) { return m.name === screen })) }
  // No pill is seen on any screen.
  readonly property bool unwatched: locked || (Quickshell.screens.length > 0 && Quickshell.screens.every(function(s) { return coveredOn(s.name) }))
  function full(monitor) {
    var ws = monitor ? monitor.activeWorkspace : null
    // hasFullscreen also counts a maximized window, which leaves the bar in view.
    if (!ws || !ws.hasFullscreen) return false
    return Hyprland.toplevels.values.some(function(t) {
      return t.workspace && t.workspace.id === ws.id && t.lastIpcObject && t.lastIpcObject.fullscreen >= 2
    })
  }
  Connections {
    target: Hyprland
    function onRawEvent(event) { if (event.name === "fullscreen") Hyprland.refreshToplevels() }
  }
  onCoveredChanged: { if (covered) { dropAbort(); useBack(); endFlight(false) } notifyDone(!covered); pump() }
  onHeldChanged: {
    var now = Date.now()
    if (held) { pausedAt = now; leftStop() }
    else {
      // The time of GitHub's or Linear's card stood still under the mouse: it goes on from where it was (1.102.0).
      if (pausedAt && lineCard) since += now - pausedAt
      pausedAt = 0
    }
    if (typingKey !== "" || keys) { if (held) leftField.stop(); else leftField.restart(); return }
    if (!shown) return
    if (held) pumpTimer.stop()
    else { hold = leaveHold(); leftRun(); pump() }
  }
  // ---- how long a card still stands (1.102.0): the line along its edge (IslandRow.qml), full when the card is whole and
  // empty when it starts to go. It never grows back, stands under the mouse, and takes the last second whole.

  property real cardLeft: 1       // 1 to 0, what the line shows
  property real leftFrom: 1       // how much there was when it last began to run
  property double leftAt: 0       // when it did (0: it stands)
  property bool cardIsWhole: false
  readonly property bool lineCard: !!shown && (shown.k === "pr" || shown.k === "linear")  // only these have the line and stand still
  function leftNow(now) {
    if (!leftAt) return leftFrom
    var end = since + hold
    return leftFrom * Math.max(0, Math.min(1, (end - now) / Math.max(1, end - leftAt)))
  }
  function leftStop() { if (leftAt) { cardLeft = leftFrom = leftNow(Date.now()); leftAt = 0 } }
  function leftRun() { if (cardIsWhole && !held && lineCard && !Style.reduceMotion) leftAt = Date.now() }
  function cardWhole() { if (shown && !cardIsWhole) { cardIsWhole = true; leftRun() } }  // Island.qml
  function leftStep() { cardLeft = leftNow(Date.now()) }  // IslandRow.qml asks, only while it draws the line
  // How long what the mouse left stays (1.71.0, Damir: "kad maknem miš prebrzo se makne"): the overview and what a click
  // opened 3 s (a list: at least), the small card that the mouse only passed over 1.5 s, the rest of the cards as before.
  function leaveHold() {
    var age = Date.now() - since
    if (looking) return age + 1500
    if (shown.k === "all" || shown.k === "live" || shown.k === "trail") return age + 3000
    if (shown.k === "list") return Math.max(hold, age + 3000)
    return Math.max(hold, age + 1000)
  }

  Timer { id: pumpTimer; onTriggered: root.pump() }
  function later(ms) { pumpTimer.interval = Math.max(20, ms); pumpTimer.restart() }

  readonly property var noteKinds: ["note", "urgent"]  // the queues and cards of notifications
  function isNoteKind(k) { return noteKinds.indexOf(k) >= 0 }
  // A sticky one that had its turn and waits to come back (noteBack).
  function waitsAgain(g) { return g.back === true && N.isSticky(g) }
  // The jobs of a queue that open now: of the notifications one app's card at a time, the others wait their turn.
  function takeQueued(p, k) {
    var next = p[k].jobs
    // A sticky one that had its turn comes after the new ones.
    if (k === "note") next = next.filter(function(g) { return !waitsAgain(g) }).concat(next.filter(waitsAgain))
    if (isNoteKind(k) && next.length > 1) { p[k] = { jobs: next.slice(1), at: p[k].at }; return next.slice(0, 1) }
    delete p[k]
    return next
  }
  function pump() {
    pumpTimer.stop()
    var now = Date.now(), p = Object.assign({}, pending)
    if (covered) {
      // Nothing opens. What needs Damir waits for the end of fullscreen.
      delete p.start; delete p.done
      // An urgent notification shows over fullscreen, as Omarchy's did; never over the lock, where it waits.
      if (shown && shown.k === "urgent" && !locked) { pending = p; return }
      pending = p
      soft = false
      shown = null
      if (p.urgent && !locked) {
        var first = takeQueued(p, "urgent")
        pending = p
        open("urgent", first)
      }
      return
    }
    // Who asks in the window in front has no card (1.123.0).
    if (p.alert) {
      var loud = p.alert.jobs.filter(away)
      if (loud.length < p.alert.jobs.length) {
        wait.filter(function(j) { return !root.away(j) && p.alert.jobs.some(function(a) { return a.key === j.key }) }).forEach(holdAsk)
        if (loud.length) p.alert = { jobs: loud, at: p.alert.at }; else delete p.alert
        pending = p
      }
    }
    if ((held || typingKey !== "" || keys) && shown) return
    // The ball of a shrunk card is on its way: only what cannot wait comes over it.
    if ((shrinking || shrinkHome.running) && !p.alert && !p.urgent) { pending = p; return }
    if (quiet) { delete p.start; delete p.done }
    if (dropping && dropKind === "done" && !shown) { together(p, now); handOver(p) }
    // A sticky card stands until Damir closes it, but after its 8 s it lets by whatever waits (as an urgent one lets
    // a question) and comes back after it. A start that came meanwhile waits for that.
    var sticky = !!shown && shown.k === "note" && N.isSticky(shown.jobs[0])
    if (p.start && now - p.start.at > (sticky ? noteTime(shown.jobs[0]) + 1000 : 6000)) delete p.start
    if (p.done && now - p.done.at > 20000) delete p.done
    if (p.alert && !p.alert.jobs.some(function(a) { return wait.some(function(j) { return j.key === a.key }) })) delete p.alert
    // A notification that waited a minute (fullscreen, the calendar) is only in the history.
    if (p.note) {
      var fresh = p.note.jobs.filter(function(g) { return g.sum || N.isSticky(g) || now - g.notes[0].at < 60000 })
      p.note.jobs.filter(function(g) { return fresh.indexOf(g) < 0 }).forEach(function(g) { quietLet(g.notes) })
      if (fresh.length) p.note = { jobs: fresh, at: p.note.at }; else delete p.note
    }
    // What waited for its turn while Damir went to that app: he sees it there.
    if (p.note) {
      p.note.jobs.filter(groupSilent).forEach(function(g) { g.notes.forEach(noteCall); quietLet(g.notes) })
      var seen = p.note.jobs.filter(function(g) { return !groupSilent(g) })
      if (seen.length) p.note = { jobs: seen, at: p.note.at }; else delete p.note
    }
    // A new pull request that waited over an hour (Ne ometaj, the lock) is no news any more; its result stays as it is.
    if (p.pr) {
      // The same for a green main (its result is from the merge, `made`); a red one waits, unless a newer green one of the same repository came.
      var newer = p.pr.jobs.filter(function(j) { return !tooOldForCard(j, now) })
      var repoOf = function(j) { return String(j.key).replace(/^[a-z]+:/, "") }
      newer = newer.filter(function(j) { return j.kind !== "mainfail" || !newer.some(function(o) { return o.kind === "mainok" && repoOf(o) === repoOf(j) && o.made > j.made }) })
      // A conflict that was settled while the card waited (Ne ometaj, the lock), or whose pull request is gone from the list (merged, closed), is no news any more.
      newer = newer.filter(function(j) { var o = openPrs.find(function(x) { return x.url === j.url }); return j.kind !== "prconf" || (!o && !openKnown) || (!!o && o.conflict === true) })
      if (newer.length) p.pr = { jobs: newer, at: p.pr.at }; else delete p.pr
    }
    // Linear's news too (1.80.0): what waited over an hour is only in the trail by the clock.
    if (p.linear) {
      var lin = p.linear.jobs.filter(function(j) { return !tooOldForCard(j, now) })
      if (lin.length) p.linear = { jobs: lin, at: p.linear.at }; else delete p.linear
    }
    pending = p
    if (calendar && !shown) { if (p.start || p.done || p.note || p.urgent) later(1000); return }
    var screen = dropScreen()
    // An urgent notification goes through Ne ometaj and before all that waits (5A).
    // A question of an agent goes through it too and over even that (Damir, 14.12.2026.); the urgent one comes back
    // after it. Only a screen recording holds it.
    var again = !!p.note && p.note.jobs.every(waitsAgain)  // only sticky ones that had their turn: after all the rest
    var k = !filming && p.alert ? "alert" : p.urgent ? "urgent" : quiet ? "" : p.sum ? "sum" : p.note && !again ? "note" : p.limit ? "limit" : p.pr ? "pr" : p.linear ? "linear" : p.start && screen === "" && !nudged.running ? "start" : ""
    var drops = !!p.done || (!!p.start && screen !== "")
    if (!k && again && !quiet && !drops && !dropping) {
      if (nudged.running) later(300); else k = "note"
    }
    if (p.done && !shown && screen === "") { nudge(p.done.jobs); delete p.done; pending = p }  // no drop: a mark in the capsule
    else if ((p.done || p.start) && !shown && !k && screen !== "") {
      // The drop comes once nothing is open over the capsule, nothing waits to open, and the last one is home.
      var kind = p.done ? "done" : "start"
      if (dropping) {}  // onDroppingChanged pumps again
      else if (islands.instances.some(function(i) { return i.up })) later(300)
      else {
        var jobs = p[kind].jobs, nextJob = jobs[0]
        if (jobs.length > 1) p[kind] = { jobs: jobs.slice(1), at: now }
        else delete p[kind]
        pending = p
        if (nextJob) {
          drop(nextJob, kind, screen)
          if (kind === "done") { together(p, now); handOver(p); pending = p }
        }
      }
    }
    // An urgent card goes at once for a question, and waits first in its queue (noteBack).
    if (shown && !(shown.k === "urgent" && k === "alert")) {
      // Notifications of other apps wait for each other, one after the other (2A); an urgent one waits for the question.
      var age = now - since, higher = k !== "" && rank[k] >= rank[shown.k] && !(k === shown.k && isNoteKind(k))
          && !(k === "urgent" && shown.k === "alert") && !(k === "note" && again)
          // A notification's card (the screenshot's Uredi) is not taken away by a question: it waits for a click on the
          // card or for its end, and then comes (Damir, 15.12.2026.).
          && !(k === "alert" && shown.k === "note")
          // One that came back waits until Damir is done with what he opened over it.
          && !(k === "urgent" && byHand.indexOf(shown.k) >= 0 && p.urgent.jobs.some(function(g) { return g.back }))
      var until = sticky && (k || drops) ? noteTime(shown.jobs[0]) : hold
      if (k === "alert" && shown.k === "note") until = Math.min(until, noteCap)
      if (!(k && (age >= until || (higher && age >= 2500)))) {
        if (age < until) { later(higher && age < 2500 ? 2500 - age : until - age); return }
        var was = shown.k
        if (lineCard && !Style.reduceMotion) cardLeft = 0  // its time is up: it goes with an empty line
        flyAway()
        if (sticky && p.start) p.start = { jobs: p.start.jobs, at: now }
        shown = null
        if (was === "alert" || was === "sum") notify()
        return
      }
      if (shown.k === "alert" && k !== "alert") notify()
    }
    if (!k) return
    var next = takeQueued(p, k)
    if (k === "linear") next = linearAllJobs(next)
    pending = p
    open(k, next)
  }
  function open(k, jobs, screenName) {
    endFlight(false)
    if (k !== "list") { looking = false; lookJob = null }
    if (k === "all") { tell("poke"); if (!demo && news.running) news.write("poke\n"); noteBox.prune() }
    if (!shown) at = screenName || (Hyprland.focusedMonitor || Quickshell.screens[0] || { name: "" }).name
    since = Date.now()
    soft = byHand.indexOf(k) < 0
    // The answers that were open belong to the card before: only a card with that question keeps them.
    if (soft && !jobs.some(function(j) { return j.key === replyKey })) replyKey = ""
    setEnded(k, jobs)
    if (k === "alert") carded(jobs)
    cardLeft = leftFrom = 1
    leftAt = 0
    cardIsWhole = false
    pausedAt = held ? since : 0
    hold = jobs.some(function(j) { return j.critical }) ? holdMs.alert : k === "note" ? noteHold(jobs[0]) : holdMs[k] + (jobs.length > 1 ? 1000 : 0)
    shown = { k: k, jobs: jobs }
    // A sticky one's hold is a day: with something already waiting, pump() looks at once how long it really stays.
    later(k === "note" && N.isSticky(jobs[0]) ? 0 : hold)
    popAnswers()
  }

  // A question with offered answers pops up with them as buttons, and stays long enough to be read
  // (Damir, 7.12.2026.). Once for each; what he closes does not come back expanded.
  property string poppedKey: ""
  readonly property int popMs: 30000
  onWaitChanged: { countQuestions(); trackAsks(); popAnswers(); pruneDrafts() }
  // A question that was not waiting before: the light around the pill pulses for it.
  property int questions: 0
  property var questionIds: ({})
  readonly property bool questionWaits: Object.keys(questionIds).length > 0
  readonly property var glowShown: ({})  // what the pill of each screen has shown already (PillGlow.qml)
  // Grows with each new error: the pill of each screen shakes once for it (BarWidget.qml, 1.102.0). It goes by the event and not by
  // `wait`, so that old errors do not shake after a restart. One that comes while a card of an error is up does not count.
  property int errorsCame: 0
  readonly property var shookShown: ({})  // what each screen has seen already
  function countError(events) {
    var error = function(j) { return !!j && j.kind === "error" }
    if (events.some(function(e) { return e.k === "alert" && error(e.job) }) && !(shown && shown.k === "alert" && shown.jobs.some(error))) errorsCame++
  }
  function askId(j) { return [j.key, j.perm ? j.perm.id : j.to || j.ask || ""].join(" ") }
  function countQuestions() {
    var now = {}, fresh = false
    wait.forEach(function(j) {
      if (j.kind === "error") return
      var id = askId(j)
      now[id] = true
      if (!questionIds[id]) fresh = true
    })
    questionIds = now
    if (fresh) questions++
  }

  // ---- 1.123.0: what an agent asks while Damir looks at its own window gets no card, only the pill (PillCall.qml). The card
  // comes once, when he goes to another program and it still waits.

  // askId -> { s: "seen" (its card may still come), "held" (kept off the card) or "card" (had one); at, again: the one repeat }
  property var askState: ({})
  function askOf(j) { return askState[askId(j)] || ({}) }
  function setAsk(j, state) {
    var next = Object.assign({}, askState)
    next[askId(j)] = Object.assign({ until: askOf(j).until }, state)
    askState = next
  }
  function heldNow() { return wait.filter(function(j) { return root.askOf(j).s === "held" }) }
  readonly property var heldJobs: heldNow()
  readonly property bool holding: heldJobs.length > 0
  readonly property color heldTone: holding && heldJobs.every(function(j) { return j.kind === "error" }) ? Theme.urgent : attention
  // A question that is not held keeps the light of the pill as it always was (PillGlow.qml).
  readonly property bool loudAsk: wait.some(function(j) { return j.kind !== "error" && root.askOf(j).s !== "held" })
  property int calls: 0  // grows each time the pill has to call: a new held one, and its one repeat
  property int repeatMs: 30000
  property int settleMs: 800  // a window the focus only passes over is not "another program"
  // A question that only a notification tells of (watch.py has none waiting) calls once: no rim, dot or repeat, as nothing says
  // when it is answered. Whichever of the two comes second does not call again.
  property int pings: 0
  property double pingAt: 0
  // A notification and a question of one app this close are the same one. Their words do not tell, so it is short: a later
  // question that watch.py tells of always calls.
  property int nearMs: 5000
  readonly property var pinged: ({})        // app -> when its notification called
  readonly property var called: ({})        // app -> when its held question called
  function callFor(j) {
    var now = Date.now(), told = now - (pinged[j.app] || 0) < nearMs
    delete pinged[j.app]
    called[j.app] = now
    if (!told) calls++
  }
  function noteCall(note) {
    if (!N.needsDamir(note)) return
    var app = N.program(frontId), now = Date.now()  // a silent one is of the program in front
    if (heldNow().some(function(j) { return j.app === app }) || now - (called[app] || 0) < nearMs || now - (pinged[app] || 0) < nearMs) return
    pinged[app] = now
    pingAt = now
    pings++
  }
  // What it was before its words came (watch.py sees "waiting" before ask.py's file): the same question. A permission
  // changes its key too. Only a bare one that has just come and had no words before it (`until`) hands its state on:
  // anything else is a new question, and in doubt it calls.
  readonly property var worded: ({})  // bare id -> a question with words was seen for it
  function bareId(j) { return (j.perm ? j.key.slice(0, j.key.length - j.perm.id.length - 1) : j.key) + " " }
  function trackAsks() {
    var next = {}
    wait.forEach(function(j) {
      var id = askId(j), bare = bareId(j), now = Date.now(), was = askState[id]
      if (!was && id !== bare && askState[bare] && askState[bare].until > now) was = Object.assign({}, askState[bare], { until: 0 })
      if (was) next[id] = was
      else {
        next[id] = away(j) ? { s: "seen" } : { s: "held", at: now }
        if (id === bare && !worded[bare]) next[id].until = now + nearMs
        if (next[id].s === "held") callFor(j)
      }
      if (id !== bare) worded[bare] = true
    })
    // While watch.py is away the list is empty: what was held is not forgotten.
    askState = snapped ? next : Object.assign({}, askState, next)
    armRepeat()
  }
  function holdAsk(j) {
    var s = askOf(j).s
    if (s === "held" || s === "card") return
    setAsk(j, { s: "held", at: Date.now() })
    callFor(j)
    armRepeat()
  }
  function armRepeat() {
    // Not heldJobs: this runs from the handlers of `wait`, maybe before its binding.
    var due = heldNow().filter(function(j) { return !root.askOf(j).again }).map(function(j) { return root.askOf(j).at + root.repeatMs })
    if (!due.length) { repeatAsk.stop(); return }
    repeatAsk.interval = Math.max(20, Math.min.apply(null, due) - Date.now())
    repeatAsk.restart()
  }
  Timer {
    id: repeatAsk
    onTriggered: {
      var now = Date.now(), due = false
      root.heldJobs.forEach(function(j) {
        var a = root.askOf(j)
        if (a.again || now < a.at + root.repeatMs - 10) return
        root.setAsk(j, Object.assign({}, a, { again: true }))
        due = true
      })
      if (due) root.calls++
      root.armRepeat()
    }
  }
  // The card of what was held, once the focus has settled elsewhere. It stays held until the card really opens (open()).
  Timer { id: focusSettle; interval: root.settleMs; onTriggered: root.releaseAsks() }
  onFrontAppChanged: if (holding) focusSettle.restart()
  onFrontPidChanged: if (holding) focusSettle.restart()
  function releaseAsks() {
    if (locked) return
    var queued = pending.alert ? pending.alert.jobs.map(function(a) { return a.key }) : []
    var jobs = heldJobs.filter(function(j) { return root.away(j) && queued.indexOf(j.key) < 0 })
    if (!jobs.length) return
    var p = Object.assign({}, pending)
    add(p, "alert", jobs, Date.now())
    pending = p
    pump()
  }
  // Held ones that stood on the card of another agent (Island.qml): seen, no card of their own.
  function sawAsks(jobs) {
    var held = heldNow().filter(function(w) { return jobs.some(function(a) { return a.key === w.key }) })
    if (!held.length) return
    carded(held)
    if (!pending.alert) return
    var p = Object.assign({}, pending), left = p.alert.jobs.filter(function(a) { return !held.some(function(h) { return h.key === a.key }) })
    if (left.length) p.alert = { jobs: left, at: p.alert.at }; else delete p.alert
    pending = p
  }
  // A card for them is open: each had it, and notify() does not bring it once more for one that was held.
  function carded(jobs) {
    var t = Object.assign({}, told)
    // As they wait now: a queued one may be from an older reading, with another way to answer.
    wait.filter(function(w) { return jobs.some(function(a) { return a.key === w.key }) }).forEach(function(j) {
      if (root.askOf(j).s === "held") t[j.key] = true
      root.setAsk(j, { s: "card" })
    })
    told = t
  }
  function popAnswers() {
    if (!shown || shown.k !== "alert" || typingKey !== "" || replyKey !== "") return
    var mine = shown.jobs.map(function(j) { return j.key })
    var hidden = grouped()
    var job = wait.slice().reverse().find(function(j) { return !!j.to && !j.perm && (j.options || []).length > 0 && mine.indexOf(j.key) >= 0 && hidden.indexOf(j) < 0 })
    if (!job || job.key === poppedKey) return
    poppedKey = job.key
    startReply(job)
    moved()
    hold = Math.max(hold, Date.now() - since + popMs)
    later(hold - (Date.now() - since))
  }

  // ---- permissions of Claude (ask.py; otok 1.61.0): the island allows what its card shows whole, as it is, or what is only too long for it; the rest it can refuse

  readonly property var permOptions: ["Dozvoli", "Odbij"]
  Code { id: permProbe; visible: false; width: Style.space(300) }  // as wide as the card's code block at its narrowest
  // Whether the card shows all of it: ask.py said it fits, and here it takes no more lines than it may.
  function permOk(j) {
    if (!j.perm) return true
    if (!j.to || j.perm.fits !== true || (j.options || []).join("|") !== permOptions.join("|")) return false
    // Python cut the rows; here none may wrap again, at the narrowest, or what is seen is not what is allowed.
    var rows = j.perm.rows, diff = j.perm.diff === undefined ? [] : j.perm.diff
    if (!Array.isArray(rows) || rows.length < 1 || !Array.isArray(diff)) return false
    // A change of a file is its path and the rows of the change together, and nothing else carries a change; a new file only has rows that come.
    if (j.perm.kind === "write" && diff.some(function(r) { return !r || r.k !== "+" })) return false
    if ((j.perm.kind === "edit" || j.perm.kind === "write") !== (diff.length > 0) || rows.length + diff.length > j.perm.limit) return false
    var drawn = diff.map(permRow)
    if (drawn.indexOf(null) >= 0) return false
    permProbe.text = rows.concat(drawn).join("\n")
    return permProbe.text.trim() !== "" && permProbe.lineCount === rows.length + drawn.length
  }
  // Control, line-breaking, invisible and direction characters: a row is one line of what can be seen.
  readonly property var permHidden: /[\u0000-\u001f\u007f-\u009f\u00ad\u061c\u180e\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff\ufff9-\ufffb]/
  readonly property var permSigns: ({ "-": "−", "+": "+", " ": " ", "…": "⋯" })
  // A row of a change as it is drawn: its sign in the first column, a space, then its text; null for what is not exactly that.
  function permRow(r) {
    if (!r || typeof r !== "object" || Object.keys(r).sort().join() !== "k,t" || typeof r.k !== "string" || typeof r.t !== "string") return null
    return !permSigns.hasOwnProperty(r.k) || permHidden.test(r.t) ? null : permSigns[r.k] + " " + r.t
  }
  // Too long for the card, and nothing else is wrong with it: it can be allowed too, the card says it is only a start (Damir, 17.12.2026.).
  function permLong(j) {
    return !!j.perm && !!j.to && j.perm.fits === false && j.perm.why === "long" && (j.options || []).join("|") === permOptions.join("|")
        && String(j.perm.text || "").trim() !== "" && String(j.perm.lines || "") !== ""
  }
  function permAllowed(j) { return permOk(j) || permLong(j) }
  // What cannot be shown as it is can only be refused here, or opened in Claude.
  function vetPerm(j) {
    if (!j.perm || !j.to || permAllowed(j) || (j.perm.fits === false && (j.options || []).join("|") === permOptions[1])) return j
    return Object.assign({}, j, { perm: Object.assign({}, j.perm, { fits: false }), options: [permOptions[1]], notes: [], best: -1, ask: j.perm.long })
  }
  // Its buttons are on the card at once, so they wait a moment after they come: a click on its way to something else
  // (or the second of two) does not answer. Not shown, no click.
  property var permSeen: ({})  // key -> since when its buttons are on screen
  function permShown(key) { permSeen[key] = Date.now() }
  function permReady(job) { return !!permSeen[job.key] && Date.now() - Math.max(permSeen[job.key], replyAt) >= 700 }

  // ---- beside the clock (otok 1.61.0): enabling the plugin again puts it behind the weather, away from the clock

  property bool clockTried: false
  // Once for each start, a few seconds after it (the bar needs them to settle): where the layout says the island is
  // not right behind the clock, `omarchy bar move` puts it there. Never again, whatever came of it; shell.json is only read.
  function besideClock(text) {
    if (clockTried || demo) return
    clockTried = true
    var section = Bar.clockMove(text)
    if (section !== "") Quickshell.execDetached(["omarchy-bar", "move", "damir.otok", "--section", section, "--after", "omarchy.clock"])
  }
  property bool clockWaited: false
  Timer { interval: 4000; running: !root.demo; onTriggered: { root.clockWaited = true; barConfig.reload() } }
  FileView {
    id: barConfig
    path: Quickshell.env("HOME") + "/.config/omarchy/shell.json"
    preload: true  // reload() after the wait loads it again; the first reading, at start, is not used
    printErrors: false
    onLoaded: if (root.clockWaited) root.besideClock(text())
  }

  // ---- the muted microphone stays on the capsule (1.110.0): a red circle on its corner (BarWidget.qml)

  readonly property bool micMuted: micWatch.muted
  MicWatch { id: micWatch; run: Quickshell.env("XDG_RUNTIME_DIR") }
  // LHub writes the file just before it sends the notification: its card gets that moment to come first.
  property bool micSettled: false
  onMicMutedChanged: { micSettled = false; if (micMuted) micSettle.restart(); else micSettle.stop() }
  Timer { id: micSettle; interval: 400; onTriggered: root.micSettled = true }
  property var micIslands: []  // those that draw the microphone's card, also while it goes back into the capsule
  function micDrawn(island, on) { micIslands = micIslands.filter(function(i) { return i !== island }).concat(on ? [island] : []) }
  // The card is on the screen, or about to be: the circle waits until it is back in the capsule.
  readonly property bool micCarded: micIslands.length > 0
      || (isNote && shown.jobs[0].notes.some(function(n) { return !!n.mic }))
      || (!shown && !calendar && !covered && !!pending.note && pending.note.jobs.some(function(g) { return g.notes.some(function(n) { return !!n.mic }) }))
  readonly property bool micBadge: micMuted && micSettled && !micCarded

  // ---- later, pinned, all read (Damir, 6.12.2026.)

  // "Za 10 min": a question leaves the island and the bar, then comes back as new.
  readonly property int snoozeMs: 10 * 60000
  property var rawWait: []
  property var snoozed: ({})  // key -> when it comes back
  function applyWait() {
    var t = Date.now(), s = snoozed
    var kept = rawWait.filter(function(j) { return !(s[j.key] > t) }).map(vetPerm)
    // A permission is at the end, where everything reads the newest first: the first one in the card, the overview and the pill.
    root.wait = kept.filter(function(j) { return !j.perm }).concat(kept.filter(function(j) { return !!j.perm }))
    if (olderOpen && !grouped(t).length) olderOpen = false
    if (typingKey !== "" && typingKey !== "jot" && typingKey !== "search" && typingKey !== "timer" && typingKey !== "settings" && !ofDone(typingKey) && !root.wait.some(function(j) { return j.key === root.typingKey })) stopTyping()
    if (replyKey !== "" && !root.wait.some(function(j) { return j.key === root.replyKey })) replyKey = ""
    for (var seen in permSeen) if (!root.wait.some(function(j) { return j.key === seen })) delete permSeen[seen]
    closeEmpty()
    var next = 0
    for (var k in s) if (s[k] > t && (!next || s[k] < next)) next = s[k]
    if (next) { wake.interval = Math.max(1000, next - t + 50); wake.restart() }
  }
  Timer {
    id: wake
    onTriggered: {
      var t = Date.now(), s = Object.assign({}, root.snoozed), back = []
      for (var k in s) if (s[k] <= t) { delete s[k]; back.push(k) }
      root.snoozed = s
      root.applyWait()
      var jobs = root.wait.filter(function(j) { return back.indexOf(j.key) >= 0 })
      if (!jobs.length) return
      var t2 = Object.assign({}, root.told)
      jobs.forEach(function(j) { delete t2[j.key] })
      root.told = t2
      var p = Object.assign({}, root.pending)
      root.add(p, "alert", jobs, t)
      root.pending = p
      root.pump()
    }
  }
  function snooze(job) {
    var s = Object.assign({}, snoozed)
    s[job.key] = Date.now() + snoozeMs
    // At most 50 waiting, so no more to remember.
    var keys = Object.keys(s)
    if (keys.length > 60) keys.sort(function(a, b) { return s[a] - s[b] }).slice(0, keys.length - 60).forEach(function(k) { delete s[k] })
    snoozed = s
    applyWait()
  }
  // ---- older questions in one row (otok 1.62.0): only a view; wait, the numbers, the sound and the notifications stay as they are

  readonly property int olderMs: 60 * 60000
  property bool olderOpen: false  // "Pokaži": each of them has its own row again
  property var olderKeys: []  // who was in the group when it was opened: an answer opened in it does not take it apart
  // While an answer is open the group is as it was: no new one forms, no one joins (the rows above it would move).
  property var groupFrozen: null
  onReplyKeyChanged: { groupFrozen = null; if (replyKey !== "") groupFrozen = grouped().map(function(j) { return j.key }) }
  onOlderOpenChanged: { olderKeys = []; if (olderOpen) olderKeys = grouped().map(function(j) { return j.key }) }
  // What Damir has open, writes in, sends or looks at is never taken into a group in the middle of it.
  function inHand(j) {
    return j.key === replyKey || j.key === typingKey || !!replies[j.key] || (!!peekJob && peekJob.key === j.key) || (looking && !!lookJob && lookJob.key === j.key)
  }
  // Questions (not errors, not permissions) that wait more than an hour, when there are two or more of them and something fresher waits.
  // Newest first, like wait.
  function grouped(at) {
    var t = at || Date.now()
    var old = wait.slice().reverse().filter(function(j) { return j.kind === "need" && !j.perm && t - j.since > olderMs && (!inHand(j) || (olderOpen && olderKeys.indexOf(j.key) >= 0)) })
    if (groupFrozen) old = old.filter(function(j) { return groupFrozen.indexOf(j.key) >= 0 })
    if (old.length < 2) return []
    var newest = Math.max.apply(null, old.map(function(j) { return j.since }))
    return wait.some(function(j) { return old.indexOf(j) < 0 && j.since > newest }) ? old : []
  }
  // The rows of what waits, newest first, a permission first: each with its job; the older questions in one row at the end, with `group`.
  // `extra` is what the row of the card (big) or the overview is given besides.
  function askRows(extra, at) {
    var old = grouped(at)
    var rows = wait.slice().reverse().filter(function(j) { return old.indexOf(j) < 0 }).map(function(j) { return Object.assign({ kind: j.kind, jobs: [j] }, extra) })
    if (!old.length) return rows
    rows.push(Object.assign({ kind: "need", jobs: old, group: true }, extra))
    return olderOpen ? rows.concat(old.map(function(j) { return Object.assign({ kind: j.kind, jobs: [j] }, extra) })) : rows
  }
  function olderTitle(jobs) { return jobs.length + " " + plural(jobs.length, "starije pitanje", "starija pitanja", "starijih pitanja") }
  // "najstarije prije 3 h": whole hours (days from 24), so that the line stays short beside its button.
  function olderLine(jobs, at) {
    var first = Math.min.apply(null, jobs.map(function(j) { return j.since }))
    var h = Math.floor(Math.max(0, (at || Date.now()) - first) / 3600000)
    return names(jobs) + " · najstarije prije " + (h < 24 ? h + " h" : Math.floor(h / 24) + " d")
  }
  // One face for each tool, so that a group does not draw the same icon over itself.
  function toolFaces(jobs) {
    var seen = {}
    return jobs.filter(function(j) { var t = tool(j); return seen[t] ? false : (seen[t] = true) }).slice(0, 3)
  }

  // Clears every question and error at once; the list stays open on who works.
  function settleAll() {
    var all = wait.slice()
    if (!demo) { unsent = unsent.concat(all.map(function(j) { return j.key })); sendSeen() }
    rawWait = rawWait.filter(function(j) { return !all.some(function(a) { return a.key === j.key }) })
    applyWait()
    prs.filter(function(p) { return p.kind === "prfail" }).forEach(seenPr)
  }
  // One job stays in the small island with its time, until it ends or is unpinned.
  property string pinKey: ""
  readonly property var pinned: pinKey === "" ? null : (busy.find(function(j) { return j.key === root.pinKey }) || null)
  onPinnedChanged: if (!pinned && pinKey !== "") Qt.callLater(unpinGone)
  function unpinGone() { if (!active.some(function(j) { return j.key === root.pinKey })) pinKey = "" }
  function pin(job) { pinKey = pinKey === job.key ? "" : job.key }

  // ---- answers from the island (Damir, 6.12.2026.)

  // A bot's card, or a question of Claude: an offered answer, or a few words typed here,
  // go to its Orca chat as if Damir wrote them there, on to its T3 Code thread, or to Claude (ask.py).
  property var replies: ({})     // key -> "sending", "sent" for a moment, or why it was not sent
  property var picks: ({})       // key -> the answer that goes
  property string typingKey: ""  // the row with the text field open; the island keeps the keyboard meanwhile
  function setReply(key, v) { var r = Object.assign({}, replies); if (v) r[key] = v; else delete r[key]; replies = r; if (!v) delete picks[key] }
  // First only what it is about; the answers come when Damir asks for them (Damir, 6.12.2026.).
  property string replyKey: ""
  property double replyAt: 0
  // A card that came or moved by itself: a click meant for what was there before does not answer.
  property double movedAt: 0
  function moved() { movedAt = Date.now() }
  function click(job, text) {
    if (Date.now() - movedAt <= 1200 || (job.perm && !permReady(job))) return
    if (qsOf(job)) choose(job, text); else answer(job, text)
  }
  function startReply(job) {
    if (!job.to) { openJob(job); return }
    if (typingKey !== job.key) stopTyping()  // the field of another question
    replyAt = Date.now()
    replyKey = job.key
    if (keys) idle.restart()
    if (!(job.options || []).length) startTyping(job)
  }
  function startTyping(job) { if (job.perm) return; typingKey = job.key; typed = ""; idle.restart() }  // a permission has no words of his own
  property bool keyed: false  // the field has the keyboard (for trying it out)
  // What is in the field: an empty one is given up when the mouse leaves the island.
  property string typed: ""
  onTypedChanged: if (typingKey !== "") idle.restart()
  Timer { id: idle; interval: root.keys ? 60000 : 30000; onTriggered: root.giveUp() }
  Timer { id: leftField; interval: 2500; onTriggered: if (!root.held && (root.typingKey === "" || root.typed.trim() === "")) root.giveUp() }
  // On a notification's card Esc only gives the keyboard back; the card goes on as before.
  function giveUp() { if (keys && isNote) { keys = false; later(0) } else if (keys) close(); else stopTyping() }
  // Esc in a field, the same in both: words are given up first, an empty field closes the island.
  function leaveField(text) { if (keys || String(text).trim() === "") close(); else stopTyping() }
  function stopTyping() {
    if (keys) idle.restart(); else idle.stop()
    leftField.stop()
    if (typingKey === "") return
    // With no offered answers to go back to, the question shows "Odgovori" again. The field of the settings is no question's.
    if (typingKey !== "settings" && !wait.some(function(j) { return j.key === root.typingKey && (j.options || []).length })) replyKey = ""
    typingKey = ""
    hold = Math.max(looking || (shown && shown.k === "all") ? 0 : hold, Date.now() - since + 1500)
    later(0)
  }
  function answer(job, text, shown) {
    if (qsOf(job) && shown === undefined) return  // the answers of several questions go only through send()
    if (job.perm && (permOptions.indexOf(text) < 0 || (job.options || []).indexOf(text) < 0 || (text === permOptions[0] && !permAllowed(job)))) return
    text = String(text || "").trim()
    if (!job.to || !text || ["sending", "sent"].indexOf(replies[job.key]) >= 0) return
    var p = Object.assign({}, picks); p[job.key] = shown === undefined ? text : shown; picks = p
    setReply(job.key, "sending")
    if (demo) { demoSend.job = job; demoSend.restart(); return }
    var msg = job.about ? "Odgovor na " + job.about + "\n\n" + text : text
    p = sender.createObject(root, { job: job })
    p.command = ["bash", script("reply.sh"), job.to, msg]
    p.running = true
  }
  function sent(job, result) {
    if (result === "ok") {
      var asks = !ofDone(job.key)
      setReply(job.key, asks ? "sent" : "")
      if (ofDone(job.key)) talked = job.key
      if (typingKey === job.key) stopTyping()
      if (talked === job.key) return
      after.createObject(root, { job: job })
    } else {
      setReply(job.key, String(result || "").replace(/^error: ?/, "") || "nije poslano")
    }
  }
  // Damir sees which answer went; then the question goes, and its row keeps that look on the way out.
  Component {
    id: after
    Timer {
      property var job: null
      property bool settled: false
      interval: settled ? 1000 : 650
      running: true
      repeat: true
      onTriggered: {
        if (settled) { root.setReply(job.key, ""); destroy(); return }
        settled = true
        root.settle(job, false)
        if (root.keys && root.typingKey === "" && root.replyKey === "") root.nextAsk()  // not from under another answer
      }
    }
  }
  Component {
    id: sender
    Process {
      id: proc
      property var job: null
      property string result: ""
      stdout: SplitParser { onRead: function(line) { proc.result = line } }
      onExited: { root.sent(proc.job, proc.result); proc.destroy() }
    }
  }
  Timer { id: demoSend; property var job: null; interval: 700; onTriggered: root.sent(job, "ok") }

  // ---- quick notes into ~/Work/inbox.md (inbox.py; Brza bilješka, Damir, 14.12.2026.)

  property var jots: []  // the newest open ones: [{id, text, at}]
  function startField(key) { if (typingKey !== key) { stopTyping(); typingKey = key; typed = ""; idle.restart() } }
  function startJot() { startField("jot") }
  function startTimerField() { startField("timer") }
  function startSearch() { startField("search") }
  // 1.103.0: the settings take the place of the content of the overview (Settings.qml). Meanwhile the island keeps the
  // keyboard, so Esc, the numbers and the arrows work also when the gear was clicked with the mouse.
  property bool settingsOpen: false
  function toggleSettings() {
    if (settingsOpen) { closeSettings(); return }
    if (!shown || shown.k !== "all") return
    settingsOpen = true
    startField("settings")
  }
  function closeSettings() {
    settingsOpen = false
    if (typingKey === "settings") stopTyping()
  }
  // True when the key was one of the settings'.
  function settingsKey(e) {
    var ctrlComma = e.key === Qt.Key_Comma && (e.modifiers & Qt.ControlModifier)
    if (!settingsOpen) {
      if (!ctrlComma || !shown || shown.k !== "all") return false
      toggleSettings()
      return true
    }
    var names = Theme.all.map(function(t) { return t.name })
    var at = names.indexOf(themeName), n = "123456789".indexOf(e.text)
    if (e.key === Qt.Key_Escape || e.key === Qt.Key_Return || e.key === Qt.Key_Enter || ctrlComma) closeSettings()
    else if (e.text !== "" && n >= 0 && n < names.length) setTheme(names[n])
    else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) setTheme(names[(at + names.length - 1) % names.length])
    else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) setTheme(names[(at + 1) % names.length])
    else return false
    return true
  }
  function jot(text) {
    text = String(text || "").trim()
    if (!text) return
    if (demo) { jots = [{ id: "demo " + text, text: text, at: Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm") }].concat(jots).slice(0, 5); return }
    inbox(["add", text])
  }
  function tick(note) {
    if (!note) return
    var i = jots.indexOf(note)
    if (i < 0) i = jots.findIndex(function(n) { return n.id === note.id })
    if (i >= 0) jots = jots.slice(0, i).concat(jots.slice(i + 1))  // at once, only that one; the file follows
    if (!demo) inbox(["done", note.id])
  }
  function readJots() { if (!demo) inbox(["list"]) }
  // Answers can come in another order than the calls went: only one newer than what is shown counts.
  property int inboxCalls: 0
  property int inboxShown: 0
  // Notes that could not be written (inbox.py ends with 1), oldest first. The overview puts the first into its field, but it
  // stays here until Damir sends it again (it leaves, and comes back if the write fails again) or empties the field himself
  // (jotDrop); time running out, closing and another card do not take it.
  property var jotLost: []
  function jotDrop() { jotLost = jotLost.slice(1) }
  function inbox(args) { var p = inboxRun.createObject(root, { seq: ++inboxCalls, words: args[0] === "add" ? args.slice(1).join(" ") : "" }); p.command = ["python3", "-I", script("inbox.py")].concat(args); p.running = true }
  Component {
    id: inboxRun
    Process {
      id: run
      property int seq: 0
      property string words: ""
      stdout: SplitParser {
        onRead: function(line) {
          try {
            if (root.demo || run.seq < root.inboxShown) return
            root.inboxShown = run.seq
            root.jots = JSON.parse(line).slice(0, 5)
          } catch (e) { console.warn("damir.otok:", e) }
        }
      }
      stderr: SplitParser { onRead: function(line) { console.warn("damir.otok:", line) } }
      onExited: function(code) {
        if (code !== 0 && run.words !== "") root.jotLost = root.jotLost.concat([run.words])
        run.destroy()
      }
    }
  }
  onBrowsingChanged: if (browsing) readJots()

  // ---- the conversation goes on from the card of what is done (Damir, 7.12.2026.)

  // Only Orca's chats and the threads of T3 Code take a message; a worker has no chat of its own.
  // The thread of "<environment>/<thread>", or "": one started by `t3 thread start` has "mcp:" before its id.
  function t3Thread(chat) {
    var m = String(chat || "").match(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\/((?:mcp:)?[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12})$/)
    return m ? m[1] : ""
  }
  function canTalk(job) {
    if (job.app === "t3") return t3Thread(job.chat) !== ""
    return job.app === "orca" && /^(bot|own):/.test(job.key) && /^[0-9a-fA-F-]{36}$/.test(job.chat || "")
  }
  function talk(job) { return Object.assign({}, job, { key: "done:" + job.key, to: job.app === "t3" ? "t3:" + t3Thread(job.chat) : job.chat, options: [], about: "" }) }
  function ofDone(key) { return key.indexOf("done:") === 0 }
  property string talked: ""  // its message went


  // ---- several questions, or several answers to one (otok 1.65.0): what is ticked lives here, per question, until it is sent or its question goes;
  // never in a file, so it neither goes to Claude by itself nor survives a restart of the shell.

  readonly property int ownMax: 2000  // characters of his own words to one question (ask.py takes no more)
  property var drafts: ({})  // key -> { id: where it goes, step, sel: [[answers] for each question], own: [his words for each question], review }
  function qsOf(job) { var s = job && job.to && job.qs; return s && s.length > 0 ? s : null }
  function blank(job) { return { id: job.to, step: 0, sel: job.qs.map(function() { return [] }), own: job.qs.map(function() { return "" }), review: false } }
  function draftOf(job) { var d = drafts[job.key]; return d && d.id === job.to ? d : blank(job) }
  function setDraft(job, d) { var n = Object.assign({}, drafts); n[job.key] = d; drafts = n }
  function pruneDrafts() {
    var gone = Object.keys(drafts).filter(function(k) { return !wait.some(function(j) { return j.key === k && j.to === drafts[k].id }) })
    if (!gone.length) return
    var n = Object.assign({}, drafts); gone.forEach(function(k) { delete n[k] }); drafts = n
  }
  // What the card of a question with several answers or questions shows now; null for an ordinary one.
  // The answers to question i: what is ticked, then his own words when they are not one of the offered ones.
  function answersOf(job, i) {
    var d = draftOf(job), own = d.own[i], l = d.sel[i].slice()
    if (own !== "" && l.indexOf(own) < 0) l.push(own)
    return l
  }
  function view(job) {
    var s = qsOf(job)
    if (!s) return null
    var d = draftOf(job), n = s.length, last = d.step >= n - 1
    var l = d.review ? [] : answersOf(job, d.step)
    return { step: d.step, count: n, review: d.review, q: s[d.step], own: d.own[d.step] || "", can: d.review || l.length > 0, last: last,
             back: d.review || d.step > 0, label: d.review || (last && n === 1) ? "Pošalji" : "Dalje",
             rows: d.review ? s.map(function(q, i) { return { ask: q.ask, text: answersOf(job, i).join(", ") } }) : [] }
  }
  // A click or key meant for the question before does not answer the one that comes now (the answers under it moved).
  function stepped() { moved(); replyAt = Date.now() }
  // Enter on the keyboard: "Dalje" or "Pošalji" of the question that has the keys (not right after it came, like the numbers).
  function enterKey() { if (asked && typingKey === "" && Date.now() - replyAt >= 400) forward(asked) }
  function ticked(job, label) { var d = draftOf(job); return (d.sel[d.step] || []).indexOf(label) >= 0 }
  // A click or a number on an offered answer: it ticks (several answers), or it is the answer and goes on (one).
  function choose(job, label) {
    var v = view(job)
    if (!v || v.review || ["sending", "sent"].indexOf(replies[job.key]) >= 0) return
    var d = JSON.parse(JSON.stringify(draftOf(job)))
    if (v.own !== "" && label === v.own) { d.own[d.step] = ""; setDraft(job, d); return }  // his own words, taken back
    if (v.q.options.indexOf(label) < 0) return
    var i = d.step, at = d.sel[i].indexOf(label)
    if (v.q.multi) { if (at >= 0) d.sel[i].splice(at, 1); else d.sel[i].push(label); setDraft(job, d); return }
    d.sel[i] = [label]; d.own[i] = ""
    setDraft(job, d)
    forward(job)
  }
  // "Dalje" or "Pošalji" (and Enter): the next question, the review, or off it goes.
  function forward(job) {
    var v = view(job)
    if (!v || !v.can || ["sending", "sent"].indexOf(replies[job.key]) >= 0) return
    if (v.review || (v.last && v.count === 1)) { send(job); return }
    var d = JSON.parse(JSON.stringify(draftOf(job)))
    if (v.last) d.review = true; else d.step++
    setDraft(job, d)
    stepped()
  }
  function backward(job) {
    var v = view(job)
    if (!v || !v.back || ["sending", "sent"].indexOf(replies[job.key]) >= 0) return
    var d = JSON.parse(JSON.stringify(draftOf(job)))
    if (d.review) d.review = false; else d.step--
    setDraft(job, d)
    stepped()
  }
  // His own words for this question (Enter in the field): with several answers they join the ticked ones, with one they are the answer.
  function ownWords(job, text) {
    var v = view(job), t = String(text || "").trim()
    if (!v || v.review || t === "" || t.length > ownMax || ["sending", "sent"].indexOf(replies[job.key]) >= 0) return
    var d = JSON.parse(JSON.stringify(draftOf(job)))
    var at = v.q.options.indexOf(t)  // the same as an offered one is that one
    if (at >= 0) { if (!v.q.multi) d.sel[d.step] = []; if (d.sel[d.step].indexOf(t) < 0) d.sel[d.step].push(t); d.own[d.step] = "" }
    else { if (!v.q.multi) d.sel[d.step] = []; d.own[d.step] = t }
    setDraft(job, d)
    if (typingKey === job.key) stopTyping()
    if (!(v.last && v.count === 1)) forward(job)  // a lone question stays: more can be ticked, "Pošalji" sends
  }
  // What goes to ask.py: the answers of each question in a JSON ("" while one has none).
  function payload(job) {
    var s = qsOf(job)
    if (!s) return ""
    var all = s.map(function(q, i) { return answersOf(job, i) })
    return all.some(function(l) { return !l.length }) ? "" : JSON.stringify({ a: all })
  }
  function send(job) {
    var t = payload(job)
    if (t !== "") answer(job, t, JSON.parse(t).a.map(function(l) { return l.join(", ") }).join(" · "))
  }

  // ---- by keyboard: SUPER + P (Damir, 7.12.2026.)

  // It opens the overview with the keyboard on it: on the offered answers (1, 2, 3) of who asks, or else in the
  // field for a message. Esc or the same keys close it.
  property bool keys: false
  readonly property var asked: replyKey === "" ? null : (wait.find(function(j) { return j.key === root.replyKey }) || null)
  function toggleKeys() {
    if (keys) { close(); return }
    if (covered || calendar) return
    if (typingKey !== "") stopTyping()
    if (!shown || shown.k !== "all") toggleAll("")
    if (!shown) return
    keys = true
    idle.restart()
    nextAsk()
  }
  function nextAsk() {
    var j = askRows({}).slice(0, 2).filter(function(r) { return !r.group }).map(function(r) { return r.jobs[0] }).find(function(j) { return !!j.to })
    if (j) startReply(j)
  }
  // Number n of what the question offers; the one after the answers is for his own words.
  function pick(n) {
    if (keys && isNote) { noteKey(n); return }
    if (!asked || ["sending", "sent"].indexOf(replies[asked.key]) >= 0 || typingKey !== "" || Date.now() - replyAt < (asked.perm ? 700 : 400)) return  // not a key meant for the one before
    // A permission keeps its numbers, also when it can only be refused: 1 allows, 2 refuses, 3 opens Claude.
    var v = view(asked)
    if (v) { if (!v.review) { if (n <= v.q.options.length) choose(asked, v.q.options[n - 1]); else if (n === v.q.options.length + 1) startTyping(asked) } return }
    var o = asked.perm ? permOptions : asked.options || []
    if (n <= o.length) answer(asked, o[n - 1])
    else if (n === o.length + 1) { if (asked.perm) openJob(asked); else startTyping(asked) }
  }

  // ---- clicks

  function settle(job, openIt) {
    if (!demo) { unsent = unsent.concat([job.key]); sendSeen() }
    rawWait = rawWait.filter(function(j) { return j.key !== job.key })
    applyWait()
    if (openIt) { go(job); close() }
  }
  // Clicks made while watch.py is being restarted wait for it.
  property var unsent: []
  // While the screen is locked watch.py asks nobody; it goes on at once when the screen is open, and when the overview is.
  function tell(what) { if (!demo && watcher.running) watcher.write(what + "\n") }
  onLockedChanged: { if (!locked && holding) focusSettle.restart(); tell(locked ? "sleep" : "wake"); if (!demo && news.running) news.write(locked ? "sleep\n" : "wake\n") }
  function sendSeen() {
    if (!watcher.running) return
    unsent.forEach(function(k) { watcher.write("seen " + k + "\n") })
    unsent = []
  }
  // What a button that opens a job says: the app it opens (Claude's two are the same program to Damir).
  function openLabel(job, pr) {
    return pr ? "Otvori PR" : job.app === "claude" || job.app === "terminal" ? "Otvori Claude" : job.app === "t3" ? "Otvori T3 Code" : job.app === "amp" ? "Otvori nit" : "Otvori chat"
  }
  // What a click on a row opens: its chat, window or pull request.
  function openJob(job) {
    if (job.kind === "need" || job.kind === "error") settle(job, true)
    else if (/^(pr|main|karlo)/.test(String(job.kind || ""))) openPr(job)
    else if (isLinear(job)) openLinear(job)
    else { go(job); close() }
  }
  function miniClicked(button, screenName, there) {
    if (button === Qt.RightButton) toggleAll(screenName, there)
    else if (justDone) openDone()
    else toggleList(screenName, there)
  }
  // Opened by Damir: a list, the overview, or what is before the clock.
  readonly property var byHand: ["list", "all", "live", "trail"]
  readonly property bool browsing: !!shown && byHand.indexOf(shown.k) >= 0
  // While what he opened himself is up, a click beside it closes it, on every screen (1.113.0, Island.qml). Not what
  // the mouse only passes over, nor a card that comes by itself. Written words stay; the click is used up either way.
  readonly property bool catching: browsing && !looking
  function clickedBeside() { if (catching && (typingKey === "" || typed.trim() === "")) close() }
  // A right click there or on the clock: the overview, also when nobody works (Damir, 7.12.2026.).
  function toggleAll(screenName, there) {
    if (shown && shown.k === "all") { close(); return }
    if (covered || calendar) return
    if (typingKey !== "") stopTyping()
    openFor("all", screenName, there)
  }
  // A click on the small island: everything there is, and closed with the next one (Damir, 6.12.2026.).
  function listable() { return wait.length + busy.length > 0 || filming || timerEnd > 0 || musicListed() }
  function toggleList(screenName, there) {
    if (browsing && !looking && (shown.k !== "live" || !listable())) { close(); return }
    if (covered || calendar || typingKey !== "") return
    if (!listable()) { toggleAll(screenName, there); return }  // nothing to list: the overview, as with a right click
    openFor("list", screenName, there)
  }
  function openFor(k, screenName, there) {
    if (!onScreen(screenName)) shown = null  // it opens anew, on this screen
    if (k === "list") { musicHeld = musicListed(); timerHeld = timerEnd > 0 }
    looking = false
    lookJob = null
    onMini = there === true  // not when another panel lies over the bar: the bar passes that click on, and nobody would leave
    open(k, [], screenName)
  }
  function onScreen(name) { return !name || !shown || at === name }

  // ---- the mouse on the small island (Damir, 6.12.2026.)

  // It opens what the small island says, larger, and under it the others who work or ask. That stays while the mouse
  // is on either of them.
  property bool onMini: false
  property bool looking: false
  property var lookJob: null
  readonly property bool held: hovered || onMini || linearDragging
  function look(line, screenName) {
    if (!line || covered || calendar || typingKey !== "") return
    var job = line.job, there = onScreen(screenName)
    // Where the mouse opens nothing over an event's card, the card stays, and its time stands (1.102.0).
    var stays = there && lineCard
    if (!job) { if (stays) onMini = true; return }
    // What a click opened stays, and so does a question Damir is answering, and the card of a notification until its time is up.
    if (!there && shown && isNote) return  // the pill of another screen does not take it, nor does it hold its time
    if (there && shown && (replyKey !== "" || isNote || (browsing && !looking))) { onMini = true; return }
    if (looking && (lookJob ? lookJob.key : "") === (job ? job.key : "")) {
      if (there) { onMini = true; return }  // back from the island
      job = lookJob  // it may have ended meanwhile
    }
    if (!lookRows(job).length) { if (stays) onMini = true; return }
    if (!there) shown = null  // it opens anew, on this screen
    lookJob = job
    looking = true
    onMini = true
    open("list", [], screenName)
  }
  function unlook() { onMini = false }
  property double now: Date.now()
  Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: root.browsing; onTriggered: root.now = Date.now() }
  // Who needs Damir, pull requests, then who works.
  function listRows() { return looking ? lookRows(lookJob) : allRows() }
  function lookRows(l) {
    var rows = allRows()
    var at = rows.findIndex(function(r) { return r.jobs.length && r.jobs[0].key === l.key })
    // What just finished is in no list.
    var first = at >= 0 ? rows.splice(at, 1)[0] : l.ms !== undefined ? { kind: "done", jobs: [l] } : l.kind === "prdone" ? { kind: "prdone", jobs: [l] } : null
    if (first) rows.unshift(Object.assign({ big: true }, first))
    return rows
  }
  function allRows() {
    return askRows({})
      .concat(prs.map(function(j) { return { kind: j.kind, jobs: [j] } }))
      .concat(busy.map(function(j) { return { kind: "work", jobs: [j] } }))
  }
  // Working longer than this looks stuck.
  readonly property int longMs: 30 * 60000

  // ---- what a job said last, at the bottom of the card while the mouse rests on its row (Damir, 7.12.2026.)

  property var peekJob: null
  property bool peeking: false
  property var peekNext: null
  Timer { id: peekRest; onTriggered: { root.peekJob = root.peekNext; root.peeking = true } }
  function peekAt(job) {
    if (peeking && peekJob.key === job.key) { peekRest.stop(); peekJob = job; return }
    if (!peeking && !job.said) { peekRest.stop(); return }
    peekNext = job
    peekRest.interval = peeking ? 120 : 500
    peekRest.restart()
  }
  // The mouse left a row before its words came.
  function passBy(job) { if (!peeking && peekNext && peekNext.key === job.key) peekRest.stop() }
  function unpeek() { peekRest.stop(); peeking = false }
  onHoveredChanged: if (!hovered) unpeek()

  // ---- done today (watch.py keeps it)

  property var done: []
  property string doneRaw: ""
  // Read again with each new reading, so after midnight yesterday goes at once, not when the overview opens.
  readonly property double dayStart: {
    void done; void minute
    var d = new Date(browsing ? now : Date.now())
    return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
  }
  // The jobs of today, each with only the steps of today (a job can go past midnight). A job without steps is one step.
  readonly property var doneToday: done.filter(function(j) { return j.at >= root.dayStart }).map(function(j) {
    var all = j.steps && j.steps.length ? j.steps : [j]
    var today = all.filter(function(s) { return s.at >= root.dayStart })
    var ms = today.length === all.length ? j.ms : today.reduce(function(n, s) { return n + (s.ms || 0) }, 0)
    return Object.assign({}, j, { steps: today, id: j.id || "job:" + j.key, ms: ms })
  })

  // The date on the clock written another way.
  readonly property var clock: { var m = minis.find(function(m) { return m.clock && m.clock.cycleFormat }); return m ? m.clock : null }

  // ---- "Ne ometaj": notifications, limits and pull requests do not open by themselves, a question of an agent does
  // (Damir, 14.12.2026.); the small island goes on (Damir, 7.12.2026.)

  // They open when it ends. Only Damir ends it, also after a restart of the
  // shell (Damir, 14.12.2026.; prefs.json).
  property bool hushed: false
  property bool hushTouched: false  // clicked before the saved one was read
  readonly property bool quiet: hushed || filming
  function toggleQuiet() {
    hushTouched = true
    hushed = !hushed
    if (!demo) savePrefs()
  }
  // When it ends, one card tells what happened meanwhile.
  property var missed: []  // what was done
  onQuietChanged: {
    // A card without words that still waits would open after the quiet, with a state of before it (1.108.0).
    if (quiet) noteEach(function(g) {
      if (g.sum || !g.notes.some(N.sign) || (isNote && shown.jobs[0].key === g.key)) return g
      quietLet(g.notes)
      return Object.assign({}, g, { notes: [] })
    })
    if (!quiet) {
      var p = Object.assign({}, pending), asks = p.alert ? wait.filter(function(j) { return p.alert.jobs.some(function(a) { return a.key === j.key }) }) : []
      if (missed.length) { delete p.alert; add(p, "sum", asks.concat(missed), Date.now()); pending = p }
      // What came meanwhile: one card that says it (4A), before the notifications that wait.
      if (notesMissed.length) {
        var sum = { key: "sum", sum: true, urgent: false, notes: notesMissed.slice().reverse() }
        p.note = { jobs: [sum].concat(p.note ? p.note.jobs : []), at: Date.now() }
        pending = p
      }
    }
    missed = []
    notesMissed = []
    quietAge.stop()
    quietExpire()  // the silent ones go on expiring
    pump()
  }
  function sumTitle(jobs) {
    var done = jobs.filter(function(j) { return j.ms !== undefined }).length, ask = jobs.length - done
    return done + " " + plural(done, "gotov", "gotova", "gotovih") + (ask ? ", " + ask + " te " + plural(ask, "pita", "pitaju", "pita") : "")
  }

  // ---- the notifications of the system (Notes.qml; Damir, 14.12.2026., stavka 292, sve opcije A)

  // A card of its own (NoteCard.qml): one app's notification, or its conversation's several (2A); an urgent one has a red
  // line and stays until it is closed (5A). While quiet they go to the history and the moon counts them (4A).
  Notes {
    id: noteBox
    demo: root.demo
    onCame: function(note) { root.noteCame(note) }
    onChanged: function(note) { root.noteChanged(note) }
    onGone: function(id) { root.noteGone(id) }
    onForgot: function(ids) { root.noteForgot(ids) }
  }
  readonly property var notes: noteBox
  // The list of notifications in the overview leaves out what the island already shows (Notes.js echoes), but only
  // while watch.py runs and has told us; the history, the cards and the counts of the moon stay as they were.
  property bool snapped: false
  readonly property bool hideEchoes: snapped
  // A string is the key: a new reading with the same names does not tell the list that it changed.
  function namesKey(app) {
    var out = []
    active.concat(wait).forEach(function(j) { if (j.app === app && (j.where || j.text)) out.push(j.where || j.text) })
    doneToday.forEach(function(j) { j.steps.forEach(function(s) { if (s.app === app && s.text) out.push(s.text) }) })
    return JSON.stringify(out)
  }
  readonly property string claudeKey: namesKey("claude")
  readonly property var claudeNames: JSON.parse(claudeKey)
  readonly property string t3Key: namesKey("t3")
  readonly property var t3Names: JSON.parse(t3Key)
  function isEcho(note) { return N.echoes(note, orcaUp, claudeNames, t3Names) }
  property var notesMissed: []  // what came while quiet
  property var notesSilent: []  // what came from the window in front: not counted, only expires when its card would
  readonly property bool isNote: !!shown && isNoteKind(shown.k)
  function noteCame(note) {
    var urgent = note.urgency === N.CRITICAL
    // A replaced one is counted once.
    var others = notesMissed.filter(function(n) { return n.id !== note.id })
    var same = notesSilent.some(function(n) { return n.id === note.id && n.summary === note.summary && n.body === note.body })
    // Replaced, it is no longer the silent one it was, whichever way it goes now.
    notesSilent = notesSilent.filter(function(n) { return n.id !== note.id })
    // One of the window in front: no card and nothing to sum up later. A card of its conversation that stands takes it, as before.
    if (noteSilent(note) && !(isNote && shown.jobs[0].key === note.group)) {
      notesMissed = others
      notesSilent = notesSilent.concat([note]).slice(-N.MOST)
      if (!same) noteCall(note)
      quietExpire()
      return
    }
    if (!urgent && quiet) {
      // A card without words is old news later: not counted, not summed up (1.108.0).
      if (N.sign(note)) { notesMissed = others; quietLet([note]); return }
      var all = others.concat([note])
      quietLet(all.slice(0, -N.MOST))
      notesMissed = all.slice(-N.MOST)
      quietExpire()
      return
    }
    notesMissed = others
    var k = urgent ? "urgent" : "note"
    // The card of its conversation takes it in place, with no new drop, and stays 8 s more.
    var g = isNote ? shown.jobs[0] : null
    if (g && !g.sum && g.key === note.group && (shown.k === k || urgent)) {
      var joined = N.join(g, note)
      var age = Date.now() - since
      shown = { k: joined.urgent ? "urgent" : "note", jobs: [joined] }
      hold = joined.urgent ? holdMs.urgent : Math.max(hold, age + noteHold(joined))
      // Messages that keep coming do not keep a waiting question away for ever.
      if (!joined.urgent && !N.isSticky(joined) && pending.alert) hold = Math.min(hold, noteCap)
      if (!held && typingKey === "" && !keys) later(N.isSticky(joined) ? 0 : hold - age)
      return
    }
    var p = Object.assign({}, pending), list = p[k] ? p[k].jobs.slice() : []
    var at = list.findIndex(function(x) { return !x.sum && x.key === note.group })
    if (at >= 0) list[at] = N.join(list[at], note); else list.push(N.join(null, note))
    p[k] = { jobs: list.slice(-20), at: Date.now() }
    pending = p
    pump()
  }
  // ---- the card of a notification shrinks (1.112.0): Damir went to the window it is from. The card (Island.qml) goes into a ball
  // with the app's logo and a check, and home into the capsule. Not under his mouse or hands, and only when all of it is from there.
  readonly property bool shrinkDue: !!shown && shown.k === "note" && !held && !keys && typingKey === "" && groupSilent(shown.jobs[0])
  property bool shrinking: false
  onShrinkDueChanged: {
    if (!shrinkDue) {
      // Cancelled with the card still up: pump() stopped the timer meanwhile, so it goes on with the time and the queue.
      var cancelled = shrinking
      shrinking = false
      if (cancelled && shown) later(0)
      return
    }
    if (Style.reduceMotion) Qt.callLater(function() { if (root.shrinkDue) root.close() })
    else shrinking = true
  }
  // The island is done with it: the ball goes home as softly as it came, and what waits opens once it is there.
  function shrunk() {
    if (!shown || !shrinking) return
    pumpTimer.stop()
    soft = true
    shrinkHome.restart()
    shown = null
    hovered = false
  }
  Timer { id: shrinkHome; interval: 640; onTriggered: root.pump() }
  // Should no island take it (no screen): the card still goes.
  Timer { interval: 3000; running: root.shrinking; onTriggered: root.shrunk() }
  property var noteOn: null  // the group on the card, to know when it goes
  // 8 s, or longer when the sender asks (expire_timeout), up to 30 s as Omarchy; urgent and sticky ones stay.
  function noteTime(g) {
    var asked = Math.max.apply(null, [0].concat(g.notes.map(function(n) { return n.expire || 0 })))
    return Math.min(30000, Math.max(holdMs.note, asked))
  }
  // A question that waits behind a notification's card gets its turn at the latest this long after the card opened.
  readonly property int noteCap: 30000
  function noteHold(g) { return N.isSticky(g) ? holdMs.urgent : noteTime(g) }
  // Urgent and sticky ones are gone only by Damir or their sender.
  function noteStays(g) { return !g.sum && g.notes.length > 0 && (g.urgent || N.isSticky(g)) }
  // One of those left the screen by itself (the overview, a question, the lock, its turn): back in its queue, the
  // urgent first, the sticky last. `pending` is changed in place: pump() may hold it right now.
  function noteBack(g) {
    var k = g.urgent ? "urgent" : "note", list = pending[k] ? pending[k].jobs.slice() : []
    var at = list.findIndex(function(x) { return !x.sum && x.key === g.key }), notes = g.notes
    if (at >= 0) {
      notes = list[at].notes.concat(g.notes.filter(function(n) { return !noteHas(list[at], n.id) }))
      list.splice(at, 1)
    }
    var back = { key: g.key, urgent: g.urgent, back: true, notes: notes }
    if (g.urgent) list.unshift(back); else list.push(back)
    pending[k] = { jobs: list, at: Date.now() }
  }
  // Their senders hear they expired, and the transient ones are let go; sticky ones never expire.
  function quietLet(list) { list.forEach(function(n) { if (!n.sticky) noteBox.expire(n.id) }) }
  // While quiet each one expires when its card would have gone.
  readonly property alias quietAge: quietAge
  Timer { id: quietAge; onTriggered: root.quietExpire() }
  function quietExpire() {
    var t = Date.now(), next = 0
    notesSilent = notesSilent.filter(function(n) { return !!noteBox.refs[n.id] })
    notesMissed.concat(notesSilent).forEach(function(n) {
      if (n.sticky || !noteBox.refs[n.id]) return
      var due = n.at + noteTime({ notes: [n] })
      if (due <= t) noteBox.expire(n.id); else next = next ? Math.min(next, due) : due
    })
    if (next) { quietAge.interval = next - t; quietAge.restart() }
  }
  // Each group that has it, on the card and waiting: changed, or without it.
  function noteEach(change) {
    var p = Object.assign({}, pending)
    noteKinds.forEach(function(k) {
      if (!p[k]) return
      var list = p[k].jobs.map(change).filter(function(g) { return g.notes.length })
      if (list.length) p[k] = { jobs: list, at: p[k].at }; else delete p[k]
    })
    pending = p
    if (isNote) {
      var g = change(shown.jobs[0])
      if (!g.notes.length) { noteOn = null; close() }  // not drawn once more with nothing in it; and an urgent one does not come back
      else if (g !== shown.jobs[0]) shown = { k: shown.k, jobs: [g] }
    }
    closeEmpty()
  }
  function noteHas(g, id) { return g.notes.some(function(n) { return n.id === id }) }
  // Replaced (replaces_id): in place on the card or in the queue; otherwise it comes as new, a card of its own, or the
  // moon counts it while it is quiet (1).
  function noteChanged(note) {
    var has = function(g) { return noteHas(g, note.id) }
    var there = (isNote && has(shown.jobs[0])) || noteKinds.some(function(k) { return !!pending[k] && pending[k].jobs.some(has) })
    if (!there) { noteCame(note); return }
    // One that turned from words into a card without them, or back, leaves its card and comes as new (1.108.0).
    var turned = function(n) { return n.id === note.id && N.sign(n) !== N.sign(note) }
    if ((isNote && shown.jobs[0].notes.some(turned)) || noteKinds.some(function(k) { return !!pending[k] && pending[k].jobs.some(function(g) { return g.notes.some(turned) }) })) {
      noteGone(note.id)
      noteCame(note)
      return
    }
    // The microphone's new state gets the card's whole time, not what was left of the old one's (1.109.0).
    if (note.mic && !quiet) { noteCame(note); return }
    var sticky = isNote && N.isSticky(shown.jobs[0])
    noteEach(function(g) {
      return has(g) ? Object.assign({}, g, { notes: g.notes.map(function(n) { return n.id === note.id ? note : n }) }) : g
    })
    // It became sticky, or stopped being: the card stays accordingly.
    if (isNote && shown.k === "note" && N.isSticky(shown.jobs[0]) !== sticky) { hold = Date.now() - since + noteHold(shown.jobs[0]); later(0) }
  }
  // The sender withdrew it: it leaves the card; the history keeps it.
  function noteGone(id) {
    noteEach(function(g) {
      return noteHas(g, id) ? Object.assign({}, g, { notes: g.notes.filter(function(n) { return n.id !== id }) }) : g
    })
  }
  // Removed from the history: off the card and the queue too.
  function noteForgot(ids) {
    notesMissed = notesMissed.filter(function(n) { return ids.indexOf(n.id) < 0 })
    ids.forEach(noteGone)
  }
  // The senders of a group hear it was dismissed; what a summary counted was never dismissed, it expires.
  function noteRelease(g) {
    if (g.sum) quietLet(g.notes)
    else if (!demo) g.notes.forEach(function(n) { noteBox.release(n.id, true) })
  }
  function onCard(group) { return isNote && shown.jobs[0].key === group.key }
  // × on the card: it goes, and its sender hears it was dismissed; the history keeps it.
  function noteClose(group) {
    noteRelease(group)
    if (onCard(group)) { noteOn = null; close() }  // closed by Damir: it does not come back
  }
  // The card's own action: what came while quiet is in the overview, otherwise a click on the notification.
  function noteMain(g) { if (g.sum) toggleAll(""); else noteOpen(g) }
  // A click on it, or a button of the sender: done with, so its group leaves the history too.
  function noteOpen(group) {
    noteBox.open(group.notes[0])
    noteDone(group)
  }
  function noteAct(group, action) {
    var note = group.notes[0]
    if (action.indexOf(N.EXEC) === 0) noteBox.run(note.execActions[Number(action.slice(1))].argv)
    else if (!noteBox.invoke(note.id, action) && !demo) noteBox.open(note)
    noteDone(group)
  }
  // Then the card or the overview closes, as after a click on any row.
  function noteDone(group) {
    if (onCard(group)) noteOn = null
    noteBox.forget(group.notes.map(function(n) { return n.id }))
    close()
  }
  // ---- SUPER + comma (Damir, 14.12.2026.): what Omarchy's keys did for its notifications, on the island's card.
  // ~/.config/hypr/bindings.lua sends them here once the island receives the notifications (tipke-obavijesti.lua).

  // Its buttons as the card shows them: the sender's, or else "Otvori".
  function noteButtons(g) { return g.sum ? [] : N.buttons(g.notes[0]) }
  // With a button, as Omarchy: the keyboard on the card (its number presses it, Enter is the click), nothing of the
  // sender's runs by itself. Without one it is a click; a summary opens the overview.
  function noteActKey() {
    if (!isNote) return "none"
    var g = shown.jobs[0], b = noteButtons(g)
    if (b.length) return noteKeys()
    noteMain(g)
    return "ok"
  }
  // The keyboard on the card, or back; Esc, a choice, or a minute without keys give it back (as SUPER + P).
  function noteKeys() {
    if (!isNote) return "none"
    if (keys) { keys = false; idle.stop(); later(0); return "off" }
    keys = true
    idle.restart()
    return "on"
  }
  // A key on the card: its number presses that button, Enter opens it, Delete closes it.
  function noteKey(n) {
    if (!isNote) return
    var g = shown.jobs[0], b = noteButtons(g)
    if (n === "open") noteMain(g)
    else if (n === "close") noteClose(g)
    else {
      var list = b.length ? b : [null]  // as the card numbers them: its buttons, or the one "Otvori" / "Pogledaj"
      if (n < 1 || n > list.length) return
      if (list[n - 1]) noteAct(g, list[n - 1].id); else noteMain(g)
    }
  }
  function noteDismissOne() {
    if (!isNote) return "none"
    noteClose(shown.jobs[0])
    return "ok"
  }
  // The card and all that waits; the history stays.
  function noteDismissAll() {
    var p = Object.assign({}, pending), groups = []
    noteKinds.forEach(function(k) { if (p[k]) groups = groups.concat(p[k].jobs); delete p[k] })
    pending = p
    groups.forEach(noteRelease)
    if (isNote) noteClose(shown.jobs[0])
    return "ok"
  }
  // The history is the part "Obavijesti" of the overview.
  function noteHistory() {
    if (!shown || shown.k !== "all") toggleAll("")
    return shown && shown.k === "all" ? "ok" : "none"
  }

  // The moon before the clock while it is quiet, and its words under the mouse (4A).
  property string quietTipAt: ""
  property point quietTipSpot: Qt.point(0, 0)
  function quietTip(name, on, box) {
    if (on && hushed) { quietTipSpot = Qt.point(box.x, box.y + box.height); quietTipAt = name }
    else if (quietTipAt === name) quietTipAt = ""
  }
  onHushedChanged: if (!hushed) quietTipAt = ""
  function quietText() {
    return "Ne ometaj" + (notesMissed.length ? " · " + N.waiting(notesMissed.length) : "")
  }

  function go(job) {
    if (!demo) Quickshell.execDetached(["bash", script("open.sh")].concat(target(job)))
  }
  // A worker's chat is found by its dispatch (open.sh).
  function target(job) { return [job.app || "orca", job.selector || "", job.chat || (/^work:ctx_/.test(job.key) ? job.key.slice(5) : ""), job.bot || "", (job.pids || []).join(" ")] }
  function script(name) { return Qt.resolvedUrl(name).toString().replace("file://", "") }

  // A notification only once the island closed on something still not clicked.
  function notify() {
    var fresh = wait.filter(function(j) { return !root.told[j.key] && root.away(j) })
    if (!fresh.length || demo || filming) return
    var t = {}
    wait.forEach(function(j) { t[j.key] = true })
    told = t
    var j = fresh[fresh.length - 1], many = fresh.length > 1
    // While the island receives the notifications itself, no banner in the corner (stavka 292): the card once more.
    // Later: pump() is in the middle of its own copy of `pending`, and would write it back over this.
    if (notes.owns) { Qt.callLater(function() { var p = Object.assign({}, root.pending); root.add(p, "alert", fresh, Date.now()); root.pending = p; root.pump() }); return }
    banner(many ? needText(fresh.length) : alertTitle(j), fresh, j.text)
  }
  // One for what is finished too (Damir, 6.12.2026.), after fullscreen if that is on.
  property var finished: []
  // `after`: fullscreen just ended. What finished meanwhile had no drop, so then the island says it on a card when it
  // receives the notifications itself (5); otherwise the drop already did.
  function notifyDone(after) {
    if (quiet) finished = []
    if (covered || !finished.length) return
    if (!notes.owns) banner(doneTitle(finished), finished, doneText(finished[0]))
    else if (after) { var p = Object.assign({}, pending); add(p, "sum", finished, Date.now()); pending = p }
    finished = []
  }
  function banner(title, jobs, text) {
    var j = jobs[jobs.length - 1]
    Quickshell.execDetached(["bash", script("notify.sh"), title,
      jobs.length > 1 ? names(jobs) : text].concat(target(j)))
  }

  // ---- shared with the robot (damir.doktor-radnici) and the dock (damir.dock)

  // Orca's only: the ✻ of damir.claude-sesije stands for Claude Desktop.
  function inOrca(list) { return list.filter(function(j) { return j.app === "orca" }).length }
  // The robot counts bots, not their chats.
  readonly property var busyBots: busy.filter(function(j, i) {
    return j.key.indexOf("bot:") !== 0 || busy.findIndex(function(o) { return o.key.indexOf("bot:") === 0 && o.bot === j.bot }) === i })
  readonly property string counts: JSON.stringify({ active: inOrca(busyBots), waiting: inOrca(wait) })
  onCountsChanged: if (!demo) writeCounts.restart()
  Timer { id: writeCounts; interval: 100; running: true; onTriggered: countsFile.setText(root.counts) }
  FileView {
    id: countsFile
    path: Quickshell.env("HOME") + "/.cache/otok/counts.json"
    preload: false
    printErrors: false
  }

  Process {
    id: watcher
    command: ["python3", "-I", root.script("watch.py")]
    running: true
    stdinEnabled: true
    onStarted: { root.deliberate = false; root.sendSeen(); if (root.locked) root.tell("sleep") }
    stdout: SplitParser {
      onRead: function(line) {
        beat.restart()
        root.watchDownAt = 0
        if (root.demo) return
        try { var s = JSON.parse(line); if (!s.beat) root.take(s) } catch (e) { console.warn("damir.otok:", e) }
      }
    }
    stderr: SplitParser { onRead: function(line) { console.warn("damir.otok:", line) } }
    onExited: { root.watchExited(root.deliberate); root.deliberate = false; root.snapped = false; root.active = []; root.helping = []; root.rawWait = []; root.orcaUp = false; root.watchHealth = ({}); root.applyWait(); again.interval = root.restarting ? 300 : 10000; root.restarting = false; again.restart() }
  }
  property bool restarting: false
  property bool deliberate: false  // the restart was asked for (demo), not a failure
  // It says something every 30 s at least; silent for longer, it hangs.
  Timer { id: beat; interval: 120000; running: watcher.running; onTriggered: { console.warn("damir.otok: watch.py ne odgovara, pokrećem ga ponovno"); root.restarting = true; watcher.signal(9) } }
  Timer { id: again; onTriggered: watcher.running = true }

  // By IPC: never a permission, that is answered only on its card.
  function answerBy(key, text) { var j = waiting(key); if (j && !j.perm && !qsOf(j)) answer(j, text); return replies[key] || "" }
  function waiting(key) { return wait.find(function(j) { return j.key === key }) }
  // omarchy-shell otok demo '<snapshot JSON>' shows made-up events; demo '' goes back to Orca.
  ShellIpc {
    target: "otok"
    function demo(snapshot: string): string {
      var s = null
      if (snapshot !== "") try { s = JSON.parse(snapshot) } catch (e) { return "nije JSON" }
      root.demo = snapshot !== ""
      root.demoMusic = s && s.music || null
      // A made-up timer goes without a word; a real one stays as it is, and then there is no made-up one.
      if (root.demoTimer) root.closeTimer()
      if (root.demo && s.timer && !root.timerOn && root.startTimer(s.timer.minutes)) { root.timerEnd -= s.timer.ran || 0; root.demoTimer = true }
      if (root.demo) { film.take(Object.assign({}, film.none, s.live)); root.takeNews({ limits: s.limits, prs: s.prs, passed: s.passed, open: s.open, trail: s.trail }); root.take(s); return "ok" }
      root.live = false; root.ended = null; calm.stop(); dropAnim.stop(); root.dropping = false; root.demoTools = null
      root.shown = null; root.pending = ({}); root.buffer = []; root.active = []; root.rawWait = []; root.applyWait()
      root.notesMissed = []; root.notes.history = root.notes.history.filter(function(n) { return !n.demo })
      root.takeNews(root.lastNews)
      root.restarting = true
      root.deliberate = true
      watcher.running = false
      return "ok"
    }
    // The mouse on the small island, off it, and a click there.
    function look(): string { root.look(root.face.line, ""); return root.shown ? root.shown.k : "" }
    function unlook(): string { root.unlook(); return "ok" }
    function press(): string { root.miniClicked(Qt.LeftButton, ""); return root.shown ? root.shown.k : "" }
    function all(): string { root.toggleAll(""); return root.shown ? root.shown.k : "" }
    function keys(): string { root.toggleKeys(); return root.keys ? "on" : "off" }
    function quiet(): string { root.toggleQuiet(); return root.quiet ? "on" : "off" }
    // SUPER + comma and its friends (tipke-obavijesti.lua), the same as omarchy-shell notifications act/dismissOne/…
    function noteAct(): string { return root.noteActKey() }
    function noteDismissOne(): string { return root.noteDismissOne() }
    function noteDismissAll(): string { return root.noteDismissAll() }
    function noteKeyboard(): string { return root.noteKeys() }
    function noteHistory(): string { return root.noteHistory() }
    function before(): string { root.toggleLive(""); return root.shown ? root.shown.k : "" }
    function list(): string { root.toggleList(""); return root.shown ? root.shown.k : "" }
    function limitsMode(): string { return root.limitsMode }
    function toggleLimitsMode(): string { return root.toggleLimitsMode() }
    // The buttons of the rows, for trying them out: pin and snooze take a job's key.
    function pin(key: string): string { var j = root.busy.find(function(x) { return x.key === key }); if (j) root.pin(j); return root.pinKey }
    function snooze(key: string): string { var j = root.waiting(key); if (j) root.snooze(j); return root.waitText }
    // As if something new came, for a picture of the stretched small island.
    function stretch(): string { root.live = true; calm.restart(); return "ok" }
    function allRead(): string { root.settleAll(); return root.waitText }
    // A made-up notification, only in demo: '{"app":"Signal","summary":"Marko","body":"…","urgency":2,"actions":[["reply","Odgovori"]]}'.
    function note(json: string): string {
      if (!root.demo) return "samo u demo načinu"
      var d = null
      try { d = JSON.parse(json) } catch (e) { return "nije JSON" }
      var n = { appName: d.app || "", summary: d.summary || "", body: d.body || "", appIcon: d.icon || "", desktopEntry: d.entry || "",
        urgency: d.urgency === undefined ? 1 : d.urgency, hints: {}, dismiss: function() {},
        actions: (d.actions || []).map(function(a) { return { identifier: String(a[0]), text: String(a[1] || a[0]), invoke: function() {} } }) }
      var made = root.notes.receive(n)
      return made ? made.id : ""
    }
    function notes(): string {
      return JSON.stringify({ owns: root.notes.owns, history: root.notes.history.length, groups: root.notes.groups.length, missed: root.notesMissed.length,
        card: root.isNote ? root.shown.k + ":" + root.shown.jobs[0].notes.length : "" })
    }
    function reply(key: string): string { var j = root.waiting(key); if (j) root.startReply(j); return root.replyKey }
    function write(key: string): string { var j = root.waiting(key); if (j) root.startTyping(j); return root.typingKey }
    function answer(key: string, text: string): string { return root.answerBy(key, text) }
    function state(): string {
      return JSON.stringify({ active: root.active.length, wait: root.wait.length, shown: root.shown ? root.shown.k : "",
        covered: root.covered, front: root.frontApp, minis: root.minis.length, clocks: root.minis.filter(function(m) { return m.withClock }).length, calendar: root.calendar,
        wide: root.wide, pill: root.face.line.name + "|" + root.face.line.text + "|" + root.face.time + "|" + root.face.more, limits: root.limits.length, prs: root.prs.length, typing: root.typingKey, keyed: root.keyed, keys: root.keys, reply: root.replyKey, quiet: root.quiet, rec: root.filming ? film.recTime : "", drop: root.filmFlow, dropHides: root.filmHidden, agent: root.dropping ? root.dropKind : "", agentDrop: root.dropFlow, music: !!root.music, reminders: film.reminders.length, peek: root.peeking ? root.peekJob.key : "", blind: root.blind.map(function(b) { return b.key }) })
    }
  }

  // The small islands on each bar; the open one drips from the one with the clock on its screen.
  property var minis: []
  function addMini(m) { minis = minis.concat([m]) }
  function removeMini(m) { minis = minis.filter(function(x) { return x !== m }) }

  property string at: ""  // the screen it is open on
  readonly property var island: islands.instances.find(function(i) { return i.modelData.name === root.at }) || null
  // Its screen is gone, and the mouse with it.
  Connections { target: Quickshell; function onScreensChanged() { if (root.shown && !Quickshell.screens.some(function(s) { return s.name === root.at })) root.close() } }
  Variants {
    id: islands
    model: Quickshell.screens
    Island { otok: root }
  }
}
