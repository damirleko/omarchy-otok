// The cards of what goes on now, on top of the big overview (1.70.0): which activities there are, in what order, how
// many cards fit and how wide they are. Only the arithmetic is here; how a card looks is ActivityCard.qml.
.pragma library

var MOST = 3  // cards in the row; what is more is behind "+N"
var MUSIC_W = 300  // the card of the music (1.77.0): this wide beside others, at most a third when there are three
var PAUSE_KEEP_MS = 10 * 60000  // a song paused for longer is no activity when the overview opens

// Paused longer than the time that keeps it; `pausedAt` 0 is not known (it is then not old).
function pausedOld(pausedAt, now) { return pausedAt > 0 && now - pausedAt > PAUSE_KEEP_MS }

// The activities in their order: the recording, the music, the agents that work, the checks of a merge on main (1.78.0), the reminders.
// Amp's agents have no card (they stay in the line of the day).
// `o`: { rec: bool, music: bool, works: [{ id, app }], mains: [{ key }], reminders: [{ timer }] }.
// Every activity has a key that stays the same as long as it lasts: the card is tied to it.
function collect(o) {
  var out = []
  if (o.rec) out.push({ kind: "rec", id: "rec" })
  if (o.music) out.push({ kind: "music", id: "music" })
  ;(o.works || []).forEach(function(w) { if (w.app !== "amp") out.push({ kind: "agent", id: "agent:" + w.id, rid: w.id }) })
  ;(o.mains || []).forEach(function(m) { out.push({ kind: "main", id: m.key, mkey: m.key }) })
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
// (the gap between them is on the line between the columns), 3 are thirds, more are three and the narrow "+N". The card of the music
// (`kinds`: the kind of each activity, in order; 1.77.0) is narrower: `musicW`, but no more than the equal share, and the others share
// the rest; alone it is the whole width, in one row (`wide`; 1.91.0). `tall`: the row has the card of the music among others and is higher.
function layout(total, count, gap, moreW, kinds, musicW) {
  var s = split(count), more = s.rest > 0 ? moreW + gap : 0
  var avail = total - 2 * gap - (s.shown - 1) * gap - more
  var at = (kinds || []).slice(0, s.shown).indexOf("music")
  var w = s.shown > 0 ? avail / s.shown : 0
  var wide = w
  if (at >= 0) {
    if (s.shown > 1) {
      w = Math.min(musicW || MUSIC_W, w)
      wide = (avail - w) / (s.shown - 1)
    }
  }
  var cards = [], x = gap
  for (var i = 0; i < s.shown; i++) {
    var cw = at < 0 ? w : i === at ? w : wide
    cards.push({ x: x, width: cw })
    x += cw + gap
  }
  return { cards: cards, rest: s.rest, tall: at >= 0 && s.shown > 1, wide: at >= 0 && s.shown === 1, more: s.rest > 0 ? { x: total - gap - moreW, width: moreW } : null }
}

// What "+N" says on the mouse: the hidden ones, one to a line.
function restText(names) { return names.filter(Boolean).join("\n") }
