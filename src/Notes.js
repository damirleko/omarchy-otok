// The notifications of the system, as the island keeps them (Damir, 14.12.2026., stavka 292): plain words of
// each, its group (one app, one conversation), and the history of today, the last 50 at most.
// Nothing here touches a file or the bus: Notes.qml does that.
.pragma library

var MOST = 50  // kept in the history (Damir)
var LOW = 0, NORMAL = 1, CRITICAL = 2  // freedesktop urgency, as Quickshell numbers it

function bounded(text, most) {
  return String(text === undefined || text === null ? "" : text).slice(0, most)
}

// A body may still come with markup from a sender that does not ask: words only, on one line each.
// 1.83.0: only what is a tag goes (a known name right after "<", then only name=value attributes); "a < b & c > d" and "x<b and y>z" stay whole.
function plain(text) {
  var t = bounded(text, 4000).replace(/<br\s*\/?>/gi, "\n").replace(/<\/?(?:b|i|u|a|img|span|p|font|em|strong|div|li|ul|ol|code|pre)(?:\s+[a-z-]+=(?:"[^"<>]{0,300}"|'[^'<>]{0,300}'|[^\s<>]{1,300})){0,10}\s*\/?>/gi, "")
  t = t.replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&")
  return t.replace(/[ \t]+/g, " ").replace(/\n{3,}/g, "\n\n").trim()
}

// Our own banners (notify.sh) say what the island already said: they are not shown twice.
function isOwn(hints) {
  var h = hints || {}
  return h["x-damir-otok"] !== undefined && h["x-damir-otok"] !== null && h["x-damir-otok"] !== ""
}

// Omarchy's hints (omarchy-notification-send --exec / --action), held to the rules of its Security.js: a list of
// words with a program first, never a line for a shell. Anything else is no command.
function execArgv(value) {
  var argv = value
  if (!Array.isArray(argv)) {
    var text = String(value || "")
    if (!text || text.length > 32768) return null
    try { argv = JSON.parse(text) } catch (e) { return null }
  }
  if (!Array.isArray(argv) || !argv.length || argv.length > 32) return null
  for (var i = 0; i < argv.length; i++)
    if (typeof argv[i] !== "string" || argv[i].length > 4096 || argv[i].indexOf("\u0000") >= 0) return null
  return argv[0] && argv[0].charAt(0) !== "-" ? argv : null
}
// Up to three buttons, each a label and its command; one wrong and there are none.
function execButtons(value) {
  var text = String(value || ""), list = null
  if (!text || text.length > 32768) return []
  try { list = JSON.parse(text) } catch (e) { return [] }
  if (!Array.isArray(list) || !list.length || list.length > 3) return []
  var out = []
  for (var i = 0; i < list.length; i++) {
    var label = list[i] && typeof list[i].label === "string" ? bounded(list[i].label, 40).trim() : ""
    var argv = label ? execArgv(list[i].argv) : null
    if (!argv) return []
    out.push({ label: label, argv: argv })
  }
  return out
}

// LHub's headset (1.108.0): the hint x-lhub-headset, '{"percent":0-100|null,"charging":bool}'. Anything else is no
// card of its own, so the notification is shown as any other.
function headset(value) {
  if (typeof value !== "string" || value.length > 1024) return null
  var d = null
  try { d = JSON.parse(value) } catch (e) { return null }
  if (!d || typeof d.charging !== "boolean") return null
  var p = d.percent
  if (p !== null && !(Number.isInteger(p) && p >= 0 && p <= 100)) return null
  return { percent: p, charging: d.charging }
}

// LHub's microphone (1.109.0): the hint x-lhub-mic, '{"muted":bool}', held as strictly as the headset's.
function mic(value) {
  if (typeof value !== "string" || value.length > 1024) return null
  var d = null
  try { d = JSON.parse(value) } catch (e) { return null }
  return d && typeof d.muted === "boolean" ? { muted: d.muted } : null
}

// Which of LHub's cards without words a notification is, or "" for one with words.
function sign(n) { return n.headset ? "headset" : n.mic ? "mic" : "" }

// What is kept of a notification: its words and buttons, never the object, which dies with its sender.
function snapshot(n) {
  n = n || {}
  var hints = n.hints || {}
  var actions = []
  var list = n.actions || []
  for (var i = 0; i < list.length && actions.length < 4; i++) {
    var a = list[i] || {}
    var id = bounded(a.identifier, 64)
    if (!id) continue
    actions.push({ id: id, text: bounded(a.text, 40) || id })
  }
  var urgency = Number(n.urgency)
  if (!(urgency === LOW || urgency === NORMAL || urgency === CRITICAL)) urgency = NORMAL
  return {
    app: bounded(n.appName, 64).trim(),
    entry: bounded(n.desktopEntry, 128),
    appIcon: bounded(n.appIcon, 512),
    image: bounded(n.image, 512),
    summary: plain(n.summary).replace(/\s+/g, " ").slice(0, 200),
    body: plain(n.body).slice(0, 1200),
    actions: actions,
    urgency: urgency,
    // How long the sender wants it, in ms (notify-send -t 15000 came as 15000, measured); 0: as the island decides.
    expire: Math.max(0, Number(n.expireTimeout) || 0),
    transient: n.transient === true || hints.transient === true || hints.transient === 1,
    resident: n.resident === true,
    // Only in memory, from the bus: save() and load() leave them out, so nothing stored ever runs.
    exec: execArgv(hints["omarchy-exec-argv"]),
    execActions: execButtons(hints["omarchy-actions"]),
    sticky: hints["omarchy-sticky"] === true || hints["omarchy-sticky"] === 1,
    // Only of an ordinary one: an urgent one keeps its words and its red line.
    headset: urgency === CRITICAL ? null : headset(hints["x-lhub-headset"]),
    mic: urgency === CRITICAL ? null : mic(hints["x-lhub-mic"])
  }
}

// One app and one conversation (its title: in a chat the name of who writes) is one group. An app's cards without
// words are one group per kind whatever their title says (percent, muted or not), apart from its notifications with words.
function groupKey(n) {
  if (sign(n)) return String(n.entry || n.app || "?").toLowerCase() + "\u0001\u0001" + sign(n)
  return String(n.entry || n.app || "?").toLowerCase() + "\u0001" + String(n.summary || "")
}

// The buttons of a card: the --action ones, then the sender's actions except the click on the card itself
// ("default"). An id that starts with EXEC is the number of a command (execActions), not an action of the sender.
var EXEC = "\u0001"
function buttons(n) {
  var exec = (n.execActions || []).map(function(a, i) { return { id: EXEC + i, text: a.label } })
  return exec.concat((n.actions || []).filter(function(a) { return a.id !== "default" })).slice(0, 3)
}
function isSticky(group) { return !!group && !group.sum && group.notes.some(function(n) { return n.sticky === true }) }

function dayStart(ms) {
  var d = new Date(ms)
  return new Date(d.getFullYear(), d.getMonth(), d.getDate()).getTime()
}
function nextDay(ms) {
  var d = new Date(ms)
  return new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1).getTime()
}

// Newest first: only today's, and the last 50 of them.
function retain(list, now) {
  var day = dayStart(now)
  // Stable: two in the same millisecond keep their order, the newer one first.
  return (list || []).filter(function(n) { return n && n.at >= day && n.at <= now + 60000 })
    .map(function(n, i) { return [n, i] }).sort(function(a, b) { return b[0].at - a[0].at || a[1] - b[1] })
    .map(function(x) { return x[0] }).slice(0, MOST)
}

// The history in groups, newest group first, each with its notes newest first.
function groups(list) {
  var out = [], at = {}
  ;(list || []).forEach(function(n) {
    var k = n.group || groupKey(n)
    if (at[k] === undefined) {
      at[k] = out.length
      out.push({ key: k, app: n.app, icon: n.icon || "", summary: n.summary, at: n.at, notes: [] })
    }
    out[at[k]].notes.push(n)
  })
  return out
}

// A group on a card, with one more note: the newest on top, the same one replaced in place.
function join(group, note) {
  var notes = (group ? group.notes : []).filter(function(n) { return n.id !== note.id })
  return { key: note.group, urgent: note.urgency === CRITICAL || (!!group && group.urgent === true), notes: [note].concat(notes).slice(0, MOST) }
}

// Croatian counting: 1 poruka, 2 poruke, 5 poruka.
function plural(n, one, few, many) {
  if (n % 10 === 1 && n % 100 !== 11) return one
  return n % 10 > 1 && n % 10 < 5 && (n % 100 < 12 || n % 100 > 14) ? few : many
}
function messages(n) { return n + " " + plural(n, "poruka", "poruke", "poruka") }
function notices(n) { return n + " " + plural(n, "obavijest", "obavijesti", "obavijesti") }
function waiting(n) { return notices(n) + " " + plural(n, "čeka", "čekaju", "čeka") }

// 1.80.1: Claude's "Claude is waiting for you ..." names the conversation in quotes; that title, or "" for any other summary
// or one without a title in quotes.
function askedTitle(summary) {
  var s = String(summary || "")
  if (!/^Claude is waiting for you/i.test(s)) return ""
  // The closing quote must match the opening one, so that a quote inside curly ones (“Fix "x" bug”) stays in the title.
  var pairs = { '"': '"', "\u201C": "\u201D", "\u201E": "\u201C", "\u00BB": "\u00AB" }
  var at = s.search(/["\u201C\u201E\u00BB]/)
  if (at < 0) return ""
  var end = s.lastIndexOf(pairs[s.charAt(at)])
  return end > at ? s.slice(at + 1, end).trim() : ""
}

// Which apps sent what was missed: "Signal 2 · Chromium 1".
function tally(list) {
  var names = [], count = {}
  ;(list || []).forEach(function(n) {
    var a = n.app || "Sustav"
    if (count[a] === undefined) { count[a] = 0; names.push(a) }
    count[a]++
  })
  return names.map(function(a) { return a + " " + count[a] }).join(" · ")
}

// Is it only a repeat of what the island already follows? Orca's "<name> - <agent> finished|stopped|needs input" and
// "<name> asked you" while Orca is up; Claude's, titled with the name of a session of Claude the island knows; and T3
// Code's "Thread completed", "Input needed" and "Approval needed", whose body is the name of a conversation of T3 Code the
// island knows. Urgent ones and unknown shapes are never repeats.
function echoes(note, orcaUp, claudeNames, t3Names) {
  if (!note || note.urgency === CRITICAL) return false
  var app = String(note.app || "").trim().toLowerCase(), title = String(note.summary || "").replace(/\s+/g, " ").trim()
  if (app === "orca") return orcaUp === true && (/^.+ - .+ (finished|stopped|needs input)$/.test(title) || /^.+ asked you$/.test(title))
  if (/^t3 code( beta)?$/.test(app) || note.entry === "com.t3tools.T3Code")
    return /^(Thread completed|Input needed|Approval needed)$/.test(title) && known(note.body, t3Names)
  return app === "claude" && known(title, claudeNames)
}

// Is the text one of the names of the conversations (watch.py clips a name to 90 characters with an ellipsis)?
function known(text, names) {
  text = String(text || "").replace(/\s+/g, " ").trim()
  return !!text && (names || []).some(function(name) {
    name = String(name || "").replace(/\s+/g, " ").trim()
    if (name === text) return true
    // Only a name really clipped (to about 90) is compared by its start.
    return name.length >= 80 && name.slice(-1) === "\u2026" && text.indexOf(name.slice(0, -1)) === 0
  })
}

// ---- 1.112.0: no card for the app whose window Damir looks at; it stays in the history.

// A window of which the island cannot know the tab or the command: a browser (also a web app of it) or a terminal.
function isBrowser(id) { return /^(chromium|google-chrome|chrome-.*|brave(-browser)?|brave-.*|firefox|zen(-browser)?|librewolf|vivaldi(-stable)?|microsoft-edge|opera)$/i.test(id) }
function isTerminal(id) { return /^(alacritty|kitty|foot|footclient|com\.mitchellh\.ghostty|org\.wezfurlong\.wezterm|org\.omarchy\..*)$/i.test(id) }

// One name for a program however a window class, a desktop entry or a sender's name says it.
function program(name) {
  var s = String(name || "").trim().toLowerCase().replace(/\.desktop$/, "")
  if (s === "orca-ide") return "orca"
  if (s === "com.anthropic.claude") return "claude"
  if (s === "com.t3tools.t3code" || /^t3 code( beta)?$/.test(s)) return "t3"
  return /(^|[.-])amp($|[.-])/.test(s) ? "amp" : s
}

var AGENTS = /^(claude|orca|t3|amp)$/

// What needs Damir: a permission or a question of an agent. Over the agent's own window it stays without a card too (1.123.0);
// a chat of another program that says "asked you" does not.
function needsDamir(note) {
  var title = String(note.summary || "").trim(), body = String(note.body || "").trim()
  // An agent's words that end with a question mark ask him too; a person's in a chat do not.
  var agent = [note.entry, note.app].some(function(n) { return AGENTS.test(program(n)) })
  if (agent && (/\?$/.test(title) || /\?$/.test(body))) return true
  return /^(Claude is waiting for you|Approval needed$|Input needed$)/i.test(title) || / (asked you|needs input)$/i.test(title)
      || title.indexOf("\u2753") === 0 || body.indexOf("\u2753") === 0
}

// Does the notification stay without a card while `front` (the class of the window in front, "" for none or the lock) is looked at?
// Only an ordinary one of that very program: never urgent, sticky, LHub's card, a browser's or a terminal's, and a question
// only of an agent's program.
function focusSilent(note, front) {
  if (!note || !front || note.urgency === CRITICAL || note.sticky || sign(note)) return false
  var entry = String(note.entry || "")
  if (isBrowser(front) || isTerminal(front) || isBrowser(entry) || isTerminal(entry)) return false
  var shown = program(front)
  if (needsDamir(note) && !AGENTS.test(shown)) return false
  return program(entry) === shown || program(note.app) === shown
}

// The words "omarchy.notifications" in disabledPlugins: then the island is the one that receives.
function ownsNotifications(text) {
  try {
    var c = JSON.parse(String(text || ""))
    return !!c && Array.isArray(c.disabledPlugins) && c.disabledPlugins.indexOf("omarchy.notifications") >= 0
  } catch (e) { return false }
}

// An app's name inside a regular expression for its window's class (omarchy-hyprland-focus-app).
function escapeRe(text) {
  return String(text || "").replace(/[.*+?^${}()|[\]\\]/g, "\\$&")
}

// The history file: only what makes a row, nothing that could run.
function load(text, now) {
  try {
    var d = JSON.parse(String(text || ""))
    var list = Array.isArray(d) ? d : d && Array.isArray(d.notes) ? d.notes : []
    return retain(list.filter(function(n) { return n && typeof n.id === "string" && typeof n.at === "number" }).map(function(n) {
      return { id: bounded(n.id, 40), app: bounded(n.app, 64), entry: bounded(n.entry, 128), icon: bounded(n.icon, 512),
        summary: bounded(n.summary, 200), body: bounded(n.body, 1200), actions: [], urgency: Number(n.urgency) || NORMAL,
        at: n.at, group: bounded(n.group, 400) || groupKey(n) }
    }), now)
  } catch (e) { return [] }
}
function save(list) {
  return JSON.stringify({ notes: (list || []).map(function(n) {
    // A picture handed over the bus lives only as long as its notification.
    var icon = String(n.icon || "").indexOf("image://qsimage") === 0 ? "" : n.icon
    return { id: n.id, app: n.app, entry: n.entry, icon: icon, summary: n.summary, body: n.body, urgency: n.urgency, at: n.at, group: n.group }
  }) })
}
