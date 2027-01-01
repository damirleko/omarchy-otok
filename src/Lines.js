// The drawing of the look "Linije" (Lines.qml): where the things of a line lie and which color it has. No QML here, so it can be
// tested without drawing.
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
// The places along a line from `a` to `b` (the end of the line, where a pull request stands). `fill`: how far tests are, 0 to 1, or null.
// mode: "steps" (a station for each step), "bar" (too many of them), "test" (a tunnel), "flow" (no steps), "pr" (only a pull request)
function layout(item, a, b, fill) {
  // Where nothing says how far the job is, the train stands at one place in the middle; in tests of unknown length at the mouth
  // of the tunnel.
  var len = b - a, o = { mode: "flow", start: a, end: b, stations: [], train: a + 0.5 * len, tunnel: null }
  if (!item.job) { o.mode = "pr"; o.start = a + 0.72 * len; o.train = o.start; return o }
  if (item.testing) {
    o.mode = "test"
    o.tunnel = [a + 0.3 * len, a + 0.85 * len]
    o.train = o.tunnel[0] + (o.tunnel[1] - o.tunnel[0]) * (fill === null ? 0 : fill)
  } else if (item.steps) {
    var t = item.steps, part = len / (t.of + 1)
    o.mode = t.of > MOST_STATIONS ? "bar" : "steps"
    o.train = a + t.n * part
    if (o.mode === "steps") for (var i = 1; i <= t.of; i++) o.stations.push(a + i * part)
  }
  return o
}
