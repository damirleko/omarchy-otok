// What a Claude that works is doing, for the card of the big overview and the row of the small card (ActivityCard.qml, IslandRow.qml).
// watch.py reads all of it from the transcript: the sign of what it does now, the step of its plan and how full the conversation is
// (a number, never what is in it).
.pragma library

var MARKS = {
  write: { glyph: "\u{F03EB}", tint: "#E3B341" }, run: { glyph: "\u{F018D}", tint: "#58A6FF" },
  read: { glyph: "\u{F0349}", tint: "#BC8CFF" }, test: { glyph: "\u{F0093}", tint: "#3FB950" } }

// {n, of, text} of the plan, or null when it has no step to show
function stepsOf(j) {
  var t = j && j.steps
  return t && typeof t.n === "number" && typeof t.of === "number" && t.of > 1 && t.n >= 1 && t.n <= t.of ? t : null
}
function signOf(j) { return j && MARKS[j.doing] ? j.doing : "" }
// How full its conversation is, in percent; 0 where watch.py tells none (under 80 %, or nothing known)
function loadOf(j) {
  var n = j ? Number(j.load) : 0
  return n >= 80 && isFinite(n) ? Math.floor(n) : 0
}
// {since, expect} of a run of tests that goes on (watch.py, 1.78.0): `since` is when it began (ms), `expect` how long the past runs of the same
// command took, in seconds (0: not known, so there is no line to fill); null when no test runs
function testingOf(j) {
  var t = j && j.testing
  if (!t || typeof t.since !== "number" || !isFinite(t.since)) return null
  var e = Number(t.expect)
  return { since: t.since, expect: isFinite(e) && e > 0 ? e : 0 }
}
// How full the line of a run is, 0 to 1: it follows the clock of the past runs, goes slower and slower and never gets to the end,
// so the end is only the real result. 0 where the time is not known.
var TEST_MOST = 0.95
function testFill(elapsed, expect) {
  var s = Number(elapsed), e = Number(expect)
  if (!(s > 0) || !(e > 0) || !isFinite(s) || !isFinite(e)) return 0
  return TEST_MOST * (1 - Math.exp(-2.2 * s / e))
}
// {n, done, text} of the helper agents that still work (watch.py), or null when there is nothing to tell
function agentsOf(j) {
  var a = j && j.agents
  if (!a || typeof a.n !== "number" || typeof a.done !== "number" || a.n < 1 || a.done < 0 || a.done >= a.n) return null
  return { n: a.n, done: a.done, text: a.n === 1 ? String(a.text || "") : "" }
}
// "4 podagenta"; one helper is what it does (its task), when that is known
function agentsWords(a) {
  if (!a) return ""
  if (a.n === 1 && a.text) return a.text
  var one = a.n % 10 === 1 && a.n % 100 !== 11, few = a.n % 10 >= 2 && a.n % 10 <= 4 && !(a.n % 100 >= 12 && a.n % 100 <= 14)
  return a.n + " " + (one ? "podagent" : few ? "podagenta" : "podagenata")
}
// How long a result of tests stands on the card, from when the card first saw it
var RESULT_MS = 6000
function stepTip(t) { return t ? "Korak " + t.n + " od " + t.of + (t.text ? ": " + String(t.text) : "") : "" }
function loadTip(n, percent) { return n > 0 ? "Razgovor je pun " + percent(n) : "" }
// A Claude, wherever it runs: Claude Desktop, a terminal, T3 Code
function isClaude(j) { return !!j && (j.app === "claude" || j.app === "terminal" || j.app === "t3") }
