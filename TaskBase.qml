import QtQuick
import "theme"
import "LinearInk.js" as LI

// What a task of Linear's is, for its card and for its row (1.81.0): the readings of it, the words of its bubble, and what a click does. The title is somebody
// else's text: it is only ever shown as plain text.
ListCard {
  id: tb
  required property var modelData
  // What Linear said with what was just chosen on top of it (1.82.0); a service without the choices (a test) shows what it was told.
  readonly property var lv: tb.overview.linearLiveOf(modelData)
  readonly property string ident: String(modelData.id || "")
  readonly property string title: String(modelData.title || "")
  readonly property int prio: Math.max(0, Math.min(4, Math.floor(Number(lv.priority) || 0)))
  readonly property string stateType: String(lv.state || "")
  readonly property var pr: modelData.pr && typeof modelData.pr === "object" ? modelData.pr : null
  readonly property var prNow: pr ? tb.overview.prByUrl(pr.url) : null
  readonly property string prMark: !pr ? "" : pr.kind === "merged" ? "merged" : prNow && prNow.conflict === true ? "conf" : "open"
  readonly property string prSign: ({ merged: "\u{F062D}", conf: "\u{F0026}", open: "\u{F04C2}" })[prMark] || ""
  readonly property color prInk: prMark === "conf" ? tb.overview.otok.ink(Theme.urgent) : tb.overview.signInk.prs
  readonly property string prioWord: LI.prioWord(prio)
  readonly property string prWord: ({ merged: "PR spojen", conf: "PR ima sukob", open: "PR otvoren" })[prMark] || ""
  readonly property string branch: String(modelData.branchName || "").trim()
  property bool cut: false  // the title is cut, so the bubble has it whole
  property bool detail: false  // 1.83.0: the big card spread over the list, with the details of the task
  property bool under: false  // 1.111.0: a small card under the PRs; its details open above, in Linear's list
  ink: prio === 1 ? tb.overview.linearInk.urgent : tb.overview.linearInk.lilac
  away: !detail && tb.overview.growFrom !== null && tb.overview.shownDetail === ident
  tipWords: lv.note ? lv.note : detail ? "" : [cut ? title : "", [lv.stateName || "", prioWord, prWord].filter(function(t) { return t !== "" }).join(" \u00B7 ")].filter(function(t) { return t !== "" }).join("\n")
  Accessible.name: ident + " " + title
  // 1.83.0: a click shows the details on the island; Linear itself opens with the round button (a service without details opens Linear, as before).
  onClicked: {
    if (detail) return
    if (under) { tb.overview.openTaskDetail(modelData); return }
    if (!tb.overview.otok.linearDetailOpen) { tb.overview.otok.linearOpen(modelData); return }
    var v = tb.overview  // the big card is gone by the time the call returns
    v.clickedId = ident
    v.otok.linearDetailOpen(modelData)
    v.clickedId = ""
  }
  // Why a change did not go through: said in the overview's bubble while it stays, and gone with it.
  property string noted: ""
  onLvChanged: {
    if (lv.note) { tb.overview.tipOn(tb, lv.note); noted = lv.note }
    else if (noted !== "") { if (tb.overview.tipRow === tb && tb.overview.tipText === noted) tb.overview.tipOff(tb); noted = "" }
  }
}
