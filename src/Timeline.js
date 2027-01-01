// The day in the big overview (1.69.0): what is merged and where it is quiet. How many cards show is the height of their area
// (Overview.qml, 1.75.0). Only the arithmetic is here; how it looks is Overview.qml.
.pragma library

var PAUSE_MS = 3 * 3600000  // this quiet between two neighbours is a row of its own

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

// 1.80.1: "5h"; the moon before it is drawn by the row (Overview.qml).
function hoursText(ms) { return Math.round(ms / 3600000) + "h" }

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
