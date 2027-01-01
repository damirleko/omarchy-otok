import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.100.0: the four areas of the big overview (PRs or Linear, the day, the quick notes and what stands in their place, the limits)
// are as high as each other, 162, with a row of cards on top and without it, whatever is in them.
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

  Component { id: playerComp; QtObject { property string trackTitle: "Pjesma"; property string trackArtist: "Izvođač"; property string identity: "Chrome"; property string trackArtUrl: ""; property bool isPlaying: true
    property bool lengthSupported: true; property bool positionSupported: true; property real length: 210; property real position: 80; property bool canGoPrevious: true; property bool canTogglePlaying: true; property bool canGoNext: true } }
  function job(i) { var at = Date.now() - (6 * i + 1) * 60000; return { key: "p" + i, id: "p" + i, kind: "done", name: "Posao", text: "Posao " + i, app: "amp", at: at, since: at - 60000, steps: [{ text: "korak", at: at }] } }
  function jobs(n) { var out = []; for (var i = 0; i < n; i++) out.push(job(i)); return out }
  function jots(n) { var out = []; for (var i = 0; i < n; i++) out.push({ id: "n" + i, text: "bilješka " + i, at: "2026-12-21 10:00" }); return out }
  function shots(n) { var out = []; for (var i = 0; i < n; i++) out.push(shot(i)); return out }
  function clips(n) { var out = []; for (var i = 0; i < n; i++) out.push(clipOf("tekst " + i, i * 60000)); return out }
  function amp() { return { ampOrbs: [{ key: "amp:t1", app: "amp", chat: "t1", exec: "orb", name: "Amp", avatar: "", text: "x", since: 1765642000000 }], ampRunner: [] } }
  Component { id: viewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: false } }

  TestCase {
    name: "Polja1100"
    when: windowShown
    function init() { Style.reduceMotion = true }

    readonly property int tall: 162

    function open(props, band) {
      var s = setup(Object.assign({ limits: day(), jots: jots(3), openPrs: prs(3), doneToday: jobs(3) }, props || {}))
      if (band) s.otok.setFilm(1, [])
      wait(250)
      return s
    }
    function one(s, name) { return findByName(s.view, name) }
    function yOf(s, item) { return item.mapToItem(s.view, 0, 0).y }
    // The card lies wholly inside the area.
    function inside(area, card, what) {
      var p = card.mapToItem(area, 0, 0)
      verify(p.x >= -0.5 && p.y >= -0.5 && p.x + card.width <= area.width + 0.5 && p.y + card.height <= area.height + 0.5,
        what + ": " + card.objectName + " viri: " + p.x + "," + p.y + " " + card.width + "x" + card.height + " u " + area.width + "x" + area.height)
    }
    function cards(s, areaName, names, what) {
      var area = one(s, areaName), n = 0
      names.forEach(function(name) {
        findAllByName(area, name).filter(function(c) { return c.visible }).forEach(function(c) { inside(area, c, what); n++ })
      })
      return n
    }
    function four(s, what) {
      ;["prsArea", "todayArea", "jotArea", "limitsArea"].forEach(function(name) { compare(one(s, name).height, tall, what + ": " + name) })
      compare(yOf(s, one(s, "prsArea")), yOf(s, one(s, "todayArea")), what + ": gornja polja počinju jednako")
      verify(Math.abs(yOf(s, one(s, "jotArea")) - yOf(s, one(s, "limitsArea"))) <= 1, what + ": donja polja počinju jednako: " + yOf(s, one(s, "jotArea")) + " / " + yOf(s, one(s, "limitsArea")))
    }

    function test_01_the_four_areas_are_as_high_as_each_other_with_and_without_the_row_of_cards() {
      var self = this
      ;[false, true].forEach(function(band) {
        ;[1, 2, 3, 4, 5, 6].forEach(function(n) {
          ;[1, 20].forEach(function(events) {
            var tag = (band ? "traka" : "bez trake") + " " + n + " PR-ova " + events + " događaja"
            var s = open({ openPrs: prs(n), doneToday: jobs(events) }, band)
            compare(s.view.bandH > 0, band, tag + ": red kartica")
            self.four(s, tag)
            compare(one(s, "prBig").height, tall, tag + ": velika PR")
            compare(one(s, "dayBig").height, tall, tag + ": velika Danas")
            findAllByName(s.view, "prCard").forEach(function(c) { compare(c.height, 36, tag + ": mala PR") })
            findAllByName(s.view, "doneJob").forEach(function(c) { compare(c.height, 36, tag + ": mala Danas") })
            self.cards(s, "prsArea", ["prBig"], tag)
            self.cards(s, "todayArea", ["dayBig"], tag)
            verify(one(s, "prsList").height <= tall + 0.5 && one(s, "timelineList").height <= tall + 0.5, tag + ": popisi")
            gone(s)
          })
        })
      })
    }

    function test_02_no_side_gets_rows_past_the_fourth_when_the_other_is_higher() {
      var self = this
      ;[false, true].forEach(function(band) {
        // Amp makes the right side higher; the music makes the left one higher.
        ;[[amp(), "Amp"], [{ music: playerComp.createObject(root) }, "glazba"]].forEach(function(c) {
          var tag = (band ? "traka " : "bez trake ") + c[1]
          var s = open(Object.assign({ openPrs: prs(12), doneToday: jobs(12) }, c[0]), band)
          wait(200)
          compare(one(s, "prsArea").height, tall, tag + ": PR-ovi")
          compare(one(s, "todayArea").height, tall, tag + ": Danas")
          compare(s.view.prShown, 4, tag + ": četiri kartice")
          verify(Math.abs(yOf(s, one(s, "jotPart")) - yOf(s, one(s, "limitsPart"))) <= 1, tag + ": donji dijelovi počinju jednako")
          gone(s)
        })
      })
    }

    function test_03_the_limits_in_every_view_fill_the_area_and_stay_in_it() {
      var self = this
      var sets = [[day(), "četiri"], [day({ maxActive: false }), "bez aktivnog Maxa"], [day().filter(function(l) { return l.accountId === "max" }), "samo Max"],
        [many(2).map(function(l) { return Object.assign({}, l, { active: false }) }), "bez aktivnog računa, šest u dva stupca"], [many(3), "s ostalima"]]
      sets.forEach(function(set) {
        ;["cards", "rows", "rings"].forEach(function(view) {
          ;[false, true].forEach(function(band) {
            var tag = set[1] + " " + view + (band ? " traka" : "")
            var s = open({ limits: set[0], limitsView: view }, band)
            compare(one(s, "limitsArea").height, tall, tag)
            var area = one(s, "limitsArea")
            var all = findAllByName(area, "limitCard").filter(function(c) { return c.visible })
            verify(all.length > 0, tag + ": ima kartica")
            var flick = one(s, "limitRowsFlick")
            if (!(view === "rows" && flick.clip)) all.forEach(function(c) { inside(area, c, tag) })
            all.forEach(function(c) {
              if (view === "cards") compare(c.height, c.big ? tall : 50, tag + ": visina kartice")
              else if (view === "rings") compare(c.height, tall, tag + ": visina prstena")
              else verify(c.height <= 38, tag + ": visina retka " + c.height)
            })
            var minis = all.filter(function(c) { return !c.big }).sort(function(a, b) { return yOf(s, a) - yOf(s, b) || a.x - b.x })
            if (view === "cards" && minis.length >= 3) {
              var rows = []
              minis.forEach(function(c) { var y = yOf(s, c); if (rows.indexOf(y) < 0) rows.push(y) })
              compare(rows.length, 3, tag + ": tri reda malih")
              compare(rows[1] - rows[0], 56, tag + ": razmak 6")
              compare(rows[2] + 50 - yOf(s, area), tall, tag + ": tri reda čine područje")
            }
            gone(s)
          })
        })
      })
    }

    function test_04_the_quick_notes_and_what_stands_in_their_place_fill_the_area() {
      var cases = [["notes", { jots: jots(0) }, "bez bilješki"], ["notes", { jots: jots(1) }, "jedna bilješka"], ["notes", { jots: jots(6) }, "šest bilješki"],
        ["shots", { shots: [] }, "bez slika"], ["shots", { shots: shots(1) }, "jedna slika"], ["shots", { shots: shots(5) }, "pet slika"],
        ["clips", { clips: [] }, "prazan međuspremnik"], ["clips", { clips: clips(5) }, "pet tekstova"],
        ["timer", {}, "bez štoperice"], ["timer", { timerTotal: 25 * 60000, timerEnd: Date.now() + 25 * 60000 }, "štoperica"]]
      cases.forEach(function(c) {
        ;[false, true].forEach(function(band) {
          var tag = c[2] + (band ? " traka" : "")
          var s = open(Object.assign({ jotView: c[0] }, c[1]), band)
          four(s, tag)
          cards(s, "jotArea", ["jotRow", "shotCard", "clipRow", "timerCard"], tag)
          gone(s)
        })
      })
    }

    function test_05_the_sizes_inside_the_area_of_the_quick_notes() {
      var s = open({ jots: jots(6) }, false)
      var rows = findAllByName(one(s, "jotArea"), "jotRow").sort(function(a, b) { return yOf(s, a) - yOf(s, b) || b.width - a.width })
      compare(rows.filter(function(r) { return r.big })[0].height, tall, "velika bilješka")
      var small = rows.filter(function(r) { return !r.big })
      compare(small.length, 4, "četiri male")
      small.forEach(function(r) { compare(r.height, 36); inside(one(s, "jotArea"), r, "sve četiri cijele") })
      compare(yOf(s, small[1]) - yOf(s, small[0]), 42, "razmak 6")
      gone(s)
      s = open({ jotView: "shots", shots: shots(5) }, false)
      var pics = findAllByName(s.view, "shotCard")
      compare(pics.map(function(c) { return c.height }), [tall, 78, 78, 78, 78], "slike")
      compare(yOf(s, pics[3]) - yOf(s, pics[1]), 84, "razmak 6")
      gone(s)
      s = open({ jotView: "clips", clips: clips(5) }, false)
      var lines = findAllByName(s.view, "clipRow")
      compare(lines.length, 5)
      compare(yOf(s, lines[4]) + lines[4].height - yOf(s, one(s, "jotArea")), tall, "pet redaka čini područje")
      gone(s)
      s = open({ jotView: "timer", timerTotal: 25 * 60000, timerEnd: Date.now() + 25 * 60000 }, false)
      compare(one(s, "timerCard").height, tall, "štoperica")
      gone(s)
    }

    function test_06_the_view_of_rows_is_no_higher_than_the_area() {
      var self = this
      ;[false, true].forEach(function(band) {
        ;[1, 4, 20].forEach(function(n) {
          var tag = (band ? "traka " : "bez trake ") + n
          var s = open({ prsView: "rows", todayView: "rows", openPrs: prs(n), doneToday: jobs(n), music: playerComp.createObject(root) }, band)
          verify(one(s, "prsArea").height <= tall, tag + ": PR-ovi " + one(s, "prsArea").height)
          verify(one(s, "todayArea").height <= tall, tag + ": Danas " + one(s, "todayArea").height)
          compare(one(s, "jotArea").height, tall, tag)
          compare(one(s, "limitsArea").height, tall, tag)
          gone(s)
        })
      })
    }

    function test_07_the_details_of_a_task_stand_in_the_area() {
      ;[false, true].forEach(function(band) {
        var tag = band ? "traka" : "bez trake"
        var svc = loadRealService()
        svc.listKind = "linear"
        var list = [1, 2, 3, 4, 5].map(function(n) { return { id: "H-" + n, number: n, title: "Zadatak " + n, url: "https://linear.app/h/issue/H-" + n, team: "H", teamId: "T1", state: "started", stateId: "s", stateName: "In Progress", priority: 3, updated: 1, pr: null } })
        var details = {}
        list.forEach(function(t) { details[t.id] = { desc: "Opis zadatka koji je dovoljno dug da se prelomi u dva retka kartice s detaljima.", comments: 1, more: false, pics: [], picsAll: 0, why: "", busy: false } })
        svc.takeNews({ linear: { issues: list, at: Date.now(), why: "", states: { T1: [{ id: "s", name: "In Progress", type: "started", color: "#f2c94c" }] }, ops: [], details: details } })
        if (band) { svc.demo = true; svc.demoMusic = playerComp.createObject(root) }  // music gives a row of cards on top
        var view = viewComp.createObject(root, { otok: svc })
        wait(200)
        compare(view.bandH > 0, band, tag + ": red kartica")
        compare(findByName(view, "prsArea").height, tall, tag + ": popis")
        svc.linearDetailOpen(list[1])
        wait(400)
        var card = findAllByName(view, "linearDetail").filter(function(c) { return c.visible })[0]
        verify(card, tag + ": detalji")
        compare(card.height, tall, tag + ": detalji na visini područja")
        var button = findByName(card, "linearOpenButton"), p = button.mapToItem(card, 0, 0)
        verify(p.y >= 0 && p.y + button.height <= card.height + 0.5, tag + ": gumb u kartici " + p.y)
        view.destroy(); svc.destroy()
      })
    }

    // The tallest case: the row of cards and the other limits opened. The number goes into the report.
    function test_08_the_tallest_case_fits_on_the_screen() {
      var s = open(Object.assign({ limits: many(6), openPrs: prs(12), doneToday: jobs(20) }, amp()), true)
      s.view.moreLimits = true
      wait(250)
      verify(findByName(s.view, "otherLimitsCol").visible, "ostali limiti su otvoreni")
      console.log("najviši slučaj: " + s.view.implicitHeight + " px")
      verify(s.view.implicitHeight <= 1080, "stane na 1080: " + s.view.implicitHeight)
      gone(s)
    }
  }
}
