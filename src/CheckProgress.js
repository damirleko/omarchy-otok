// How far the checks of a pull request are (1.126.0), said once for every look of the pill (CheckMark.qml). `row` is a row of
// the list (news.py): { kind: prwait | prfail | prdone, done, total, failed }.
.pragma library

var MOST = 5  // dots; more checks are shortened in proportion

function count(v) { return Math.max(0, Math.floor(Number(v) || 0)) }

function progress(row) {
  var kind = row ? row.kind : ""
  var state = kind === "prfail" ? "fail" : kind === "prdone" ? "ok" : "wait"
  var total = count(row && row.total)
  // What still runs never looks done: one is left, whatever is counted as finished.
  var done = state === "ok" ? total : Math.min(count(row && row.done), state === "wait" ? Math.max(0, total - 1) : total)
  var failed = state === "fail" ? Math.max(1, Math.min(count(row && row.failed), Math.max(1, total))) : 0
  done = Math.max(done, Math.min(failed, total))  // a failed one has finished
  return { state: state, done: done, total: total, failed: failed, unknown: state === "wait" && total <= 1,  // one check, or a number GitHub did not say
    share: state === "ok" ? 1 : total ? done / total : 0 }
}

// One word for each dot: "ok", "fail" or "wait". A failed one is always seen, whatever is cut off; with all finished none
// waits, and while one still runs at least one does.
function dots(p) {
  var n = Math.max(1, Math.min(MOST, p.total))
  var running = p.done < p.total || p.state === "wait"
  var red = p.failed ? Math.min(running && n > 1 ? n - 1 : n, Math.max(1, Math.floor(p.failed * n / Math.max(1, p.total)))) : 0
  var green = !running ? n - red : Math.max(0, Math.min(n - red - 1, Math.floor(Math.max(0, p.done - p.failed) * n / Math.max(1, p.total))))
  var out = []
  for (var i = 0; i < n; i++) out.push(i < green ? "ok" : i < green + red ? "fail" : "wait")
  return out
}
