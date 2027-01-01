// What goes on now, for the card the mouse on the small island opens (1.124.0): the jobs that work, their pull requests and the
// song. Only what there is to tell, nothing of how it looks: a look of the card (Lines.qml) draws it.
.pragma library
.import "Doing.js" as D

var MOST = 4  // lines; the rest are only counted

function repoOf(url) {
  var m = String(url || "").match(/^https:\/\/github\.com\/([^/]+\/[^/]+)\/pull\/\d+/)
  return m ? m[1].toLowerCase() : ""
}
// Only the same branch in the same repository ties a pull request to a job; nothing is guessed, and the default branch says
// nothing of the work.
function linked(job, pr) {
  return !!job.branch && job.branch !== "main" && job.branch !== "master" && job.branch === pr.branch && !!job.repo && repoOf(pr.url) === String(job.repo).toLowerCase()
}
// `row` is the row of the list (news.py); the number of its checks is in the list of the open ones
function pull(row, open) {
  var o = (open || []).find(function(p) { return p.url === row.url }) || {}
  return { key: row.key, job: row, number: String(row.url || "").split("/").pop(), title: String(row.text || ""),
    check: row.kind === "prfail" ? "fail" : row.kind === "prwait" ? "wait" : "ok", done: Number(o.done) || 0, total: Number(o.total) || 0 }
}
// A job is `{ id, job, pr }`; a pull request that no job has is the same with `job` null
function item(job, pr, first) {
  var j = job || pr.job
  var claude = job && D.isClaude(job) ? job : null  // only a Claude says where its plan is and what it does
  return { id: job ? job.key : pr.key, job: job, pr: pr, first: first,
    title: job ? String((job.topic !== undefined ? job.topic : job.text) || job.name || "") : pr.title, since: j.since,
    steps: D.stepsOf(claude), agents: D.agentsOf(claude), testing: D.testingOf(claude), doing: D.signOf(claude),
    said: job ? String(job.said || "") : "" }
}
// What stands for a row that just went, until its item is gone
function blank(id) {
  return { id: id, job: null, pr: { key: id, job: { since: 0 }, check: "wait", number: "", title: "", done: 0, total: 0 }, title: "", since: 0, steps: null, agents: null, testing: null, doing: "", said: "" }
}
// How far tests are, in percent, by the past runs (never 100); null where that is not known
function testPercent(testing, now) {
  return testing && testing.expect ? Math.floor(100 * D.testFill((now - testing.since) / 1000, testing.expect)) : null
}
// `rows` are rows of the card ({ kind, jobs, big }), `open` the open pull requests, `song` { title, artist, art } or null.
// First the one the mouse is on, then those whose pull request failed, then the jobs, then the other pull requests.
function model(rows, open, song) {
  var prs = (rows || []).filter(function(r) { return r.kind === "prwait" || r.kind === "prfail" })
    .map(function(r) { return { pr: pull(r.jobs[0], open), first: r.big === true } })
  var taken = {}
  var jobs = (rows || []).filter(function(r) { return r.kind === "work" }).map(function(r) {
    var j = r.jobs[0]
    var own = prs.find(function(p) { return !taken[p.pr.key] && linked(j, p.pr.job) })
    if (own) taken[own.pr.key] = true
    return item(j, own ? own.pr : null, r.big === true || !!own && own.first)
  })
  var alone = prs.filter(function(p) { return !taken[p.pr.key] }).map(function(p) { return item(null, p.pr, p.first) })
  var rank = function(i) { return i.first ? 0 : i.pr && i.pr.check === "fail" ? 1 : i.job ? 2 : 3 }
  var all = jobs.concat(alone).map(function(i, n) { return [rank(i), n, i] })
    .sort(function(a, b) { return a[0] - b[0] || a[1] - b[1] }).map(function(x) { return x[2] })
  return { items: all.slice(0, MOST), hidden: Math.max(0, all.length - MOST), music: song || null }
}
