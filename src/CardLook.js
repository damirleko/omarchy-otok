// What the looks of the card the mouse opens share that is no drawing (CardLook.qml and its looks): how many steps are still
// told one by one, and which color a job has. No QML here, so it can be tested without drawing.
.pragma library

var MOST_STATIONS = 12  // more steps would be dust: one line, with the exact "n/of" under it

// id -> the number of its color. A line keeps its color while it lives; a new one takes the least used, and Amp likes the third.
function paint(before, items) {
  var out = {}, used = [0, 0, 0, 0]
  items.forEach(function(i) { var c = (before || {})[i.id]; if (c !== undefined && out[i.id] === undefined) { out[i.id] = c; used[c]++ } })
  items.forEach(function(i) {
    if (out[i.id] !== undefined) return
    var want = i.job && i.job.app === "amp" && !used[2] ? 2 : used.indexOf(Math.min.apply(null, used))
    out[i.id] = want
    used[want]++
  })
  return out
}
