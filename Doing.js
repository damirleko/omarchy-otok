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
function stepTip(t) { return t ? "Korak " + t.n + " od " + t.of + (t.text ? ": " + String(t.text) : "") : "" }
function loadTip(n, percent) { return n > 0 ? "Razgovor je pun " + percent(n) : "" }
// A Claude, wherever it runs: Claude Desktop, a terminal, T3 Code
function isClaude(j) { return !!j && (j.app === "claude" || j.app === "terminal" || j.app === "t3") }
