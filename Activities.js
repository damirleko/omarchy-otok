// The cards of what goes on now, on top of the big overview (1.70.0): which activities there are, in what order, how
// many cards fit and how wide they are. Only the arithmetic is here; how a card looks is ActivityCard.qml.
.pragma library

var MOST = 3  // cards in the row; what is more is behind "+N"
var PAUSE_KEEP_MS = 10 * 60000  // a song paused for longer is no activity when the overview opens

// Paused longer than the time that keeps it; `pausedAt` 0 is not known (it is then not old).
function pausedOld(pausedAt, now) { return pausedAt > 0 && now - pausedAt > PAUSE_KEEP_MS }

// The activities in their order: the recording, the music, the agents that work, the reminders. Amp's agents have no card
// (they stay in the line of the day). `o`: { rec: bool, music: bool, works: [{ id, app }], reminders: [{ timer }] }.
// Every activity has a key that stays the same as long as it lasts: the card is tied to it.
function collect(o) {
  var out = []
  if (o.rec) out.push({ kind: "rec", id: "rec" })
  if (o.music) out.push({ kind: "music", id: "music" })
  ;(o.works || []).forEach(function(w) { if (w.app !== "amp") out.push({ kind: "agent", id: "agent:" + w.id, rid: w.id }) })
  ;(o.reminders || []).forEach(function(r) { out.push({ kind: "reminder", id: "rem:" + r.timer, timer: r.timer }) })
  return out
}

// What tells one list of activities from another (not what they say: that a card reads live).
function key(acts) { return acts.map(function(a) { return a.id }).join("|") }

// How many cards show and how many hide behind "+N".
function split(count) { return { shown: Math.min(MOST, count), rest: Math.max(0, count - MOST) } }

// The agents that have a card: they are not in the line of the day.
function carded(acts) {
  return acts.slice(0, MOST).filter(function(a) { return a.kind === "agent" }).map(function(a) { return a.rid })
}

// Where the cards stand in a row `total` wide with `gap` on both sides and between them: 1 is the whole width, 2 are halves
// (the gap between them is on the line between the columns), 3 are thirds, more are three and the narrow "+N".
function layout(total, count, gap, moreW) {
  var s = split(count), more = s.rest > 0 ? moreW + gap : 0
  var w = s.shown > 0 ? (total - 2 * gap - (s.shown - 1) * gap - more) / s.shown : 0
  var cards = []
  for (var i = 0; i < s.shown; i++) cards.push({ x: gap + i * (w + gap), width: w })
  return { cards: cards, rest: s.rest, more: s.rest > 0 ? { x: total - gap - moreW, width: moreW } : null }
}

// What "+N" says on the mouse: the hidden ones, one to a line.
function restText(names) { return names.filter(Boolean).join("\n") }
