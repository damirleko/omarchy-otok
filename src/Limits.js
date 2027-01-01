.pragma library

// The limit widgets (1.73.0): the pure parts, so a test can ask them directly.

var PERIOD = { "5h": 18000, "tj": 604800 }  // seconds in the period of a limit (news.py: short)

// How long, in the short English words of the limit widgets: 45m, 1h 12m, 2d 6h. At least a minute, as Service.renewsIn.
function span(sec) {
  var m = Math.max(1, Math.floor(sec / 60)), h = Math.floor(m / 60), d = Math.floor(h / 24)
  if (m < 60) return m + "m"
  if (h < 24) return h + "h" + (m % 60 ? " " + (m % 60) + "m" : "")
  return d + "d" + (h % 24 ? " " + (h % 24) + "h" : "")
}

// How much of the period of a limit has passed (0 to 1), or -1 where there is no way to say: no `resetsAt`, or it is over.
function elapsed(l, nowSec) {
  var reset = l && l.resetsAt || 0
  if (!(reset > nowSec)) return -1
  var period = PERIOD[l.short] || PERIOD.tj
  return Math.max(0, Math.min(1, 1 - (reset - nowSec) / period))
}

// Is `a` nearer to its end than `b`: one that is old or waits comes last, then least left, then the one that renews first.
function nearer(a, b, left) {
  var muted = function(l) { return l.stale === true || l.blocked === true }
  if (muted(a) !== muted(b)) return muted(b)
  if (left(a) !== left(b)) return left(a) < left(b)
  return (a.resetsAt || 0) > 0 && ((b.resetsAt || 0) === 0 || a.resetsAt < b.resetsAt)
}

// The limit nearest to its end, or null.
function nearest(limits, left) {
  var best = null
  limits.forEach(function(l) { if (best === null || nearer(l, best, left)) best = l })
  return best
}

// The account of a limit card as a sign (1.80.1): Claude's (and its plan, "Max", "Pro", as the rest), Gemini's and Google's, which have no
// word beside it. null for any other name: that stays a word.
function accountMark(name) {
  var n = String(name || "").trim()
  if (n === "Claude" || n.indexOf("Claude ") === 0) return { glyph: "\u273B", kind: "claude", color: "#D97757", rest: n.slice(6).trim() }
  if (n === "Gemini") return { glyph: "\u2726", kind: "gemini", color: "#4E82EE", rest: "" }
  if (n === "Google") return { glyph: "G", kind: "google", color: "#4285F4", rest: "" }
  return null
}
