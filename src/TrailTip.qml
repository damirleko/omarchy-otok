import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "LinearInk.js" as LI

// Otok 1.106.0: the details of the row of the trail under the mouse, beside the card at the height of the row (Damir, 25.12.2026.).
// The delay, ground and edge are Tip's (its own word is empty). It takes no mouse: it lies outside the mask of the island.
// Checks and a conflict are said only for a pull request that is still open, from the fresh list (otok.openPrs); those of the row are old.
Tip {
  id: tip
  property var otok: null
  property var row: null  // the row of the trail, null when the mouse is on none
  property real cardX: 0  // the card it stands beside
  property real cardWidth: 0
  property real rowY: 0  // the middle of the row, on the screen
  property real screenWidth: 0
  property real screenHeight: 0
  readonly property real gap: Style.space(6)
  readonly property real edge: Style.space(12)

  readonly property var r: row || ({})
  readonly property string kind: String(r.kind || "")
  readonly property bool linear: kind.indexOf("linear") === 0
  readonly property bool main: kind.indexOf("main") === 0
  readonly property var openPr: {
    if (!otok || linear || main || kind === "karlomerged" || kind === "karloclosed") return null
    return (otok.openPrs || []).find(function(p) { return p.url === tip.r.url && p.kind !== "prmerged" }) || null
  }
  // Linear's: the state and the importance of the task as it is now; those of the row are from when the event came,
  // so they are said only until the next reading: a task that is no longer in it is done, canceled or somebody else's.
  readonly property var task: {
    if (!linear || !otok) return r
    return (otok.linearTasks || []).find(function(t) { return t.id === tip.r.ident }) || (otok.linearAt > (r.at || 0) ? ({}) : r)
  }
  readonly property string title: linear ? (String(r.ident || "") + " " + String(r.title || "")).trim() : String((main ? r.title : r.text || r.title) || "")
  readonly property string said: main || kind === "linearcomment" ? String(r.text || "") : ""
  readonly property string author: String(r.author || "")
  readonly property string what: ({ karloopen: "Karlo otvorio", karlomerged: "Karlo spojio", karloapproved: "Karlo odobrio", karlochanges: "Karlo traži izmjene", karloclosed: "Karlo zatvorio",
    prconf: "Nastao sukob", mainok: "Spojen · provjere prošle", mainfail: "Spojen · provjere pale" })[kind]
    || (linear ? (/^karlo(cicko)?$/i.test(author) ? "Karlo · " : author !== "" ? author + " · " : "") + (kind === "linearcomment" ? "komentar" : "novi zadatak") : "")
  // "danas u 11:34", "jučer u 18:10", "12.12. u 9:05"; a conflict has only the time it was noted (as trailAgo).
  readonly property string when: {
    var t = kind === "prconf" || !(r.made > 0) ? r.at : r.made
    if (!(t > 0) || !otok) return ""
    var d = new Date(t), now = new Date(otok.now)
    var days = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(d.getFullYear(), d.getMonth(), d.getDate())) / 86400000)
    return (days === 0 ? "danas" : days === 1 ? "jučer" : Qt.formatDate(d, "d.M.")) + " u " + Qt.formatTime(d, "H:mm")
  }
  readonly property var checks: {
    var p = openPr, out = []
    if (!p) return out
    if (p.kind === "prdone") out.push({ glyph: "\u{F012C}", text: "Provjere su prošle", tone: otok.ink(Theme.green) })
    else if (p.kind === "prwait") out.push({ glyph: "\u{F0150}", text: "Provjere traju" + (p.total > 1 ? " " + p.done + "/" + p.total : ""), tone: otok.ink(Theme.warning) })
    else if (p.kind === "prfail") out.push({ glyph: "\u{F0156}", text: "Provjere su pale", tone: otok.ink(Theme.urgent) })
    // Only true: the list says false also when GitHub does not know yet.
    if (p.conflict === true) out.push({ glyph: "\u{F0026}", text: "Sukob s mainom", tone: otok.ink(Theme.urgent) })
    return out
  }
  function dim(part) { return otok ? otok.dim(part) : Commons.Color.popups.text }

  // From the data, not from the lines' own `visible`, which follows their parent's and would stay false.
  readonly property bool counted: r.adds > 0 || r.dels > 0 || r.files > 0
  readonly property bool placed: !linear && !!r.repo
  text: row ? " " : ""
  width: Style.space(278)
  height: body.implicitHeight + Style.space(26)
  radius: Theme.radius(Style.space(16))
  // Right of the card; left of it when there is no room there; never past an edge of the screen.
  x: {
    var right = cardX + cardWidth + gap
    var at = right + width <= screenWidth - edge ? right : cardX - gap - width
    return Math.round(Math.max(edge, Math.min(screenWidth - edge - width, at)))
  }
  y: Math.round(Math.max(Style.bar.sizeHorizontal + gap, Math.min(screenHeight - edge - height, rowY - height / 2)))

  component Word: Plain { elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall }
  component Line: Plain { width: parent.width; font.pixelSize: Style.font.bodySmall }
  Column {
    id: body
    x: Style.space(15); y: Style.space(13)
    width: parent.width - 2 * x
    spacing: Style.space(11)
    Plain { objectName: "trailTipTitle"; width: parent.width; font.pixelSize: Style.font.body; font.bold: true; wrapMode: Text.Wrap; maximumLineCount: 4; text: tip.title }
    Row {
      width: parent.width; spacing: Style.space(13)
      KarloFace { id: face; objectName: "trailTipFace"; size: Style.space(32); otok: tip.otok; job: tip.r; initials: tip.linear ? String(tip.r.initials || "") : "" }
      Column {
        width: parent.width - face.width - parent.spacing
        anchors.verticalCenter: parent.verticalCenter
        Line { objectName: "trailTipWhat"; visible: text !== ""; color: tip.dim(0.8); text: tip.what }
        Line { objectName: "trailTipWhen"; visible: text !== ""; color: tip.dim(0.6); text: tip.when }
      }
    }
    Line { objectName: "trailTipSaid"; visible: text !== ""; wrapMode: Text.Wrap; maximumLineCount: 5; color: tip.dim(0.8); text: tip.said }
    Column {
      visible: tip.counted || tip.placed
      width: parent.width; spacing: Style.space(2)
      Row {
        objectName: "trailTipStats"
        visible: tip.counted
        spacing: Style.space(10)
        Word { objectName: "trailTipAdds"; visible: tip.r.adds > 0 || tip.r.dels > 0; color: Theme.adds; text: "+" + (tip.r.adds || 0) }
        Word { objectName: "trailTipDels"; visible: tip.r.adds > 0 || tip.r.dels > 0; color: Theme.dels; text: "−" + (tip.r.dels || 0) }
        Word {
          objectName: "trailTipFiles"; visible: tip.r.files > 0; color: tip.dim(0.7)
          text: tip.r.files > 0 && tip.otok ? tip.r.files + " " + tip.otok.plural(tip.r.files, "datoteka", "datoteke", "datoteka") : ""
        }
      }
      Line { objectName: "trailTipRepo"; visible: tip.placed; color: tip.dim(0.6); text: String(tip.r.repo || "") }
    }
    Column {
      visible: tip.checks.length > 0
      width: parent.width; spacing: Style.space(2)
      Repeater {
        model: tip.checks
        Row {
          id: check
          required property var modelData
          spacing: Style.space(6)
          Word { color: check.modelData.tone; text: check.modelData.glyph }
          Word { objectName: "trailTipCheck"; color: check.modelData.tone; text: check.modelData.text }
        }
      }
    }
    // Linear's: the state and the importance, each with its sign.
    Column {
      visible: tip.linear && (!!tip.task.stateName || tip.task.priority > 0)
      width: parent.width; spacing: Style.space(4)
      Row {
        visible: !!tip.task.stateName
        spacing: Style.space(7)
        LinearSign { kind: "state"; stateType: String(tip.task.state || ""); size: Style.space(14) }
        Word { objectName: "trailTipState"; color: tip.dim(0.8); text: String(tip.task.stateName || "") }
      }
      Row {
        visible: tip.task.priority > 0
        spacing: Style.space(7)
        LinearSign { kind: "prio"; level: Number(tip.task.priority) || 0; size: Style.space(14) }
        Word { objectName: "trailTipPrio"; color: tip.dim(0.8); text: LI.prioWord(tip.task.priority) }
      }
    }
  }
}
