import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Notes.js" as N
import "Timeline.js" as TL
import "Activities.js" as AC
import "LinearInk.js" as LI
import "Buttons.js" as B

// Overview card (1.70.0): on top, over both sides, a card for each thing that goes on (the recording, the music, the agents
// that work, the reminders); under them, on the left, who asks, the open pull requests and the quick notes; on the right
// Amp's places (only while Amp works), the day (1.75.0: cards of the jobs done and the notifications, newest first, with the agents
// that have no card; the big card and a list beside it, or small cards only) and the limits as widgets (1.73.0: a big card for the active Claude, small ones for the rest; the notes are
// cards too, in an area as high). Both sides are as wide. The quick icons are in the foot. A part with nothing
// in it is not shown.
Item {
  id: view
  required property var otok
  required property var rows  // who asks, then who works; they stand still while typing an answer
  required property var fresh  // id -> a row with what is new in it
  required property int more
  required property bool live
  readonly property var asks: rows.filter(function(r) { return r.kind !== "work" })
  readonly property var works: rows.filter(function(r) { return r.kind === "work" })
  readonly property color soft: otok.dim(0.65)
  // What goes on now (1.70.0). The row of cards stands still while the mouse is on the overview (1.107.0: a card that came
  // would push everything under the mouse) and while a note or an answer is typed; when that is over it takes what there
  // is at once. A question of an agent comes in all the same.
  property bool musicOld: false  // a song paused for long when the overview opened is no activity
  readonly property bool musicPlays: !!otok.music && otok.music.isPlaying === true
  onMusicPlaysChanged: if (musicPlays) musicOld = false  // once it plays it is an activity again, whatever it was
  readonly property bool musicOn: !!otok.music && (otok.music.isPlaying === true || !musicOld)
  readonly property var actsNow: AC.collect({
    rec: otok.film.rec > 0, music: musicOn, mains: otok.mains, reminders: otok.film.reminders,
    works: works.map(function(r) { var j = (fresh[r.id] || r).jobs[0] || {}; return { id: r.id, app: j.app } }) })
  property var acts: []
  property var hotAsks: ({})
  readonly property bool still: otok.hovered === true || otok.typingKey !== "" || Object.keys(hotAsks).length > 0
  function askHot(id, on) {
    if (!!hotAsks[id] === on) return
    var next = Object.assign({}, hotAsks)
    if (on) next[id] = true; else delete next[id]
    hotAsks = next
  }
  // What Damir takes away himself with a click on a card (a reminder, the recording) goes at once, also while the row
  // stands still; nothing else comes or goes with it.
  property var byHand: ({})
  function takeByHand(id) { byHand[id] = true }
  function takeActs() {
    var now = actsNow
    var next = !still ? now : acts.filter(function(a) { return !byHand[a.id] || now.some(function(b) { return b.id === a.id }) })
    if (!still) byHand = ({})
    if (AC.key(next) !== AC.key(acts)) acts = next
  }
  onActsNowChanged: takeActs()
  onStillChanged: takeActs()
  // The agents that have a card are not in the line of the day. Nor is one that the mouse keeps from a card it would
  // otherwise get (it would come under the mouse as a row and leave it again); one behind "+N" is, and so is one that waits
  // for the end of typing.
  readonly property var carded: {
    var now = actsNow, shown = acts  // actsNow first: read late, it would change `acts` in the middle of this binding
    var out = AC.carded(shown)
    if (otok.hovered !== true || otok.typingKey !== "") return out
    return out.concat(AC.carded(now).filter(function(rid) { return !shown.some(function(a) { return a.rid === rid }) }))
  }
  // The top over both sides: the row of cards, then the questions of the agents. When its height changes while the
  // overview is open it slides there (1.107.0); the island's window goes with it (`sliding`), so its edge cuts nothing.
  property real stripH: strip.height
  property real askH: asking.implicitHeight
  Behavior on stripH { enabled: view.slides; NumberAnimation { id: stripSlide; duration: Style.duration(220); easing.type: Easing.OutCubic } }
  Behavior on askH { enabled: view.slides; NumberAnimation { id: askSlide; duration: Style.duration(220); easing.type: Easing.OutCubic } }
  readonly property bool slides: warm && !settingsOn && !Style.reduceMotion
  readonly property bool sliding: stripSlide.running || askSlide.running
  readonly property real bandH: stripH + askH
  readonly property real pad: Style.space(18)
  // A long list shows this many rows and scrolls the rest in the same place, with no "Još" row
  // (Damir, 14.12.2026.; the row went 15.12.2026.).
  // Each of the four areas (the list, the day, the quick notes, the limits) is this high, with a row of cards on top or without it (1.100.0).
  readonly property real areaH: Style.space(162)
  readonly property int prMost: 4  // cards in the area of the PRs: four of 36 and three gaps of 6 make areaH
  // The view of the PRs (1.75.0, the choice is kept by the service): "cards" is the big card and small ones, "rows" is a row for each (1.81.0).
  // Linear's tasks have a view of their own (1.81.0); a service that lacks it (a test) is "cards".
  readonly property bool prsRows: otok.prsView === "rows"
  readonly property bool linearRows: otok.linearView === "rows"
  // 1.84.0: "Ploča", a column for each state; it lies over the list of cards, which keeps the height of the area.
  readonly property bool linearBoard: linearOn && otok.linearView === "board"
  readonly property real boardCardH: Style.space(62)
  // The view of the day (1.75.0): "cards" is the big card and small ones beside it, "rows" small ones only.
  readonly property bool todayRows: otok.todayView === "rows"
  readonly property real prCardH: Style.space(36)
  // The view "Redci" (1.81.0): low rows, seven of them whole in the area (7 x 21 + 6 x 2 = 159, under areaH). Cards keep prCardH and their gap of 6.
  readonly property real lineH: Style.space(21)
  readonly property real lineGap: Style.space(2)
  readonly property int lineMost: 7
  // Rows that are shown (not just chosen: the kind of row changes after the rows are gone, see retarget), how many of them the area has at least.
  readonly property int listMost: listLines ? lineMost : prMost
  // The room of the number of a PR and of the identifier of a task: the longest of those in the list, so a long one (#12345, DESIGN-123) never reaches the title and a short one leaves no gap.
  FontMetrics { id: numberFont; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
  FontMetrics { id: identFont; font.family: Style.font.family; font.pixelSize: Style.font.caption }
  readonly property real numberRoom: {
    var most = 0, f = numberFont.font.pixelSize
    prsRaw.forEach(function(p) { most = Math.max(most, numberFont.advanceWidth("#" + String(p.url || "").split("/").pop())) })
    return f > 0 ? Math.ceil(most) : 0
  }
  FontMetrics { id: boldIdentFont; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: true }  // a small card of a task writes it bold
  function longestIdent(metrics) {
    var most = 0, f = metrics.font.pixelSize
    linearRaw.forEach(function(t) { most = Math.max(most, metrics.advanceWidth(String(t.id || ""))) })
    return f > 0 ? Math.ceil(most) : 0
  }
  readonly property real identRoom: longestIdent(identFont)
  readonly property real boldIdentRoom: longestIdent(boldIdentFont)
  readonly property real boldNumberRoom: {  // a tall small card of a PR writes the number as a task's identifier is written
    var most = 0, f = boldIdentFont.font.pixelSize
    prsRaw.forEach(function(p) { most = Math.max(most, boldIdentFont.advanceWidth("#" + String(p.url || "").split("/").pop())) })
    return f > 0 ? Math.ceil(most) : 0
  }
  function prDraft(p) { return p.draft === true && p.kind !== "prfail" && p.kind !== "prwait" }
  // Which PR is the big one: Damir's first with failing checks; else (1.76.0) Damir's first whose checks run; else Damir's first
  // finished one that is no draft; else the first of the list, whose ever it is. Karlo's PR is never red, but it can be the big one.
  // One that was just merged (and stays a moment, saying so) is still what it was.
  function prPick(p) { return p.kind === "prmerged" ? "prdone" : p.kind }
  readonly property int bigPrAt: {
    var list = prsFiltered
    var at = list.findIndex(function(p) { return !p.author && p.kind === "prfail" })
    if (at < 0) at = list.findIndex(function(p) { return !p.author && p.kind === "prwait" })
    if (at < 0) at = list.findIndex(function(p) { return !p.author && prPick(p) === "prdone" && !prDraft(p) })
    return at >= 0 ? at : list.length > 0 ? 0 : -1
  }
  readonly property var bigPr: bigPrAt >= 0 ? prsFiltered[bigPrAt] : null
  // The big card is kept by its address, so it stays the same card (and its motion goes on) while the readings change.
  readonly property string bigUrl: bigPr ? String(bigPr.url) : ""
  function prByUrl(url) { return prsRaw.find(function(p) { return p.url === url }) || null }
  // The motion of the big card (1.76.0), only while the overview has been open for a moment, never for what already stands
  // there when it opens. fxUrl is the card it is for; with Style.reduceMotion nothing moves, the new state is simply there.
  property bool warm: false
  Timer { id: warming; interval: 700; onTriggered: view.warm = true }
  onLiveChanged: { listPick = false; limitsPick = false; jotPick = false; pickKey = ""; warm = false; if (live) warming.restart(); else { warming.stop(); clearSearch(); branchToastTimer.stop(); branchToastText = "" } }
  property string fxUrl: ""
  property real fxHot: 0  // the card turns red, then calms (0 to 1 and back)
  property real fxShake: 1  // the triangle shakes while this goes 0 to 1
  property real fxPop: 1  // the new sign comes in, a little too big first
  property var prSnap: ({})
  SequentialAnimation {
    id: fxHotAnim
    NumberAnimation { target: view; property: "fxHot"; from: 0; to: 1; duration: Style.duration(300); easing.type: Easing.OutCubic }
    PauseAnimation { duration: Style.duration(1000) }
    NumberAnimation { target: view; property: "fxHot"; to: 0; duration: Style.duration(900); easing.type: Easing.InOutCubic }
  }
  NumberAnimation { id: fxShakeAnim; target: view; property: "fxShake"; from: 0; to: 1; duration: Style.duration(700); easing.type: Easing.Linear }
  NumberAnimation { id: fxPopAnim; target: view; property: "fxPop"; from: 0; to: 1; duration: Style.duration(350); easing.type: Easing.OutBack }
  function playFx(url, conflict) {
    fxUrl = url
    fxPopAnim.restart()
    if (conflict) { fxShakeAnim.restart(); fxHotAnim.restart() }
  }
  function takePrSnap() {
    var next = {}
    ;(otok.openPrs || []).forEach(function(p) {
      var old = prSnap[p.url]
      if (old && warm && !Style.reduceMotion && !p.author) {
        if (p.conflict === true && !old.conflict) playFx(p.url, true)
        else if (p.kind === "prdone" && old.kind !== "prdone") playFx(p.url, false)
      }
      next[p.url] = { kind: p.kind, conflict: p.conflict === true }
    })
    prSnap = next
  }
  Connections { target: view.otok; function onOpenPrsChanged() { view.takePrSnap() } }
  // Otok 1.85.0: Traži u pregledu (filters Linear tasks, PRs and quick notes without changing the overview height).
  property string query: ""
  readonly property string queryNorm: String(query || "").trim().toLowerCase()
  readonly property bool searching: queryNorm !== ""
  property bool searchOpen: false
  function matchQuery(parts) {
    if (queryNorm === "") return true
    return parts.some(function(p) { return String(p || "").toLowerCase().indexOf(queryNorm) >= 0 })
  }
  function prNumberOf(p) {
    var s = p && p.url ? String(p.url).split("/").pop() : p && p.number !== undefined ? String(p.number) : ""
    return s !== "" ? "#" + s : ""
  }
  function openSearch() {
    listPick = false
    jotPick = false
    searchOpen = true
    if (detailOn && otok.linearDetailClose) otok.linearDetailClose()
    if (otok.startSearch) otok.startSearch()
    else otok.typingKey = "search"
    Qt.callLater(function() { if (searchInput.mine) searchInput.forceActiveFocus() })
  }
  function clearSearch() {
    query = ""
    searchOpen = false
    if (otok.typingKey === "search") {
      if (otok.stopTyping) otok.stopTyping()
      else otok.typingKey = ""
    }
  }
  onQueryChanged: if (searchInput.text !== query) searchInput.text = query
  onQueryNormChanged: if (queryNorm !== "" && detailOn && otok.linearDetailClose) otok.linearDetailClose()
  // Otok 1.85.0: Agent zna zadatak — matches a job's branch to a Linear task (exact branchName or damir/h-<num>-*).
  function normBranch(b) {
    var s = String(b || "").trim()
    if (s.indexOf("refs/heads/") === 0) s = s.slice(11)
    return s.toLowerCase()
  }
  function taskForBranch(branch) {
    var nb = normBranch(branch)
    if (nb === "" || nb === "main" || nb === "master" || nb === "head") return null
    for (var i = 0; i < linearRaw.length; i++) {
      var tb = normBranch(linearRaw[i].branchName)
      if (tb !== "" && tb === nb) return linearRaw[i]
    }
    var m = /^damir\/h-(\d+)(?:-|$)/.exec(nb)
    if (m) {
      var want = "H-" + m[1]
      for (var j = 0; j < linearRaw.length; j++) if (String(linearRaw[j].id || "").toUpperCase() === want) return linearRaw[j]
    }
    return null
  }
  function taskForJob(j) { return j ? taskForBranch(j.branch) : null }
  function openTaskDetail(task) {
    if (!task) return
    if (!linearOn && otok.setList) otok.setList("linear")
    if (otok.linearDetailOpen) otok.linearDetailOpen(task)
    else if (otok.linearOpen) otok.linearOpen(task)
  }
  // Otok 1.80.0: the same part shows Linear's tasks when the choice is "linear" (the service keeps it). The big card is the first task that has no
  // pull request yet; with none such the view is the small ones only. The service of a mock may lack these (a test), so everything has a default.
  readonly property bool linearOn: otok.listKind === "linear"
  readonly property var linearRaw: otok.linearTasks || []
  readonly property var prsRaw: otok.openPrs || []
  readonly property var jotsRaw: otok.jots || []
  readonly property var linearAll: !searching ? linearRaw : linearRaw.filter(function(t) { return matchQuery([t.title, t.id]) })
  readonly property var prsFiltered: !searching ? prsRaw : prsRaw.filter(function(p) { return matchQuery([p.text, prNumberOf(p)]) })
  readonly property var jotsFiltered: !searching ? jotsRaw : jotsRaw.filter(function(n) { return matchQuery([n.text]) })
  readonly property int searchHits: linearAll.length + prsFiltered.length + jotsFiltered.length
  // The rows of the list of Linear's, kept by the identifier of the task: a task that changes is read again by its card, which stays where it is (and so does the list).
  KeyedModel { id: keyedLinear; source: view.linearOn ? view.prsModel : [] }
  // 1.111.0: the gap over Zapiši holds small cards of the list that is not chosen above (only with the view of cards), two by two in the
  // rows there is room for. They stand inside the gap, so they take no part in counting it.
  readonly property real underH: Style.space(48)
  readonly property real underGap: Style.space(6)
  readonly property int underRows: leftGapH >= 2 * underH + underGap - 0.5 ? 2 : leftGapH >= underH - 0.5 ? 1 : 0
  readonly property int underMost: rowsMode || linearBoard ? 0 : underRows * 2
  KeyedModel { id: underTasks; source: view.linearOn ? [] : view.linearAll.slice(0, view.underMost) }
  Timer { id: underGuard; interval: 400 }  // after a switch of the lists other cards stand under the mouse
  KeyedModel { id: underPrs; source: !view.linearOn ? [] : view.prsFiltered.slice(0, view.underMost).map(function(p) { return Object.assign({}, p, { id: String(p.url) }) }) }
  readonly property int linearBigAt: linearAll.findIndex(function(t) { return !t.pr })
  readonly property string linearBigId: linearOn && !listFlat && linearBigAt >= 0 ? String(linearAll[linearBigAt].id) : ""
  // The view that is chosen for the shown list ("Redci"), and whether the list has no big card (rows, or Linear's tasks that all have a PR already).
  readonly property bool rowsMode: linearOn ? linearRows : prsRows
  readonly property bool listFlat: linearOn ? (linearRows || linearBigAt < 0) : prsRows
  readonly property int linearBigW: 152  // 1.92.0: the big card of Linear's is narrower, its list wider (the PRs keep 202)
  function linearById(id) { return linearRaw.find(function(t) { return t.id === id }) || null }
  // 1.83.0: the task whose details are open in place of the list (the big card spread over it); gone with the task.
  readonly property string detailId: linearOn ? String(otok.linearDetailId || "") : ""
  readonly property bool detailOn: detailId !== "" && linearById(detailId) !== null
  // 1.99.0: the details grow out of the card or the row that was clicked and go back into it (about 0.3 s); where there is no
  // such place (the board, a job's badge, a task that is gone or scrolled away) they only fade.
  property string shownDetail: ""  // the task the detail card shows, also on its way out
  property var growFrom: null      // {x, y, w, h, r} in the area of the list
  property var growHeld: null      // the place it was lost in the middle of the way: it fades there
  property real growHeldAt: 1
  property real growT: 1           // the time of the way: 0 at the start, 1 the details
  property string clickedId: ""    // set only while a click on a card or a row is being handled
  readonly property string wantDetail: detailOn ? detailId : ""
  onWantDetailChanged: followDetail()
  // What lies under the details fades out early on the way there, and comes back late on the way back.
  readonly property real restOpacity: shownDetail === "" ? 1 : 1 - Math.min(1, growT * 2.5)
  readonly property bool restGone: restOpacity <= 0
  readonly property real detailText: growFrom ? Math.max(0, Math.min(1, (growT - 0.6) / 0.4)) : 1  // the words of the details come last
  NumberAnimation { id: growRun; target: view; property: "growT"; onFinished: if (view.growT === 0) view.endDetail() }
  // Where the card or the row of a task stands now, the part of it that is in view; null when there is none to speak of.
  function taskRect(id) {
    if (linearBoard) return null
    if (id === linearBigId) return { x: 0, y: 0, w: prListN > 0 ? Style.space(linearBigW) : prsArea.width, h: prsArea.height, r: Theme.radius(Style.space(16)) }
    var row = prsList.rowOf(id)
    if (!row) return null
    var at = row.mapToItem(prsList, 0, 0), top = Math.max(0, at.y), bottom = Math.min(prsList.height, at.y + row.height)
    if (bottom - top < row.height / 2) return null
    var p = row.mapToItem(prsArea, 0, 0)
    return { x: p.x, y: p.y + top - at.y, w: row.width, h: bottom - top, r: row.round }
  }
  // Where the detail card is at this moment; its final place is the whole area of the list.
  function detailRect() {
    if (growHeld) return growHeld
    var full = { x: 0, y: 0, w: prsArea.width, h: prsArea.height, r: Theme.radius(Style.space(16)) }, a = growFrom
    if (!a) return full
    var k = 1 - Math.pow(1 - growT, 3)
    function mix(u, v) { return u + (v - u) * k }
    return { x: mix(a.x, full.x), y: mix(a.y, full.y), w: mix(a.w, full.w), h: mix(a.h, full.h), r: mix(a.r, full.r) }
  }
  function followDetail() {
    var id = wantDetail
    growRun.stop()
    if (id !== "") {
      if (id !== shownDetail) {
        var from = clickedId === id ? taskRect(id) : null
        growT = shownDetail !== "" && !from ? 1 : 0  // one task after another with no place to grow from: swapped at once, the list does not flash
        growHeld = null
        growFrom = from
        shownDetail = id
      } else if (growHeld) {  // back before it had faded
        growHeld = null
        growFrom = null
      }
      runDetail(1)
    } else if (shownDetail !== "") {
      if (!linearOn) { endDetail(); return }
      if (growFrom) {
        var back = linearById(shownDetail) ? taskRect(shownDetail) : null
        if (back) growFrom = back
        else { growHeld = detailRect(); growHeldAt = growT; growFrom = null }
      }
      runDetail(0)
    }
  }
  function runDetail(to) {
    if (Style.reduceMotion || !open) {
      growT = to
      if (to === 0) endDetail()
      return
    }
    growRun.from = growT
    growRun.to = to
    growRun.duration = Math.round(Style.duration(300) * Math.abs(to - growT))
    growRun.restart()
  }
  // Nothing is left half way: the details stand whole, or are gone.
  function endDetail() {
    growRun.stop()
    shownDetail = wantDetail
    growFrom = null
    growHeld = null
    growT = 1
  }
  readonly property var prsModel: linearOn ? (listFlat ? linearAll : linearAll.filter(function(t, i) { return i !== linearBigAt }))
    : prsRows ? prsFiltered : prsFiltered.filter(function(p, i) { return i !== bigPrAt })
  readonly property int prListN: prsModel.length
  // Why Linear's list may not be right (news.py; the service keeps it): the key is missing or refused (a sign on the icon, and the reason in place of an empty list), or the reading
  // is old (no connection, too many questions; the bubble of the icon says it).
  readonly property string linearWhy: otok.linearWhy || ""
  readonly property bool linearKeyBad: linearWhy === "nokey" || linearWhy === "refused"
  readonly property string linearWhyText: {
    var at = linearAt0 > 0 ? Qt.formatTime(new Date(linearAt0), "HH:mm") : ""
    return linearWhy === "nokey" ? "Linear: ključ nije spremljen ili je zaključan" : linearWhy === "refused" ? "Linear: ključ je odbijen"
      : linearWhy === "limited" ? "Linear: previše upita" + (at ? ", popis od " + at : "") : linearWhy === "network" ? "Linear: nema veze" + (at ? ", popis od " + at : "") : ""
  }
  readonly property bool listHas: prsRaw.length > 0 || linearRaw.length > 0 || linearKeyBad
  readonly property bool linearEmpty: linearOn && linearAll.length === 0 && (prsRaw.length > 0 || linearKeyBad || searching)
  readonly property bool prsEmpty: !linearOn && prsFiltered.length === 0 && (linearRaw.length > 0 || searching)
  readonly property real linearAt0: Number(otok.linearAt) || 0
  function listChanged() { prsList.contentY = 0; tipOff(null); prsFade.restart(); settled = false; settleLater() }
  onListFlatChanged: listChanged()
  // Which kind of rows the list holds, and whether they are cards or lines. On a switch the rows go first, then the kind of row changes, then the new rows come: a row of one kind never meets the model of the other.
  // The choice of the view is open (the icon is a capsule with the views) until the icon is clicked again, the list changes or the overview closes.
  property bool listLinear: linearOn
  property bool listLines: rowsMode
  property bool listGate: true
  property bool listPick: false
  function retarget() { listGate = false; listLinear = linearOn; listLines = rowsMode; listGate = true; listChanged() }
  property bool made: false  // the first reading of the list's choice is no switch
  onLinearOnChanged: { listPick = false; if (made) underGuard.restart(); retarget() }
  onLinearBoardChanged: listChanged()
  onRowsModeChanged: retarget()
  onLinearAllChanged: {
    if (settled && !prsCounted && !freezeLayout && listHas) settled = false
    settleLater()
  }
  function linearAtText() {
    var at = Number(otok.linearAt) || 0
    return linearRaw.length + (at > 0 ? " \u00B7 od " + Qt.formatTime(new Date(at), "HH:mm") : "")
  }
  onTodayRowsChanged: { tlList.contentY = 0; tipOff(null); todayFade.restart(); settled = false; settleLater() }
  onPrMostChanged: { settled = false; settleLater() }
  function changeTodayView() { otok.toggleTodayView(); jobOpen = ""; tlList.contentY = 0 }
  readonly property int notesMost: 5  // quick notes in their area: the big card and four small ones
  // A note that was not there before (new, or one given back) comes first in the list; one that comes at the end (the file gives the fifth back after a tick) is not new: the list goes to its top so it is seen. The
  // same notes read again, or one ticked off, leave a scrolled list where it is.
  property var jotIds: []  // the ids of the last reading; a plain value, not a binding, so it still has the old ones in the handler
  function jotsRead() {
    var now = (otok.jots || []).map(function(n) { return n.id }), had = jotIds
    jotIds = now
    var firstKnown = now.findIndex(function(id) { return had.indexOf(id) >= 0 })
    if (firstKnown < 0 ? now.length > 0 : firstKnown > 0) jotList.contentY = 0  // an unknown one ahead of the known ones: it is new, at the top
  }
  Connections { target: view.otok; function onJotsChanged() { view.jotsRead() } }
  readonly property int jotCount: jotsFiltered.length
  // The notifications of today in groups (Notes.qml); none, or no notes at all in a test, is no part.
  // Without the repeats of what the island follows (Service.isEcho), once it knows what that is.
  readonly property var noteList: otok.notes && otok.hideEchoes ? otok.notes.history.filter(function(n) { return !otok.isEcho(n) }) : null
  readonly property var noteGroups: !otok.notes ? [] : noteList ? N.groups(noteList) : otok.notes.groups
  readonly property bool hasAmp: view.otok.ampOrbs.length > 0 || view.otok.ampRunner.length > 0
  readonly property var mainLimits: view.otok.limits.filter(function(l) { return view.otok.isMainLimit(l) })
  readonly property var otherLimits: view.otok.limits.filter(function(l) { return !view.otok.isMainLimit(l) })
  readonly property var mainLimitGroups: {
    var groups = [], byKey = {}
    mainLimits.forEach(function(l) {
      var id = String(l.accountId || l.account || "")
      if (!byKey[id]) {
        byKey[id] = {
          id: id,
          account: String(l.account || ""),
          accountFull: String(l.accountFull || l.account || ""),
          plan: String(l.plan || ""),
          active: l.active !== false,
          paused: l.paused === true,
          statusText: String(l.statusText || (l.paused === true ? "pauzirano" : "")),
          limits: []
        }
        groups.push(byKey[id])
      }
      byKey[id].limits.push(l)
    })
    return groups
  }
  property bool moreLimits: false
  // The view of the limits (1.86.0), chosen in the gauge as the views of the lists are in their icons.
  readonly property string limitsView: otok.limitsView === "rows" || otok.limitsView === "rings" ? otok.limitsView : "cards"
  property bool limitsPick: false
  // Never two capsules open, and none of the limits once their part is gone.
  readonly property bool hasLimits: otok.limits.length > 0
  onHasLimitsChanged: if (!hasLimits) limitsPick = false
  onListPickChanged: if (listPick) { limitsPick = false; jotPick = false }
  onLimitsPickChanged: if (limitsPick) { listPick = false; jotPick = false }
  // Otok 1.87.0: what the place of the quick notes shows, chosen in its pen with the same capsule (Bilješke stay the default).
  // "none" hides the place: the list beside it takes the room, and a small pen in the row of its icons opens the same menu.
  readonly property var jotViews: [{ name: "notes", words: "Bilješke", glyph: "\u{F03EB}" }, { name: "shots", words: "Slike zaslona", glyph: "\u{F02E9}" },
    { name: "clips", words: "Međuspremnik", glyph: "\u{F014E}" }, { name: "timer", words: "Štoperica", glyph: "\u{F051B}" }, { name: "none", words: "Ništa", glyph: "\u{F0209}" }]
  readonly property string jotView: jotViews.some(function(v) { return v.name === otok.jotView }) ? otok.jotView : "notes"
  readonly property var jotNow: jotViews.find(function(v) { return v.name === jotView })
  readonly property bool jotGone: jotView === "none"
  readonly property real jotExtra: Style.space(8 + 28 * jotViews.length + 1)  // what the capsule has beside the pen: the five
  property bool jotPick: false
  onJotPickChanged: if (jotPick) { listPick = false; limitsPick = false }
  readonly property var jotShots: jotView === "shots" ? (otok.shots || []).slice(0, 5) : []
  readonly property var jotClips: jotView === "clips" ? (otok.clips || []).slice(0, 5) : []
  property string jotWas: "notes"
  // The menu moves with the place (into the row of the list and back): there it closes; between the other views it stays, as the one of the limits.
  onJotViewChanged: {
    if (jotView === "none" || jotWas === "none") jotPick = false  // not jotGone: it may not be read again yet
    // A field that goes with the view gives its keys back, else the hidden field would keep them and the layout frozen.
    if ((otok.typingKey === "jot" && jotView !== "notes") || (otok.typingKey === "timer" && jotView !== "timer")) otok.stopTyping()
    jotWas = jotView
    settled = false
    settleLater()
  }
  // The minutes of the timer, "25" or "1,5"; false for anything else (nothing starts).
  function startTimerFrom(text) {
    var t = String(text || "").trim().replace(",", ".")
    if (!/^\d+(\.\d+)?$/.test(t)) return false
    var m = Number(t)
    if (!(m > 0) || m > 999) return false
    return otok.startTimer(m) !== false
  }
  // What is left of the timer, read once a second while it can be seen.
  property double timerNow: Date.now()
  Timer { interval: 1000; repeat: true; running: view.otok.timerOn === true && !view.otok.timerPaused; triggeredOnStart: true; onTriggered: view.timerNow = Date.now() }
  readonly property double timerLeftMs: !otok.timerOn ? 0 : otok.timerPaused ? otok.timerLeft : Math.max(0, otok.timerEnd - timerNow)
  function clock(ms) {
    var sec = Math.ceil(ms / 1000), h = Math.floor(sec / 3600), m = Math.floor(sec % 3600 / 60), x = sec % 60
    function two(n) { return (n < 10 ? "0" : "") + n }
    return (h > 0 ? h + ":" + two(m) : String(m)) + ":" + two(x)
  }
  // How long ago something was copied: "sad", "8m", "1h", "2d".
  function ago(at) {
    var m = Math.floor(Math.max(0, (otok.now || Date.now()) - at) / 60000)
    return m < 1 ? "sad" : m < 60 ? m + "m" : m < 1440 ? Math.floor(m / 60) + "h" : Math.floor(m / 1440) + "d"
  }
  // The cards (1.73.0): the active Claude is the big one, every other account and group of limits a small one. The small cards past
  // the room of the area (3 beside the big one, 6 in two columns without it) wait behind the open row, as bars.
  readonly property var noGroup: ({ name: "", info: "", limits: [] })
  function cardGroup(g) { return { name: g.accountFull || g.account || "Claude", info: accountTip(g), limits: g.limits } }
  // Who is big and who is small comes from one reading in one step: two steps would show an account twice for a moment, and the
  // rows and rings would be made anew, with nothing left to turn a number over (1.99.0).
  readonly property var split: {
    var raw = mainLimitGroups.find(function(g) { return g.active }) || null
    var out = mainLimitGroups.filter(function(g) { return g !== raw }).map(cardGroup), at = {}
    otherLimits.forEach(function(l) {
      var name = String(l.group || "").replace("Claude Google", "Google")
      if (at[name] === undefined) { at[name] = out.length; out.push({ name: name, info: "", limits: [] }) }
      out[at[name]].limits.push(l)
    })
    var big = raw ? cardGroup(raw) : null, room = big ? 3 : 6
    // shown: the accounts of the area in a row or a ring each: the same ones as the cards, so the part is as high in every view.
    return { big: big, minis: out.slice(0, room), rest: out.slice(room), shown: (big ? [big] : []).concat(out.slice(0, room)) }
  }
  readonly property var bigGroup: split.big
  readonly property var shownMinis: split.minis
  readonly property var restMinis: split.rest
  readonly property var shownGroups: split.shown
  readonly property var restLimits: restMinis.reduce(function(all, g) { return all.concat(g.limits) }, [])
  readonly property string otherLimitNames: restMinis.map(function(g) { return g.name }).join(" · ")
  readonly property int otherMinRest: {
    var min = -1
    restLimits.forEach(function(l) {
      if (l.stale === true) return
      var r = view.otok.limitLeft(l)
      if (min < 0 || r < min) min = r
    })
    return min
  }
  readonly property int otherShown: otherMinRest >= 0 ? (view.otok.limitsUsed ? 100 - otherMinRest : otherMinRest) : -1
  implicitHeight: bandH + Math.max(people.implicitHeight, facts.implicitHeight) + foot.height

  // The quiet sign of an empty list (Linear's logo or the sign of PRs, pale), its words only in the bubble on the mouse.
  component EmptyMark: Item {
    id: mark
    property bool shown: false
    property bool logo: false
    property string glyph: ""
    property string name: ""
    property string tipText: ""
    property string words: ""  // said on the place of the list too (why it is empty), not only in the bubble
    visible: shown
    width: parent.width
    height: Style.space(32)
    Accessible.role: Accessible.StaticText
    Accessible.name: mark.name
    LinearSign {
      visible: mark.logo
      anchors.verticalCenter: parent.verticalCenter
      x: mark.words !== "" ? Style.space(10) : (parent.width - width) / 2
      kind: "logo"
      size: Style.space(16)
      tone: Theme.fg(0.28)
    }
    Small {
      objectName: "emptyWords"
      visible: mark.words !== ""
      x: Style.space(34); width: parent.width - x - Style.space(10)
      anchors.verticalCenter: parent.verticalCenter
      color: view.soft
      text: mark.words
    }
    Small {
      visible: !mark.logo
      anchors.verticalCenter: parent.verticalCenter
      x: mark.words !== "" ? Style.space(10) : (parent.width - width) / 2
      font.pixelSize: Style.space(18)
      text: mark.glyph
      color: Theme.fg(0.28)
      elide: Text.ElideNone
      Accessible.ignored: true
    }
    MouseArea { id: markMouse; anchors.fill: parent; hoverEnabled: true }
    Tip {
      open: markMouse.containsMouse && mark.visible
      anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: Style.space(2) }
      text: mark.tipText
    }
  }
  component Small: Plain { font.pixelSize: Style.font.bodySmall }
  function limitLabel(l) { return otok.limitLabel(l) }
  function limitRowLabel(l) {
    if (l.rowLabel) return l.rowLabel
    if (l.group === "Claude Fable") return "Fable"
    return l.short === "5h" ? "5 h" : "Tj."
  }
  function accountTip(g) {
    var parts = []
    if (g.accountFull || g.account) parts.push(g.accountFull || g.account)
    if (g.plan) parts.push(g.plan)
    parts.push(g.paused ? (g.statusText || "pauzirano") : (g.active ? "aktivan" : "neaktivan"))
    return parts.join(" · ")
  }
  function prRepo(p) {
    if (p && p.repo) return p.repo
    var parts = String((p && p.url) || "").split("/")
    return parts.length > 4 ? parts[4] : ""
  }
  function doneIcon(j) {
    if (!j) return ""
    if (j.app === "orca") return view.otok.orcaIcon || ""
    return view.otok.appIcon(j) || ""
  }
  function doneGlyph(j) {
    if (!j) return "\u{F05E1}"
    if (j.app === "orca") return "O"
    if (j.app === "amp") return "\u{F0415}"
    if (j.app === "terminal") return "\u{F018D}"
    if (j.app === "claude" || j.app === "t3") return "✻"
    return "\u{F05E1}"
  }
  // A note is kept with Enter; the field stays, empty, for the next one.
  function keep(text) {
    if (String(text).trim() === "") return
    if (offered) { offered = false; view.otok.jotDrop() }  // the words that came back leave the queue (they come back if the write fails again)
    view.otok.jot(text)
    blank()
    offerJot()
  }
  // A note that could not be saved is offered in the field of the overview that is open, and only when the field is empty and
  // the keyboard is free. It stays in the queue of the service until it is sent again or Damir empties the field (`offered`).
  property bool open: true
  // The way in (1.98.0): as the overview comes onto the screen its cards appear from the top and the bars of the limits fill.
  // Only what stands there then moves (it gets its `enterRow`); a card made later is simply there.
  property bool revealed: false  // said by the island: the words of the overview are on the screen
  readonly property bool entering: open && revealed
  property real enterMs: 520  // since the way in began; 520: it is over
  NumberAnimation { id: enterRun; target: view; property: "enterMs"; from: 0; to: 520; duration: Style.duration(520) }
  onEnteringChanged: if (entering) enter()
  function enter() {
    if (Style.reduceMotion) return
    enterRun.restart()
    markRows(view)
  }
  // The row of a card is read once, here: 70 px of height to a row, the seventh and all under it together.
  function markRows(item) {
    if (item.enterRow !== undefined) item.enterRow = Math.max(0, Math.min(6, item.parent.mapToItem(view, item.x, item.y).y / Style.space(70)))
    for (let i = 0; i < item.children.length; i++) markRows(item.children[i])
  }
  // How far (0 to 1, slower at the end) a step of the way in is that begins at `from` ms and takes `ms`.
  function enterPart(from, ms) { return 1 - Math.pow(1 - Math.max(0, Math.min(1, (enterMs - from) / ms)), 3) }
  function come(row) { return row < 0 ? 1 : enterPart(row * 40, 280) }
  property bool offered: false
  property bool blanking: false
  property int lostSeen: 0
  function blank() { blanking = true; jotInput.text = ""; blanking = false; offered = false }
  function offerJot() {
    var lost = otok.jotLost
    if (otok.keys === true && otok.replyKey !== "") return  // the keyboard belongs to the question (SUPER + P): its numbers must not go into a note
    if (!open || !settled || !lost || lost.length === 0 || jotInput.text !== "" || (otok.typingKey !== "" && otok.typingKey !== "jot")) return
    otok.startJot()
    jotInput.text = lost[0]
    offered = true
  }
  onOpenChanged: { if (open) offerJot(); else { clearSearch(); endDetail() } }
  onSettledChanged: if (settled) offerJot()  // not before the heights are counted: typing freezes them
  Connections {
    target: view.otok
    function onJotLostChanged() {
      var n = (view.otok.jotLost || []).length
      var grew = n > view.lostSeen
      view.lostSeen = n
      if (grew) view.offerJot()
    }
  }
  // "danas 22:40", "jučer 18:10" or "12.12. 9:05" from "2026-12-14 22:40".
  function jotWhen(at) {
    var m = String(at || "").match(/^(\d{4})-(\d\d)-(\d\d) (\d\d):(\d\d)$/)
    if (!m) return ""
    var day = new Date(+m[1], +m[2] - 1, +m[3]).getTime(), today = view.otok.dayStart || new Date().setHours(0, 0, 0, 0)
    var time = m[4] + ":" + m[5]
    return day === today ? "danas " + time : day === today - 86400000 ? "jučer " + time : (+m[3]) + "." + (+m[2]) + ". " + time
  }
  function toolMeta(id) {
    if (id === "claude-new") return { name: "quickClaudeNew", image: view.otok.claudeIcon, glyph: "✻", tip: "Nova Claude sesija", plus: true }
    if (id === "claude") return { name: "quickClaude", image: view.otok.claudeIcon, glyph: "✻", tip: "Claude Desktop", plus: false }
    if (id === "github") return { name: "quickGithub", image: view.otok.githubIcon, glyph: "\u{F02A4}", tip: "GitHub Desktop", plus: false }
    if (id === "orca") return { name: "quickOrca", image: view.otok.orcaIcon, glyph: "O", tip: "Orca", plus: false }
    if (id === "amp") return { name: "quickAmp", image: view.otok.ampIcon, glyph: "\u{F0415}", tip: "Amp", plus: false }
    if (id === "t3") return { name: "quickT3", image: view.otok.t3Icon, glyph: "T3", tip: "T3 Code", plus: false }
    return null
  }

  component Rule: Item {  // a thin line, short of both sides
    width: parent ? parent.width : 0
    height: 1
    Hair { x: view.pad; width: parent.width - 2 * x }
  }
  component Tile: Rectangle { radius: Theme.radius(Style.space(18)); color: Theme.fill(Theme.fg(0.06)); border { width: Theme.hem; color: Theme.hemColor } }
  // The colors of the signs of the parts (Damir, 15.12.2026.: the sign says the part, its words are in the tip). Fixed colors in a
  // pair for each theme, the yellow and the blue from the theme itself; only the PR purple is new.
  readonly property bool lightTheme: Theme.light
  readonly property var signInk: ({
    work: lightTheme ? "#C4552F" : "#D97757", done: Theme.done, jot: otok.ink(Theme.warning),
    prs: Theme.pr, notes: Theme.mic, limits: otok.ink(Theme.accent)
  })
  // Linear's own colors (1.80.0), as the sketch has them: the lilac of its logo, the orange of an urgent task, the ground of the round button.
  readonly property var linearInk: Theme.linear
  component Head: Item {
    id: head
    property string text
    property string end
    property string sign
    property color tint: view.soft  // the color of the sign
    property real signSize: Style.space(16)  // of a sign of its own
    property string hue: ""  // the circle's ground and edge in the sign's color, as a Chip with a hue
    property bool off: false  // the sign of the list that is not shown: a grey circle
    property string shape: ""  // Amp's icon in place of the sign: "orb" or "cube"
    property var jobs: []  // the icon is the first one's
    property string iconName: ""
    // 1.75.0: the sign of PRs and of the day is a button that changes the view of its list; a part that has no such choice leaves it off.
    property bool button: false
    property string buttonName: ""
    property string tipWords: ""  // the words of the bubble when they are not the name and "klik mijenja prikaz"
    readonly property string tipText: tipWords !== "" ? tipWords : button ? text + " \u00B7 klik mijenja prikaz" : text
    property bool shut: false  // clicked: the bubble stays shut until the mouse has left
    signal clicked()
    // A part with a sign of its own has no title: the sign says what it is, and its words are in the tip and for the reader of the screen.
    readonly property bool signOnly: shape === "" && sign !== ""
    width: parent.width
    height: Style.space(26)
    Accessible.role: Accessible.Heading
    Accessible.name: text
    Glyph {
      id: signed
      objectName: "headSign"
      centered: head.signOnly
      midX: Style.space(B.SIZE) / 2
      width: head.signOnly ? implicitWidth : Style.space(20)
      font.pixelSize: head.signOnly ? head.signSize : Style.font.bodySmall
      text: head.sign
      color: head.signOnly ? head.tint : view.soft
      Accessible.ignored: true  // the Head says its name, the glyph is only a picture
      HoverHandler { id: headAim; enabled: head.signOnly }
      Tip {
        objectName: "headTip"
        open: (headAim.hovered || headButton.containsMouse) && !head.shut
        x: Style.space(B.SIZE + 4) - parent.x  // beside the circle
        y: (parent.height - height) / 2
        text: head.tipText
      }
    }
    // The sign's circle, as big as a round Chip.
    Rectangle {
      id: headCircle
      objectName: "prsHeadCircle"
      visible: head.button
      y: (parent.height - height) / 2
      width: Style.space(B.SIZE); height: width; radius: Theme.radius(width / 2)
      z: -1
      color: Theme.fill(head.hue !== "" ? Util.alpha(head.hue, headButton.containsMouse ? B.WASH_HOVER : B.WASH)
        : Theme.fg(headButton.containsMouse ? 0.16 : head.off ? B.GREY : 0.03))
      border.width: 1
      border.color: Theme.edge(head.hue !== "" ? Util.alpha(head.hue, B.EDGE) : Theme.stroke(head.off ? B.GREY_LINE : B.LINE), headButton.containsMouse, false, head.hue)
      scale: headButton.pressed ? 0.96 : 1
      Behavior on color { ColorAnimation { duration: Style.duration(140) } }
      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    }
    MouseArea {
      id: headButton
      objectName: head.buttonName
      enabled: head.button
      anchors.fill: headCircle
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      Accessible.role: Accessible.Button
      Accessible.name: head.tipText
      Accessible.onPressAction: head.clicked()
      onContainsMouseChanged: if (!containsMouse) head.shut = false
      onClicked: { head.shut = true; head.clicked() }
    }
    AmpIcon {
      objectName: parent.iconName
      visible: parent.shape !== ""
      anchors.verticalCenter: signed.verticalCenter
      width: Style.space(13)
      shape: parent.shape || "orb"
      thread: parent.jobs.length ? parent.jobs[0].chat || "" : ""
    }
    Small { visible: !head.signOnly; anchors { left: signed.right; verticalCenter: parent.verticalCenter } text: parent.text; font.bold: true }
    Small { anchors { right: parent.right; verticalCenter: parent.verticalCenter } text: parent.end; color: view.soft }
  }
  // The capsule that the views open in, beside the icon: a line stands between the two.
  component Capsule: Rectangle {
    property real reveal: 0
    property real extra: 0
    visible: reveal > 0
    y: (parent.height - height) / 2
    // As high as the sign's circle and starting on it; the views end where they did beside a circle of 26.
    width: Style.space(B.SIZE) + (extra - Style.space(2)) * reveal; height: Style.space(B.SIZE); radius: Theme.radius(height / 2)
    color: Theme.fill(Theme.fg(0.08))
    border { width: Theme.hem; color: Theme.hemColor }
    Rectangle {
      opacity: parent.reveal
      x: Style.space(31); y: Style.space(8)
      width: 1; height: Style.space(12)
      color: Theme.fg(0.22)
    }
  }
  // One view in a capsule: its shape in a circle, its name in the bubble.
  component ViewPick: Item {
    id: pick
    property string name  // "cards", "board", "rows" or "rings"; or a sign of its own (`glyph`, 1.87.0)
    property string words
    property string glyph: ""
    property bool current: false
    property bool open: false  // the capsule is open: the place takes clicks
    readonly property color shapeInk: Theme.fg(current || pickMouse.containsMouse ? 0.95 : 0.55)
    signal chosen()
    width: Style.space(26); height: Style.space(26)
    Accessible.role: Accessible.Button
    Accessible.name: words
    Accessible.onPressAction: pick.chosen()
    Rectangle {
      anchors.centerIn: parent
      width: Style.space(24); height: width; radius: Theme.radius(width / 2)
      color: Theme.fill(Theme.fg(pick.current ? 0.16 : pickMouse.containsMouse ? 0.12 : 0))
      border { width: Theme.edgeWidth(pick.current ? 1.5 : 0, pick.current); color: Theme.edge(Theme.stroke(0.55), pickMouse.containsMouse, pick.current) }
      Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    }
    Row {  // the board (1.84.0): three columns, the middle one shorter
      anchors.centerIn: parent
      spacing: Style.space(2)
      Repeater {
        model: pick.name === "board" ? [10, 7, 10] : []
        Rectangle {
          required property int modelData
          anchors.top: parent.top
          width: Style.space(3); height: Style.space(modelData); radius: Style.space(1)
          color: pick.shapeInk
        }
      }
    }
    Column {  // the shape of the view: cards are two bars, rows are three lines
      anchors.centerIn: parent
      spacing: Style.space(2)
      Repeater {
        model: pick.name === "cards" ? [6, 4] : pick.name === "rows" ? [2, 2, 2] : []
        Rectangle {
          required property int modelData
          width: Style.space(12); height: Style.space(modelData); radius: pick.name === "cards" ? Style.space(2) : height / 2
          color: pick.shapeInk
        }
      }
    }
    Plain {  // a sign (1.87.0: the menu of the pen)
      visible: pick.glyph !== ""
      anchors.centerIn: parent
      elide: Text.ElideNone
      font.pixelSize: Style.space(15)
      color: pick.shapeInk
      text: pick.glyph
    }
    Rectangle {  // rings (1.86.0)
      visible: pick.name === "rings"
      anchors.centerIn: parent
      width: Style.space(12); height: width; radius: width / 2
      color: "transparent"
      border { width: Style.space(2.5); color: pick.shapeInk }
    }
    MouseArea {
      id: pickMouse
      objectName: pick.objectName + "Mouse"
      anchors.fill: parent
      enabled: pick.open
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: pick.chosen()
    }
    Tip {
      open: pickMouse.containsMouse
      anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: Style.space(2) }
      text: pick.words
    }
  }
  // The sign of Linear beside the sign of the PRs (1.80.0): a pill that holds Linear's logo, lit while the list of tasks is the shown one. Its words are in the tip.
  component LinearTab: Item {
    id: tab
    property bool on: false
    property bool bad: false  // the key of Linear is missing or refused: a small orange dot on the mark
    property string tipText: ""
    property bool shut: false
    signal clicked()
    width: Style.space(B.SIZE)
    height: width
    y: (parent.height - height) / 2
    Accessible.role: Accessible.Button
    Accessible.name: "Linear"
    Accessible.onPressAction: tab.clicked()
    Rectangle {
      objectName: "linearPill"
      anchors.centerIn: parent
      width: Style.space(B.SIZE); height: width; radius: Theme.radius(width / 2)
      color: Theme.fill(tab.on ? Util.alpha(view.linearInk.lilac, tabMouse.containsMouse ? B.WASH_HOVER : B.WASH) : Theme.fg(tabMouse.containsMouse ? 0.16 : B.GREY))
      border.width: 1
      border.color: Theme.edge(tab.on ? Util.alpha(view.linearInk.lilac, B.EDGE) : Theme.stroke(B.GREY_LINE), tabMouse.containsMouse, false, tab.on ? view.linearInk.lilac : "")
      scale: tabMouse.pressed ? 0.96 : 1
      Behavior on color { ColorAnimation { duration: Style.duration(140) } }
      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
      LinearSign {
        objectName: "linearLogo"
        anchors.centerIn: parent
        kind: "logo"
        size: Style.space(12)
        tone: tab.on ? view.linearInk.lilac : Theme.fg(0.5)
      }
      Rectangle {
        objectName: "linearDot"
        visible: tab.bad
        x: parent.width - width - Style.space(1); y: Style.space(1)
        width: Style.space(7); height: width; radius: Theme.dot(width)
        color: view.signInk.notes
        border { width: 1; color: Util.alpha(Theme.ground, 0.9) }
      }
    }
    MouseArea {
      id: tabMouse
      objectName: "linearHeadButton"
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: if (!containsMouse) tab.shut = false
      onClicked: { tab.shut = true; tab.clicked() }
    }
    Tip {
      open: tabMouse.containsMouse && !tab.shut && tab.tipText !== ""
      anchors { left: parent.right; leftMargin: Style.space(2); verticalCenter: parent.verticalCenter }
      text: tab.tipText
    }
  }
  // The views of a capsule in their places beside its icon, whose circle starts at `from`; `prefix` begins their object names.
  component ViewPicks: Repeater {
    id: picks
    property string prefix
    property real from: 0
    property real reveal: 0
    property string current
    property bool open: false
    signal chosen(string name)
    ViewPick {
      required property var modelData
      required property int index
      objectName: picks.prefix + name.charAt(0).toUpperCase() + name.slice(1)
      name: modelData.name
      words: modelData.words
      glyph: modelData.glyph || ""
      current: picks.current === name
      open: picks.open
      x: picks.from + Style.space(26) + Style.space(8 + 28 * index) * picks.reveal
      visible: picks.reveal > 0
      opacity: picks.reveal
      onChosen: picks.chosen(name)
    }
  }
  // The menu of the pen (1.87.0): the capsule with the five things the place of the quick notes can show, as the views of the
  // limits; the one that is on is lit, the name is in the bubble, a click changes it at once and the menu closes (1.89.0). `prefix` names the copy: "jot" beside the
  // pen of the place, "jotBack" in the row of the list while the place is gone.
  component JotMenu: Item {
    id: menu
    property real reveal: 0
    property string prefix: "jot"
    width: Style.space(26); height: Style.space(26)
    Capsule { objectName: menu.prefix + "Capsule"; reveal: menu.reveal; extra: view.jotExtra }
    ViewPicks {
      model: view.jotViews
      prefix: menu.prefix + "View"
      reveal: menu.reveal
      current: view.jotView
      open: view.jotPick && menu.reveal > 0
      onChosen: function(name) { view.otok.setView("jot", name); view.jotPick = false }
    }
  }
  // A card of the limits comes in without moving, all at once, and then its bars fill.
  component LimitTile: LimitCard {
    property real enterRow: -1
    tall: view.areaH
    opacity: enterRow < 0 ? 1 : Math.max(0, Math.min(1, (view.enterMs - 70) / 240))
    fill: enterRow < 0 ? 1 : view.enterPart(200, 320)
  }
  // One screenshot (1.87.0): the picture cut to its card; a click copies it, a right click opens it. Its time is in the bubble.
  component ShotCard: Item {
    id: sc
    objectName: "shotCard"
    property var shot: null
    property bool big: false
    property bool copied: false
    z: shotMouse.containsMouse ? 20 : 0
    readonly property real corner: Theme.radius(Style.space(big ? 16 : 14))
    readonly property string at: shot && shot.at ? Qt.formatTime(new Date(shot.at), "HH:mm") : ""
    readonly property string path: shot ? String(shot.path) : ""
    Accessible.role: Accessible.Button
    Accessible.name: "Slika zaslona " + at
    ClippingRectangle {
      anchors.fill: parent
      radius: sc.corner
      color: Theme.fg(0.06)
      Image {
        objectName: "shotImage"
        anchors.fill: parent
        source: sc.path !== "" ? "file://" + sc.path : ""
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.width: Math.ceil(sc.width * 2)
      }
    }
    Rectangle {
      anchors.fill: parent
      radius: sc.corner
      color: "transparent"
      border.width: Theme.edgeWidth(shotMouse.containsMouse ? 2 : 1, false)
      border.color: Theme.edge(shotMouse.containsMouse ? Theme.accent : Theme.stroke(0.12), shotMouse.containsMouse, false)
    }
    MouseArea {
      id: shotMouse
      anchors.fill: parent
      hoverEnabled: true
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: if (!containsMouse) sc.copied = false
      onClicked: function(mouse) {
        if (mouse.button === Qt.RightButton) view.otok.openShot(sc.path)
        else { view.otok.copyShot(sc.path); sc.copied = true }
      }
    }
    Tip {
      open: shotMouse.containsMouse
      anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: Style.space(6) }
      text: sc.copied ? "Kopirano" : (sc.at !== "" ? sc.at + " \u00B7 " : "") + "klik kopira"
    }
  }
  // One copied text (1.87.0): one line, cut at the end, how long ago on the right; a click copies it again (the whole text).
  component ClipRow: Item {
    id: cr
    objectName: "clipRow"
    property var entry: null  // not `clip`: that is Item's own
    property bool copied: false
    width: parent ? parent.width : 0
    height: Style.space(30)
    Accessible.role: Accessible.Button
    Accessible.name: "Kopiraj ponovno"
    Rectangle {
      objectName: "clipTile"
      anchors.fill: parent
      radius: Theme.radius(Style.space(6))  // a row as the rows of PRs and tasks, not a pill
      color: Theme.fill(Theme.fg(clipMouse.containsMouse ? 0.12 : 0.06))
      border.width: 1
      border.color: Theme.edge(Theme.stroke(clipMouse.containsMouse ? 0.3 : 0.12), clipMouse.containsMouse, false)
    }
    Plain {
      objectName: "clipText"
      x: Style.space(12)
      anchors.verticalCenter: parent.verticalCenter
      width: parent.width - x - Style.space(48)
      font.pixelSize: Style.font.bodySmall
      wrapMode: Text.NoWrap
      maximumLineCount: 1
      elide: Text.ElideRight
      text: cr.entry ? String(cr.entry.text).replace(/\s+/g, " ").trim().slice(0, 300) : ""  // the row shows the start only
    }
    Small {
      objectName: "clipTime"
      anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
      visible: !clipMouse.containsMouse
      elide: Text.ElideNone
      color: view.soft
      text: cr.entry ? view.ago(cr.entry.at) : ""
    }
    Plain {
      anchors { right: parent.right; rightMargin: Style.space(11); verticalCenter: parent.verticalCenter }
      visible: clipMouse.containsMouse
      elide: Text.ElideNone
      font.pixelSize: Style.font.body
      color: cr.copied ? view.signInk.done : Theme.accent
      text: cr.copied ? "\u{F012C}" : "\u{F018F}"
    }
    MouseArea {
      id: clipMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onContainsMouseChanged: if (!containsMouse) cr.copied = false
      onClicked: { if (cr.entry) view.otok.copyClip(cr.entry.text); cr.copied = true }
    }
  }
  // What an empty area of the quick notes' place says (1.87.0).
  component Hint: Small { anchors.centerIn: parent; color: view.soft }
  // A part of the right column, with a line over it unless it is the first.
  component Part: Item {
    property bool first: false
    property real trim: 0  // room taken back from the bottom (the PRs: 5 more under the title, so the line over the next part stays)
    default property alias inside: body.data
    width: parent.width
    implicitHeight: body.implicitHeight + Style.space(10) - trim
    Hair { objectName: "partRule"; visible: !parent.first; x: view.pad; y: Style.space(9); width: parent.width - 2 * x }
    Column { id: body; x: view.pad + Style.space(2); y: Style.space(10); width: parent.width - 2 * x; topPadding: Style.space(11); bottomPadding: Style.space(10) }
  }
  // The ring of a note: an empty ring in the yellow of the notes (dim), a check in it and the full color while the mouse is on it.
  // Its place to click is 28 x 28 whatever the ring is.
  component JotTick: Item {
    id: tick
    objectName: "jotTick"
    readonly property bool hovered: tickMouse.containsMouse
    signal clicked()
    width: Style.space(28); height: Style.space(28)
    Accessible.name: "Gotovo"  // only the name for the reader of the screen; the word is drawn in the card
    Rectangle {
      id: jotRing
      objectName: "jotRing"
      anchors.centerIn: parent
      width: Style.space(22); height: width; radius: Theme.radius(width / 2)
      color: "transparent"
      border.width: Style.space(2.5)
      border.color: Util.alpha(view.signInk.jot, tick.hovered ? 1 : 0.62)
      Behavior on border.color { ColorAnimation { duration: Style.duration(120) } }
      Plain {
        id: jotCheck
        objectName: "jotCheck"
        anchors.centerIn: parent
        elide: Text.ElideNone
        font.pixelSize: Style.font.body
        color: view.signInk.jot
        opacity: tick.hovered ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
        text: "\u{F012C}"
      }
    }
    MouseArea { id: tickMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: tick.clicked() }
  }
  // One quick note as a card like the cards of the limits (1.74.0). The newest is the big card (202 x 162, the yellow of the notes,
  // bold words in up to four lines, the ring below); the others are small (36, gray, the ring where the ring of a limit is, one
  // line). While the mouse is on a card, when it was written is in it (dim), and "Gotovo" in its place while the mouse is on the
  // ring; a small card gives that room to the date only then, so its words are never short for nothing. A note that does not
  // fit (measured at the whole width, so the date alone does not count) has a bubble with all its words.
  component JotRow: Item {
    id: jotRow
    property var note: null
    property bool big: false
    objectName: "jotRow"
    width: parent ? parent.width : 0
    height: big ? view.areaH : Style.space(36)
    z: jotAim.hovered ? 20 : 0  // its bubble over the cards under it
    readonly property string said: jotRow.note ? view.jotWhen(jotRow.note.at) : ""
    readonly property real dateRoom: Math.max(whenText.implicitWidth, doneText.implicitWidth) + Style.space(8)
    readonly property real textX: big ? Style.space(12) : Style.space(47)
    readonly property real textFull: width - textX - Style.space(big ? 12 : 11)  // the room of the words with no date
    HoverHandler { id: jotAim }
    Rectangle {
      id: jotTile
      objectName: "jotTile"
      anchors.fill: parent
      radius: Theme.radius(Style.space(jotRow.big ? 16 : 14))
      color: Theme.fill(jotRow.big ? Util.alpha(Theme.warning, 0.11) : Theme.fg(0.07))
      border.width: 1
      border.color: Theme.edge(jotRow.big ? Util.alpha(Theme.warning, 0.36) : Theme.stroke(0.12), jotAim.hovered, false, jotRow.big ? Theme.warning : "")
    }
    Plain {
      id: jotText
      objectName: "jotText"
      x: jotRow.textX
      y: jotRow.big ? Style.space(11) : (parent.height - height) / 2
      width: jotRow.big ? jotRow.textFull : jotRow.textFull - (jotAim.hovered ? jotRow.dateRoom : 0)
      font.pixelSize: Style.font.body
      font.bold: jotRow.big
      wrapMode: jotRow.big ? Text.Wrap : Text.NoWrap
      maximumLineCount: jotRow.big ? 4 : 1
      text: jotRow.note ? jotRow.note.text : ""
    }
    // The same words at the whole width, not drawn: they say whether the card needs its bubble.
    Plain {
      id: jotMeasure
      visible: false
      width: jotRow.textFull
      font: jotText.font
      wrapMode: jotText.wrapMode
      maximumLineCount: jotText.maximumLineCount
      text: jotText.text
    }
    Small {
      id: whenText
      objectName: "jotWhen"
      anchors { right: parent.right; rightMargin: Style.space(jotRow.big ? 12 : 11); verticalCenter: tickChip.verticalCenter }
      elide: Text.ElideNone
      color: view.soft
      opacity: jotAim.hovered && !tickChip.hovered ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
      text: jotRow.said
    }
    Small {
      id: doneText
      objectName: "jotDone"
      anchors { right: parent.right; rightMargin: Style.space(jotRow.big ? 12 : 11); verticalCenter: tickChip.verticalCenter }
      elide: Text.ElideNone
      color: view.signInk.done
      opacity: tickChip.hovered ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
      text: "Gotovo"
    }
    // Its words are said by the bubble of the overview (jotTip), under the area of the notes, so no note is covered.
    readonly property bool wide: jotAim.hovered && jotMeasure.truncated
    onWideChanged: view.jotHot = wide ? jotRow : (view.jotHot === jotRow ? null : view.jotHot)
    Component.onDestruction: if (view.jotHot === jotRow) view.jotHot = null
    JotTick {
      id: tickChip
      x: jotRow.big ? Style.space(9) : Style.space(10)
      y: jotRow.big ? parent.height - height - Style.space(8) : (parent.height - height) / 2
      onClicked: if (jotRow.note) view.otok.tick(jotRow.note)
    }
  }
  // The card of the upper lists (1.75.0), small (gray) or big (the color of its kind): its ground, its mouse and its bubble; what stands
  // in it is the card's own (a PR below, the day in 1.75.0 B). The colors are the theme's, a ground and an edge that grow while the
  // mouse is on it or its steps are open. Nothing moves and nothing grows (1.76.0: but the ground of the big PR card, `heat`).
  component ListCard: Item {
    id: card
    property real enterRow: -1
    readonly property real come: view.come(enterRow)
    property bool away: false  // 1.99.0: the details are on their way out of it, or back into it
    opacity: away ? 0 : come
    property real groundW: width   // 1.99.0: the ground and what it shows may be smaller than the card (the details while they grow)
    property real groundH: height
    property real contentOpacity: 1
    property alias slide: shift.x  // to the side, for a card that leaves
    transform: Translate { id: shift; y: (1 - card.come) * Style.space(16) }  // drawn lower, the layout does not move
    property bool big: false
    property color ink: view.signInk.prs  // the color of the kind, for the big card
    property bool lit: false  // open: it looks as if the mouse were on it
    property real round: Theme.radius(Style.space(big ? 16 : 14))  // the radius of its ground
    property real heat: 0  // the big card's ground grows stronger (a conflict that just came, a merge)
    property string tipWords: ""  // what its bubble says (the overview's own bubble)
    property bool bare: false  // no card: a line of the list that only stands there (a quiet of 3 h or more)
    property real hitHeight: -1  // the mouse is on this much of the top of it (the steps of an open job have their own); -1: all
    readonly property bool hovered: cardMouse.containsMouse
    readonly property bool cardTip: true
    property bool tipInside: false  // 1.83.0: its bubble stays inside it, over its foot (the big card of Linear: above it are the signs of the lists)
    readonly property bool on: hovered || lit
    default property alias content: inner.data
    signal clicked()
    signal rightClicked()
    signal moved()
    Rectangle {
      objectName: "cardGround"
      visible: !card.bare
      width: card.groundW
      height: card.groundH
      radius: card.round
      color: Theme.fill(card.big ? Util.alpha(card.ink, (card.on ? 0.16 : 0.11) + 0.17 * card.heat) : Theme.fg(card.on ? 0.12 : 0.07))
      border.width: 1
      border.color: Theme.edge(card.big ? Util.alpha(card.ink, card.on ? 0.50 : 0.36) : Theme.stroke(card.on ? 0.20 : 0.12), card.on, false, card.big ? card.ink : "")
      Behavior on color { ColorAnimation { duration: Style.duration(140) } }
      Behavior on border.color { ColorAnimation { duration: Style.duration(140) } }
    }
    // Under what stands in it, so a button in the card (a cross, a step) gets its own clicks.
    MouseArea {
      id: cardMouse
      enabled: !card.bare
      width: card.groundW
      height: card.hitHeight >= 0 ? card.hitHeight : card.groundH
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onPositionChanged: function(m) { if (view.mouseMoved(cardMouse, m)) card.moved() }
      onClicked: function(e) { if (e.button === Qt.RightButton) card.rightClicked(); else card.clicked() }
    }
    Item { id: inner; width: card.groundW; height: card.groundH; opacity: card.contentOpacity; clip: card.groundW < card.width || card.groundH < card.height }
    onHoveredChanged: view.tipHover(card, tipWords)
    onMoved: view.tipMove(card, tipWords)
    onTipWordsChanged: if (view.tipRow === card && tipWords) view.tipText = tipWords
    Component.onDestruction: view.tipOff(card)
  }
  // The ring of checks that run (1.76.0): full as far as the checks that are done; one check, or a number GitHub did not say, is a
  // short arc that turns (still with Style.reduceMotion).
  component PrRing: Gauge {
    id: ring
    property real done: 0
    property real total: 0
    readonly property bool spin: total <= 1
    onSpinChanged: if (!spin) rotation = 0  // the arc stopped where it was turned: a ring that fills starts from the top
    pct: spin ? 28 : 100 * Math.min(1, done / total)
    Behavior on pct { enabled: !ring.spin && !Style.reduceMotion; NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
    NumberAnimation on rotation { running: ring.spin && !Style.reduceMotion && view.live; from: 0; to: 360; duration: 1100; loops: Animation.Infinite }
  }
  // Karlo's picture: the trail's (news.py caches it) or, when the trail has none, the standing cache file; "" while neither loads, so that
  // his name stays. The two probes are never shown.
  property string avatarCache: Quickshell.env("HOME") + "/.cache/otok/avatar-karlocicko.png"
  readonly property string trailAvatar: { var r = (otok.trail || []).find(function(t) { return !!t.avatar }); return r ? String(r.avatar) : "" }
  readonly property string karloAvatar: trailProbe.status === Image.Ready ? trailAvatar : cacheProbe.status === Image.Ready ? avatarCache : ""
  Image { id: trailProbe; visible: false; cache: false; width: 1; height: 1; sourceSize: Qt.size(1, 1); source: view.trailAvatar.charAt(0) === "/" ? "file://" + view.trailAvatar : "" }
  Image { id: cacheProbe; visible: false; cache: false; width: 1; height: 1; sourceSize: Qt.size(1, 1); source: view.avatarCache.charAt(0) === "/" ? "file://" + view.avatarCache : "" }
  Timer { interval: 30000; repeat: true; running: view.live && cacheProbe.status === Image.Error; onTriggered: { var u = cacheProbe.source; cacheProbe.source = ""; cacheProbe.source = u } }  // the file may come after the island opened
  function plural(n, one, few, many) { return n % 10 === 1 && n % 100 !== 11 ? one : n % 10 >= 2 && n % 10 <= 4 && (n % 100 < 12 || n % 100 > 14) ? few : many }
  // What a PR is, for its card and for its row (1.81.0): the readings of it, the words of its bubble, and what a click does.
  component PrBase: ListCard {
    id: pb
    required property var modelData
    readonly property string author: modelData.author || ""  // empty for Damir's own
    readonly property string kind: modelData.kind || ""
    readonly property string number: "#" + String(modelData.url || "").split("/").pop()
    readonly property string tag: author || view.prRepo(modelData)
    readonly property bool draft: view.prDraft(modelData)
    readonly property bool conflict: modelData.conflict === true
    readonly property int comments: Math.max(0, Math.floor(Number(modelData.comments) || 0))
    readonly property int total: Math.max(0, Math.floor(Number(modelData.total) || 0))
    readonly property int done: Math.max(0, Math.min(total, Math.floor(Number(modelData.done) || 0)))
    readonly property string mark: kind === "prmerged" ? "merged" : draft ? "draft" : kind === "prfail" ? "fail" : kind === "prwait" ? "wait"
      : conflict ? "conf" : comments > 0 && !author ? "comm" : kind === "prdone" ? "ok" : "none"
    readonly property bool ring: mark === "wait" && !author  // Damir's own PR whose checks run: a ring in place of the sign
    readonly property bool red: kind === "prfail" && !author && !view.seenHere[modelData.url]  // Damir's own, failing, not seen yet
    readonly property string checks: ({ prfail: "Provjere su pale", prwait: "Provjere traju", prdone: "Provjere su prošle", prmerged: "Spojen" })[kind] || "bez provjera"
    readonly property string sign: ({ merged: "\u{F062D}", draft: "\u{F4DD}", fail: "\u{F015A}", wait: "\u{F0150}", conf: "\u{F0026}", comm: "\u{F0188}", ok: "\u{F05E1}" })[mark] || "\u{F09DE}"
    // The conflict has no word (1.80.1): its sign says it, and the bubble has "sukob s mainom".
    readonly property string word: mark === "merged" ? "spojeno" : author ? ""
      : mark === "comm" ? comments + " " + view.plural(comments, "komentar", "komentara", "komentara") : mark === "wait" && total > 1 ? done + " / " + total : ""
    readonly property color signInk: mark === "merged" ? view.signInk.prs : red ? view.otok.ink(Theme.urgent)
      : mark === "conf" && !author ? view.otok.ink(Theme.urgent) : mark === "comm" ? view.otok.ink(Theme.warning)
      : ring || mark === "ok" ? view.otok.ink(Theme.accent) : view.soft
    // Karlo's round picture in place of his name (1.80.1); without a picture (none cached yet) his name stays.
    readonly property string face: ["karlo", "karlocicko"].indexOf(author.toLowerCase()) >= 0 ? view.karloAvatar : ""
    readonly property string stateText: {
      var s = (face || authorTip ? author + " \u00B7 " : "") + (author ? view.prRepo(modelData) + " \u00B7 " : "") + (modelData.draft === true ? "nacrt \u00B7 " : "") + checks.toLowerCase()
      return author ? s : s.charAt(0).toUpperCase() + s.slice(1)
    }
    // What the bubble adds to it: the conflict, the comments not settled (Damir's own), how far the checks are.
    readonly property string moreText: [
      conflict ? "sukob s mainom" : "",
      comments > 0 && !author ? comments + " " + view.plural(comments, "neriješen komentar", "neriješena komentara", "neriješenih komentara") : "",
      kind === "prwait" && total > 1 ? done + " od " + total + " provjera gotovo" : ""
    ].filter(function(t) { return t !== "" }).join("\n")
    property bool cut: false  // the title is cut, so the bubble has it whole
    property bool authorTip: false  // the card shows neither Karlo's picture nor a name: the bubble says whose it is
    // A row has no repository (1.81.0): for Damir's own PRs it is the first line of the bubble.
    property bool rowTip: false
    tipWords: (cut ? modelData.text + "\n" : "") + (rowTip && !author ? view.prRepo(modelData) + "\n" : "") + stateText + (moreText ? "\n" + moreText : "")
    Accessible.name: number + " " + (modelData.text || "") + (word ? " " + word : "")
    onClicked: view.otok.openPr(modelData)
    onRightClicked: { view.otok.seenPr(modelData); var s = Object.assign({}, view.seenHere); s[modelData.url] = true; view.seenHere = s }
  }
  // One open PR as a card (1.75.0). Small (the number and the repository or author under the title) and the big one (the number, the tag,
  // the title in up to four lines, the sign of the checks below) stand beside each other; the view of rows is PrRow (1.81.0).
  // 1.76.0: the sign is the heaviest of what is the matter (checks failed, checks run, a conflict, comments not settled, checks passed),
  // with its word ("sukob", "2 komentara", "5 / 7", "spojeno") beside it, in the line under the title of a small card.
  // Karlo's PR shows no comments, and its conflict is a gray sign without a word.
  component PrCard: PrBase {
    id: pc
    cut: titleMeasure.truncated
    property bool tall: false  // 1.111.0: the small card under Linear's list: the title in two lines, the number under the sign, nothing else
    rowTip: tall  // it names no repository
    authorTip: tall && author !== "" && face === ""
    // Karlo's picture on a tall card stands after the number; with no room there before the title, in the bottom right corner, which the title leaves free.
    readonly property bool faceCorner: tall && face !== "" && Style.space(10) + view.boldNumberRoom + Style.space(3 + 14 + 2) > titleX
    readonly property real tallTop: (height - Style.space(20) - Style.space(2) - numberText.height) / 2  // of the sign with the number under it
    readonly property real titleX: big ? Style.space(12) : tall ? Math.max(Style.space(50), Style.space(10 + 4) + view.boldNumberRoom) : Style.space(41)
    readonly property real titleW: big ? width - Style.space(24) : width - titleX - Style.space(tall ? 8 : 11) - (faceCorner ? Style.space(16) : 0)
    // The motion of the big card, only for the card the overview played it for (Overview: playFx).
    readonly property bool fxOn: big && view.fxUrl === String(modelData.url)
    objectName: big ? "prBig" : tall ? "underPr" : "prCard"
    ink: big ? (red ? Theme.urgent : fxOn && mark === "conf" ? Qt.tint(view.signInk.prs, Util.alpha(Theme.urgent, view.fxHot)) : view.signInk.prs) : view.signInk.prs
    heat: !big ? 0 : fxOn && mark === "conf" ? view.fxHot : mark === "merged" ? 0.88 : 0
    // A new big card comes in, the merged one goes (a second after it says so). Never when the overview has only just opened.
    ParallelAnimation {
      id: enterAnim
      NumberAnimation { target: pc; property: "opacity"; from: 0; to: 1; duration: Style.duration(350); easing.type: Easing.OutCubic }
      NumberAnimation { target: pc; property: "scale"; from: 0.94; to: 1; duration: Style.duration(350); easing.type: Easing.OutCubic }
    }
    SequentialAnimation {
      id: leaveAnim
      PauseAnimation { duration: Style.duration(1000) }
      ParallelAnimation {
        NumberAnimation { target: pc; property: "opacity"; to: 0; duration: Style.duration(450); easing.type: Easing.OutCubic }
        NumberAnimation { target: pc; property: "slide"; to: -Style.space(60); duration: Style.duration(450); easing.type: Easing.OutCubic }
      }
    }
    NumberAnimation { id: wordIn; targets: [bigWord, smallWord]; property: "opacity"; from: 0; to: 1; duration: Style.duration(300); easing.type: Easing.OutCubic }
    onMarkChanged: {
      if (!big || !view.warm || Style.reduceMotion) return
      if (word) wordIn.restart()
      if (mark === "merged") leaveAnim.restart()
    }
    Component.onCompleted: if (big && view.warm && !Style.reduceMotion) enterAnim.start()
    // The same words at the width they have, not drawn: whether the title is cut says whether the bubble has it whole.
    Plain {
      id: titleMeasure
      visible: false
      width: pc.titleW
      font: titleText.font
      wrapMode: titleText.wrapMode
      maximumLineCount: titleText.maximumLineCount
      text: pc.modelData.text || ""
    }
    Plain {  // the sign of the checks: small ones at the left in a field of 22, the big one below, from the left edge of the title
      objectName: "prSign"
      visible: !pc.ring
      x: pc.big ? Style.space(12) : Style.space(10)
      y: pc.big ? pc.height - height - Style.space(10) : pc.tall ? pc.tallTop + (Style.space(20) - height) / 2 : (pc.height - height) / 2
      width: Style.space(pc.big ? 24 : 22)
      horizontalAlignment: pc.big ? Text.AlignLeft : Text.AlignHCenter
      elide: Text.ElideNone
      font.pixelSize: Style.space(pc.big ? 22 : 18)
      color: pc.signInk
      text: pc.sign
      scale: pc.fxOn ? view.fxPop : 1
      transform: Translate { x: pc.fxOn ? Style.space(5) * Math.sin(view.fxShake * 23.8) * (1 - view.fxShake) : 0 }
    }
    PrRing {
      objectName: "prRing"
      visible: pc.ring
      width: Style.space(pc.big ? 24 : 20)
      x: pc.big ? Style.space(12) : Style.space(10) + (Style.space(22) - width) / 2
      y: pc.big ? pc.height - height - Style.space(10) + Style.space(1) : pc.tall ? pc.tallTop : (pc.height - height) / 2
      line: Style.space(pc.big ? 3 : 2.5)
      tint: pc.signInk
      done: pc.done
      total: pc.total
    }
    Plain {  // the word of the big card, beside its sign
      id: bigWord
      objectName: "prWord"
      visible: pc.big && pc.word !== ""
      x: Style.space(12) + Style.space(30)
      y: pc.height - Style.space(10) - Style.space(22) / 2 - height / 2 - Style.space(3)
      width: pc.width - x - Style.space(12)
      font.pixelSize: Style.font.subtitle
      font.bold: true
      color: pc.signInk
      text: pc.word
    }
    Rectangle {  // the big card while checks run: a light line along the bottom (not with Style.reduceMotion)
      objectName: "prLine"
      visible: pc.big && pc.ring && !Style.reduceMotion
      x: Style.space(16); y: pc.height - Style.space(4)
      width: pc.width - Style.space(32); height: Style.space(3)
      color: "transparent"
      clip: true
      Rectangle {
        id: runner
        width: Style.space(100); height: parent.height; radius: Theme.radius(height / 2)
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0; color: Util.alpha(pc.signInk, 0) }
          GradientStop { position: 0.5; color: pc.signInk }
          GradientStop { position: 1; color: Util.alpha(pc.signInk, 0) }
        }
        NumberAnimation on x { running: pc.big && pc.ring && !Style.reduceMotion && view.live; from: -runner.width; to: pc.width - Style.space(32); duration: 1800; loops: Animation.Infinite }
      }
    }
    Plain {
      id: numberText
      objectName: "prNumber"
      visible: pc.big || pc.tall
      x: Style.space(pc.tall ? 10 : 12)
      y: pc.tall ? pc.tallTop + Style.space(22) : Style.space(11)
      width: pc.tall ? pc.titleX - x - Style.space(4) : pc.width - Style.space(24) - Style.space(104)
      font.pixelSize: pc.tall ? Style.font.caption : Style.space(19)
      font.bold: true
      color: pc.tall ? view.soft : Commons.Color.popups.text
      text: pc.number
    }
    Rectangle {  // the author or the repository, as a small tag
      id: tagBox
      objectName: "prTagBox"
      visible: pc.big
      width: pc.face !== "" ? Style.space(22) : Math.min(tagLabel.implicitWidth + Style.space(8), Style.space(96))
      height: Style.space(16)
      x: pc.width - Style.space(12) - width
      y: Style.space(11) + (Style.space(19) * 1.3 - height) / 2
      radius: Theme.radius(Style.space(4))
      color: Theme.fill(Theme.fg(0.07))
      border.width: Theme.edgeWidth(0, false)
      border.color: Theme.edge("transparent", false, false)
      Plain {
        id: tagLabel
        anchors { left: parent.left; right: parent.right; leftMargin: Style.space(4); rightMargin: Style.space(4); verticalCenter: parent.verticalCenter }
        font.pixelSize: Style.font.caption
        color: view.soft
        text: pc.face !== "" ? "" : pc.tag
      }
      KarloFace {
        objectName: "prTagFace"
        visible: pc.face !== ""
        anchors.centerIn: parent
        size: Style.space(14)
        badge: false
        job: ({ avatar: pc.face })
      }
    }
    Plain {
      id: titleText
      objectName: "prTitle"
      x: pc.titleX
      y: pc.big ? Style.space(11) + Style.space(19) * 1.3 + Style.space(10) : (pc.height - height - (pc.tall ? 0 : underText.height)) / 2
      width: pc.titleW
      font.pixelSize: Style.font.body
      font.bold: pc.big
      wrapMode: pc.big || pc.tall ? Text.Wrap : Text.NoWrap
      // Four lines, fewer where the card is not high enough for them above the sign.
      maximumLineCount: pc.big ? Math.max(1, Math.min(4, Math.floor((pc.height - y - Style.space(36)) / Math.max(1, Math.ceil(boldBodyFont.height))))) : pc.tall ? 2 : 1
      text: pc.modelData.text || ""
    }
    Plain {  // under the title of a small card: the number and the tag (or the word, where there is one)
      id: underText
      objectName: "prUnder"
      visible: !pc.big && !pc.tall
      x: pc.titleX
      y: titleText.y + titleText.height
      width: pc.titleW
      font.pixelSize: Style.font.caption
      color: view.soft
      text: pc.face !== "" || pc.mark === "conf" && pc.word === "" && !pc.author ? pc.number : pc.number + " \u00B7 " + (pc.word !== "" ? "" : pc.tag)
    }
    TextMetrics { id: underHead; font: underText.font; text: pc.number + (pc.face !== "" ? " " : " \u00B7 ") }  // where the word or the picture begins
    KarloFace {
      id: smallFace
      objectName: "prFace"
      visible: !pc.big && pc.face !== ""
      x: !pc.tall ? underText.x + underHead.advanceWidth : pc.faceCorner ? pc.width - width - Style.space(6) : numberText.x + numberText.implicitWidth + Style.space(3)
      y: !pc.tall ? underText.y + (underText.height - height) / 2 : pc.faceCorner ? pc.height - height - Style.space(4) : numberText.y + (numberText.height - height) / 2
      size: Style.space(14)
      badge: false
      job: ({ avatar: pc.face })
    }
    Plain {
      id: smallWord
      objectName: "prWordSmall"
      visible: !pc.big && !pc.tall && pc.word !== ""
      readonly property real beside: pc.face !== "" ? smallFace.width + Style.space(5) : 0  // the picture, when there is one, stands before the word
      x: underText.x + underHead.advanceWidth + beside
      y: underText.y
      width: Math.max(0, pc.titleW - underHead.advanceWidth - beside)
      font.pixelSize: Style.font.caption
      font.bold: true
      color: pc.signInk
      text: pc.word
    }
  }
  // One open PR as a row (1.81.0; the view "Redci"): the sign of what it is (open, draft, merged), the number, the title; at the right Karlo's picture (his name
  // while there is none), then the signs of what is the matter: a conflict, the comments not settled and how many, the checks (failed, run, passed). What the
  // small card said in words is in the bubble, with the repository.
  component PrRow: PrBase {
    id: pr
    cut: titleMeasure.truncated
    rowTip: true
    objectName: "prRow"
    round: Theme.radius(Style.space(6))
    readonly property bool merged: mark === "merged"
    readonly property real numberX: Style.space(30)
    readonly property real titleX: numberX + view.numberRoom + Style.space(8)
    readonly property real titleW: Math.max(0, width - Style.space(9) - tail.width - (tail.width > 0 ? Style.space(8) : 0) - titleX)
    readonly property color stateInk: draft ? view.soft : view.signInk.prs
    readonly property bool plainChecks: !ring && (kind === "prfail" || kind === "prwait" || kind === "prdone")
    Plain {
      id: titleMeasure
      visible: false
      width: pr.titleW
      font: titleText.font
      maximumLineCount: 1
      text: pr.modelData.text || ""
    }
    Plain {  // what the PR is
      objectName: "prSign"
      x: Style.space(8); width: Style.space(18)
      y: (pr.height - height) / 2
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideNone
      font.pixelSize: Style.space(14)
      color: pr.merged ? view.signInk.prs : pr.stateInk
      text: pr.merged ? "\u{F062D}" : pr.draft ? "\u{F4DD}" : "\u{F04C2}"
    }
    Plain {
      objectName: "prNumber"
      x: pr.numberX; y: (pr.height - height) / 2
      font.pixelSize: Style.font.bodySmall
      color: view.soft
      text: pr.number
    }
    Plain {
      id: titleText
      objectName: "prTitle"
      x: pr.titleX; y: (pr.height - height) / 2
      width: pr.titleW
      font.pixelSize: Style.font.body
      wrapMode: Text.NoWrap
      maximumLineCount: 1
      text: pr.modelData.text || ""
    }
    Row {
      id: tail
      objectName: "prTail"
      anchors { right: parent.right; rightMargin: Style.space(9); verticalCenter: parent.verticalCenter }
      spacing: Style.space(8)
      Rectangle {  // Karlo's name while his picture is not there (it is the author, not the repository)
        objectName: "prTagBox"
        visible: pr.author !== "" && pr.face === ""
        width: Math.min(tagLabel.implicitWidth + Style.space(8), Style.space(96)); height: Style.space(14); radius: Theme.radius(Style.space(4))
        anchors.verticalCenter: parent.verticalCenter
        color: Theme.fill(Theme.fg(0.07))
        border.width: Theme.edgeWidth(0, false)
        border.color: Theme.edge("transparent", false, false)
        Plain {
          id: tagLabel
          anchors { left: parent.left; right: parent.right; leftMargin: Style.space(4); rightMargin: Style.space(4); verticalCenter: parent.verticalCenter }
          font.pixelSize: Style.font.caption
          color: view.soft
          text: pr.author
        }
      }
      KarloFace {
        objectName: "prTagFace"
        visible: pr.face !== ""
        anchors.verticalCenter: parent.verticalCenter
        size: Style.space(15)
        badge: false
        job: ({ avatar: pr.face })
      }
      Plain {  // a conflict: gray for Karlo's
        objectName: "prConflict"
        visible: pr.conflict
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideNone
        font.pixelSize: Style.space(13)
        color: pr.author ? view.soft : view.otok.ink(Theme.urgent)
        text: "\u{F0026}"
      }
      Row {  // comments not settled, with their number (Damir's own)
        objectName: "prComments"
        visible: pr.comments > 0 && !pr.author
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(3)
        Plain { objectName: "prCommentSign"; elide: Text.ElideNone; font.pixelSize: Style.space(13); color: view.otok.ink(Theme.warning); text: "\u{F0188}"; anchors.verticalCenter: parent.verticalCenter }
        Plain { objectName: "prCommentCount"; font.pixelSize: Style.font.caption; font.bold: true; color: view.otok.ink(Theme.warning); text: String(pr.comments); anchors.verticalCenter: parent.verticalCenter }
      }
      PrRing {  // Damir's own PR whose checks run
        objectName: "prRing"
        visible: pr.ring
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(13)
        line: Style.space(2)
        tint: view.otok.ink(Theme.accent)
        done: pr.done
        total: pr.total
      }
      Plain {  // how far they are ("5 / 7"), beside the ring
        objectName: "prProgress"
        visible: pr.ring && pr.total > 1
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Style.font.caption
        font.bold: true
        color: view.otok.ink(Theme.accent)
        text: pr.done + " / " + pr.total
      }
      Plain {  // the checks: failed (red while it was not looked at), run (Karlo's), passed
        objectName: "prChecks"
        visible: pr.plainChecks
        anchors.verticalCenter: parent.verticalCenter
        elide: Text.ElideNone
        font.pixelSize: Style.space(13)
        color: pr.kind === "prfail" ? (pr.red ? view.otok.ink(Theme.urgent) : view.soft) : pr.kind === "prdone" ? view.otok.ink(Theme.accent) : view.soft
        text: pr.kind === "prfail" ? "\u{F015A}" : pr.kind === "prwait" ? "\u{F0150}" : "\u{F05E1}"
      }
      Plain {  // merged
        objectName: "prMerged"
        visible: pr.merged
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Style.font.caption
        font.bold: true
        color: view.signInk.prs
        text: pr.word
      }
    }
  }
  // The strip of choices (1.82.0): a click on the state or the importance of a task opens it at the sign, the current choice marked, its name in the bubble on the mouse; the same click
  // or the mouse going away closes it without a change. One strip at a time (`pickKey`). While the answer of Linear is awaited the sign pulses.
  property string pickKey: ""
  component PickSign: Item {
    id: ps
    required property var task
    required property var host  // the card or the row: the strip stays inside it
    property string field: "state"
    property var lv: ({})
    property real size: Style.space(16)
    property bool alignRight: false  // the strip grows to the left
    property bool above: false  // the strip stands over the sign, not beside it (the big card: beside it, it would cover the round button)
    property bool edge: false  // 1.92.0: no sign, a coloured line along the left edge of a small card says it (a click on it opens the same choices)
    property alias mouseArea: signMouse
    readonly property string key: String(task.id || "") + "|" + field
    // A card has the sign of its state twice (big and small), only the shown one opens; while the details are open (1.83.0), only theirs (the list under them is faded, not gone).
    readonly property bool opened: view.pickKey === key && visible && (!view.detailOn || host.detail === true)
    readonly property bool pending: field === "state" ? !!lv.stateWait : !!lv.prioWait
    readonly property string stateType: String(lv.state || "")
    readonly property int level: Math.max(0, Math.min(4, Math.floor(Number(lv.priority) || 0)))
    readonly property var choices: view.otok.linearChoices ? view.otok.linearChoices(task, field) : []
    readonly property var current: field === "state" ? lv.stateId : level
    property real pulse: 1
    width: edge ? Style.space(9) : size; height: size
    z: opened ? 20 : 0  // over the round button and the signs beside it
    SequentialAnimation on pulse {
      running: ps.pending && !Style.reduceMotion
      loops: Animation.Infinite
      NumberAnimation { to: 0.35; duration: Style.duration(450); easing.type: Easing.InOutSine }
      NumberAnimation { to: 1; duration: Style.duration(450); easing.type: Easing.InOutSine }
    }
    onPendingChanged: if (!pending) pulse = 1
    Rectangle {
      objectName: "linearEdge"
      visible: ps.edge
      width: Style.space(signMouse.containsMouse || ps.opened ? 5 : 3); height: parent.height; radius: Theme.radius(Style.space(2))
      // urgent red, high orange, medium yellow, low grey; none: a faint line, so there is still something to click
      color: ps.level === 1 ? Theme.urgent : ps.level === 2 ? view.linearInk.high : ps.level === 3 ? view.linearInk.medium : Theme.fg(ps.level === 4 ? 0.45 : 0.16)
      opacity: ps.pending ? ps.pulse : 1
    }
    LinearSign {
      visible: !ps.edge
      kind: ps.field === "state" ? "state" : "prio"
      level: ps.level
      stateType: ps.stateType
      size: ps.size
      opacity: ps.pending ? ps.pulse : 1
    }
    MouseArea {
      id: signMouse
      anchors { fill: parent; margins: -Style.space(3) }
      hoverEnabled: true
      cursorShape: ps.choices.length > 0 && !!view.otok.linearSet ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: if (ps.choices.length > 0 && !!view.otok.linearSet) view.pickKey = ps.opened ? "" : ps.key  // never the task under it: without choices nothing happens
    }
    Timer {
      interval: 280
      running: ps.opened && !signMouse.containsMouse && !stripHover.hovered
      onTriggered: if (ps.opened) view.pickKey = ""
    }
    onOpenedChanged: if (opened) place()
    function place() {
      var at = ps.mapToItem(host, 0, 0)
      var x = alignRight ? at.x - strip.width - Style.space(4) : at.x + ps.width + Style.space(4)  // beside the sign, which stays under the mouse to close it
      var y = 0
      if (above) { x = at.x; y = Math.min(at.y - strip.height - Style.space(4), host.height - Style.space(B.SIZE + 12) - strip.height) }  // over the round button too (the narrower card, 1.92.0)
      else y = at.y + (ps.height - strip.height) / 2
      strip.x = Math.max(Style.space(2), Math.min(host.width - strip.width - Style.space(2), x)) - at.x
      strip.y = Math.max(Style.space(1), Math.min(host.height - strip.height - Style.space(1), y)) - at.y
    }
    Rectangle {
      id: strip
      objectName: "pickStrip"
      visible: ps.opened
      z: 50
      readonly property real cell: Math.min(Style.space(26), host.height - Style.space(4))
      width: row.width + Style.space(6); height: cell + Style.space(2)
      onWidthChanged: if (ps.opened) ps.place()  // the choices come after it opens
      radius: Theme.radius(height / 2)
      color: Theme.solid
      border { width: 1; color: Theme.rim }
      HoverHandler { id: stripHover }
      MouseArea { anchors.fill: parent }  // the room between the choices is not the task under it
      Row {
        id: row
        anchors.centerIn: parent
        Repeater {
          model: ps.opened ? ps.choices : []
          Item {
            id: ch
            required property var modelData
            objectName: "pickChoice"
            readonly property var value: modelData.value
            readonly property bool current: modelData.value === ps.current
            readonly property bool hovered: chMouse.containsMouse
            width: strip.cell; height: strip.cell
            onHoveredChanged: view.tipHover(ch, modelData.name)
            Component.onDestruction: view.tipOff(ch)
            Rectangle {
              anchors.fill: parent
              radius: Theme.radius(width / 2)
              color: Theme.fill(Theme.fg(chMouse.containsMouse ? 0.16 : ch.current ? 0.10 : 0))
              border.width: Theme.edgeWidth(ch.current ? 1 : 0, ch.current)
              border.color: Theme.edge(Theme.stroke(0.55), chMouse.containsMouse, ch.current)
            }
            LinearSign {
              anchors.centerIn: parent
              kind: ps.field === "state" ? "state" : "prio"
              level: ps.field === "priority" ? ch.modelData.value : 0
              stateType: ch.modelData.type
              size: strip.cell * 0.62
            }
            MouseArea {
              id: chMouse
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: { view.otok.linearSet(ps.task, ps.field, ch.modelData.value); view.tipOff(ch); view.pickKey = "" }  // the strip goes with the last of it
            }
          }
        }
      }
    }
  }
  // "Vrati" (1.82.0): the arrow that stays for 6 s after a change that went through.
  component UndoButton: Rectangle {
    id: ub
    property var task: null
    property string field: ""
    property real size: Style.space(17)
    property alias mouseArea: ubMouse
    readonly property bool hovered: ubMouse.containsMouse
    objectName: "linearUndo"
    width: size; height: size; radius: Theme.radius(size / 2)
    color: Theme.fill(ubMouse.containsMouse ? Theme.fg(0.28) : Theme.fg(0.14))
    border.width: Theme.edgeWidth(0, false)
    border.color: Theme.edge("transparent", ubMouse.containsMouse, false)
    Accessible.role: Accessible.Button
    Accessible.name: "Vrati"
    Accessible.onPressAction: view.otok.linearUndo(ub.task, ub.field)
    onHoveredChanged: view.tipHover(ub, "Vrati")
    Component.onDestruction: view.tipOff(ub)
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: ub.size * 0.7; color: Commons.Color.popups.text; text: "\u21B6" }
    MouseArea {
      id: ubMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: { view.tipOff(ub); view.otok.linearUndo(ub.task, ub.field) }
    }
  }
  // What a task of Linear's is, for its card and for its row (1.81.0): the readings of it, the words of its bubble, and what a click does. The title is somebody
  // else's text: it is only ever shown as plain text.
  component TaskBase: ListCard {
    id: tb
    required property var modelData
    // What Linear said with what was just chosen on top of it (1.82.0); a service without the choices (a test) shows what it was told.
    readonly property var lv: view.otok.linearLive ? view.otok.linearLive(modelData) : ({ state: String(modelData.state || ""), stateName: String(modelData.stateName || ""),
      priority: Number(modelData.priority) || 0, stateWait: false, prioWait: false, undo: "", note: "" })
    readonly property string ident: String(modelData.id || "")
    readonly property string title: String(modelData.title || "")
    readonly property int prio: Math.max(0, Math.min(4, Math.floor(Number(lv.priority) || 0)))
    readonly property string stateType: String(lv.state || "")
    readonly property var pr: modelData.pr && typeof modelData.pr === "object" ? modelData.pr : null
    readonly property var prNow: pr ? view.prByUrl(pr.url) : null
    readonly property string prMark: !pr ? "" : pr.kind === "merged" ? "merged" : prNow && prNow.conflict === true ? "conf" : "open"
    readonly property string prSign: ({ merged: "\u{F062D}", conf: "\u{F0026}", open: "\u{F04C2}" })[prMark] || ""
    readonly property color prInk: prMark === "conf" ? view.otok.ink(Theme.urgent) : view.signInk.prs
    readonly property string prioWord: LI.prioWord(prio)
    readonly property string prWord: ({ merged: "PR spojen", conf: "PR ima sukob", open: "PR otvoren" })[prMark] || ""
    readonly property string branch: String(modelData.branchName || "").trim()
    property bool cut: false  // the title is cut, so the bubble has it whole
    property bool detail: false  // 1.83.0: the big card spread over the list, with the details of the task
    property bool under: false  // 1.111.0: a small card under the PRs; its details open above, in Linear's list
    ink: prio === 1 ? view.linearInk.urgent : view.linearInk.lilac
    away: !detail && view.growFrom !== null && view.shownDetail === ident
    tipWords: lv.note ? lv.note : detail ? "" : [cut ? title : "", [lv.stateName || "", prioWord, prWord].filter(function(t) { return t !== "" }).join(" \u00B7 ")].filter(function(t) { return t !== "" }).join("\n")
    Accessible.name: ident + " " + title
    // 1.83.0: a click shows the details on the island; Linear itself opens with the round button (a service without details opens Linear, as before).
    onClicked: {
      if (detail) return
      if (under) { view.openTaskDetail(modelData); return }
      if (!view.otok.linearDetailOpen) { view.otok.linearOpen(modelData); return }
      var v = view  // the big card is gone by the time the call returns
      v.clickedId = ident
      v.otok.linearDetailOpen(modelData)
      v.clickedId = ""
    }
    // Why a change did not go through: said in the overview's bubble while it stays, and gone with it.
    property string noted: ""
    onLvChanged: {
      if (lv.note) { view.tipOn(tb, lv.note); noted = lv.note }
      else if (noted !== "") { if (view.tipRow === tb && view.tipText === noted) view.tipOff(tb); noted = "" }
    }
  }
  // One of Linear's tasks as a card (1.80.0; not LinearCard.qml, which is the card of its news), made like PrCard: small (1.92.0: the importance as a coloured edge, the state over the identifier
  // of the task, the title in up to two lines; 1.96.0: the sign of the pull request beside the state) and big (the identifier, the importance, the title, the state and the round button with Linear's mark); the view of rows is TaskRow (1.81.0).
  // No words on it: the signs of Linear and of the PRs say them, and the bubble has the whole title and the meanings.
  component TaskCard: TaskBase {
    id: lc
    cut: titleMeasure.truncated
    readonly property real titleX: big ? Style.space(12) : Math.max(Style.space(50), Style.space(10 + 4) + view.boldIdentRoom)  // one x for all the small cards
    readonly property real titleW: big ? width - Style.space(24) : width - titleX - Style.space(8) - (lv.undo !== "" ? Style.space(24) : 0)
    objectName: !detail ? (big ? "linearBig" : under ? "underTask" : "linearCard") : view.detailOn ? "linearDetail" : "linearClosing"
    tipInside: big
    lit: branchButton.hovered
    readonly property real textPart: detail ? view.detailText : 1
    readonly property var dv: detail && view.otok.linearDetails ? view.otok.linearDetails[ident] || null : null
    readonly property var pics: dv ? dv.pics : []
    property int picAt: -1  // the picture shown over the card; -1: none
    onPicsChanged: if (picAt >= pics.length) picAt = -1  // fewer pictures after a new reading: back to the details
    Plain {
      id: titleMeasure
      visible: false
      width: lc.titleW
      font: titleText.font
      wrapMode: titleText.wrapMode
      maximumLineCount: titleText.maximumLineCount
      text: lc.title
    }
    PickSign {  // the importance: the left edge of a small card, the sign at the top right of the big one
      objectName: "linearPrio"
      task: lc.modelData; host: lc; field: "priority"; lv: lc.lv; alignRight: lc.big
      edge: !lc.big
      size: Style.space(lc.big ? 20 : 24)
      x: lc.big ? lc.width - Style.space(12) - width : 0
      y: lc.big ? Style.space(11) : (lc.height - height) / 2
    }
    Plain {
      id: idText
      objectName: "linearId"
      visible: lc.big
      x: Style.space(lc.detail ? 44 : 12)
      y: Style.space(21) - height / 2  // the middle of the importance sign (11 + 20 / 2)
      width: lc.width - Style.space(24) - Style.space(30)
      font.pixelSize: Style.space(15)
      font.bold: true
      color: view.soft
      text: lc.ident
    }
    Plain {
      id: titleText
      objectName: "linearTitle"
      x: lc.titleX
      y: lc.big ? Style.space(39) : (lc.height - height) / 2
      width: lc.titleW
      font.pixelSize: Style.font.body
      font.bold: lc.big
      wrapMode: lc.detail ? Text.NoWrap : Text.Wrap
      maximumLineCount: lc.detail ? 1 : lc.big ? Math.max(1, Math.min(4, Math.floor((lc.height - y - Style.space(44)) / Math.max(1, Math.ceil(boldBodyFont.height))))) : 2
      text: lc.title
    }
    PickSign {  // a small card: the state and the pull request at the top of its left column, the identifier under them
      id: smallState
      objectName: "linearState"
      visible: !lc.big
      task: lc.modelData; host: lc; field: "state"; lv: lc.lv; size: Style.space(12)
      x: Style.space(10)
      y: Math.max(0, (lc.height - size - Style.space(2) - numText.height) / 2)
    }
    Plain {
      id: numText
      objectName: "linearNum"
      visible: !lc.big
      x: Style.space(10)
      y: Math.max(0, (lc.height - Style.space(12) - Style.space(2) - height) / 2) + Style.space(14)
      font.pixelSize: Style.font.caption
      font.bold: true
      color: view.soft
      elide: Text.ElideNone
      text: lc.ident
    }
    Plain {
      objectName: "linearPr"
      visible: !lc.big && lc.prSign !== ""
      x: Style.space(28)
      y: smallState.y + (smallState.height - height) / 2
      text: lc.prSign
      font.pixelSize: Style.space(12)
      color: lc.prInk
      elide: Text.ElideNone
    }
    PickSign {  // the big card: the state at the bottom left; it and the PR sign are level with the round button's middle
      objectName: "linearState"
      visible: lc.big
      opacity: lc.textPart
      task: lc.modelData; host: lc; field: "state"; lv: lc.lv; above: true
      size: Style.space(19)
      x: Style.space(12)
      y: lc.height - Style.space(10) - (Style.space(B.SIZE) + height) / 2
    }
    Plain {
      objectName: "linearPrBig"
      visible: lc.big && lc.prSign !== ""
      opacity: lc.textPart
      x: Style.space(12) + Style.space(28)
      y: lc.height - Style.space(10) - (Style.space(B.SIZE) + height) / 2
      text: lc.prSign
      font.pixelSize: Style.space(18)
      color: lc.prInk
      elide: Text.ElideNone
    }
    Loader {  // only an open card has these: a list of a hundred tasks would build them for nothing
      anchors.fill: parent
      active: lc.detail
      sourceComponent: Item {
        Row {  // how many comments, left of the importance
          objectName: "linearComments"
          visible: lc.detail && !!lc.dv && lc.dv.comments > 0
          opacity: lc.textPart
          x: lc.width - Style.space(12) - Style.space(20) - Style.space(12) - width
          y: Style.space(21) - height / 2  // on one line with the identifier and the importance
          spacing: Style.space(4)
          Plain { text: "\u{F017A}"; font.pixelSize: Style.space(15); color: view.linearInk.card; elide: Text.ElideNone }
          Plain { objectName: "linearCommentsN"; text: lc.dv ? lc.dv.comments + (lc.dv.more ? "+" : "") : ""; font.pixelSize: Style.font.bodySmall; font.bold: true; color: view.soft; elide: Text.ElideNone }
        }
        Flickable {  // the description, in plain words: as many lines as there is room for, the rest on the wheel
          id: descFlick
          objectName: "linearDesc"
          visible: lc.detail
          opacity: lc.textPart
          x: Style.space(12)
          y: titleText.y + titleText.height + Style.space(6)
          width: lc.width - Style.space(30)
          height: Math.max(0, lc.height - Style.space(10) - Style.space(30) - Style.space(6) - y)
          clip: true
          contentHeight: descText.height
          boundsBehavior: Flickable.StopAtBounds
          Plain {
            id: descText
            objectName: "linearDescText"
            width: descFlick.width
            wrapMode: Text.Wrap
            maximumLineCount: 400
            font.pixelSize: Style.font.bodySmall
            color: view.soft
            text: !lc.dv || (lc.dv.busy && lc.dv.desc === "") ? "\u2026" : lc.dv.desc !== "" ? lc.dv.desc
              : lc.dv.why ? "Opis se ne da pročitati" : "Bez opisa"
          }
        }
        Rectangle {  // where the wheel is in the description
          objectName: "linearDescBar"
          visible: lc.detail && descFlick.contentHeight > descFlick.height + 1
          opacity: lc.textPart
          x: lc.width - Style.space(8)
          width: Style.space(3); radius: Theme.radius(width / 2)
          height: Math.max(Style.space(8), descFlick.height * descFlick.height / Math.max(1, descFlick.contentHeight))
          y: descFlick.y + (descFlick.height - height) * descFlick.contentY / Math.max(1, descFlick.contentHeight - descFlick.height)
          color: Theme.fg(0.4)
        }
        Row {  // the pictures of the description: three, then "+N"
          objectName: "linearPics"
          visible: lc.detail && lc.pics.length > 0 && lc.picAt < 0
          opacity: lc.textPart
          x: Style.space(12) + Style.space(30) + (lc.prSign !== "" ? Style.space(26) : 0)
          y: lc.height - Style.space(10) - Style.space(30)
          spacing: Style.space(6)
          Repeater {
            model: lc.detail ? lc.pics.slice(0, 3) : []
            ClippingRectangle {
              id: thumb
              required property string modelData
              required property int index
              objectName: "linearPic"
              width: Style.space(54); height: Style.space(30)
              radius: Theme.radius(Style.space(6))
              color: Theme.fg(0.08)
              border.width: Theme.edgeWidth(thumbMouse.containsMouse ? 2 : 1, false)
              border.color: Theme.edge(thumbMouse.containsMouse ? view.linearInk.card : Theme.stroke(0.18), thumbMouse.containsMouse, false)
              Image { anchors.fill: parent; source: "file://" + thumb.modelData; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: Style.space(108) }
              MouseArea { id: thumbMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lc.picAt = thumb.index }
            }
          }
          Rectangle {
            objectName: "linearPicsMore"
            visible: lc.pics.length > 3
            width: Style.space(30); height: Style.space(30); radius: Theme.radius(Style.space(6))
            color: Theme.fill(Theme.fg(moreMouse.containsMouse ? 0.14 : 0.08))
            border.width: 1; border.color: Theme.edge(Theme.stroke(0.14), moreMouse.containsMouse, false)
            Plain { anchors.centerIn: parent; text: "+" + (lc.pics.length - 3); font.pixelSize: Style.font.caption; font.bold: true; color: view.soft; elide: Text.ElideNone }
            MouseArea { id: moreMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: lc.picAt = 3 }
          }
        }
      }
    }
    Chip {  // 1.85.0: copies the task's Linear branch name (wl-copy; nothing in demo)
      id: branchButton
      objectName: "linearBranchButton"
      visible: lc.big && lc.branch !== ""
      opacity: lc.textPart
      x: lc.width - Style.space(10) - Style.space(B.SIZE) - Style.space(8) - width
      y: lc.height - Style.space(10) - height
      glyph: "\u{F062C}"
      tip: "Kopiraj granu"
      bubble: false
      readonly property bool tipLeftOf: true
      Accessible.name: "Kopiraj granu " + lc.branch
      onHoveredChanged: { if (hovered && view.branchToastOn) return; view.tipHover(branchButton, branchButton.tip) }
      Component.onDestruction: view.tipOff(branchButton)
      onClicked: view.copyTaskBranch(lc.branch, branchButton)
    }
    LinearButton {  // the round button of the big card: the task opens in Linear
      objectName: "linearOpenButton"
      visible: lc.big
      opacity: lc.textPart
      x: lc.width - Style.space(10) - width
      y: lc.height - Style.space(10) - height
      task: lc.modelData
    }
    UndoButton {  // for 6 s after a change: the big card has it beside the round button, a small one at its right edge
      visible: lc.lv.undo !== ""
      opacity: lc.textPart
      task: lc.modelData; field: lc.lv.undo
      size: Style.space(lc.big ? 24 : 20)
      x: lc.big ? lc.width - Style.space(10) - Style.space(B.SIZE) - Style.space(8) - (branchButton.visible ? branchButton.width + Style.space(8) : 0) - width : lc.width - Style.space(8) - width
      y: lc.big ? lc.height - Style.space(10) - Style.space(B.SIZE) + (Style.space(B.SIZE) - height) / 2 : (lc.height - height) / 2
    }
    Loader {  // over everything else: back, the guard of the way there and the picture
      anchors.fill: parent
      active: lc.detail
      sourceComponent: Item {
        Chip {  // 1.83.0: back to the list
          objectName: "linearBack"
          visible: lc.detail
          z: lc.textPart < 1 ? 1 : 0  // over the guard below: it works in the middle of the way too
          x: Style.space(10); y: Style.space(7)
          glyph: "\u{F0141}"; tip: "Natrag"; tipLeft: true; tipBelow: true
          onClicked: view.otok.linearDetailClose()
        }
        MouseArea {  // 1.99.0: while the details grow, a second click of a double one must not land on a button that is not seen yet
          objectName: "linearGuard"
          anchors.fill: parent
          visible: lc.detail && lc.textPart < 1
        }
        Rectangle {  // 1.83.0: one picture over the whole card; ‹ › go through them, the top ‹ back to the details
          objectName: "linearPicView"
          visible: lc.detail && lc.picAt >= 0 && lc.picAt < lc.pics.length
          anchors.fill: parent
          radius: lc.round
          color: Qt.darker(Theme.ground, 1.4)
          border.width: 1
          border.color: Theme.stroke(0.12)
          MouseArea { anchors.fill: parent; hoverEnabled: true }  // nothing under it takes a click
          Image {
            objectName: "linearPicImage"
            x: Style.space(46); y: Style.space(10)
            width: parent.width - Style.space(92); height: parent.height - Style.space(20)
            source: parent.visible ? "file://" + lc.pics[lc.picAt] : ""
            fillMode: Image.PreserveAspectFit
            asynchronous: true
          }
          Chip { objectName: "linearPicBack"; x: Style.space(10); y: Style.space(7); glyph: "\u{F0141}"; tip: "Natrag"; tipLeft: true; tipBelow: true; onClicked: lc.picAt = -1 }
          Chip { objectName: "linearPicPrev"; visible: lc.pics.length > 1; x: Style.space(10); y: (parent.height - height) / 2; glyph: "\u{F0141}"; tip: "Prethodna"; tipLeft: true
            onClicked: lc.picAt = (lc.picAt + lc.pics.length - 1) % lc.pics.length }
          Chip { objectName: "linearPicNext"; visible: lc.pics.length > 1; x: parent.width - Style.space(10) - width; y: (parent.height - height) / 2; glyph: "\u{F0142}"; tip: "Sljedeća"; tipRight: true
            onClicked: lc.picAt = (lc.picAt + 1) % lc.pics.length }
          Plain { objectName: "linearPicCount"; x: parent.width - Style.space(10) - width; y: parent.height - Style.space(12) - height; text: (lc.picAt + 1) + "/" + lc.pics.length
            font.pixelSize: Style.font.caption; font.bold: true; color: view.soft; elide: Text.ElideNone }
        }
      }
    }
  }
  // The round button with Linear's mark that opens a task in Linear (the big card, and a row on the mouse).
  component LinearButton: Rectangle {
    id: lb
    property real size: Style.space(B.SIZE)
    property var task: null
    readonly property bool containsMouse: lbMouse.containsMouse
    width: size; height: size; radius: Theme.radius(size / 2)
    color: Theme.fill(lbMouse.containsMouse ? view.linearInk.card : view.linearInk.lilac)
    border.width: Theme.edgeWidth(0, false)
    border.color: Theme.edge("transparent", lbMouse.containsMouse, false, view.linearInk.lilac)
    scale: lbMouse.pressed ? 0.94 : 1
    Behavior on color { ColorAnimation { duration: Style.duration(140) } }
    Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }
    Accessible.role: Accessible.Button
    Accessible.name: "Otvori " + (task ? String(task.id || "") : "") + " u Linearu"
    Accessible.onPressAction: view.otok.linearOpen(lb.task)
    LinearSign { anchors.centerIn: parent; kind: "logo"; size: lb.size * 0.56; tone: Theme.wire ? view.linearInk.lilac : view.linearInk.onLilac }
    MouseArea {
      id: lbMouse
      objectName: parent.objectName + "Mouse"
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: view.otok.linearOpen(lb.task)
    }
    Tip {
      open: lbMouse.containsMouse
      anchors { right: parent.left; rightMargin: Style.space(6); verticalCenter: parent.verticalCenter }
      text: "Otvori u Linearu"
    }
  }
  // The board (1.84.0, "Ploča", sketch 21): a column for each state, and a task taken by the mouse to another column is given that state, the same change as a click
  // on its sign (1.82.0: the pulse, "Vrati", the words of a failure). What a task is now: what Linear said with what was just chosen on top of it.
  function linearLiveOf(t) {
    return otok.linearLive ? otok.linearLive(t) : { stateId: String(t.stateId || ""), state: String(t.state || ""), stateName: String(t.stateName || ""),
      priority: Number(t.priority) || 0, stateWait: false, prioWait: false, undo: "", note: "" }
  }
  // The columns: the states of the teams of the shown tasks from Todo to In Review, by name (two teams with a "Todo" have one column), in Linear's order. Backlog (and
  // Triage) only with a task in it, never Done or Canceled. A task whose state is among none of them (the states are not read yet) brings its own.
  readonly property var boardRanks: ({ triage: 0, backlog: 1, unstarted: 2, started: 3 })
  readonly property var boardCols: {
    if (!linearBoard) return []
    var states = otok.linearStates || {}, live = linearAll.map(linearLiveOf), out = [], seen = {}, ranks = boardRanks
    function add(name, type, color) {
      if (!name || seen[name] || ranks[type] === undefined) return
      if ((type === "triage" || type === "backlog") && !live.some(function(l) { return l.stateName === name })) return
      seen[name] = true
      out.push({ name: name, type: type, color: color })
    }
    linearAll.forEach(function(t) { (states[t.teamId] || []).forEach(function(s) { add(s.name, s.type, s.color) }) })
    live.forEach(function(l) { add(l.stateName, l.state, "") })
    return out.map(function(c, i) { return { c: c, i: i } }).sort(function(a, b) { return ranks[a.c.type] - ranks[b.c.type] || a.i - b.i }).map(function(x) { return x.c })
  }
  // The state of the task's own team that a column stands for; "" when its team has none of that name (the column does not take it).
  function boardTarget(task, col) {
    var s = ((otok.linearStates || {})[task.teamId] || []).find(function(x) { return x.name === col.name })
    return s ? s.id : ""
  }
  component TaskBoard: Item {
    id: boardRoot
    objectName: "linearBoard"
    readonly property var cols: view.boardCols
    readonly property real gap: Style.space(6)
    readonly property real colW: cols.length > 0 ? (width - gap * (cols.length - 1)) / cols.length : width
    // The task in the hand: its card stays in its column as an empty dashed place, a copy of it follows the mouse. While it is held the overview stays.
    property var hand: null
    property int from: -1
    property int over: -1
    property real grabX: 0
    property real grabY: 0
    property real handX: 0
    property real handY: 0
    property real handW: 0
    function colAt(p) {
      if (p.x < 0 || p.y < 0 || p.x > width || p.y > height || cols.length === 0) return -1
      return Math.max(0, Math.min(cols.length - 1, Math.floor((p.x + gap / 2) / (colW + gap))))
    }
    function target(i) { return hand && i >= 0 && i < cols.length && i !== from ? view.boardTarget(hand, cols[i]) : "" }
    function lift(card, task, col, at) {
      view.tipOff(card)
      view.pickKey = ""
      var p = card.mapToItem(boardRoot, 0, 0)
      hand = task; from = col; over = col
      grabX = at.x; grabY = at.y; handX = p.x; handY = p.y; handW = card.width
      if (view.otok.linearDragging === false) view.otok.linearDragging = true
    }
    function move(p) { handX = p.x - grabX; handY = p.y - grabY; over = colAt(p) }
    // Let go over another column that takes it: the change; anywhere else (its own column, outside the board): nothing.
    function drop() {
      var t = hand, to = target(over)
      end()
      if (t && to !== "") view.otok.linearSet(t, "state", to)
    }
    function end() {
      hand = null; from = -1; over = -1
      if (view.otok && view.otok.linearDragging === true) view.otok.linearDragging = false
    }
    Component.onDestruction: end()
    Repeater {
      model: boardRoot.cols
      Item {
        id: boardCol
        objectName: "boardColumn"
        required property var modelData
        required property int index
        readonly property string name: modelData.name
        readonly property var tasks: view.linearAll.filter(function(t) { var l = view.linearLiveOf(t); return l.stateName === boardCol.name && l.state !== "completed" })
        readonly property bool lit: boardRoot.hand !== null && boardRoot.over === index && boardRoot.target(index) !== ""
        x: index * (boardRoot.colW + boardRoot.gap)
        width: boardRoot.colW
        height: boardRoot.height
        Rectangle {
          objectName: "boardGround"
          anchors.fill: parent
          radius: Theme.radius(Style.space(14))
          color: Theme.fill(Theme.fg(boardCol.lit ? 0.07 : 0.035))
          border.width: boardCol.lit ? Theme.edgeWidth(1.5, true) : Theme.hem
          border.color: Theme.edge(boardCol.lit || !Theme.hem ? Util.alpha(boardCol.modelData.color || Commons.Color.popups.text, 0.85) : Theme.hemColor, false, boardCol.lit)
          Behavior on color { ColorAnimation { duration: Style.duration(120) } }
        }
        Item {  // the head: the state's sign in Linear's color and how many are in it; the name is in the bubble
          id: head
          objectName: "boardHead"
          readonly property bool hovered: headMouse.containsMouse
          x: Style.space(4); y: Style.space(2)
          width: boardCol.width - 2 * x; height: Style.space(26)
          onHoveredChanged: view.tipHover(head, boardCol.name)
          Component.onDestruction: view.tipOff(head)
          LinearSign {
            x: Style.space(6); anchors.verticalCenter: parent.verticalCenter
            kind: "state"; stateType: boardCol.modelData.type; stateColor: boardCol.modelData.color; size: Style.space(14)
          }
          Plain {
            objectName: "boardCount"
            x: Style.space(27); anchors.verticalCenter: parent.verticalCenter
            text: String(boardCol.tasks.length)
            font.pixelSize: Style.font.body; font.bold: true; elide: Text.ElideNone
            color: Commons.Color.popups.text
            opacity: boardCol.tasks.length > 0 ? 0.9 : 0.5
          }
          MouseArea { id: headMouse; anchors.fill: parent; hoverEnabled: true }
        }
        KeyedModel { id: keyedColumn; source: boardCol.tasks }
        Item {
          x: Style.space(5); y: Style.space(30)
          width: boardCol.width - 2 * x; height: boardCol.height - y - Style.space(5)
          ScrollList {
            objectName: "boardList"
            fixed: Math.max(1, parent.height)
            gap: Style.space(6)
            fadeOnCut: true
            model: keyedColumn
            row: boardCard
          }
        }
        Component {
          id: boardCard
          BoardCard {
            required property string rid
            modelData: keyedColumn.row(rid) || ({})
            width: parent ? parent.width : 0
            height: view.boardCardH
            board: boardRoot
            column: boardCol.index
          }
        }
      }
    }
    Item {  // the card in the hand
      objectName: "boardHand"
      visible: boardRoot.hand !== null
      z: 10
      x: boardRoot.handX; y: boardRoot.handY
      width: boardRoot.handW; height: view.boardCardH
      rotation: Style.reduceMotion ? 0 : -2.5
      Rectangle { x: Style.space(3); y: Style.space(6); width: parent.width; height: parent.height; radius: Theme.radius(Style.space(12)); color: Theme.fill(Qt.rgba(0, 0, 0, 0.45)) }
      Rectangle {
        anchors.fill: parent
        radius: Theme.radius(Style.space(12))
        color: Theme.solid
        Rectangle {
          anchors.fill: parent
          radius: parent.radius
          color: Theme.fill(Theme.fg(0.14))
          border.width: Theme.edgeWidth(1, true)
          border.color: Theme.edge(Theme.stroke(0.28), false, true)
        }
      }
      LinearSign { x: Style.space(10); y: Style.space(9); kind: "prio"; level: boardRoot.hand ? Number(view.linearLiveOf(boardRoot.hand).priority) || 0 : 0; size: Style.space(13) }
      Plain { x: Style.space(29); y: Style.space(7); text: boardRoot.hand ? String(boardRoot.hand.id || "") : ""; font.pixelSize: Style.font.caption; color: view.soft }
      Plain {
        x: Style.space(10); y: Style.space(25); width: parent.width - Style.space(20)
        font.pixelSize: Style.font.body; font.bold: true
        wrapMode: Text.Wrap; maximumLineCount: 2
        text: boardRoot.hand ? String(boardRoot.hand.title || "") : ""
      }
    }
  }
  // A task on the board: the importance (a click opens its strip), the identifier, the title in two lines; the state is the column's. A click opens the details (1.83.0),
  // a press moved 6 px takes it in the hand. While Linear has not answered a change it pulses and stays where it is.
  component BoardCard: TaskBase {
    id: bc
    property TaskBoard board: null
    property int column: -1
    readonly property bool inHand: !!board && !!board.hand && board.hand.id === ident
    objectName: "boardCard"
    round: Theme.radius(Style.space(12))
    bare: inHand
    cut: titleMeasure.truncated
    property real pulse: 1
    SequentialAnimation on pulse {
      running: bc.lv.stateWait && !Style.reduceMotion
      loops: Animation.Infinite
      NumberAnimation { to: 0.45; duration: Style.duration(450); easing.type: Easing.InOutSine }
      NumberAnimation { to: 1; duration: Style.duration(450); easing.type: Easing.InOutSine }
    }
    // A change that failed puts the card back in its column as a new one: the bubble says why there too, over it once the column has placed it.
    Component.onCompleted: if (lv.note) { view.tipOn(bc, lv.note); noted = lv.note }
    onYChanged: if (noted !== "" && view.tipRow === bc) view.tipOn(bc, noted)
    // News that moves the card while it is in the hand makes it anew elsewhere: the hand is let go, so the overview may close again.
    Component.onDestruction: if (inHand) board.end()
    Shape {  // its place while it is in the hand
      objectName: "boardHole"
      id: hole
      visible: bc.inHand
      anchors.fill: parent
      ShapePath {
        fillColor: Theme.fg(0.03)
        strokeColor: Theme.stroke(0.35)
        strokeWidth: 1.5
        strokeStyle: ShapePath.DashLine
        dashPattern: [3, 2.5]
        PathRectangle { x: 1; y: 1; width: hole.width - 2; height: hole.height - 2; radius: Theme.radius(Style.space(12)) }
      }
    }
    Item {
      anchors.fill: parent
      opacity: bc.inHand ? 0 : bc.lv.stateWait ? bc.pulse : 1
      MouseArea {  // under the signs, so they keep their clicks: a press that moves 6 px takes the card in the hand, one that does not is a click
        id: dragMouse
        objectName: "boardDrag"
        anchors.fill: parent
        enabled: !!bc.board
        preventStealing: true
        cursorShape: bc.inHand ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        property point at: Qt.point(0, 0)
        property bool lifted: false
        onPressed: function(m) { at = Qt.point(m.x, m.y); lifted = false }
        onPositionChanged: function(m) {
          if (!pressed) return
          if (!lifted) {
            if (bc.lv.stateWait || !view.otok.linearSet || Math.abs(m.x - at.x) + Math.abs(m.y - at.y) < Style.space(6)) return
            lifted = true
            bc.board.lift(bc, bc.modelData, bc.column, at)
          }
          bc.board.move(mapToItem(bc.board, m.x, m.y))
        }
        onReleased: if (lifted) { var b = bc.board; Qt.callLater(function() { b.drop() }) }  // the card may go to another column: not while its own handler still runs
        onClicked: if (!lifted) bc.clicked()
        onCanceled: if (lifted) { lifted = false; bc.board.end() }
      }
      PickSign {
        objectName: "linearPrio"
        task: bc.modelData; host: bc; field: "priority"; lv: bc.lv
        size: Style.space(13)
        x: Style.space(10); y: Style.space(9)
      }
      Plain {
        objectName: "linearId"
        x: Style.space(29); y: Style.space(7)
        width: bc.width - x - Style.space(8) - (prMark.visible ? Style.space(18) : 0) - (undo.visible ? undo.width + Style.space(4) : 0)
        font.pixelSize: Style.font.caption
        color: view.soft
        text: bc.ident
      }
      Plain {
        id: prMark
        objectName: "linearPr"
        visible: bc.prSign !== ""
        x: bc.width - Style.space(8) - (undo.visible ? undo.width + Style.space(4) : 0) - width; y: Style.space(6)
        text: bc.prSign; font.pixelSize: Style.space(13); color: bc.prInk; elide: Text.ElideNone
      }
      UndoButton {
        id: undo
        visible: bc.lv.undo !== ""
        task: bc.modelData; field: bc.lv.undo
        x: bc.width - Style.space(8) - width; y: Style.space(6)
      }
      Plain {
        id: titleText
        objectName: "linearTitle"
        x: Style.space(10); y: Style.space(25)
        width: bc.width - Style.space(20)
        font.pixelSize: Style.font.body; font.bold: true
        wrapMode: Text.Wrap; maximumLineCount: 2
        text: bc.title
      }
      Plain { id: titleMeasure; visible: false; width: titleText.width; font: titleText.font; wrapMode: Text.Wrap; maximumLineCount: 2; text: bc.title }
    }
  }
  // One of Linear's tasks as a row (1.81.0; the view "Redci"): the importance, the state, the identifier, the title; at the right the sign of its PR and, while the mouse is on
  // the row, a small round button with Linear's mark (its room is kept, so nothing moves). What the card said in words is in the bubble.
  component TaskRow: TaskBase {
    id: tr
    cut: titleMeasure.truncated
    objectName: "linearRow"
    round: Theme.radius(Style.space(6))
    readonly property real button: Style.space(17)
    readonly property real identX: Style.space(46)
    readonly property real titleX: identX + view.identRoom + Style.space(8)
    readonly property real prRoom: prSign !== "" ? Style.space(16) : 0
    readonly property real titleW: Math.max(0, width - Style.space(9) - prRoom - button - Style.space(8) - titleX - Style.space(6))
    Plain {
      id: titleMeasure
      visible: false
      width: tr.titleW
      font: titleText.font
      maximumLineCount: 1
      text: tr.title
    }
    PickSign {
      objectName: "linearPrio"
      task: tr.modelData; host: tr; field: "priority"; lv: tr.lv
      size: Style.space(13)
      x: Style.space(8) + (Style.space(18) - width) / 2
      y: (tr.height - height) / 2
    }
    PickSign {
      objectName: "linearState"
      task: tr.modelData; host: tr; field: "state"; lv: tr.lv
      size: Style.space(12)
      x: Style.space(29)
      y: (tr.height - height) / 2
    }
    Plain {
      objectName: "linearId"
      x: tr.identX; y: (tr.height - height) / 2
      font.pixelSize: Style.font.caption
      color: view.soft
      text: tr.ident
    }
    Plain {
      id: titleText
      objectName: "linearTitle"
      x: tr.titleX; y: (tr.height - height) / 2
      width: tr.titleW
      font.pixelSize: Style.font.body
      wrapMode: Text.NoWrap
      maximumLineCount: 1
      text: tr.title
    }
    Plain {  // the pull request of the task, at the right edge
      objectName: "linearPr"
      visible: tr.prSign !== ""
      x: tr.width - Style.space(9) - width; y: (tr.height - height) / 2
      width: Style.space(16)
      horizontalAlignment: Text.AlignRight
      text: tr.prSign
      font.pixelSize: Style.space(13)
      color: tr.prInk
      elide: Text.ElideNone
    }
    LinearButton {
      id: rowButton
      objectName: "linearRowButton"
      size: tr.button
      x: tr.width - Style.space(9) - tr.prRoom - width
      y: (tr.height - height) / 2
      task: tr.modelData
      opacity: tr.lv.undo === "" && (tr.hovered || rowButton.containsMouse) ? 1 : 0
      enabled: opacity > 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }
    }
    UndoButton {  // in the place of that button for 6 s after a change
      visible: tr.lv.undo !== ""
      task: tr.modelData; field: tr.lv.undo
      size: tr.button
      x: tr.width - Style.space(9) - tr.prRoom - width
      y: (tr.height - height) / 2
    }
  }
  // The picture of a thing of the day: the icon of its app (a glyph while there is none) and a small picture in its corner (T3 on
  // the face of Claude); the same box and the same corner for every picture of the day.
  component DayPic: Item {
    id: pic
    property string source: ""
    property string glyph: ""
    property string corner: ""
    property real radius: Theme.radius(Style.space(5))
    property real cornerSize: Style.space(9)
    property real glyphSize: Style.space(13)
    objectName: "entryIcon"
    readonly property bool pictured: source !== "" && img.status === Image.Ready
    // Without a picture (or while it does not load) the box has the ground of a face (Face.qml) and the glyph in its middle.
    Rectangle {
      objectName: "entryIconGround"
      anchors.fill: parent
      visible: !pic.pictured
      radius: pic.radius
      color: Theme.fill(Theme.fg(0.10))
      border.width: Theme.edgeWidth(0, false)
      border.color: Theme.edge("transparent", false, false)
    }
    ClippingRectangle {
      objectName: "entryIconClip"
      anchors.fill: parent
      visible: pic.pictured
      radius: pic.radius
      color: "transparent"
      Image { id: img; anchors.fill: parent; source: pic.source; fillMode: Image.PreserveAspectCrop; mipmap: true }
    }
    Small {
      objectName: "entryGlyph"
      anchors.centerIn: parent
      visible: !pic.pictured && pic.glyph !== ""
      elide: Text.ElideNone
      font.pixelSize: pic.glyphSize
      color: view.soft
      text: pic.glyph
    }
    Image {
      objectName: "entryCorner"
      visible: pic.corner !== ""
      x: parent.width - width + Style.space(2); y: parent.height - height + Style.space(2)
      width: pic.cornerSize; height: width
      source: pic.corner
      sourceSize: Qt.size(width * 2, height * 2)
      mipmap: true
    }
  }
  // One step of a job under it (1.75.0): 21 high, the time in a field of 32, the words in one line; a click opens its chat.
  component StepRow: Item {
    id: step
    required property var modelData
    objectName: "doneStep"
    readonly property bool hovered: stepMouse.containsMouse
    width: parent ? parent.width : 0
    height: Style.space(21)
    Rectangle {
      anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
      radius: Theme.radius(Style.space(9))
      color: Theme.fill(Theme.fg(0.07))
      border.width: Theme.edgeWidth(0, false)
      border.color: Theme.edge("transparent", true, false)
      opacity: step.hovered ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }
    Plain { width: Style.space(32); anchors.verticalCenter: parent.verticalCenter; font.pixelSize: Style.font.caption; color: view.soft; text: Qt.formatTime(new Date(step.modelData.at), "HH:mm") }
    Plain {
      objectName: "entryText"
      x: Style.space(40); width: parent.width - x
      anchors.verticalCenter: parent.verticalCenter
      font.pixelSize: Style.font.caption
      text: step.modelData.text || step.modelData.name || ""
    }
    onHoveredChanged: view.tipHover(step, view.doneTipText(modelData))
    Component.onDestruction: view.tipOff(step)
    MouseArea {
      id: stepMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onPositionChanged: function(m) { if (view.mouseMoved(stepMouse, m)) view.tipMove(step, view.doneTipText(step.modelData)) }
      onClicked: { view.tipOff(step); view.otok.openJob(step.modelData) }
    }
  }
  // One thing of the day (1.75.0): an agent that works ("sada"), a job done (its steps open under it) or a group of notifications
  // (one card, a cross takes the whole group away). The big one stands beside the column in the view of cards (the whole height of its
  // area); the small ones are 36 (38) high in the column, and as cards of the whole width in the view of small ones. A quiet of 3 h
  // or more and "+N" are lines without a card (16 high). What it says is read live by its id: the line is built again only when its
  // key changes.
  component DayCard: ListCard {
    id: dc
    required property var item  // what the line says of it: kind, id, the agent, the words of a pause
    property bool wide: false  // the view of small ones: the whole width, in one line
    property bool first: false  // the first of its list
    readonly property var modelData: item
    readonly property string kind: item.kind || "pause"
    readonly property bool counted: kind !== "pause" && kind !== "more"
    readonly property bool leads: kind === "more" || (kind === "pause" && first)  // it has its height also as the first row
    readonly property var agent: kind === "agent" ? view.agentRow(item.agent) : null
    readonly property var work: agent ? (view.fresh[agent.id] || agent).jobs[0] : null
    readonly property var job: kind === "job" ? view.jobById(item.id) : null
    readonly property var dayTask: kind === "agent" && work ? view.taskForJob(work) : kind === "job" && job ? view.taskForJob(job) : null
    readonly property var group: kind === "note" ? view.groupById(item.id) : null
    readonly property var newest: group ? group.notes[0] : null
    readonly property bool asked: !!newest && N.askedTitle(newest.summary) !== ""  // "Claude is waiting for you": the title of the conversation says it, with a sign
    readonly property var steps: job ? (job.steps || [job]) : []
    readonly property bool many: steps.length > 1
    readonly property bool open: many && view.jobOpen === item.id
    readonly property bool shown: !counted || !!(work || job || newest)
    readonly property real baseHeight: counted ? view.prCardH : Style.space(16)  // closed
    readonly property real ran: work ? Math.max(0, view.otok.now - work.since) : 0
    readonly property bool long: ran > view.otok.longMs
    readonly property string timeText: kind === "agent" ? "sada" : job ? Qt.formatTime(new Date(job.at), "HH:mm") : newest ? Qt.formatTime(new Date(newest.at), "HH:mm") : ""
    readonly property string words: view.tlWords(item)
    // What the card does not write, in the bubble on the mouse: how long an agent works and what it said last; what a job took and said;
    // what a notification says, and how many there are in its group. A title that is cut comes first, whole. A row (1.93.0) writes
    // no time, so the bubble of a job or a notification begins with it.
    readonly property string tipText: {
      if (work) return [view.otok.duration(ran), work.said].filter(Boolean).join(" \u00B7 ")
      var at = wide ? timeText : ""
      if (job) return [at, view.doneTipText(job)].filter(Boolean).join(" \u00B7 ")
      if (!newest) return ""
      var body = String(newest.body || "").replace(/\s+/g, " ")
      var said = [asked ? newest.summary : "", body, group.notes.length > 1 ? N.notices(group.notes.length) : ""].filter(Boolean).join(" \u00B7 ") || newest.app || ""
      return [at, said].filter(Boolean).join(" \u00B7 ")
    }
    readonly property string picture: work ? (work.avatar ? Qt.resolvedUrl("assets/" + work.avatar + ".png") : view.doneIcon(work)) : job ? view.doneIcon(job) : group ? group.icon || "" : ""
    readonly property string corner: work ? view.otok.appBadge(work) : job ? view.otok.appBadge(job) : ""
    readonly property string glyph: work ? view.doneGlyph(work) : job ? view.doneGlyph(job) : "\u{F009A}"
    readonly property bool cut: counted && titleMeasure.truncated
    readonly property bool tall: big && !open  // the big card closed: the picture above, the title in up to three lines, the sign below
    readonly property real headH: big ? Style.space(40) : baseHeight  // the line of a small card, and of the big one with its steps
    readonly property bool onMouse: hovered || cross.hovered
    readonly property var list: parent && parent.parent && parent.parent.parent && parent.parent.parent.contentY !== undefined ? parent.parent.parent : null
    readonly property real signScale: tall || wide ? 1 : 0.8
    readonly property real imgX: wide ? Style.space(11) : big ? Style.space(12) : Style.space(10)
    readonly property real titleX: tall ? Style.space(12) : imgX + Style.space(31)
    readonly property real countRoom: many ? countBox.width + Style.space(8) : 0
    readonly property bool crossed: wide && kind === "note" && onMouse  // the cross takes the place of the sign
    readonly property real taskRoom: wide && dayTask !== null ? dayTaskChip.width + Style.space(8) : 0
    readonly property real endRoom: wide ? sign.width + Style.space(8) + taskRoom : 0  // a row, from its right edge: the sign and the task
    // The room of the words with nothing else shown on the mouse (this decides whether the bubble needs the whole title) and with the
    // cross of a group (a small card of the column gives it the room only while the mouse is on it).
    readonly property real titleFull: tall ? width - Style.space(24) : wide ? width - titleX - Style.space(11) - endRoom - countRoom : width - titleX - Style.space(11) - countRoom
    readonly property real titleW: Math.max(0, titleFull - (!tall && !wide && kind === "note" && onMouse ? Style.space(32) : 0))
    readonly property real lineH: Math.max(1, Math.ceil(boldBodyFont.height))
    objectName: big ? "dayBig" : kind === "job" ? "doneJob" : kind === "note" ? "noteEntry" : kind === "agent" ? "workRow" : kind === "pause" ? "tlPause" : "tlMore"
    bare: !counted
    visible: shown
    hitHeight: tall ? -1 : headH
    ink: kind === "agent" ? Theme.accent : kind === "job" ? view.signInk.done : view.signInk.notes
    lit: open || cross.hovered || dayTaskChip.hovered  // the card stays lit while the mouse is on its cross or task badge
    z: cross.hovered ? 20 : 0  // the bubble of the cross over the card under it
    tipWords: counted ? (cut ? words + (tipText ? "\n" : "") : "") + tipText : ""
    Accessible.name: counted ? (wide ? words + ", " + timeText : words) : ""
    // Where it stands with every row closed, which is how the rows lie once it is the one open.
    function closedY() {
      var y = 0, kids = parent.children
      for (var i = 0; i < kids.length && kids[i] !== dc; i++) if (kids[i].baseHeight !== undefined && kids[i].visible && kids[i].height > 0) y += kids[i].baseHeight + (list ? list.gap : 0)
      return y
    }
    onClicked: {
      if (!counted) return
      view.tipOff(dc)
      if (kind === "agent") { view.otok.openJob(work); return }
      if (kind === "note") { view.otok.noteOpen(group); return }
      if (!many) { view.otok.openJob(job); return }
      view.jobOpen = open ? "" : item.id
      // The open job goes to the top of the list, where there is something to scroll.
      if (open) Qt.callLater(function() { if (dc.list && dc.list.most > 0) dc.list.contentY = Math.min(dc.list.most, dc.closedY()) })
    }
    // The same words at the width they have with nothing else shown, not drawn: whether the title is cut says whether the bubble has it whole.
    Plain {
      id: titleMeasure
      visible: false
      width: dc.titleFull
      font: titleText.font
      wrapMode: titleText.wrapMode
      maximumLineCount: titleText.maximumLineCount
      text: dc.words
    }
    DayPic {
      visible: dc.counted
      x: dc.tall ? Style.space(12) : dc.imgX
      y: dc.tall ? Style.space(11) : (dc.headH - height) / 2
      width: dc.tall ? Style.space(36) : Style.space(22)
      height: width
      radius: Theme.radius(dc.tall ? Style.space(8) : Style.space(5))
      cornerSize: dc.tall ? Style.space(16) : Style.space(10)
      glyphSize: dc.tall ? Style.space(20) : Style.space(13)
      source: dc.picture; glyph: dc.glyph; corner: dc.corner
    }
    Plain {
      id: titleText
      objectName: "entryText"
      visible: dc.counted
      x: dc.titleX
      y: dc.tall ? Style.space(57) : dc.wide ? (dc.headH - height) / 2 : (dc.headH - height - clockText.implicitHeight) / 2
      width: dc.titleW
      font.pixelSize: Style.font.body
      font.bold: dc.big
      wrapMode: dc.tall ? Text.Wrap : Text.NoWrap
      maximumLineCount: dc.tall ? Math.max(1, Math.min(3, Math.floor((dc.height - y - Style.space(36)) / dc.lineH))) : 1
      text: dc.words
    }
    // The sign of what it is: a ring (an agent that works), a ring that is full (a job done) or a dot (a notification). In a row
    // (1.93.0) it stands at the end: the turning ring, a check or a bell; a question that waits has its own sign there (askMark).
    Item {
      id: sign
      objectName: "daySign"
      visible: dc.counted
      width: dc.wide ? Style.space(14) : (dc.kind === "agent" ? Style.space(16) : Style.space(11)) * dc.signScale
      height: width
      opacity: dc.crossed ? 0 : 1
      x: dc.wide ? dc.width - Style.space(11) - width : dc.titleX
      y: dc.tall ? clockText.y + (clockText.implicitHeight - height) / 2 : dc.wide ? (dc.headH - height) / 2 : titleText.y + titleText.height + (clockText.implicitHeight - height) / 2
      Rectangle {
        visible: dc.kind === "job" && !dc.wide
        anchors.fill: parent
        radius: Theme.dot(width)
        color: Qt.rgba(0, 0, 0, 0)
        border.width: Style.space(2) * dc.signScale
        border.color: dc.ink
      }
      Rectangle {
        objectName: "tlDot"
        visible: dc.kind === "note" && !dc.wide
        anchors.centerIn: parent
        width: Style.space(7) * dc.signScale; height: width; radius: Theme.dot(width)
        color: dc.ink
      }
      Ring {
        objectName: "tlCheck"
        visible: dc.kind === "job" && dc.wide
        anchors.fill: parent
        kind: "done"
        tint: dc.ink
      }
      Plain {
        objectName: "tlBell"
        visible: dc.kind === "note" && dc.wide && !dc.asked
        anchors.centerIn: parent
        elide: Text.ElideNone
        font.pixelSize: Style.space(14)
        color: dc.ink
        text: "\u{F009A}"
      }
      Ring {
        objectName: "tlRing"
        visible: dc.kind === "agent"
        anchors.fill: parent
        kind: "start"
        tint: dc.long ? Theme.warning : view.otok.ink(Theme.accent)
        live: view.live
      }
    }
    Plain {
      id: clockText
      objectName: "dayClock"
      visible: dc.counted && !dc.wide
      elide: Text.ElideNone
      font.pixelSize: dc.tall ? Style.font.body : Style.font.caption
      font.bold: dc.kind === "agent"
      color: dc.kind === "agent" ? view.otok.ink(Theme.accent) : view.soft
      text: dc.timeText
      x: sign.x + sign.width + Style.space(dc.tall ? 7 : 6)
      y: dc.tall ? dc.height - Style.space(12) - implicitHeight : titleText.y + titleText.height
    }
    LinearChip {
      id: dayTaskChip
      objectName: "dayTaskChip"
      otok: view.otok
      task: dc.counted && !(dc.big && dc.open) ? dc.dayTask : null
      compact: !dc.tall
      x: dc.tall ? clockText.x + clockText.implicitWidth + Style.space(10)
        : dc.wide ? sign.x - Style.space(8) - width
        : clockText.x + clockText.implicitWidth + Style.space(6)
      y: dc.wide ? (dc.headH - height) / 2 : clockText.y + (clockText.implicitHeight - height) / 2
      onHoveredChanged: view.tipHover(dayTaskChip, dayTaskChip.tip)
      Component.onDestruction: view.tipOff(dayTaskChip)
      onClicked: { view.tipOff(dayTaskChip); view.openTaskDetail(dc.dayTask) }
    }
    // A question that waits (1.80.1): an orange sign of it after the time (in a row in the place of the sign), in place of the words
    // "Claude is waiting for you".
    Rectangle {
      id: askMark
      objectName: "askMark"
      visible: dc.asked
      width: Style.space(12); height: width; radius: Theme.dot(width)
      opacity: dc.crossed ? 0 : 1
      x: dc.wide ? sign.x + (sign.width - width) / 2 : clockText.x + clockText.implicitWidth + Style.space(6)
      y: dc.wide ? (dc.headH - height) / 2 : clockText.y + (clockText.implicitHeight - height) / 2
      color: dc.ink  // the same as the dot beside the time
      Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.space(9); font.bold: true; color: view.otok.filledInk; text: "?" }
    }
    // The count of the steps of a job.
    Rectangle {
      id: countBox
      objectName: "dayCount"
      visible: dc.many
      width: Math.max(Style.space(20), countLabel.implicitWidth + Style.space(10))
      height: Style.space(16)
      radius: Theme.radius(height / 2)
      color: Theme.fill(Theme.fg(0.1))
      border.width: Theme.edgeWidth(0, false)
      border.color: Theme.edge("transparent", false, false)
      x: dc.tall ? dc.width - Style.space(12) - width : dc.wide ? (dayTaskChip.visible ? dayTaskChip.x : sign.x) - Style.space(8) - width : dc.width - Style.space(11) - width
      y: dc.tall ? Style.space(11) + (Style.space(36) - height) / 2 : (dc.headH - height) / 2
      Plain { id: countLabel; anchors.centerIn: parent; font.pixelSize: Style.font.caption; color: view.soft; text: dc.steps.length }
    }
    // The cross takes the whole group of a notification away; it is seen only on the mouse, in room kept for it (in a row the place of
    // the sign), so nothing moves.
    Chip {
      id: cross
      objectName: "noteForget"
      visible: dc.kind === "note"
      x: dc.tall ? dc.width - Style.space(12) - width : dc.wide ? sign.x + (sign.width - width) / 2 : dc.width - Style.space(8) - width
      y: dc.tall ? dc.height - Style.space(12) - height : (dc.headH - height) / 2
      enabled: dc.onMouse  // not a click where it cannot be seen
      opacity: dc.onMouse ? 1 : 0
      glyph: "\u{F0156}"
      tip: "Obriši"
      tipRight: true
      tipBelow: dc.list !== null && dc.y - dc.list.contentY < dc.list.height / 2
      onClicked: view.otok.notes.forget(dc.group ? dc.group.notes.map(function(n) { return n.id }) : [])
    }
    // The steps of an open job: in the small card under its line, in the big one in a list of their own (the big card does not grow).
    Item {
      id: stepsBox
      objectName: "doneSteps"
      visible: dc.open && !dc.big
      x: dc.wide ? dc.titleX : Style.space(11)
      y: dc.baseHeight
      width: dc.width - x - Style.space(11)
      height: dc.steps.length * Style.space(21)
      Column {
        width: parent.width
        Repeater { model: stepsBox.visible ? dc.steps : []; StepRow {} }
      }
    }
    Loader {
      active: dc.big
      x: Style.space(11); y: Style.space(44)
      width: dc.width - Style.space(20)
      height: Math.max(0, Math.floor((dc.height - Style.space(52)) / Style.space(21)) * Style.space(21))  // whole steps, so the fifth does not fade
      sourceComponent: Item {
        id: bigSteps
        objectName: "doneSteps"
        visible: dc.open
        ScrollList {
          objectName: "bigSteps"
          fixed: Math.max(1, parent.height)
          fadeOnCut: true
          model: bigSteps.visible ? dc.steps : []
          row: StepRow {}
        }
      }
    }
    // A quiet of 3 h or more: its words in the middle and a thin line each side. "+N": the agents that are not shown.
    Item {
      visible: dc.kind === "pause"
      width: parent.width; height: dc.baseHeight
      Rectangle { x: 0; width: Math.max(0, pauseText.x - Style.space(8)); height: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.fg(0.12) }
      Rectangle { x: pauseText.x + pauseText.width + Style.space(8); width: Math.max(0, parent.width - x); height: 1; anchors.verticalCenter: parent.verticalCenter; color: Theme.fg(0.12) }
      Plain { id: pauseText; objectName: "pauseText"; anchors.verticalCenter: parent.verticalCenter; x: (parent.width - implicitWidth) / 2; elide: Text.ElideNone; font.pixelSize: Style.font.caption; color: view.soft; text: dc.item.text ? "\u{F0594} " + dc.item.text : "" }
    }
    Plain {
      objectName: "moreText"
      visible: dc.kind === "more"
      width: dc.width; height: dc.baseHeight
      horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
      font.pixelSize: Style.font.caption
      color: view.soft
      text: "+" + (dc.item.n || 0)
    }
  }
  // A row of the list of the day: the card of its place, as high as it is (closed, or with its steps under its line).
  component TodayRow: DayCard {
    required property string rid
    required property int index
    item: keyedTl.row(rid) || ({ kind: "pause", id: rid })
    first: index === 0
    wide: view.todayRows
    width: parent ? parent.width : 0
    height: baseHeight + (open && counted ? steps.length * Style.space(21) + Style.space(6) : 0)
  }
  // Rows of a part that scroll in their own place: as tall as its first `rows` rows, the rest under the wheel, the
  // bottom fading while there is more. The card does not grow with the list.
  component ScrollList: Flickable {
    id: list
    property var model: []
    property Component row: null
    property int rows: 5
    property int keep: 0
    property real fixed: 0  // a height of its own, whatever the rows are (the notes: the area is as high as the limits)
    property real gap: 0  // between the rows
    property bool fades: true  // the notes show a whole row at the bottom, the track says there is more
    property bool fadeOnCut: false  // fades only while a row is cut at the bottom: whole cards at the edge need no fade (1.75.0)
    property real minHeight: 0  // the list is at least this high, whatever its rows are
    property real growTo: 0  // with fewer than 3 rows the list may grow to this height, or the open one would not show
    readonly property real out: Style.space(6)  // the rows' hover reaches this far past both sides, so the clip leaves it
    x: -out
    width: parent ? parent.width + 2 * out : 0
    // A row may have a baseHeight (it is closed): the list is as tall as its first rows closed, an open one scrolls. A row
    // that is `counted: false` (a pause in the line of the day) is no row of the `rows`, but has its height when it lies
    // between two that are; "+N" (`leads`) has its height also as the first, or it would push the last row out of the list.
    // `keep` rows of the first one's height are the least it is, so it does not shrink under
    // something typed beside it.
    // The height of the first `count` rows (and the pauses between them), by the rules above.
    function heightOf(count) {
      var h = 0, n = 0, first = 0, any = false, kids = col.children
      for (var i = 0; i < kids.length; i++) {
        if (!kids[i].visible || kids[i].height <= 0) continue
        var b = kids[i].baseHeight !== undefined ? kids[i].baseHeight : kids[i].height
        if (kids[i].counted === false) { if ((n > 0 || kids[i].leads === true) && n < count) { h += b + (any ? gap : 0); any = true } continue }
        if (n < count) { h += b + (any ? gap : 0); any = true }
        if (n === 0) first = b
        n++
      }
      h = Math.max(h, keep > 0 ? keep * first + (keep - 1) * gap : 0)
      return growTo > 0 && n < 3 ? Math.max(h, Math.min(contentHeight, growTo)) : h
    }
    height: fixed > 0 ? fixed : Math.max(minHeight, heightOf(rows))
    contentHeight: col.implicitHeight
    // Clipped only while there is more under the wheel: with all rows in view the tips of their buttons are whole.
    clip: most > 0
    // The wheel is handled below: what this list cannot take goes on to the overview's own scroll.
    interactive: false
    readonly property real most: Math.max(0, contentHeight - height)
    readonly property bool more: contentY < most - 1
    signal wheeled()  // Damir scrolled it
    function rowOf(ident) {
      var kids = col.children
      for (var i = 0; i < kids.length; i++) if (kids[i].visible && kids[i].ident === ident) return kids[i]
      return null
    }
    // How much one more row takes: the first row and the gap before the next.
    function firstHeight() {
      var kids = col.children
      for (var i = 0; i < kids.length; i++) if (kids[i].visible && kids[i].height > 0) return (kids[i].baseHeight !== undefined ? kids[i].baseHeight : kids[i].height) + gap
      return 0
    }
    // A row that is cut by the bottom edge (not one that ends there or lies under it).
    readonly property bool cutBottom: {
      var edge = contentY + height, kids = col.children
      for (var i = 0; i < kids.length; i++) if (kids[i].visible && kids[i].y < edge - 0.5 && kids[i].y + kids[i].height > edge + 0.5) return true
      return false
    }
    function keepIn() { if (contentY > most) contentY = most; if (contentY < 0) contentY = 0 }
    // A list that is scrolled keeps what is in view where it is when rows come or go above it (a model that says
    // when it changes its rows: KeyedModel); at the top a new row comes in at the top.
    property Item pinned: null
    property real pinnedAt: 0
    function pin() {
      pinned = null
      if (contentY <= 0) return
      var kids = col.children
      for (var i = 0; i < kids.length; i++) {
        var k = kids[i]
        if (!k.visible || k.height <= 0 || k.y + k.height <= contentY) continue
        pinned = k; pinnedAt = k.y - contentY
        return
      }
    }
    function unpin() {
      if (!pinned) return
      col.forceLayout()
      var at = pinned.y - pinnedAt
      contentY = Math.max(0, Math.min(most, at))
      pinned = null
    }
    Connections {
      target: list.model && list.model.aboutToSync !== undefined ? list.model : null
      function onAboutToSync() { list.pin() }
      function onSynced() { list.unpin() }
    }
    onHeightChanged: keepIn()
    onContentHeightChanged: keepIn()
    // Over the rows, but it takes no clicks and no hover, so those still reach the rows. A WheelHandler here got
    // no wheel in the real shell (only in tests), so a MouseArea it is (Damir, 15.12.2026.: "scrol ne radi").
    MouseArea {
      objectName: "listWheel"
      parent: list
      anchors.fill: parent
      acceptedButtons: Qt.NoButton
      onWheel: function(e) {
        var dy = e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y / 2
        var next = Math.max(0, Math.min(list.most, list.contentY - dy))
        e.accepted = next !== list.contentY
        if (e.accepted) { list.contentY = next; list.wheeled() }
      }
    }
    Column { id: col; x: list.out; width: list.width - 2 * list.out; spacing: list.gap; Repeater { model: list.model; delegate: list.row } }
    // A thin track on the right says how much more there is and where in it the list stands.
    Rectangle {
      objectName: "listTrack"
      parent: list
      visible: list.most > 0
      x: list.width - width - Style.space(1)
      width: Style.space(2); radius: Theme.radius(width / 2)
      height: list.height
      color: Theme.fg(0.08)
      Rectangle {
        objectName: "listThumb"
        width: parent.width; radius: Theme.radius(width / 2)
        height: Math.max(Style.space(12), parent.height * list.height / Math.max(1, list.contentHeight))
        y: list.most > 0 ? (parent.height - height) * list.contentY / list.most : 0
        color: Theme.fg(0.35)
      }
    }
    layer.enabled: list.more && list.fades && (!list.fadeOnCut || list.cutBottom)  // the bottom fades while there is more
    layer.effect: BottomFade { fade: Style.space(18) }
  }

  // Minimal Option A limit bar: short label on left, percent (or red locked capsule) on right, thin 5 px bar below.
  // Renew / blocked / paused details show only in hover Tip. Color always follows actual remaining (limitLeft).
  component LimitBar: Column {
    id: limit
    objectName: "limitBar"
    required property var modelData
    property bool compact: false
    readonly property bool stale: modelData.stale === true
    readonly property bool blocked: modelData.blocked === true
    readonly property bool muted: stale || blocked
    readonly property int rest: view.otok.limitLeft(modelData)
    readonly property int shown: view.otok.limitShown(modelData)
    readonly property bool locked: rest === 0 && !stale
    readonly property color tone: muted ? view.soft : view.otok.limitTint(rest)
    readonly property bool low: rest <= 20 && !muted
    readonly property bool runs: !muted && view.otok.runsOut(modelData)  // it will not last until it is renewed (1.66.0)
    readonly property string hoverTip: {
      if (modelData.paused === true || stale) return "Pauzirano"
      if (blocked) return modelData.blockedUntil ? ("Čeka tjedni limit · " + modelData.blockedUntil) : "Čeka tjedni limit"
      if (runs) return String(modelData.forecast.tip || "")
      var r = view.otok.renewsIn(modelData)
      return r ? ("\u{F0150} Obnova za " + r) : ""
    }
    width: parent.width
    spacing: Style.space(4)
    Beat { id: beat; objectName: "limitBeat"; beating: limit.rest <= 5 && limit.rest > 0 && !limit.muted && limit.visible }
    Item {
      id: head
      width: parent.width
      height: Math.max(named.implicitHeight, lockedPill.visible ? lockedPill.height : Style.space(16))
      z: aim.hovered ? 20 : 0
      Small {
        id: named
        objectName: "limitName"
        anchors.verticalCenter: parent.verticalCenter
        font.bold: true
        elide: Text.ElideRight
        width: Math.max(0, parent.width - (lockedPill.visible ? lockedPill.width : pctText.implicitWidth) - (runsText.visible ? runsText.implicitWidth + Style.space(8) : 0) - Style.space(6))
        color: limit.muted ? view.soft : Commons.Color.popups.text
        text: limit.compact ? view.limitRowLabel(limit.modelData) : view.limitLabel(limit.modelData)
      }
      Rectangle {
        id: lockedPill
        objectName: "limitLockedPill"
        visible: limit.locked
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        height: Style.space(18)
        width: lockedRow.implicitWidth + Style.space(10)
        radius: Theme.radius(height / 2)
        color: Theme.fill(Util.alpha(Theme.urgent, 0.18))
        border.width: 1
        border.color: Theme.edge(Util.alpha(Theme.urgent, 0.45), false, false, Theme.urgent)
        Row {
          id: lockedRow
          anchors.centerIn: parent
          spacing: Style.space(4)
          Small { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; text: "\u{F033E}"; color: view.otok.ink(Theme.urgent) }
          Small { objectName: "limitLockedPct"; anchors.verticalCenter: parent.verticalCenter; font.bold: true; elide: Text.ElideNone; text: view.otok.percent(limit.shown); color: view.otok.ink(Theme.urgent) }
        }
      }
      // When it runs out, before the percent: the triangle says it, the time or the day when (F, 1.66.0).
      Small {
        id: runsText
        objectName: "limitForecast"
        visible: limit.runs && !limit.locked
        anchors { right: pctText.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
        font.bold: true
        elide: Text.ElideNone
        text: limit.runs ? "\u25B2 " + modelData.forecast.text : ""
        color: view.otok.ink(Theme.urgent)
      }
      Small {
        id: pctText
        objectName: "limitPct"
        visible: !limit.locked
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        opacity: 1 - 0.4 * beat.value
        font.bold: true
        elide: Text.ElideNone
        text: view.otok.percent(limit.shown)
        color: limit.muted ? view.soft : limit.low ? view.otok.ink(limit.tone) : view.otok.dim(0.95)
      }
      HoverHandler { id: aim }
      Tip {
        objectName: "limitTip"
        open: aim.hovered && text !== ""
        anchors { bottom: parent.top; bottomMargin: Style.space(4); horizontalCenter: parent.horizontalCenter }
        text: limit.hoverTip
      }
    }
    Rectangle {
      id: track
      width: parent.width
      height: Style.space(5)
      radius: Theme.radius(height / 2)
      color: Theme.fg(0.12)
      Rectangle {
        id: fillBar
        objectName: "limitFill"
        height: parent.height
        radius: parent.radius
        width: limit.shown > 0 ? Math.max(height, parent.width * limit.shown / 100) : 0
        color: limit.muted ? Theme.fg(0.28) : limit.tone
        Behavior on width { enabled: !Style.reduceMotion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
      }
      Blocks { objectName: "meterBlocks" }
      // A soft glow under the bar while it beats.
      Rectangle {
        visible: beat.value > 0
        x: -Style.space(2); y: -Style.space(2)
        width: Math.max(parent.height, parent.width * limit.shown / 100) + Style.space(4); height: parent.height + Style.space(4); radius: Theme.radius(height / 2)
        color: "transparent"
        border { width: Style.space(2); color: Util.alpha(limit.tone, 0.45 * beat.value) }
      }
    }
  }

  // While the top slides down the row is cut where the columns under it are, so its cards are not drawn over them.
  Item {
    id: stripBox
    width: parent.width
    height: view.stripH
    clip: stripSlide.running
    ActivityStrip { id: strip; objectName: "strip"; view: view; otok: view.otok; width: parent.width }
  }
  // The questions of the agents, over both sides (1.107.0), so the sides stay as high as each other. Cut only while it slides.
  Item {
    id: askBox
    y: view.stripH
    width: parent.width
    height: view.askH
    clip: askSlide.running
    Column {
      id: asking
      objectName: "askColumn"
      width: parent.width
      move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: keyedAsks.moving ? Style.duration(220) : 0; easing.type: Easing.OutCubic }
        NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      KeyedModel { id: keyedAsks; source: view.asks }
      Repeater {
        id: askRows
        model: keyedAsks
        Column {
          id: ask
          required property string rid
          required property int index
          readonly property var modelData: keyedAsks.row(rid) || ({ id: rid, kind: "need", jobs: [{}] })
          width: asking.width
          topPadding: Style.space(index ? 8 : strip.height ? 10 : 8)
          Item {
            objectName: "askRow"
            width: parent.width
            height: row.height
            HoverHandler { onHoveredChanged: view.askHot(ask.rid, hovered) }
            Component.onDestruction: view.askHot(ask.rid, false)
            // Its edges are those of the cards over it.
            Tile { objectName: "askTile"; radius: Theme.radius(Style.space(strip.height ? 16 : 18)); x: Style.space(10); width: parent.width - x - Style.space(10); height: parent.height; color: Theme.fill(Util.alpha(view.otok.waitColor, 0.12)); border.color: Theme.edge(Theme.hemColor, false, false, view.otok.waitColor); border.width: Theme.edgeWidth(Theme.hem, false) }
            IslandRow { id: row; x: Style.space(9); width: parent.width - 2 * x; otok: view.otok; live: view.live; kind: ask.modelData.kind; older: ask.modelData.group === true; jobs: (view.fresh[ask.modelData.id] || ask.modelData).jobs; big: true; overview: true }
          }
        }
      }
    }
  }
  Column {
    id: people
    y: view.bandH
    objectName: "peopleColumn"
    width: parent.width - facts.width
    move: Transition { enabled: !Style.reduceMotion
      NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    Part {
      id: prsPart
      objectName: "prsPart"
      visible: view.listHas || view.prsFrozen > 0
      height: view.prsFrozen >= 0 ? view.prsFrozen : implicitHeight
      clip: view.prsFrozen >= 0
      opacity: view.listHas ? 1 : 0
      onImplicitHeightChanged: Qt.callLater(view.rememberHeights)
      onVisibleChanged: Qt.callLater(view.rememberHeights)
      first: true  // nothing of the left side is above it
      trim: Style.space(5)
      // The icons of the two lists (1.81.0). A click on the one that is not shown shows its list; a click on the shown one opens a capsule beside it with the
      // views, Kartice and Redci, and for Linear also Ploča between them (1.84.0; the one that is on is lit, the name is in the bubble); a click on a view changes it at once, one more on the icon
      // closes the capsule. It closes too when the list changes or the overview closes. A third view is one more entry of `views` and one more shape below.
      Item {
        id: listHead
        objectName: "listHead"
        width: parent.width
        height: Style.space(26)
        z: 5  // the bubbles lie over the list
        readonly property real extra: Style.space(view.linearOn ? 93 : 65)  // what the capsule has beside the icon: the views
        property real reveal: view.listPick ? 1 : 0
        Behavior on reveal { enabled: !Style.reduceMotion; NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
        readonly property real capX: view.linearOn ? linearTab.x : prsHead.x
        readonly property real tabsEnd: linearTab.x + linearTab.width + (view.linearOn ? listHead.extra * listHead.reveal : 0)
        // 1.87.0: while the place of the quick notes is gone, a small pen after the icons opens its menu here; the search gives way.
        property real jotReveal: view.jotPick && view.jotGone ? 1 : 0
        Behavior on jotReveal { enabled: !Style.reduceMotion; NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
        readonly property real afterTabs: tabsEnd + (view.jotGone ? Style.space(B.SIZE + B.GAP) + view.jotExtra * jotReveal : 0)
        readonly property var views: view.linearOn ? [{ name: "cards", words: "Kartice" }, { name: "board", words: "Ploča" }, { name: "rows", words: "Redci" }]
          : [{ name: "cards", words: "Kartice" }, { name: "rows", words: "Redci" }]
        readonly property string current: view.linearBoard ? "board" : view.rowsMode ? "rows" : "cards"
        Capsule {
          objectName: "listCapsule"
          x: listHead.capX
          reveal: listHead.reveal
          extra: listHead.extra
        }
        Head {
          id: prsHead
          width: Style.space(28)
          sign: "\u{F04C2}"; tint: view.linearOn ? view.soft : view.signInk.prs; text: "Otvoreni PR-ovi"
          hue: view.linearOn ? "" : view.signInk.prs
          off: view.linearOn
          tipWords: view.linearOn ? "Otvoreni PR-ovi" : "Otvoreni PR-ovi \u00B7 klik bira prikaz"
          button: true; buttonName: "prsHeadButton"
          onClicked: view.linearOn ? view.otok.setList("prs") : view.listPick = !view.listPick
        }
        LinearTab {
          id: linearTab
          x: Style.space(B.SIZE + B.GAP) + (view.linearOn ? 0 : listHead.extra * listHead.reveal)
          on: view.linearOn
          bad: view.linearKeyBad
          tipText: view.linearWhyText !== "" ? view.linearWhyText : "Linear \u00B7 " + view.linearAtText() + (view.linearOn ? " \u00B7 klik bira prikaz" : "")
          onClicked: view.linearOn ? view.listPick = !view.listPick : view.otok.setList("linear")
        }
        ViewPicks {
          model: listHead.views
          prefix: "view"
          from: listHead.capX
          reveal: listHead.reveal
          current: listHead.current
          open: view.listPick
          onChosen: function(name) { view.otok.setView(view.linearOn ? "linear" : "prs", name); view.listPick = false }
        }
        JotMenu { x: jotBack.x; prefix: "jotBack"; reveal: listHead.jotReveal }
        Chip {
          id: jotBack
          objectName: "jotBack"
          visible: view.jotGone
          x: listHead.tabsEnd + Style.space(B.GAP)
          anchors.verticalCenter: parent.verticalCenter
          glyph: "\u{F03EB}"
          ink: view.signInk.jot
          tip: view.jotPick ? "" : "Zapiši \u00B7 klik bira prikaz"
          tipBelow: true
          onClicked: view.jotPick = !view.jotPick
        }
        Chip {
          objectName: "searchButton"
          visible: !view.searchOpen && !view.searching
          x: listHead.afterTabs + Style.space(6)
          anchors.verticalCenter: parent.verticalCenter
          glyph: "\u{F0349}"
          signSize: Style.space(17)  // the magnifier and the bin look as large as the signs of the parts
          tip: "Traži"
          tipBelow: true
          onClicked: view.openSearch()
        }
        Field {
          id: searchField
          objectName: "searchField"
          visible: view.searchOpen || view.searching
          x: listHead.afterTabs + Style.space(8)
          width: Math.min(Style.space(250), Math.max(Style.space(120), parent.width - x))
          height: Style.space(26)
          anchors.verticalCenter: parent.verticalCenter
          lit: view.otok.typingKey === "search"
          tint: Qt.color(view.linearInk.card)
          Plain {
            x: Style.space(9); anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideNone; font.pixelSize: Style.space(14); color: view.soft; text: "\u{F0349}"
            Accessible.ignored: true
          }
          Plain {
            visible: searchInput.text === ""
            anchors { left: searchInput.left; verticalCenter: parent.verticalCenter }
            font.pixelSize: Style.font.bodySmall; color: Theme.sheer ? Theme.fg(0.55) : view.otok.dim(0.4); text: "Traži\u2026"
            Accessible.ignored: true
          }
          TextInput {
            id: searchInput
            objectName: "searchInput"
            anchors { top: parent.top; bottom: parent.bottom; left: parent.left; leftMargin: Style.space(28); right: searchTail.left; rightMargin: Style.space(6) }
            verticalAlignment: TextInput.AlignVCenter
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(Theme.accent, 0.4)
            clip: true
            maximumLength: 100
            readonly property bool mine: view.otok.typingKey === "search"
            onMineChanged: {
              if (mine) forceActiveFocus()
              else { focus = false; if (view.query.trim() === "") view.searchOpen = false }
            }
            onVisibleChanged: if (visible && mine) forceActiveFocus()
            onTextChanged: {
              if (view.query !== text) view.query = text
              if (mine) view.otok.typed = text
            }
            Keys.onEscapePressed: view.clearSearch()
          }
          MouseArea {
            anchors { top: parent.top; bottom: parent.bottom; left: parent.left; right: searchTail.left }
            visible: !searchInput.mine
            cursorShape: Qt.IBeamCursor
            onClicked: view.openSearch()
          }
          Row {
            id: searchTail
            anchors { right: parent.right; rightMargin: Style.space(4); verticalCenter: parent.verticalCenter }
            spacing: Style.space(4)
            Plain {
              id: searchCount
              objectName: "searchCount"
              visible: view.searching
              anchors.verticalCenter: parent.verticalCenter
              elide: Text.ElideNone
              font.pixelSize: Style.font.caption
              font.bold: true
              color: view.soft
              text: String(view.searchHits)
            }
            Chip {
              objectName: "searchClear"
              anchors.verticalCenter: parent.verticalCenter
              height: Style.space(B.INLINE)
              border.width: hovered ? Theme.edgeWidth(0, false) : 0  // no line at rest; "Terminal" draws one under the mouse
              glyph: "\u{F0156}"
              tip: "Očisti"
              tipBelow: true
              onClicked: view.clearSearch()
            }
          }
        }
      }
      Item { width: 1; height: Style.space(5) }
      // The open PRs as cards (1.75.0): the big one and the small ones beside it, or small ones only. In the view of cards the area
      // is areaH whatever their number (1.100.0); in the view of rows it is as high as the rows.
      Component {
        id: prRow
        PrCard {
          width: parent ? parent.width : 0
          height: view.prCardH
        }
      }
      Component {
        id: prLine
        PrRow {
          width: parent ? parent.width : 0
          height: view.lineH
        }
      }
      Component {
        id: linearRow
        TaskCard {
          required property string rid  // the role of KeyedModel (the list of Linear's)
          modelData: keyedLinear.row(rid) || ({})
          width: parent ? parent.width : 0
          height: view.prCardH
        }
      }
      Component {
        id: linearLine
        TaskRow {
          required property string rid
          modelData: keyedLinear.row(rid) || ({})
          width: parent ? parent.width : 0
          height: view.lineH
        }
      }
      Item {
        id: prsArea
        objectName: "prsArea"
        width: parent.width
        height: Math.max(prsList.height, view.linearEmpty || view.prsEmpty ? Style.space(32) : 0)
        NumberAnimation { id: prsFade; target: prsArea; property: "opacity"; from: 0; to: 1; duration: Style.duration(120) }
        // A list with nothing in it while the other one has something: a quiet sign, not a hole. What it means is said by the bubble.
        EmptyMark {
          objectName: "linearEmpty"
          shown: view.linearEmpty
          name: tipText
          tipText: view.searching ? "Nema pogodaka u Linearu" : view.linearWhyText !== "" ? view.linearWhyText : view.linearAt0 > 0 ? "Nema zadataka u Linearu \u00B7 od " + Qt.formatTime(new Date(view.linearAt0), "HH:mm") : "Linear još nije pročitan"
          words: view.searching ? "Nema pogodaka u Linearu" : view.linearKeyBad ? view.linearWhyText : ""
          logo: true
        }
        EmptyMark {
          objectName: "prsEmpty"
          shown: view.prsEmpty
          name: view.searching ? "Nema pogodaka u PR-ovima" : "Nema otvorenih PR-ova"
          tipText: view.searching ? "Nema pogodaka u PR-ovima" : "Nema otvorenih PR-ova"
          words: view.searching ? "Nema pogodaka u PR-ovima" : ""
          glyph: "\u{F04C2}"
        }
        // Kept by its address: the card stays while its readings change, and goes only when another PR becomes the big one.
        Repeater {
          model: view.linearOn || view.prsRows || !view.bigUrl ? [] : [view.bigUrl]
          Item {
            id: slot
            required property string modelData
            readonly property var found: view.prByUrl(modelData)
            property var kept: ({})
            onFoundChanged: if (found) kept = found
            Component.onCompleted: if (found) kept = found
            width: view.prListN > 0 ? Style.space(202) : prsArea.width
            height: prsArea.height
            PrCard {
              big: true
              anchors.fill: parent
              modelData: slot.found || slot.kept
            }
          }
        }
        Repeater {  // the big card of Linear's list: kept by the identifier of its task
          model: view.linearBigId && !view.restGone && !view.linearBoard ? [view.linearBigId] : []
          Item {
            id: lslot
            required property string modelData
            readonly property var found: view.linearById(modelData)
            property var kept: ({})
            onFoundChanged: if (found) kept = found
            Component.onCompleted: if (found) kept = found
            width: view.prListN > 0 ? Style.space(view.linearBigW) : prsArea.width
            height: prsArea.height
            opacity: view.restOpacity
            enabled: !view.detailOn
            TaskCard {
              big: true
              anchors.fill: parent
              modelData: lslot.found || lslot.kept
            }
          }
        }
        Repeater {  // 1.83.0: the details of a task, the big card spread over the list (the height stays the list's)
          model: view.shownDetail ? [view.shownDetail] : []
          Item {
            id: dslot
            required property string modelData
            readonly property var found: view.linearById(modelData)
            property var kept: ({ id: modelData, title: "" })
            onFoundChanged: if (found) kept = found
            Component.onCompleted: if (found) kept = found
            readonly property var box: view.detailRect()
            width: prsArea.width
            height: prsArea.height
            z: 1  // over the list while that one fades
            Rectangle {  // while it grows the list does not show through it; gone before it stands, so the details look as ever
              objectName: "linearBacking"
              readonly property color ground: view.otok.cardGround
              x: dslot.box.x; y: dslot.box.y; width: dslot.box.w; height: dslot.box.h
              radius: dslot.box.r
              color: Qt.rgba(ground.r, ground.g, ground.b, 1)
              visible: !!view.growFrom && view.growT < 1
              opacity: Math.min(1, (1 - view.growT) / 0.3)
            }
            TaskCard {
              enabled: view.detailOn
              big: true
              detail: true
              x: dslot.box.x; y: dslot.box.y
              width: dslot.width; height: dslot.height  // the words keep their final layout, the ground shows as much as it has grown
              groundW: dslot.box.w; groundH: dslot.box.h
              round: dslot.box.r
              opacity: come * (view.growHeld ? view.growT / Math.max(0.001, view.growHeldAt) : view.growFrom ? 1 : view.growT)
              contentOpacity: view.growFrom ? Math.min(1, view.growT / 0.35) : 1
              modelData: dslot.found || dslot.kept
            }
            MouseArea {  // on its way back a click on it must not open what lies under it and is not seen yet
              x: dslot.box.x; y: dslot.box.y; width: dslot.box.w; height: dslot.box.h
              visible: !view.detailOn
              acceptedButtons: Qt.AllButtons
            }
          }
        }
        Repeater {  // 1.84.0: the board over the list; under the details it is only faded, so its columns keep where they were scrolled
          model: view.linearBoard && view.linearAll.length > 0 ? [1] : []
          TaskBoard {
            width: prsArea.width
            height: prsArea.height
            opacity: view.restOpacity
            enabled: !view.detailOn
          }
        }
        Item {
          // Hidden by opacity, not visibility: a row that is not visible has no height, and the details (and the board) keep the height of the list.
          opacity: view.linearBoard ? 0 : view.restOpacity
          enabled: !view.detailOn && !view.linearBoard
          x: view.listFlat ? 0 : Style.space((view.listLinear ? view.linearBigW : 202) + 8)
          width: parent.width - x
          height: parent.height
          ScrollList {
            id: prsList
            objectName: "prsList"
            rows: view.prShown
            keep: Math.min(view.prShown, view.prListN)  // never an empty row
            gap: view.listLines ? view.lineGap : Style.space(6)
            fadeOnCut: true
            minHeight: view.listFlat ? 0 : view.areaH
            model: !view.listGate ? [] : view.listLinear ? keyedLinear : view.prsModel
            row: view.listLinear ? (view.listLines ? linearLine : linearRow) : (view.listLines ? prLine : prRow)
          }
        }
      }
    }
    // What is over in the higher column goes here, so the bottom parts of the two sides (Zapiši, Limiti) begin at the same height.
    Item {
      id: underArea
      objectName: "underArea"
      width: parent.width
      height: view.leftGapH
      Item {
        id: underGrid
        x: view.pad + Style.space(2)  // the edges of the list above
        y: Math.max(0, Math.min(Style.space(1), underArea.height - view.underRows * (view.underH + view.underGap) + view.underGap))
        width: underArea.width - 2 * x
        readonly property real cellW: (width - view.underGap) / 2
        Repeater {
          model: underTasks
          TaskCard {
            required property string rid
            required property int index
            under: true
            modelData: underTasks.row(rid) || ({})
            x: index % 2 * (underGrid.cellW + view.underGap)
            y: Math.floor(index / 2) * (view.underH + view.underGap)
            width: underGrid.cellW
            height: view.underH
          }
        }
        Repeater {
          model: underPrs
          PrCard {
            required property string rid
            required property int index
            tall: true
            modelData: underPrs.row(rid) || ({})
            x: index % 2 * (underGrid.cellW + view.underGap)
            y: Math.floor(index / 2) * (view.underH + view.underGap)
            width: underGrid.cellW
            height: view.underH
          }
        }
      }
      MouseArea {  // the second click of a double one must not open the card that came in the place of the clicked one
        objectName: "underGuard"
        anchors.fill: parent
        visible: underGuard.running
        acceptedButtons: Qt.AllButtons
      }
    }
    // A quick note into ~/Work/inbox.md, and the newest open ones under it; a check ticks one off (Damir, 14.12.2026.).
    Part {
      id: jotPart
      first: !prsPart.visible
      objectName: "jotPart"
      // 1.87.0: gone with "Ništa", unless there is no list beside it (then its pen stays, else there would be no way back).
      visible: !view.jotGone || !prsPart.visible
      // The pen and the field in one row of 26; the notes are cards in an area as high as the limits, whatever their number.
      // A click on the pen opens the capsule of what the place shows (1.87.0); the field gives way to it.
      Item {
        id: jotHead
        width: parent.width
        height: Style.space(26)
        z: view.jotPick ? 20 : 0  // the bubbles lie over the cards
        property real reveal: view.jotPick && !view.jotGone ? 1 : 0
        Behavior on reveal { enabled: !Style.reduceMotion; NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
        readonly property real fieldX: Style.space(B.SIZE + B.GAP) + view.jotExtra * reveal
        JotMenu { x: jotSign.x; reveal: view.jotGone ? (view.jotPick && !prsPart.visible ? 1 : 0) : jotHead.reveal }
        Head {
          id: jotSign
          width: Style.space(28)
          sign: view.jotNow.glyph; signSize: Style.space(15); tint: view.signInk.jot; hue: view.signInk.jot; text: view.jotView === "notes" ? "Zapiši" : view.jotNow.words
          tipWords: (view.jotView === "notes" ? "Zapiši" : view.jotNow.words) + " \u00B7 klik bira prikaz"
          button: true; buttonName: "jotHeadButton"
          onClicked: view.jotPick = !view.jotPick
        }
        Field {
          id: jotField
          objectName: "jotField"
          visible: view.jotView === "notes"
          x: jotHead.fieldX
          width: parent.width - x
          height: Style.space(26)
          lit: view.otok.typingKey === "jot"
          TextInput {
            id: jotInput
            objectName: "jotInput"
            anchors { fill: parent; leftMargin: Style.space(12); rightMargin: Style.space(32) }
            verticalAlignment: TextInput.AlignVCenter
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(Theme.accent, 0.4)
            clip: true
            maximumLength: 500
            readonly property bool mine: view.otok.typingKey === "jot"
            // Focus comes with the keyboard the island takes for typing.
            // Given up (Esc, or 30 s without a key): the words go, as in the field of an answer.
            onMineChanged: if (mine) forceActiveFocus(); else { focus = false; view.blank() }
            onTextChanged: {
              if (mine) view.otok.typed = text
              if (text === "" && view.offered && !view.blanking) { view.offered = false; view.otok.jotDrop() }  // Damir emptied the words that came back
            }
            Keys.onReturnPressed: view.keep(text)
            Keys.onEnterPressed: view.keep(text)
            // Esc gives up the words first; in an empty field it closes the island.
            Keys.onEscapePressed: view.otok.leaveField(text)
          }
          // No instruction (1.80.1): the sign of Enter on the right; "Ideja ili zadatak, Enter sprema" is in the bubble on the mouse.
          Plain {
            objectName: "jotEnter"
            anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            elide: Text.ElideNone
            font.pixelSize: Style.font.body
            color: view.soft
            text: "\u21B5"
          }
          HoverHandler { id: jotAim }
          readonly property bool hovered: jotAim.hovered && !jotInput.mine
          onHoveredChanged: view.tipHover(jotField, "Ideja ili zadatak, Enter sprema")
          MouseArea { anchors.fill: parent; visible: !jotInput.mine; cursorShape: Qt.IBeamCursor; onClicked: view.otok.startJot() }
        }
        // The minutes of the timer (1.87.0): "25" and Enter starts it; the field is empty again for the next one.
        Field {
          id: timerField
          objectName: "timerField"
          visible: view.jotView === "timer"
          x: jotHead.fieldX
          width: parent.width - x
          height: Style.space(26)
          lit: view.otok.typingKey === "timer"
          TextInput {
            id: timerInput
            objectName: "timerInput"
            anchors { fill: parent; leftMargin: Style.space(12); rightMargin: Style.space(32) }
            verticalAlignment: TextInput.AlignVCenter
            font.family: Style.font.family
            font.pixelSize: Style.font.bodySmall
            color: Commons.Color.popups.text
            selectionColor: Util.alpha(Theme.accent, 0.4)
            clip: true
            maximumLength: 6
            readonly property bool mine: view.otok.typingKey === "timer"
            onMineChanged: if (mine) forceActiveFocus(); else { focus = false; text = "" }
            onTextChanged: if (mine) view.otok.typed = text
            function go() { if (view.startTimerFrom(text)) text = "" }
            Keys.onReturnPressed: go()
            Keys.onEnterPressed: go()
            Keys.onEscapePressed: view.otok.leaveField(text)
          }
          Plain {
            visible: timerInput.text === ""
            anchors { left: timerInput.left; verticalCenter: parent.verticalCenter }
            font.pixelSize: Style.font.bodySmall; color: Theme.sheer ? Theme.fg(0.55) : view.otok.dim(0.4); text: "Minute"
            Accessible.ignored: true
          }
          Plain {
            anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            elide: Text.ElideNone
            font.pixelSize: Style.font.body
            color: view.soft
            text: "\u21B5"
          }
          MouseArea { anchors.fill: parent; visible: !timerInput.mine; cursorShape: Qt.IBeamCursor; onClicked: view.otok.startTimerField() }
        }
      }
      Item { width: 1; height: Style.space(4); visible: !view.jotGone }
      // The area of the notes is as high as the limits: the newest note is the big card (the whole width when it is alone), the
      // others are small cards beside it, four of them whole (1.100.0). The screenshots, the clipboard
      // and the timer (1.87.0) have the same area.
      Item {
        id: jotArea
        objectName: "jotArea"
        width: parent.width
        height: view.areaH
        visible: !view.jotGone
        Repeater {
          model: view.jotView === "notes" && view.jotCount > 0 ? 1 : 0
          JotRow {
            big: true
            note: view.jotsFiltered[0] || null
            width: view.jotCount > 1 ? Style.space(202) : jotArea.width
          }
        }
        Item {
          x: Style.space(210)
          width: parent.width - x
          height: view.areaH
          visible: view.jotView === "notes" && view.jotCount > 1
          ScrollList {
            id: jotList
            objectName: "jotList"
            fixed: view.areaH
            gap: Style.space(6)  // four of 36 and three gaps make the 162 of the big card
            fades: false
            model: view.jotsFiltered.slice(1, view.notesMost)
            row: JotRow { required property var modelData; note: modelData }
          }
        }
        // The screenshots (1.87.0): the newest big, as the newest note, the next four small in two columns beside it.
        Repeater {
          model: view.jotShots
          ShotCard {
            id: shotIn
            property real enterRow: -1
            opacity: view.come(enterRow)
            transform: Translate { y: (1 - view.come(shotIn.enterRow)) * Style.space(16) }
            required property var modelData
            required property int index
            readonly property real colW: (jotArea.width - Style.space(210) - Style.space(6)) / 2
            shot: modelData
            big: index === 0
            x: big ? 0 : Style.space(210) + ((index - 1) % 2) * (colW + Style.space(6))
            y: big ? 0 : Math.floor((index - 1) / 2) * Style.space(84)  // two of 78 and a gap of 6 make areaH
            width: big ? (view.jotShots.length > 1 ? Style.space(202) : jotArea.width) : colW
            height: big ? view.areaH : Style.space(78)
          }
        }
        Hint {
          objectName: "shotsEmpty"
          visible: view.jotView === "shots" && view.jotShots.length === 0
          text: "Još nema slika zaslona"
        }
        // The clipboard (1.87.0): the last five texts, the newest on top.
        Column {
          visible: view.jotView === "clips"
          width: parent.width
          spacing: Style.space(3)  // five of 30 and four gaps make the 162 of the area
          Repeater {
            model: view.jotClips
            ClipRow { required property var modelData; entry: modelData }
          }
        }
        Hint {
          objectName: "clipEmpty"
          visible: view.jotView === "clips" && view.jotClips.length === 0
          text: "Kopiraj tekst i bit će ovdje"
        }
        // The timer (1.87.0): the ring of what is left, the time left big, when it ends under it, pause and close on the right.
        Rectangle {
          id: timerCard
          objectName: "timerCard"
          visible: view.jotView === "timer" && view.otok.timerOn === true
          anchors.fill: parent
          radius: Theme.radius(Style.space(16))
          color: Theme.fill(Util.alpha(Theme.accent, 0.1))
          border { width: 1; color: Theme.edge(Util.alpha(Theme.accent, 0.4), false, false, Theme.accent) }
          Gauge {
            id: timerRing
            objectName: "timerRing"
            x: Style.space(16)
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(84); height: width  // 16 from the edge, as the close button on the right
            line: Style.space(7)
            tint: Theme.accent
            pct: view.otok.timerTotal > 0 ? 100 * view.timerLeftMs / view.otok.timerTotal : 0
          }
          Plain {
            objectName: "timerTotal"
            anchors.centerIn: timerRing
            elide: Text.ElideNone
            font.pixelSize: Style.font.bodySmall
            font.bold: true
            color: view.soft
            text: view.otok.timerWords(view.otok.timerTotal).replace(" min", "m")
          }
          Column {
            anchors { left: timerRing.right; leftMargin: Style.space(18); verticalCenter: parent.verticalCenter }
            spacing: Style.space(2)
            Plain {
              objectName: "timerLeft"
              elide: Text.ElideNone
              font.pixelSize: Style.space(34)
              font.bold: true
              color: Commons.Color.popups.text
              text: view.clock(view.timerLeftMs)
            }
            Row {
              spacing: Style.space(4)
              Small { elide: Text.ElideNone; color: view.soft; text: view.otok.timerPaused ? "\u{F03E4}" : "\u{F0150}"; Accessible.ignored: true }
              Small {
                objectName: "timerEnd"
                elide: Text.ElideNone
                color: view.soft
                text: view.otok.timerPaused ? "pauza" : "kraj " + Qt.formatTime(new Date(view.otok.timerEnd), "HH:mm")
              }
            }
          }
          Row {
            anchors { right: parent.right; rightMargin: Style.space(16); verticalCenter: parent.verticalCenter }
            spacing: Style.space(B.GAP)
            Chip {
              objectName: "timerPause"
              glyph: view.otok.timerPaused ? "\u{F040A}" : "\u{F03E4}"
              tip: view.otok.timerPaused ? "Nastavi" : "Pauza"
              onClicked: view.otok.pauseTimer()
            }
            Chip {
              objectName: "timerClose"
              glyph: "\u{F0156}"
              tip: "Zatvori"
              tipRight: true
              onClicked: view.otok.closeTimer()
            }
          }
        }
        Hint {
          objectName: "timerEmpty"
          visible: view.jotView === "timer" && view.otok.timerOn !== true
          text: "Upiši minute i Enter"
        }
      }
    }
  }
  // Between the two sides.
  Hair { id: midRule; x: people.width; y: view.bandH + Style.space(view.bandH ? 12 : 18); width: 1; height: view.height - foot.height - Style.space(6) - y }

  // Both sides are as wide: 470 each (1.70.0), whatever a question says (1.107.0).
  readonly property real leftWidth: Style.space(470)
  FontMetrics { id: boldBodyFont; font.family: Style.font.family; font.pixelSize: Style.font.body; font.bold: true }  // the line of a bold title

  readonly property real factsWidth: leftWidth
  property var seenHere: ({})  // PRs right-clicked as seen while it is open

  // The line of the day: agents, then jobs and notifications. The rows are rebuilt only when the line changes (a key
  // of what is drawn), not at each reading; a row reads what it shows from the live data by its id.
  readonly property var tlNow: TL.build(works.filter(function(r) { return carded.indexOf(r.id) < 0 }).map(function(r) { return r.id }), TL.merge(otok.doneToday, noteGroups), more)
  readonly property string tlKey: TL.key(tlNow)
  readonly property var tlItems: JSON.parse(tlKey)
  // The rows are kept by their id: a new reading changes what a row says, not the row (and not its bubble). In the view of cards the
  // big card is the first thing of the day (an agent that works, else the newest job or notification) and the list has the rest.
  KeyedModel { id: keyedTl; source: view.tlModel }
  readonly property var tlBig: !todayRows ? (tlItems.find(function(i) { return i.kind === "agent" || i.kind === "job" || i.kind === "note" }) || null) : null
  readonly property string tlBigId: tlBig ? tlBig.id : ""
  readonly property var tlModel: tlBig ? tlItems.filter(function(i) { return i.id !== tlBig.id }) : tlItems
  readonly property int tlCounted: tlModel.filter(function(i) { return i.kind !== "pause" && i.kind !== "more" }).length
  // The big card gives way to a new one: an open job stays open as the first small card and the list goes to its top.
  onTlBigIdChanged: if (jobOpen !== "") Qt.callLater(function() { tlList.contentY = 0 })
  // In the view of cards the area of the day is areaH whatever is in it (1.100.0); in the view of rows it is as high as the rows, up
  // to areaH.
  readonly property real tlMost: areaH
  // Also the whole area while more cards wait behind a pause, so the next one is under the edge and fades.
  readonly property real tlMin: tlCounted > tlRows || !todayRows ? areaH : 0
  // How many cards of the list fit in the most (counted from the kinds of the rows, as the list counts the heights of its rows).
  readonly property int tlRows: {
    var gap = Style.space(6), line = Style.space(16), total = 0, kids = 0, n = 0, waiting = []
    for (var i = 0; i < tlModel.length; i++) {
      var k = tlModel[i].kind
      if (k === "pause" || k === "more") { if (n > 0 || k === "more" || i === 0) waiting.push(line); continue }
      var t = total, m = kids
      waiting.forEach(function(w) { t += w + (m > 0 ? gap : 0); m++ })
      t += prCardH + (m > 0 ? gap : 0); m++
      if (t > tlMost + 0.5) break
      total = t; kids = m; n++; waiting = []
    }
    return n
  }
  // The words of a row, by kind (the row draws them; a title longer than the row ends in "…").
  function tlWords(it) {
    if (it.kind === "agent") {
      var r = agentRow(it.agent), w = r ? (fresh[r.id] || r).jobs[0] : null
      if (!w) return ""
      return (w.avatar || w.worker) && w.name && w.text ? w.name + ": " + w.text : w.text || w.name || ""
    }
    if (it.kind === "job") { var j = jobById(it.id); return j ? j.text || j.name || "" : "" }
    if (it.kind === "note") { var g = groupById(it.id), n = g ? g.notes[0] : null; return n ? N.askedTitle(n.summary) || n.summary || n.app || "Obavijest" : "" }
    return ""
  }
  function agentRow(id) { return works.find(function(r) { return r.id === id }) || null }
  function jobById(id) { return otok.doneToday.find(function(j) { return jobId(j) === id }) || null }
  function groupById(id) { return noteGroups.find(function(g) { return "note:" + g.key === id }) || null }

  // 1.69.1: the bottom parts (Zapiši, Limiti) begin at the same height, the height of the higher top part (music, asks,
  // PRs; Amp, the line of the day); what the lower side lacks to it is a gap over its bottom part. The areas of the lists
  // never take more rows to fill it (1.100.0): all four areas are as high as each other. Only with the quick notes gone
  // ("Ništa", 1.87.0) does the list of the PRs take their room, counted when it opens and kept while it is open (counted
  // again only until two counts agree: the PRs come a moment after it opens).
  property int prShown: listMost
  property real leftGapH: 0
  property real rightGapH: 0
  // What the settled count gave: a later count may give less (no room), never more, and gives it back when the room returns.
  property int prCap: 0
  property bool settled: false
  property bool prsCounted: false  // the PRs have been seen by a settled count; those that come later are counted once
  readonly property bool typingNote: otok.typingKey === "jot"
  readonly property bool searchActive: searchOpen || searching
  readonly property bool freezeLayout: typingNote || searchActive
  property real prsRestH: 0
  // How high the place of the quick notes is while it is there (pen, field and area): the room the list gets when it is gone.
  property real jotRestH: Style.space(223)
  property real tlRestH: 0
  function rememberHeights() {
    if (freezeLayout) return
    prsRestH = prsPart.visible ? prsPart.implicitHeight : 0
    tlRestH = tlPart.visible ? tlPart.implicitHeight : 0
    if (jotPart.visible && !jotGone && jotPart.implicitHeight > 0) jotRestH = jotPart.implicitHeight
  }
  readonly property bool aligned: limitsPart.visible && jotPart.visible
  // Room for the PR rows that are over: a row that lacks a few pixels is let in.
  readonly property real prSlack: Style.space(6)
  function fitRows(spare, each, most) { return each > 0 ? Math.max(0, Math.min(most, Math.floor((spare + prSlack) / each))) : 0 }
  // Counted after the layout is composed (the heights of both sides change), not at the moment the PRs come: the left
  // side does not yet have them then. Settled when a second count gives the same; `late` is a count after that.
  function count(late) {
    var n = prListN, first = prsList.firstHeight(), prs = listMost, leftBase = 0, rightBase = 0, top = 0
    var over = n > listMost ? (prShown - listMost) * first : 0  // the height of the rows that are over now
    if (jotGone && !jotPart.visible) {  // 1.87.0: the list takes the room of the quick notes that are gone (sketch 5)
      if (n > listMost && first > 0) prs += fitRows(facts.implicitHeight - people.implicitHeight + over + jotRestH, first, n - listMost)
      if (late) prs = Math.min(prs, prCap)
    }
    if (aligned) {
      // Tops without the rows that are over, and the common height of the bottoms.
      leftBase = people.implicitHeight - jotPart.implicitHeight - leftGapH - over
      rightBase = facts.implicitHeight - limitsPart.implicitHeight - rightGapH
      top = Math.max(leftBase, rightBase)
      if (Math.abs(top - leftBase - leftGapH) > 0.5) leftGapH = top - leftBase
      if (Math.abs(top - rightBase - rightGapH) > 0.5) rightGapH = top - rightBase
    } else {
      leftGapH = 0
      rightGapH = 0
    }
    var same = prs === prShown
    prShown = prs
    return same
  }
  function settle() {
    if (settled || freezeLayout) return
    settled = count(false)
    if (settled) prCap = prShown
    if (settled && listHas) prsCounted = true
  }
  function settleLater() { if (!settled) Qt.callLater(settle) }
  // After it settled, a change of the top parts (the music above the PRs, an agent, the limits gone) takes rows away only
  // for lack of room (and gives them back, up to the settled count), and the gaps follow (measured by heights, not by
  // the y of the parts, which runs through values while a row moves), unless a note is typed or search is open (then nothing moves; it is counted when done).
  function trimLater() { if (settled && !freezeLayout) Qt.callLater(trim) }
  function trim() { if (settled && !freezeLayout) count(true) }
  Connections {
    target: view.otok
    function onOpenPrsChanged() {
      if (view.settled && !view.prsCounted && !view.freezeLayout && view.listHas) view.settled = false
      view.settleLater()
    }
  }
  Connections { target: people; function onImplicitHeightChanged() { view.settleLater() } }
  Connections { target: facts; function onImplicitHeightChanged() { view.settleLater() } }
  Connections { target: people; function onImplicitHeightChanged() { view.trimLater() } }
  Connections { target: facts; function onImplicitHeightChanged() { view.trimLater() } }
  onAlignedChanged: trimLater()
  // While a note is typed or search is active the PR part and the part of the day keep the height they had, and take the one they should have when that is over.
  property real prsFrozen: -1
  property real tlFrozen: -1  // the same for the day: a new event while typing does not move the field either
  onFreezeLayoutChanged: {
    prsFrozen = freezeLayout ? (prsRestH > 0 ? prsRestH : (prsPart.visible ? prsPart.height : 0)) : -1
    tlFrozen = freezeLayout ? (tlRestH > 0 ? tlRestH : (tlPart.visible ? tlPart.height : 0)) : -1
    if (freezeLayout) return
    if (settled && !prsCounted && listHas) settled = false  // the PRs came while typing
    settleLater()
    trimLater()  // what came while typing: the gaps follow now
  }
  // 1.103.0: the settings in place of the content; the foot stays.
  readonly property bool settingsOn: otok.settingsOpen === true
  // What lies open over the content goes when the settings come.
  onSettingsOnChanged: {
    if (!settingsOn) return
    listPick = jotPick = false
    jotHot = null
    tipOff(null)
    if (searchOpen) searchOpen = false
    query = ""
    if (detailOn && otok.linearDetailClose) otok.linearDetailClose()
  }
  // A field of the content that has the keys (Ctrl+, pressed in it) passes what it does not take up to here.
  Keys.onPressed: function(e) { if (otok.settingsKey && otok.settingsKey(e)) e.accepted = true }
  Binding { target: strip; property: "opacity"; value: 0; when: view.settingsOn }
  Binding { target: strip; property: "enabled"; value: false; when: view.settingsOn }
  Binding { target: askBox; property: "opacity"; value: 0; when: view.settingsOn }
  Binding { target: askBox; property: "enabled"; value: false; when: view.settingsOn }
  Binding { target: people; property: "opacity"; value: 0; when: view.settingsOn }
  Binding { target: people; property: "enabled"; value: false; when: view.settingsOn }
  Binding { target: facts; property: "opacity"; value: 0; when: view.settingsOn }
  Binding { target: facts; property: "enabled"; value: false; when: view.settingsOn }
  Binding { target: midRule; property: "opacity"; value: 0; when: view.settingsOn }
  Loader {
    active: view.settingsOn
    width: view.width
    height: view.height - foot.height
    z: 10
    sourceComponent: Settings { otok: view.otok; pad: view.pad }
  }

  Component.onCompleted: {
    made = true
    if (wantDetail !== "") shownDetail = wantDetail  // made with the details already open: they are simply there
    takePrSnap()
    if (live) warming.restart()
    jotIds = (otok.jots || []).map(function(n) { return n.id })
    musicOld = !!otok.music && otok.music.isPlaying !== true && AC.pausedOld(otok.musicPausedAt || 0, Date.now())
    acts = actsNow
    lostSeen = (otok.jotLost || []).length
    Qt.callLater(rememberHeights)
    settleLater()
  }
  readonly property real wanted: leftWidth + factsWidth

  Column {
    id: facts
    objectName: "factsColumn"
    x: people.width
    y: view.bandH
    width: view.factsWidth
    Part {
      objectName: "ampPart"
      visible: view.hasAmp
      first: true
      Row {
        width: parent.width
        spacing: Style.space(24)
        Column {
          id: orbsSide
          width: Style.space(108)
          z: orbsFleet.hot ? 1 : 0
          Head { shape: "orb"; iconName: "orbsIcon"; jobs: view.otok.ampOrbs; text: "Orbovi"; end: view.otok.ampOrbs.length + "/" + view.otok.orbsMost }
          Fleet { id: orbsFleet; bound: facts; otok: view.otok; jobs: view.otok.ampOrbs; slots: view.otok.orbsMost; shape: "orb"; meter: true; live: view.live; freeTip: "Slobodan orb" }
        }
        Column {
          width: parent.width - orbsSide.width - parent.spacing
          z: runnerFleet.hot ? 1 : 0
          Head { shape: "cube"; iconName: "runnerIcon"; jobs: view.otok.ampRunner; text: "Runner"; end: view.otok.ampRunner.length }
          Fleet { id: runnerFleet; bound: facts; otok: view.otok; jobs: view.otok.ampRunner; slots: 1; shape: "cube"; size: Style.space(30); live: view.live }
        }
      }
    }
    // The day (1.69.0, as cards since 1.75.0): agents that work ("sada"), jobs done and notifications, newest first; a quiet of 3 h or
    // more is a line of its own. The big card and the list beside it, or small cards only. Nothing to show, no part.
    Part {
      id: tlPart
      objectName: "timelinePart"
      visible: view.tlItems.length > 0 || view.tlFrozen > 0
      height: view.tlFrozen >= 0 ? view.tlFrozen : implicitHeight
      clip: view.tlFrozen >= 0
      opacity: view.tlItems.length > 0 ? 1 : 0
      onImplicitHeightChanged: Qt.callLater(view.rememberHeights)
      onVisibleChanged: Qt.callLater(view.rememberHeights)
      first: !view.hasAmp
      trim: Style.space(5)
      Item {
        width: parent.width
        height: Style.space(26)
        z: clearNotes.hovered ? 20 : 0
        Head {
          sign: "\u{F02DA}"; tint: Commons.Color.popups.text; text: "Danas"
          button: true; buttonName: "todayHeadButton"
          onClicked: view.changeTodayView()
        }
        Chip {
          id: clearNotes
          objectName: "clearNotes"
          visible: view.noteGroups.length > 0
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          glyph: "\u{F0A7A}"  // a bin: takes away the notifications, never the jobs
          signSize: Style.space(17)
          tip: "Obriši obavijesti"
          tipRight: true
          onClicked: view.otok.notes.clear()
        }
      }
      Item { width: 1; height: Style.space(5) }
      Item {
        id: todayArea
        objectName: "todayArea"
        width: parent.width
        height: tlList.height
        NumberAnimation { id: todayFade; target: todayArea; property: "opacity"; from: 0; to: 1; duration: Style.duration(120) }
        Repeater {
          model: view.tlBig ? 1 : 0
          DayCard {
            big: true
            item: view.tlBig || ({ kind: "pause", id: "" })
            width: view.tlModel.length > 0 ? Style.space(202) : todayArea.width
            height: todayArea.height
          }
        }
        Item {
          x: view.todayRows ? 0 : Style.space(210)
          width: parent.width - x
          height: parent.height
          ScrollList {
            id: tlList
            objectName: "timelineList"
            rows: view.tlRows
            gap: Style.space(6)
            fadeOnCut: true
            minHeight: view.tlMin
            growTo: view.tlMost
            onWheeled: { view.tipHold = true; view.tipOff(null) }
            model: keyedTl
            row: TodayRow {}
          }
        }
      }
    }
    Item { width: 1; height: view.rightGapH }
    Part {
      id: limitsPart
      objectName: "limitsPart"
      visible: view.otok.limits.length > 0
      first: !view.hasAmp && view.tlItems.length === 0
      // A click on the gauge opens a capsule beside it with the views (1.86.0), as the icons of the two lists do.
      Item {
        id: limitsHead
        width: parent.width
        height: Style.space(26)
        z: modeToggle.hovered || view.limitsPick ? 20 : 0  // the bubbles lie over the cards
        property real reveal: view.limitsPick ? 1 : 0
        Behavior on reveal { enabled: !Style.reduceMotion; NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
        Capsule {
          objectName: "limitsCapsule"
          x: gauge.x
          reveal: limitsHead.reveal
          extra: Style.space(93)
        }
        Head {
          id: gauge
          width: Style.space(28)
          sign: "\u{F04C5}"; tint: view.signInk.limits; hue: view.signInk.limits; text: "Limiti"
          tipWords: "Limiti \u00B7 klik bira prikaz"
          button: true; buttonName: "limitsHeadButton"
          onClicked: view.limitsPick = !view.limitsPick
        }
        ViewPicks {
          model: [{ name: "cards", words: "Kartice" }, { name: "rows", words: "Redci" }, { name: "rings", words: "Prsteni" }]
          prefix: "limitsView"
          from: gauge.x
          reveal: limitsHead.reveal
          current: view.limitsView
          open: view.limitsPick
          onChosen: function(name) { view.otok.setView("limits", name); view.limitsPick = false }
        }
        Chip {
          id: modeToggle
          objectName: "limitsModeToggle"
          anchors { right: parent.right; verticalCenter: parent.verticalCenter }
          glyph: "\u200B"  // round chip; custom Shape avoids font-glyph fallback
          tip: view.otok.limitsUsed ? "Prikaz: potrošeno" : "Prikaz: ostalo"
          tipRight: true
          tint: Theme.accent
          glow: view.otok.limitsUsed ? 0.25 : 0
          on: view.otok.limitsUsed
          border.color: Theme.edge(view.otok.limitsUsed ? Util.alpha(Theme.accent, 0.45) : Theme.stroke(0.16), hovered, on)
          onClicked: view.otok.toggleLimitsMode()
          Shape {
            id: swapIcon
            objectName: "limitsSwapIcon"
            anchors.centerIn: parent
            width: Style.space(14); height: width
            preferredRendererType: Shape.CurveRenderer
            rotation: view.otok.limitsUsed ? 180 : 0
            Behavior on rotation { enabled: !Style.reduceMotion; NumberAnimation { duration: Style.duration(200); easing.type: Easing.OutCubic } }
            readonly property color stroke: view.otok.limitsUsed ? view.otok.ink(Theme.accent) : Commons.Color.popups.text
            ShapePath {
              strokeColor: swapIcon.stroke; strokeWidth: Style.space(1.4); fillColor: "transparent"
              capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
              startX: Style.space(2.2); startY: Style.space(4.5)
              PathLine { x: Style.space(11.8); y: Style.space(4.5) }
              PathMove { x: Style.space(9.2); y: Style.space(2.2) }
              PathLine { x: Style.space(11.8); y: Style.space(4.5) }
              PathLine { x: Style.space(9.2); y: Style.space(6.8) }
            }
            ShapePath {
              strokeColor: swapIcon.stroke; strokeWidth: Style.space(1.4); fillColor: "transparent"
              capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
              startX: Style.space(11.8); startY: Style.space(9.5)
              PathLine { x: Style.space(2.2); y: Style.space(9.5) }
              PathMove { x: Style.space(4.8); y: Style.space(7.2) }
              PathLine { x: Style.space(2.2); y: Style.space(9.5) }
              PathLine { x: Style.space(4.8); y: Style.space(11.8) }
            }
          }
        }
      }
      Item { width: 1; height: Style.space(4) }
      // The area of the cards is as high as that of the notes, whatever is in it: the big card beside up to three small ones, or
      // up to six small ones in two columns. The views of rows and rings (1.86.0) show the same accounts in the same area.
      Item {
        id: limitsArea
        objectName: "limitsArea"
        width: parent.width
        height: view.areaH
        Repeater {
          model: view.bigGroup && view.limitsView === "cards" ? 1 : 0
          LimitTile {
            otok: view.otok
            big: true
            group: view.bigGroup || view.noGroup
            within: view
            width: Style.space(202)
            onScreen: view.visible
          }
        }
        Grid {
          id: miniGrid
          x: view.bigGroup ? Style.space(210) : 0
          width: parent.width - x
          columns: view.bigGroup ? 1 : 2
          rowSpacing: Style.space(6)  // three of 50 and two gaps make the 162 of the big card
          columnSpacing: Style.space(6)
          Repeater {
            model: view.limitsView === "cards" ? view.shownMinis.length : 0
            LimitTile {
              required property int index
              otok: view.otok
              group: view.shownMinis[index] || view.noGroup
              within: view
              width: (miniGrid.width - (miniGrid.columns - 1) * miniGrid.columnSpacing) / miniGrid.columns
              onScreen: view.visible
            }
          }
        }
        // One row for each account; even six of them (the most, when no Claude is active) fit the area whole.
        Flickable {
          id: limitRowsFlick
          objectName: "limitRowsFlick"
          visible: view.limitsView === "rows"
          anchors.fill: parent
          contentWidth: width
          contentHeight: rowsColumn.height
          clip: contentHeight > height + 0.5
          interactive: clip
          boundsBehavior: Flickable.StopAtBounds
          Column {
            id: rowsColumn
            width: parent.width
            spacing: Style.space(view.shownGroups.length > 3 ? 4 : 6)
            readonly property real rowHeight: Math.max(Style.space(22), Math.min(Style.space(38), (limitsArea.height - (view.shownGroups.length - 1) * spacing) / Math.max(1, view.shownGroups.length)))
            Repeater {
              model: view.limitsView === "rows" ? view.shownGroups.length : 0
              LimitTile {
                required property int index
                otok: view.otok
                form: "row"
                big: !!view.bigGroup && index === 0
                group: view.shownGroups[index] || view.noGroup
                within: view
                width: rowsColumn.width
                height: rowsColumn.rowHeight
                onScreen: view.visible
              }
            }
          }
        }
        Row {
          id: ringsRow
          anchors.fill: parent
          spacing: Style.space(6)
          Repeater {
            model: view.limitsView === "rings" ? view.shownGroups.length : 0
            LimitTile {
              required property int index
              otok: view.otok
              form: "ring"
              big: !!view.bigGroup && index === 0
              group: view.shownGroups[index] || view.noGroup
              within: view
              width: (ringsRow.width - (view.shownGroups.length - 1) * ringsRow.spacing) / view.shownGroups.length
              height: ringsRow.height
              onScreen: view.visible
            }
          }
        }
      }
      Column {
        id: limitRows
        width: parent.width
        spacing: Style.space(8)
        topPadding: Style.space(8)
        visible: view.restLimits.length > 0
        Item {
          id: moreLimitsRow
          objectName: "moreLimitsRow"
          visible: view.restLimits.length > 0
          width: parent.width
          height: moreLabel.implicitHeight + Style.space(8)
          Rectangle {
            anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
            radius: Theme.radius(Style.space(9))
            color: Theme.fill(Theme.fg(0.07))
            border.width: Theme.edgeWidth(0, false)
            border.color: Theme.edge("transparent", true, false)
            opacity: moreMouse.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
          }
          Small {
            id: moreArrow
            width: Style.space(16)
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideNone
            text: view.moreLimits ? "\u{F0140}" : "\u{F0142}"
            color: view.soft
          }
          Small {
            id: moreLabel
            anchors { left: moreArrow.right; leftMargin: Style.space(4); right: moreRest.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
            text: view.otherLimitNames
            color: view.soft
          }
          Small {
            id: moreRest
            objectName: "moreLimitsRest"
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            elide: Text.ElideNone
            text: view.otherShown >= 0 ? view.otok.percent(view.otherShown) : String(view.restLimits.length)
            color: view.otherMinRest >= 0 && view.otherMinRest <= 20 ? view.otok.ink(view.otok.limitTint(view.otherMinRest)) : view.soft
          }
          MouseArea {
            id: moreMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: view.moreLimits = !view.moreLimits
          }
        }
        Column {
          id: otherLimitsCol
          objectName: "otherLimitsCol"
          visible: view.restLimits.length > 0 && view.moreLimits
          width: parent.width
          spacing: Style.space(8)
          Repeater {
            objectName: "otherLimitsRepeater"
            model: otherLimitsCol.visible ? view.restLimits : []
            LimitBar { compact: false }
          }
        }
      }
    }
  }

  // The whole words of a note that does not fit: one bubble for all the notes, under their area and inside the card; where
  // that leaves no room (the foot), above the field. It never lies over another note, and is over every rule.
  property var jotHot: null
  Tip {
    objectName: "jotTip"
    who: view.jotHot
    open: view.jotHot !== null
    text: view.jotHot && view.jotHot.note ? view.jotHot.note.text : ""
    lines: 4
    maxWidth: Math.min(Style.space(280), jotField.width)
    // Under the area of the notes and over the card; else above the field; else (no room for either) in the right column, level with its note and
    // as far up as it must go to be all inside the card.
    readonly property bool aside: {
      if (!view.jotHot) return false
      var below = jotArea.mapToItem(view, 0, jotArea.height).y + Style.space(3)
      return below + height > view.height - foot.height && jotField.mapToItem(view, 0, 0).y - height - Style.space(3) < 0
    }
    x: !view.jotHot ? 0 : aside ? Math.min(facts.x + view.pad, view.width - view.pad - width) : jotField.mapToItem(view, 0, 0).x
    y: {
      if (!view.jotHot) return 0
      if (aside) return Math.max(0, Math.min(view.jotHot.mapToItem(view, 0, 0).y, view.height - height - Style.space(3)))
      var below = jotArea.mapToItem(view, 0, jotArea.height).y + Style.space(3)
      return below + height <= view.height - foot.height ? below : jotField.mapToItem(view, 0, 0).y - height - Style.space(3)
    }
  }

  // What a row does not write: how long a job or a step of "Danas gotovo" took and what it said last, and when a
  // notification came, in a bubble on the mouse. A list clips what is in it, so the bubble is
  // the overview's own: over the row (under it only when there is no room above), inside the card. It goes when the mouse
  // leaves, the list scrolls or the row goes, and comes back only when the mouse moves again. A new reading that changes
  // the rows does not take it: a row built under a still mouse brings it back.
  property var tipRow: null
  property string tipText: ""
  property real tipAnchorX: 0
  property real tipX: 0
  property real tipY: 0
  property real tipH: 0
  property bool tipHold: false
  function tipOn(row, text) {
    if (!text) { tipOff(row); return }
    var p = row.mapToItem(view, 0, 0)
    tipRow = row; tipText = text; tipAnchorX = p.x; tipX = p.x + Style.space(40); tipY = p.y; tipH = row.height
  }
  function tipOff(row) { if (!row || tipRow === row) { tipRow = null; tipText = "" } }
  function tipHover(row, text) { if (row.hovered) { if (!tipHold) tipOn(row, text) } else tipOff(row) }
  function tipMove(row, text) { tipHold = false; tipOn(row, text) }
  // A row that moves under a still mouse is no move of the mouse (the bubble stays away after a scroll), whichever row it is.
  property point mouseAt: Qt.point(-1, -1)
  function mouseMoved(area, m) {
    var g = area.mapToGlobal(m.x, m.y)
    if (g.x === mouseAt.x && g.y === mouseAt.y) return false
    mouseAt = g
    return true
  }
  function doneTipText(j) { return [j.ms > 0 ? otok.duration(j.ms) : "", j.said].filter(Boolean).join(" · ") }
  Tip {
    objectName: "rowTip"
    who: view.tipRow
    open: view.tipRow !== null
    text: view.tipText
    // The bubble of a card says more; that of "+N" has a line for each of those that wait.
    lines: !view.tipRow ? 4 : view.tipRow.tipLines > 0 ? view.tipRow.tipLines : view.tipRow.cardTip === true ? 6 : 4
    maxWidth: Math.min(Style.space(280), view.width - 2 * view.pad)
    // Left of its button (1.85.0) while there is room; on the narrower big card (1.92.0) there is none, so then over the button.
    readonly property bool leftOf: !!view.tipRow && view.tipRow.tipLeftOf === true && view.tipAnchorX - width - Style.space(6) >= view.pad
    x: Math.max(view.pad, Math.min(leftOf ? view.tipAnchorX - width - Style.space(6) : view.tipX, view.width - view.pad - width))
    y: leftOf ? Math.max(Style.space(6), Math.min(view.tipY + (view.tipH - height) / 2, view.height - height - Style.space(6)))
      : view.tipRow && view.tipRow.tipInside === true ? Math.max(view.tipY + Style.space(8), view.tipY + view.tipH - height - Style.space(46))
      : view.tipY - height - Style.space(3) < 0 ? view.tipY + view.tipH + Style.space(3) : view.tipY - height - Style.space(3)
  }
  // 1.85.0: toast shown for 2 s after copying a task's Linear branch name (never clipped by the card).
  property string branchToastText: ""
  property real branchToastX: 0
  property real branchToastY: 0
  property real branchToastH: 0
  readonly property bool branchToastOn: branchToastText !== ""
  property int branchToastMs: 2000
  Timer { id: branchToastTimer; interval: view.branchToastMs; onTriggered: view.branchToastText = "" }
  function copyTaskBranch(branch, anchor) {
    var b = String(branch || "").trim()
    if (!b) return
    if (otok.copyBranch) otok.copyBranch(b)
    var p = anchor ? anchor.mapToItem(view, 0, 0) : Qt.point(view.pad, view.pad)
    branchToastX = p.x + (anchor ? anchor.width / 2 : 0)
    branchToastY = p.y
    branchToastH = anchor ? anchor.height : Style.space(30)
    branchToastText = "Kopirano: " + b
    tipOff(null)
    branchToastTimer.restart()
  }
  Tip {
    id: branchToast
    objectName: "branchToast"
    delay: 0
    open: view.branchToastOn
    text: view.branchToastText
    maxWidth: Math.min(Style.space(420), view.width - 2 * view.pad)
    x: Math.max(view.pad, Math.min(view.branchToastX - width / 2, view.width - view.pad - width))
    y: {
      var below = view.branchToastY + view.branchToastH + Style.space(6)
      return below + height <= view.height - Style.space(6) ? below : Math.max(Style.space(6), view.branchToastY - height - Style.space(6))
    }
  }

  // The job that is open in "Danas gotovo" (by id, so a new reading does not close it); at most one.
  property string jobOpen: ""
  function jobId(j) { return j.id || "at:" + j.at }
  Connections {
    target: view.otok
    function onDoneTodayChanged() {
      var open = view.jobOpen
      if (open !== "" && !view.otok.doneToday.some(function(j) { return view.jobId(j) === open && (j.steps || []).length > 1 })) view.jobOpen = ""
    }
  }

  Item {
    id: foot
    anchors.bottom: parent.bottom
    width: parent.width
    height: Style.space(48)
    Rule {}
    // The quick icons: only installed and currently running tools; the row is not there when there are none.
    Row {
      id: quickRow
      objectName: "quickRow"
      x: view.pad; anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(B.GAP)
      Repeater {
        objectName: "quickRepeater"
        model: (view.otok.activeTools || []).filter(function(id) { return view.toolMeta(id) !== null })
        Chip {
          required property string modelData
          required property int index
          readonly property var meta: view.toolMeta(modelData)
          objectName: meta.name
          image: meta.image
          glyph: meta.glyph
          tip: meta.tip
          tipLeft: index === 0
          tipBelow: false
          onClicked: view.otok.quick(modelData)
          Rectangle {  // a plus on the logo: a new session
            visible: parent.meta.plus && parent.pictured
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: -Style.space(1) }
            width: Style.space(12); height: width; radius: Theme.radius(width / 2)
            color: Theme.accent
            Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.caption; font.bold: true; color: view.otok.filledInk; text: "+" }
          }
        }
      }
    }
    Row {
      anchors { right: parent.right; rightMargin: view.pad; verticalCenter: parent.verticalCenter }
      spacing: Style.space(B.GAP)
      Chip {
        visible: view.otok.wait.length > 0
        glyph: "\u{F012D}"
        tip: "Sve pročitano"
        onClicked: view.otok.settleAll()
      }
      Chip {
        objectName: "gear"
        visible: !!view.otok.toggleSettings
        glyph: "\u{F0493}"
        tip: "Postavke"
        hue: view.settingsOn ? String(Theme.accent) : ""
        onClicked: view.otok.toggleSettings()
      }
      Chip {
        id: hush
        objectName: "hush"
        glyph: "\u{F0594}"  // a moon, lit while it is on
        tip: view.otok.hushed ? "Isključi Ne ometaj" : "Ne ometaj"
        tint: Theme.accent
        glow: view.otok.hushed ? 0.3 : 0
        on: view.otok.hushed
        onClicked: view.otok.toggleQuiet()
      }
      Chip {
        visible: !!view.otok.clock
        glyph: "\u{F0954}"
        tip: "Promijeni sat"
        tipRight: true
        onClicked: view.otok.clock.cycleFormat()
      }
    }
  }
}
