// The line of the day in the big overview (1.69.0): what is merged, where it is quiet, how many rows show.
// Only the arithmetic is here; how it looks is Overview.qml.
.pragma library

var PAUSE_MS = 3 * 3600000  // this quiet between two neighbours is a row of its own
var ROWS = 8  // rows before it scrolls, the agents in them
var ROWS_CARDS = 6  // the same, while the cards of what goes on stand over it (1.70.0); more only where there is room
var MIN_EVENTS = 5  // but with agents there are always this many events, if there are so many

// Jobs of today and groups of notifications, newest first. A group is one event, at the time of its newest.
function merge(jobs, groups) {
  var out = []
  ;(jobs || []).forEach(function(j) { out.push({ kind: "job", id: j.id || "at:" + j.at, at: j.at, job: j }) })
  ;(groups || []).forEach(function(g) {
    var at = 0
    g.notes.forEach(function(n) { at = Math.max(at, n.at) })
    out.push({ kind: "note", id: "note:" + g.key, at: at, group: g })
  })
  // Stable: what was equal keeps its order, jobs before notifications.
  return out.map(function(e, i) { return [e, i] }).sort(function(a, b) { return b[0].at - a[0].at || a[1] - b[1] }).map(function(p) { return p[0] })
}

function hoursText(ms) { return Math.round(ms / 3600000) + " h mirno" }

// A row of quiet between two events that are 3 h or more apart: measured from one event to the next, not to now.
function withPauses(events) {
  var out = []
  events.forEach(function(e, i) {
    if (i > 0 && events[i - 1].at - e.at >= PAUSE_MS)
      out.push({ kind: "pause", id: "pause:" + e.id, text: hoursText(events[i - 1].at - e.at) })
    out.push(e)
  })
  return out
}

// How many rows (a pause is no row) show before the rest scrolls: 8 with the agents, never fewer than 5 events; 6 under cards.
function rowLimit(agents, events, cards) { return Math.min(agents + events, Math.max(cards ? ROWS_CARDS : ROWS, agents + MIN_EVENTS)) }

// The agents first (no pause after them: "now" is not an event), the count of those not shown, then the events.
function build(agentIds, events, more) {
  var out = agentIds.map(function(id) { return { kind: "agent", id: "agent:" + id, agent: id } })
  if (more > 0) out.push({ kind: "more", id: "more", n: more })
  return out.concat(withPauses(events))
}

// What a row needs to be told apart, as text: the line is rebuilt only when this changes, not at every reading.
// A row reads the rest (words, icon, steps) from the live data by its id.
function key(items) {
  return JSON.stringify(items.map(function(i) {
    return { kind: i.kind, id: i.id, agent: i.agent || "", at: i.at || 0, n: i.n || 0, text: i.text || "", count: i.group ? i.group.notes.length : 0 }
  }))
}
