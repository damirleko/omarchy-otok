import QtQuick
import "theme"
import "Notes.js" as N

// What a PR is, for its card and for its row (1.81.0): the readings of it, the words of its bubble, and what a click does.
ListCard {
  id: prBase
  required property var modelData
  readonly property string author: modelData.author || ""  // empty for Damir's own
  readonly property string kind: modelData.kind || ""
  readonly property string number: "#" + String(modelData.url || "").split("/").pop()
  readonly property string tag: author || prBase.overview.prRepo(modelData)
  readonly property bool draft: prBase.overview.prDraft(modelData)
  readonly property bool conflict: modelData.conflict === true
  readonly property int comments: Math.max(0, Math.floor(Number(modelData.comments) || 0))
  readonly property int total: Math.max(0, Math.floor(Number(modelData.total) || 0))
  readonly property int done: Math.max(0, Math.min(total, Math.floor(Number(modelData.done) || 0)))
  readonly property string mark: kind === "prmerged" ? "merged" : draft ? "draft" : kind === "prfail" ? "fail" : kind === "prwait" ? "wait"
    : conflict ? "conf" : comments > 0 && !author ? "comm" : kind === "prdone" ? "ok" : "none"
  readonly property bool ring: mark === "wait" && !author  // Damir's own PR whose checks run: a ring in place of the sign
  readonly property bool red: kind === "prfail" && !author && !prBase.overview.seenHere[modelData.url]  // Damir's own, failing, not seen yet
  readonly property string checks: ({ prfail: "Provjere su pale", prwait: "Provjere traju", prdone: "Provjere su prošle", prmerged: "Spojen" })[kind] || "bez provjera"
  readonly property string sign: ({ merged: "\u{F062D}", draft: "\u{F4DD}", fail: "\u{F015A}", wait: "\u{F0150}", conf: "\u{F0026}", comm: "\u{F0188}", ok: "\u{F05E1}" })[mark] || "\u{F09DE}"
  // The conflict has no word (1.80.1): its sign says it, and the bubble has "sukob s mainom".
  readonly property string word: mark === "merged" ? "spojeno" : author ? ""
    : mark === "comm" ? comments + " " + N.plural(comments, "komentar", "komentara", "komentara") : mark === "wait" && total > 1 ? done + " / " + total : ""
  readonly property color signInk: mark === "merged" ? prBase.overview.signInk.prs : red ? prBase.overview.otok.ink(Theme.urgent)
    : mark === "conf" && !author ? prBase.overview.otok.ink(Theme.urgent) : mark === "comm" ? prBase.overview.otok.ink(Theme.warning)
    : ring || mark === "ok" ? prBase.overview.otok.ink(Theme.accent) : prBase.overview.soft
  // Karlo's round picture in place of his name (1.80.1); without a picture (none cached yet) his name stays.
  readonly property string face: ["karlo", "karlocicko"].indexOf(author.toLowerCase()) >= 0 ? prBase.overview.karloAvatar : ""
  readonly property string stateText: {
    var s = (face || authorTip ? author + " \u00B7 " : "") + (author ? prBase.overview.prRepo(modelData) + " \u00B7 " : "") + (modelData.draft === true ? "nacrt \u00B7 " : "") + checks.toLowerCase()
    return author ? s : s.charAt(0).toUpperCase() + s.slice(1)
  }
  // What the bubble adds to it: the conflict, the comments not settled (Damir's own), how far the checks are.
  readonly property string moreText: [
    conflict ? "sukob s mainom" : "",
    comments > 0 && !author ? comments + " " + N.plural(comments, "neriješen komentar", "neriješena komentara", "neriješenih komentara") : "",
    kind === "prwait" && total > 1 ? done + " od " + total + " provjera gotovo" : ""
  ].filter(function(t) { return t !== "" }).join("\n")
  property bool cut: false  // the title is cut, so the bubble has it whole
  property bool authorTip: false  // the card shows neither Karlo's picture nor a name: the bubble says whose it is
  // A row has no repository (1.81.0): for Damir's own PRs it is the first line of the bubble.
  property bool rowTip: false
  tipWords: (cut ? modelData.text + "\n" : "") + (rowTip && !author ? prBase.overview.prRepo(modelData) + "\n" : "") + stateText + (moreText ? "\n" + moreText : "")
  Accessible.name: number + " " + (modelData.text || "") + (word ? " " + word : "")
  onClicked: prBase.overview.otok.openPr(modelData)
  onRightClicked: { prBase.overview.otok.seenPr(modelData); var s = Object.assign({}, prBase.overview.seenHere); s[modelData.url] = true; prBase.overview.seenHere = s }
}
