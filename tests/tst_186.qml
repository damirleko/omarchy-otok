import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.86.0: a click on the gauge of the limits chooses their view: cards, rows or rings.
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
      function setView(list, name) { if (list === "limits") limitsView = name; return name }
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
    name: "Limiti186"
    when: windowShown
    function init() { Style.reduceMotion = false }

    function open(props) { var s = setup(Object.assign({ limits: day() }, props || {})); wait(80); return s }
    function click(item) { verify(item); mouseClick(item, item.width / 2, item.height / 2); wait(260) }
    function gauge(s) { return findByName(s.view, "limitsHeadButton") }
    function opened(s) { var c = findByName(s.view, "limitsCapsule"); return c.visible && c.width > 40 }
    function pick(s, which) { click(findByName(s.view, "limitsView" + which + "Mouse")) }
    function cards(s) { return shown(s.view, "limitCard") }

    function test_01_a_click_on_the_gauge_opens_the_capsule_and_one_more_closes_it() {
      var s = open()
      verify(!opened(s))
      click(gauge(s))
      verify(opened(s))
      ;["Cards", "Rows", "Rings"].forEach(function(v) { verify(findByName(s.view, "limitsView" + v).visible, v) })
      compare(findByName(s.view, "limitsViewCards").current, true)
      click(gauge(s))
      verify(!opened(s))
      gone(s)
    }
    function test_02_each_button_changes_the_view_and_the_capsule_closes() {
      var s = open()
      click(gauge(s))
      pick(s, "Rows")
      compare(s.otok.limitsView, "rows")
      compare(cards(s).map(function(c) { return c.form }), ["row", "row", "row", "row"])
      compare(findByName(s.view, "limitsViewRows").current, true)
      verify(!opened(s), "the capsule closes after a choice (1.89.0)")
      click(gauge(s))
      pick(s, "Rings")
      compare(s.otok.limitsView, "rings")
      compare(cards(s).map(function(c) { return c.form }), ["ring", "ring", "ring", "ring"])
      click(gauge(s))
      pick(s, "Cards")
      compare(cards(s).map(function(c) { return c.form }), ["card", "card", "card", "card"])
      verify(!opened(s), "as the capsule of the lists")
      gone(s)
    }
    function test_03_a_row_has_the_week_the_five_hours_and_the_renewal() {
      var s = open({ limitsView: "rows" })
      var row = cards(s)[0]
      compare(findByName(row, "rowName").text, "Max")
      var m = shown(row, "limitMeter").sort(function(a, b) { return a.x - b.x })
      compare(m.map(function(x) { return x.shown }), [40, 79])
      compare(findByName(m[0], "meterLabel").text, "Week")
      compare(findByName(m[1], "meterLabel").text, "5h", "the 5h in a row says its name (1.90.0)")
      verify(findByName(m[1], "meterLabel").visible)
      verify(findByName(row, "rowTime").text.indexOf("2d 6h") >= 0, findByName(row, "rowTime").text)
      var names = cards(s).map(function(c) { return findByName(c, "rowName").text })
      compare(names, ["Max", "Pro", "Gemini", "Google"])
      compare(shown(cards(s)[3], "limitMeter").length, 1, "Google has a week only")
      gone(s)
    }
    function test_04_a_ring_shows_the_limit_of_the_small_card() {
      var s = open({ limitsView: "rings" })
      compare(cards(s).map(function(c) { return findByName(c, "limitRing").shown }), [40, 0, 23, 50])
      compare(cards(s).map(function(c) { return findByName(c, "ringName").text }), ["Max", "Pro", "Gemini", "Google"])
      var w = cards(s).map(function(c) { return c.width })
      compare(Math.max.apply(null, w), Math.min.apply(null, w), "all as big")
      gone(s)
    }
    function test_05_the_swap_works_in_every_view() {
      ;["cards", "rows", "rings"].forEach(function(v) {
        var s = open({ limitsView: v })
        function first() { var c = cards(s)[0]; return v === "rings" ? findByName(c, "limitRing").shown : shown(c, "limitMeter").map(function(m) { return m.shown }).sort() }
        var left = first()
        click(findByName(s.view, "limitsModeToggle"))
        compare(first(), v === "rings" ? 60 : [21, 60], v)
        verify(String(first()) !== String(left), v)
        gone(s)
      })
    }
    function test_06_the_part_is_as_high_in_every_view() {
      ;[1, 4, 6].forEach(function(n) {
        var limits = n === 1 ? [five("max", "Claude Max", true), week("max", "Claude Max", true)] : many(n - 4)
        var s = open({ limits: limits })
        var part = findByName(s.view, "limitsPart"), height = part.implicitHeight
        ;["rows", "rings", "cards"].forEach(function(v) {
          s.otok.limitsView = v; wait(60)
          compare(part.implicitHeight, height, n + " " + v)
          compare(findByName(s.view, "limitsArea").height, 162)
          var area = findByName(s.view, "limitsArea")
          cards(s).forEach(function(c) {
            var p = c.mapToItem(area, 0, 0)
            verify(p.x >= 0 && p.x + c.width <= area.width + 0.5 && p.y >= 0 && p.y + c.height <= 162.5, n + " " + v + " inside")
          })
          compare(cards(s).length, Math.min(n, 4), "the same accounts in every view")
        })
        gone(s)
      })
    }
    function test_07_without_an_active_claude_six_rows_fit_and_scroll_only_when_lower() {
      var s = open({ limitsView: "rows", limits: [0, 1, 2, 3, 4, 5].map(function(i) { return other("Codex" + i, "tj", 10) }) })
      compare(cards(s).length, 6)
      var list = findByName(s.view, "limitRowsFlick")
      verify(list.contentHeight <= list.height + 0.5 && !list.interactive && !list.clip, "šest redaka stane u 162")
      findByName(s.view, "limitsArea").height = 104; wait(60)
      verify(list.contentHeight > list.height && list.interactive && list.clip)
      gone(s)
    }
    function test_08_the_capsule_closes_with_the_overview() {
      var s = open()
      click(gauge(s)); verify(opened(s))
      s.view.live = true; wait(60); s.view.live = false; wait(300)
      verify(!opened(s))
      gone(s)
    }
    function test_08b_one_capsule_at_a_time_and_none_without_limits() {
      var s = open()
      s.view.limitsPick = true; s.view.listPick = true
      compare(s.view.limitsPick, false, "the list closes the limits")
      s.view.limitsPick = true
      compare(s.view.listPick, false, "the limits close the list")
      s.otok.limits = []
      compare(s.view.limitsPick, false, "no limits, no capsule")
      gone(s)
    }
    function test_09_the_view_is_kept_in_prefs() {
      var svc = loadRealService(), f = prefsOf(svc)
      f._content = '{"prsView":"rows"}'; f.loaded()
      compare(svc.limitsView, "cards")
      compare(svc.setView("limits", "rings"), "rings")
      compare(JSON.parse(f.text()).limitsView, "rings")
      compare(svc.prsView, "rows"); compare(svc.linearView, "rows")
      svc.setView("limits", "cards")
      compare(JSON.parse(f.text()).limitsView, undefined, "the default is not written")
      svc.destroy()
      ;[["rows", "rows"], ["rings", "rings"], ["board", "cards"], [3, "cards"]].forEach(function(c) {
        var two = loadRealService(), g = prefsOf(two)
        g._content = JSON.stringify({ limitsView: c[0] }); g.loaded()
        compare(two.limitsView, c[1])
        two.destroy()
      })
    }
  }
}
