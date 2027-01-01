import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.87.0: a click on the pen of the quick notes chooses what that place shows: the notes, the screenshots, the clipboard,
// a timer, or nothing (then the list beside it takes the room, and a small pen in its row of icons brings the menu back).
Item {
  id: root
  width: 1920
  height: 900

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function findByName(item, name) { var r = find(item, name); return r.length ? r[0] : null }
  function findAllByName(item, name) { return find(item, name) }
  Component {
    id: mockOtokComp
    QtObject {
      property double now: Date.now()
      property string t3Icon: ""
      property var ampOrbs: []
      property var ampRunner: []
      property int orbsMost: 2
      property var openPrs: []
      property var limits: []
      property string limitsView: "cards"
      property string jotView: "notes"
      function setView(list, name) { if (list === "limits") limitsView = name; if (list === "jot") jotView = name; return name }
      property var shots: []
      property var copiedShots: []
      property var openedShots: []
      function copyShot(p) { copiedShots = copiedShots.concat([p]) }
      function openShot(p) { openedShots = openedShots.concat([p]) }
      property var clips: []
      property var copiedClips: []
      function copyClip(t) { copiedClips = copiedClips.concat([t]) }
      property double timerTotal: 0
      property double timerEnd: 0
      property double timerLeft: 0
      readonly property bool timerOn: timerTotal > 0
      readonly property bool timerPaused: timerOn && timerEnd === 0
      property var started: []
      property int pauses: 0
      property int closes: 0
      function startTimer(m) { started = started.concat([m]); timerTotal = m * 60000; timerEnd = Date.now() + timerTotal; timerLeft = 0; return true }
      function pauseTimer() { pauses++; if (timerEnd > 0) { timerLeft = timerEnd - Date.now(); timerEnd = 0 } else { timerEnd = Date.now() + timerLeft; timerLeft = 0 } }
      function closeTimer() { closes++; timerTotal = 0; timerEnd = 0; timerLeft = 0 }
      function startTimerField() { typingKey = "timer" }
      function stopTyping() { typingKey = "" }
      function timerWords(ms) { return ms / 60000 + " min" }
      property string listKind: "prs"
      property string prsView: "cards"
      function toggleLimitsMode() { limitsUsed = !limitsUsed }
      property var doneToday: []
      property var jots: []
      property var jotLost: []
      function jotDrop() {}
      property string typed: ""
      property bool looking: false
      function jot(t) {}
      function leaveField(t) {}
      property string typingKey: ""
      property int longMs: 30 * 60000
      property var openedJobs: []
      function openJob(j) { openedJobs = openedJobs.concat([j]) }
      property var activeTools: []
      property var wait: []
      property var music: null
      property double musicPausedAt: 0
      property var clock: null
      property int stops: 0
      property var dropped: []
      function setFilm(rec, reminders, time) { film = { some: rec > 0 || reminders.length > 0, rec: rec, recTime: rec > 0 ? time || "05:43" : "", reminders: reminders, part: function(r) { return r.part || 60 }, until: function(r) { return "10 min" } } }
      property var film: ({ some: false, rec: 0, recTime: "", reminders: [], part: function(r) { return 60 }, until: function(r) { return "10 min" } })
      function stopFilm() { stops++ }
      function dropReminder(r) { dropped = dropped.concat([r.timer]) }
      property bool hushed: false
      property color attention: "#FF5A1F"
      property color waitColor: "#FF5A1F"
      property color filledInk: "#0F1215"
      property color capsule: "#000000"
      property color cardGround: "#C70F1215"
      property bool limitsUsed: false
      function startJot() { typingKey = "jot" }
      property var notes: null
      property bool hideEchoes: false
      readonly property bool light: Commons.Color.background.hslLightness > 0.5
      function dim(p) { return Util.alpha(Commons.Color.popups.text, light ? Math.max(0.9, p) : p) }
      function ink(c) { return light ? Qt.darker(c, 1.7) : c }
      function isMainLimit(l) { return l.main === true }
      property double dayStart: 0
      function tick(n) { ticked = ticked.concat([n.id]) }
      function percent(n) { return n + " %" }
      function limitLabel(l) { return l.rowLabel || "" }
      function limitLeft(l) { return Math.max(0, 100 - l.pct) }
      function limitShown(l) { return limitsUsed ? Math.max(0, Math.min(100, l.pct)) : Math.max(0, 100 - l.pct) }
      function brief(j) { return "" }
      function renewsIn(l) { return "3 h 24 min" }
      property var ticked: []
      function runsOut(l) { return !!l && !!l.forecast && String(l.forecast.text || "") !== "" }
      function limitTint(left) { return left <= 5 ? Commons.Color.urgent : left <= 20 ? Commons.Color.warning : Commons.Color.accent }
      function duration(ms) { return Math.max(1, Math.round(ms / 60000)) + " min" }
      function appIcon(j) { return "" }
      function appBadge(j) { return j.app === "t3" ? t3Icon : "" }
      function toggleQuiet() {}
      function settleAll() {}
      // What a question of an agent asks of the service.
      property var picks: ({})
      property var replies: ({})
      property string replyKey: ""
      property double replyAt: 0
      property bool keys: false
      property string talked: ""
      property var permOptions: ["Dozvoli", "Odbij"]
      function talk(j) { return j }
      function view(j) { return null }
      function alertTitle(j) { return j.name }
      function openLabel(j, pr) { return pr ? "Otvori PR" : j.app === "t3" ? "Otvori T3 Code" : j.app === "amp" ? "Otvori nit" : "Otvori Claude" }
      function startTitle(js) { return js[0].name }
      function permShown(k) {}
      function snooze(j) {}
      function settle(j, o) {}
      function click(j, t) {}
    }
  }

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: false } }
  function setup(props) {
    var otok = mockOtokComp.createObject(root, props || {})
    return { otok: otok, view: overviewComp.createObject(root, { otok: otok }) }
  }
  function gone(s) { s.view.destroy(); s.otok.destroy() }
  property double t0: Date.now() / 1000
  function pr(num) {
    return { key: "pr:" + num, kind: "prdone", repo: "horvind-admin", text: "Naslov broj " + num,
      url: "https://github.com/damir/horvind-admin/pull/" + num, since: Date.now() - 60000 }
  }
  function prs(n) { var out = []; for (var i = 1; i <= n; i++) out.push(pr(i)); return out }
  function shot(i, at) { return { path: "/tmp/shots/screenshot-" + i + ".png", at: at || Date.now() - i * 60000 } }
  function clipOf(text, ago) { return { text: text, at: Date.now() - (ago || 0) } }
  // One limit as news.py gives it; `main` is what the mock reads in isMainLimit.
  function lim(o) {
    return Object.assign({ provider: "claude", accountId: "max", account: "Max", accountFull: "Claude Max", plan: "Max 5x", active: true, paused: false, group: "Claude", short: "5h", rowLabel: "5 h",
      name: "Claude Max 5 sati", pct: 21, stale: false, resetsAt: t0 + 4350, resets: "", fetched: 1, main: true }, o || {})
  }
  function five(id, name, active, o) { return lim(Object.assign({ accountId: id, accountFull: name, active: active }, o || {})) }
  function week(id, name, active, o) { return lim(Object.assign({ accountId: id, accountFull: name, active: active, short: "tj", rowLabel: "Tj.", pct: 60, resetsAt: t0 + 194430 }, o || {})) }
  function fable(id, name, active, pct) { return week(id, name, active, { group: "Claude Fable", rowLabel: "Fable", pct: pct }) }
  function other(group, short, pct, o) { return Object.assign({ provider: group.toLowerCase(), accountId: "", account: "", accountFull: "", plan: "", active: true, paused: false, group: group, short: short, rowLabel: short === "5h" ? "5 h" : "Tj.",
    name: group, pct: pct, stale: false, resetsAt: t0 + (short === "5h" ? 31530 : 164430), resets: "", fetched: 1, main: false }, o || {}) }
  // Damir's day: Claude Max (active), Claude Pro, Gemini, Google.
  function day(over) {
    over = over || {}
    return [five("max", "Claude Max", over.maxActive !== false), week("max", "Claude Max", over.maxActive !== false),
      five("pro", "Claude Pro", over.maxActive === false, { pct: 100 }), week("pro", "Claude Pro", over.maxActive === false, { pct: 30 }),
      other("Gemini", "5h", 20), other("Gemini", "tj", 77), other("Google", "tj", 50)]
  }
  function loadRealService() {
    return Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
  }
  function prefsOf(svc) {
    for (var i = 0; i < svc.data.length; i++)
      if (svc.data[i] && String(svc.data[i].path || "").endsWith("/prefs.json")) return svc.data[i]
    return null
  }
  // Claude Max (active), Claude Pro, Gemini, Google, and as many more as asked.
  function many(n) { var out = day(); for (var i = 0; i < n; i++) out.push(other("Codex" + i, "tj", 10)); return out }
  function shown(view, name) { return findAllByName(view, name).filter(function(i) { return i.visible }) }

  TestCase {
    name: "Olovka187"
    when: windowShown
    function init() { Style.reduceMotion = false }

    function open(props) { var s = setup(Object.assign({ limits: day(), jots: [{ id: "1", text: "kada napravim PR", at: "2026-12-21 10:00" }] }, props || {})); wait(80); return s }
    function click(item, button) { verify(item); mouseClick(item, item.width / 2, item.height / 2, button || Qt.LeftButton); wait(260) }
    function pen(s) { return findByName(s.view, "jotHeadButton") }
    function opened(s, name) { var c = findByName(s.view, name || "jotCapsule"); return !!c && c.visible && c.width > 40 }
    function pick(s, which) { click(findByName(s.view, "jotView" + which + "Mouse")) }
    function part(s) { return findByName(s.view, "jotPart") }
    function xLeft(s, name) { return findByName(s.view, name).mapToItem(s.view, 0, 0).x }
    function xRight(s, name) { var i = findByName(s.view, name); return i.mapToItem(s.view, i.width, 0).x }

    function test_01_a_click_on_the_pen_opens_the_menu_and_one_more_closes_it() {
      var s = open()
      verify(!opened(s))
      click(pen(s))
      verify(opened(s))
      ;["Notes", "Shots", "Clips", "Timer", "None"].forEach(function(v) { verify(findByName(s.view, "jotView" + v).visible, v) })
      compare(findByName(s.view, "jotViewNotes").current, true, "the notes stay the default")
      compare(findByName(s.view, "jotViewShots").words, "Slike zaslona")
      verify(findByName(s.view, "jotViewShots").glyph !== "", "icons only, the name is in the bubble")
      verify(xLeft(s, "jotField") >= xRight(s, "jotCapsule") - 1, "the field gives way")
      click(pen(s))
      verify(!opened(s))
      gone(s)
    }
    function test_02_each_choice_changes_the_place_at_once() {
      var s = open({ shots: [shot(1), shot(2)], clips: [clipOf("omarchy restart shell", 60000)] })
      click(pen(s))
      pick(s, "Shots")
      compare(s.otok.jotView, "shots")
      compare(shown(s.view, "shotCard").length, 2)
      verify(!findByName(s.view, "jotField").visible, "no field for the screenshots")
      verify(!opened(s), "the menu closes after a choice (1.89.0), the choice stays lit")
      click(pen(s))
      pick(s, "Clips")
      compare(shown(s.view, "clipRow").length, 1)
      compare(shown(s.view, "shotCard").length, 0)
      click(pen(s))
      pick(s, "Timer")
      verify(findByName(s.view, "timerField").visible)
      compare(shown(s.view, "clipRow").length, 0)
      click(pen(s))
      pick(s, "Notes")
      verify(findByName(s.view, "jotField").visible)
      compare(shown(s.view, "jotRow").length, 1)
      gone(s)
    }
    function test_03_the_screenshots_big_and_small_click_copies_right_click_opens() {
      var s = open({ jotView: "shots", shots: [shot(1), shot(2), shot(3), shot(4), shot(5)] })
      var cards = shown(s.view, "shotCard")
      compare(cards.length, 5)
      var big = cards.filter(function(c) { return c.big })
      compare(big.length, 1)
      compare(big[0].height, 162)
      verify(big[0].width > cards.filter(function(c) { return !c.big })[0].width)
      var area = findByName(s.view, "jotArea")
      cards.forEach(function(c) { var p = c.mapToItem(area, 0, 0); verify(p.x >= 0 && p.y >= 0 && p.x + c.width <= area.width + 0.5 && p.y + c.height <= 162.5, "inside") })
      click(big[0])
      compare(s.otok.copiedShots, ["/tmp/shots/screenshot-1.png"])
      click(cards.filter(function(c) { return !c.big })[0], Qt.RightButton)
      compare(s.otok.openedShots, ["/tmp/shots/screenshot-2.png"])
      gone(s)
    }
    function test_04_the_clipboard_rows_with_time_click_copies_again() {
      var long = "SELECT id, code, status FROM boxes WHERE status = 'open' AND created_at > now() - interval 7 day ORDER BY id DESC"
      var s = open({ jotView: "clips", clips: [clipOf("damir/otok-1.86-limiti-prikazi", 10000), clipOf(long, 8 * 60000), clipOf("omarchy restart shell", 3600000)] })
      var rows = shown(s.view, "clipRow")
      compare(rows.length, 3)
      compare(findByName(rows[1], "clipTime").text, "8m")
      compare(findByName(rows[2], "clipTime").text, "1h")
      compare(findByName(rows[0], "clipTile").radius, 6, "rows as the PRs, not pills")
      var words = findByName(rows[1], "clipText")
      verify(words.truncated, "long text is cut in the row")
      compare(words.maximumLineCount, 1)
      click(rows[1])
      compare(s.otok.copiedClips, [long], "the whole text, not the cut one")
      gone(s)
    }
    function test_05_no_clips_yet_says_so() {
      var s = open({ jotView: "clips" })
      compare(shown(s.view, "clipRow").length, 0)
      verify(findByName(s.view, "clipEmpty").visible)
      gone(s)
    }
    function test_06_the_timer_minutes_and_enter_start_it() {
      var s = open({ jotView: "timer" })
      verify(!findByName(s.view, "timerCard").visible)
      click(findByName(s.view, "timerField"))
      compare(s.otok.typingKey, "timer")
      var input = findByName(s.view, "timerInput")
      input.text = "25"
      input.forceActiveFocus()
      keyClick(Qt.Key_Return)
      compare(s.otok.started, [25])
      compare(input.text, "", "the field is empty again")
      wait(60)
      verify(findByName(s.view, "timerCard").visible)
      gone(s)
    }
    function test_07_bad_minutes_do_not_start() {
      var s = open({ jotView: "timer" })
      ;["", "abc", "0", "-5", "1000"].forEach(function(t) { compare(s.view.startTimerFrom(t), false, t) })
      compare(s.otok.started, [])
      compare(s.view.startTimerFrom(" 1,5 "), true)
      compare(s.otok.started, [1.5])
      gone(s)
    }
    function test_08_the_card_says_what_is_left_and_when_it_ends_apart() {
      var s = open({ jotView: "timer" })
      s.otok.startTimer(25)
      wait(60)
      var left = findByName(s.view, "timerLeft"), end = findByName(s.view, "timerEnd")
      verify(/^2[45]:[0-5]\d$/.test(left.text), left.text)
      compare(findByName(s.view, "timerLeftWord"), null, "no word over the time: the big number says it")
      var card = findByName(s.view, "timerCard"), ring = findByName(s.view, "timerRing"), close = findByName(s.view, "timerClose")
      compare(ring.x, 16); compare(ring.width, 84)
      compare(card.width - close.mapToItem(card, close.width, 0).x, 16, "both edges 16")
      var top = left.mapToItem(card, 0, 0).y, bottom = end.mapToItem(card, 0, end.height).y
      verify(Math.abs((top + bottom) / 2 - card.height / 2) <= 2, "the time and the end in the middle: " + top + " " + bottom)
      var endAt = Qt.formatTime(new Date(s.otok.timerEnd), "HH:mm")
      compare(end.text, "kraj " + endAt)
      verify(left.font.pixelSize > end.font.pixelSize * 1.8, "the time left is the big one")
      compare(findByName(s.view, "timerTotal").text, "25m")
      click(findByName(s.view, "timerPause"))
      compare(s.otok.pauses, 1)
      verify(s.otok.timerPaused)
      verify(findByName(s.view, "timerEnd").text.indexOf("pauza") >= 0, findByName(s.view, "timerEnd").text)
      click(findByName(s.view, "timerClose"))
      compare(s.otok.closes, 1)
      verify(!findByName(s.view, "timerCard").visible)
      gone(s)
    }
    function test_09_nothing_hides_the_place_and_the_list_takes_its_room() {
      var s = open({ openPrs: prs(12) })
      wait(300)
      var before = s.view.prShown
      verify(part(s).visible)
      verify(!findByName(s.view, "jotBack").visible, "no second pen while the place is there")
      click(pen(s))
      pick(s, "None")
      compare(s.otok.jotView, "none")
      compare(s.view.jotPick, false, "the menu moves with the place: it closes")
      wait(400)
      verify(!part(s).visible)
      verify(s.view.prShown > before, before + " -> " + s.view.prShown)
      var back = findByName(s.view, "jotBack")
      verify(back.visible, "a small pen in the row of the icons")
      compare(back.height, findByName(s.view, "searchButton").height, "as high as the search")
      compare(back.height, 28)
      var search = findByName(s.view, "searchButton")
      verify(xLeft(s, "jotBack") < xLeft(s, "searchButton"), "beside PR, Linear and the search")
      click(back)
      verify(opened(s, "jotBackCapsule"))
      verify(xLeft(s, "searchButton") >= xRight(s, "jotBackCapsule") - 1, "the search gives way")
      click(findByName(s.view, "jotBackViewNotesMouse"))
      compare(s.otok.jotView, "notes")
      wait(300)
      verify(part(s).visible)
      verify(!findByName(s.view, "jotBack").visible)
      gone(s)
    }
    function test_10_nothing_without_a_list_keeps_the_pen() {
      var s = open({ jotView: "none" })
      verify(part(s).visible, "else there is no way back")
      verify(findByName(s.view, "jotHeadButton").visible)
      verify(!findByName(s.view, "jotArea").visible)
      verify(!findByName(s.view, "jotField").visible)
      gone(s)
    }
    function test_11_one_menu_at_a_time_and_it_closes_with_the_overview() {
      var s = open()
      s.view.jotPick = true; s.view.limitsPick = true
      compare(s.view.jotPick, false, "the limits close the pen")
      s.view.jotPick = true
      compare(s.view.limitsPick, false)
      s.view.listPick = true
      compare(s.view.jotPick, false)
      s.view.jotPick = true
      compare(s.view.listPick, false)
      s.view.live = true; wait(60); s.view.live = false; wait(300)
      verify(!s.view.jotPick)
      gone(s)
    }
    function test_13_another_view_while_typing_gives_the_keys_back() {
      ;[["notes", "startJot", "jot", "shots"], ["timer", "startTimerField", "timer", "notes"], ["notes", "startJot", "jot", "none"]].forEach(function(c) {
        var s = open({ jotView: c[0], openPrs: prs(8) })
        s.otok[c[1]]()
        compare(s.otok.typingKey, c[2])
        verify(s.view.freezeLayout || c[2] === "timer", "a note being typed holds the layout")
        s.otok.jotView = c[3]
        wait(60)
        compare(s.otok.typingKey, "", c[0] + " -> " + c[3] + ": the hidden field keeps no keys")
        verify(!s.view.freezeLayout, "the layout is free again")
        gone(s)
      })
      var t = open({ jotView: "notes" })
      t.otok.startJot()
      t.otok.jotView = "notes"; t.otok.jotView = "notes"
      compare(t.otok.typingKey, "jot", "the same view keeps typing")
      gone(t)
    }
    function test_12_the_sign_of_the_pen_is_the_one_of_the_choice() {
      var s = open()
      var signs = {}
      ;["notes", "shots", "clips", "timer"].forEach(function(v) { s.otok.jotView = v; wait(20); signs[v] = findByName(findByName(s.view, "jotPart"), "headSign").text })
      compare(Object.keys(signs).map(function(k) { return signs[k] }).filter(function(x, i, a) { return a.indexOf(x) === i }).length, 4)
      gone(s)
    }

    // ---- the service
    function test_20_the_choice_is_kept_in_prefs() {
      var svc = loadRealService(), f = prefsOf(svc)
      f._content = '{"prsView":"rows"}'; f.loaded()
      compare(svc.jotView, "notes")
      compare(svc.setView("jot", "timer"), "timer")
      compare(JSON.parse(f.text()).jotView, "timer")
      svc.setView("jot", "notes")
      compare(JSON.parse(f.text()).jotView, undefined, "the default is not written")
      svc.destroy()
      ;[["shots", "shots"], ["clips", "clips"], ["none", "none"], ["rows", "notes"], [3, "notes"]].forEach(function(c) {
        var two = loadRealService(), g = prefsOf(two)
        g._content = JSON.stringify({ jotView: c[0] }); g.loaded()
        compare(two.jotView, c[1])
        two.destroy()
      })
    }
    function clipProc(svc) {
      for (var i = 0; i < svc.data.length; i++) { var d = svc.data[i]; if (d && d.command && String(d.command).indexOf("clip.py") >= 0) return d }
      return null
    }
    function test_21_the_clipboard_is_watched_only_while_chosen() {
      var svc = loadRealService(), p = clipProc(svc)
      verify(p, "a process for the clipboard")
      compare(p.command.slice(0, 4), ["wl-paste", "--type", "text", "--watch"], "the text of the offer itself, never asked again")
      compare(p.running, false, "never started while not chosen")
      svc.setView("jot", "clips")
      compare(p.running, true)
      p.stdout.read(JSON.stringify({ text: "prvo" }))
      p.stdout.read(JSON.stringify({ text: "drugo" }))
      p.stdout.read(JSON.stringify({ text: "prvo" }))
      compare(svc.clips.map(function(c) { return c.text }), ["prvo", "drugo"], "the same text again goes to the top, once")
      for (var i = 0; i < 7; i++) p.stdout.read(JSON.stringify({ text: "t" + i }))
      compare(svc.clips.length, 5)
      compare(svc.clips[0].text, "t6")
      p.stdout.read("not json")
      compare(svc.clips.length, 5)
      svc.setView("jot", "notes")
      compare(p.running, false)
      compare(svc.clips, [], "nothing stays in memory once it is not shown")
      svc.destroy()
    }
    function test_22_copying_goes_to_wl_copy_never_to_a_file() {
      var svc = loadRealService()
      Quickshell.execLog = []
      svc.copyClip("tajna linija")
      svc.copyShot("/tmp/a b.png")
      svc.openShot("/tmp/a b.png")
      var log = Quickshell.execLog
      compare(log[0], ["wl-copy", "--", "tajna linija"])
      compare(log[1][0], "bash")
      verify(log[1][2].indexOf("wl-copy --type image/png") >= 0, log[1][2])
      compare(log[1][4], "/tmp/a b.png")
      compare(log[2], ["xdg-open", "/tmp/a b.png"])
      svc.destroy()
    }
    function test_23_the_folder_of_screenshots() {
      var svc = loadRealService()
      compare(svc.shotsDirFrom("", "", "/home/d"), "/home/d/Pictures/Screenshots")
      compare(svc.shotsDirFrom("", "/x/old", "/home/d"), "/x/old")
      compare(svc.shotsDirFrom("/y/new", "/x/old", "/home/d"), "/y/new")
      compare(svc.shotsDirFrom("/y/new/", "", "/home/d"), "/y/new")
      svc.destroy()
    }
    function test_23b_the_screenshots_are_read_from_the_folder_newest_five() {
      var svc = loadRealService()
      svc.shotsDir = Qt.resolvedUrl("shots").toString().replace("file://", "")
      wait(300)
      compare(svc.shots, [], "not read while another view is shown")
      svc.setView("jot", "shots")
      tryVerify(function() { return svc.shots.length === 5 }, 3000, "five of the seven pictures")
      svc.shots.forEach(function(x, i) {
        verify(/\/tests\/shots\/screenshot-[1-6x]\.(png|jpg)$/.test(x.path), x.path)
        verify(x.at > 0)
        if (i > 0) verify(svc.shots[i - 1].at >= x.at, "the newest first")
      })
      verify(!svc.shots.some(function(x) { return /notes\.txt|sub\.png/.test(x.path) }), "no text file, no folder")
      svc.setView("jot", "notes")
      wait(300)
      compare(svc.shots, [], "nothing kept once another view is shown")
      svc.destroy()
    }
    function test_24_the_timer_counts_pauses_and_tells_at_the_end() {
      var svc = loadRealService()
      Quickshell.execLog = []
      compare(svc.startTimer(25), true)
      verify(Math.abs(svc.timerEnd - Date.now() - 25 * 60000) < 2000)
      verify(svc.timerOn && !svc.timerPaused)
      svc.pauseTimer()
      verify(svc.timerPaused)
      verify(Math.abs(svc.timerLeft - 25 * 60000) < 2000)
      svc.pauseTimer()
      verify(!svc.timerPaused)
      compare(svc.startTimer(0), false)
      svc.timerRang()
      verify(!svc.timerOn, "done")
      var told = Quickshell.execLog.filter(function(a) { return a[0] === "notify-send" })
      compare(told.length, 1)
      verify(told[0].join(" ").indexOf("25 min") >= 0, told[0].join(" "))
      svc.startTimer(1); svc.closeTimer()
      verify(!svc.timerOn)
      compare(Quickshell.execLog.filter(function(a) { return a[0] === "notify-send" }).length, 1, "closed is not done")
      svc.destroy()
    }
    function test_25_the_timer_field_takes_the_keys_as_the_note() {
      var svc = loadRealService()
      svc.startTimerField()
      compare(svc.typingKey, "timer")
      svc.destroy()
    }
  }
}
