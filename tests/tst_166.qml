import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// Otok 1.66.0: kartica kad će limit nestati prije obnove (5 h i tjedni) i znak u velikom pregledu.
// Pravi Service, Island, IslandRow i Overview; podaci su izmišljeni, onakvi kakve šalje news.py.
Item {
  id: root
  width: 960
  height: 700

  function findByName(item, name) {
    if (!item) return null
    if (item.objectName === name) return item
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) {
      var found = findByName(kids[i], name)
      if (found) return found
    }
    return null
  }
  function findAllByName(item, name, out) {
    out = out || []
    if (!item) return out
    if (item.objectName === name) out.push(item)
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) findAllByName(kids[i], name, out)
    return out
  }
  function loadRealService() {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../src/Service.qml"), false)
    xhr.send()
    var src = Izvor.strict(xhr.responseText, "Service.qml").replace("Island { otok: root }", "Item {}").text
    var svc = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    if (!svc) throw new Error("Service.qml se ne može učitati (QML_XHR_ALLOW_FILE_READ=1)")
    svc.demo = true
    return svc
  }
  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1920, height: 1080 })
  function loadIsland(svc) {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../src/Island.qml"), false)
    xhr.send()
    testOtok = svc
    var src = Izvor.strict(xhr.responseText, "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
  }
  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: false } }

  // Što šalje news.py (Forecast.job i Forecast.say).
  function five(over) {
    return Object.assign({ key: "limit:claude:Session (5-hour)", provider: "claude", group: "Claude", short: "5h", rowLabel: "5 h", name: "Claude Max 5 h",
      title: "Claude Max 5 h: ostalo 38 %", text: "", kind: "limit", app: "news", critical: false, pct: 62, active: true, stale: false, resetsAt: 0, resets: "17:00",
      forecast: { at: 0, text: "15:40", outText: "15:40", resetText: "17:00", nowText: "14:10", frac: 0.58, tip: "Nestaje oko 15:40 · obnova 17:00" } }, over || {})
  }
  function week(over) {
    return Object.assign(five({ key: "limit:claude:Weekly (7-day)", short: "tj", rowLabel: "Tj.", name: "Claude Max tjedni", title: "Claude Max tjedni: ostalo 40 %", pct: 60, resets: "pon",
      forecast: { at: 0, text: "sub", outText: "sub", resetText: "pon 21:00", nowText: "čet", frac: 0.62, tip: "Nestaje oko sub · obnova pon 21:00" } }), over || {})
  }
  function text(item, name) { var t = findByName(item, name); return t ? String(t.text) : "?" }

  TestCase {
    name: "Otok166"
    when: windowShown

    function card(svc, job) {
      svc.queue([{ k: "limit", job: job }])
      tryVerify(function() { return !!svc.shown }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 }, 2000)
      wait(120)
      return island
    }

    function test_01_the_five_hour_card_says_now_when_it_runs_out_and_the_renewal() {
      var svc = loadRealService()
      var island = card(svc, five())
      compare(text(island, "rowTitle"), "Claude Max 5 h: ostalo 38 %")
      var bar = findByName(island, "forecastBar")
      verify(bar && bar.visible)
      compare(text(bar, "forecastNowLabel"), "sada")
      compare(text(bar, "forecastNow"), "14:10")
      compare(text(bar, "forecastOutLabel"), "nestaje oko")
      compare(text(bar, "forecastOut"), "15:40")
      compare(text(bar, "forecastResetLabel"), "obnova")
      compare(text(bar, "forecastReset"), "17:00")
      var track = findByName(bar, "forecastTrack"), mark = findByName(bar, "forecastMark")
      verify(track.width > 100)
      fuzzyCompare(mark.x + mark.width / 2, track.width * 0.58, 2)
      fuzzyCompare(findByName(bar, "forecastFill").width, track.width * 0.58, 2)
      var row = bar.parent.parent
      verify(bar.height > 40, "visina crte i natpisa: " + bar.height)
      verify(row.height >= bar.mapToItem(row, 0, bar.height).y, "natpisi ispod crte stanu u redak: " + row.height + " < " + bar.mapToItem(row, 0, bar.height).y)
      verify(!findAllByName(island, "rowLine").some(function(l) { return l.visible }), "ispod naslova nema praznog retka")
      island.destroy(); svc.destroy()
    }

    function test_02_the_weekly_card_names_days() {
      var svc = loadRealService()
      var island = card(svc, week())
      var bar = findByName(island, "forecastBar")
      verify(bar && bar.visible)
      compare(text(island, "rowTitle"), "Claude Max tjedni: ostalo 40 %")
      compare(text(bar, "forecastNow"), "čet")
      compare(text(bar, "forecastOut"), "sub")
      compare(text(bar, "forecastReset"), "pon 21:00")
      island.destroy(); svc.destroy()
    }

    function test_03_nothing_is_cut_off_even_when_the_mark_is_at_either_end() {
      var svc = loadRealService()
      ;[0, 0.02, 0.5, 0.98, 1].forEach(function(f) {
        var job = five({ key: "limit:x" + f })
        job.forecast = Object.assign({}, job.forecast, { frac: f })
        var island = card(svc, job)
        var bar = findByName(island, "forecastBar")
        ;["forecastNow", "forecastOut", "forecastReset"].forEach(function(n) {
          var t = findByName(bar, n), p = t.mapToItem(bar, 0, 0)
          verify(p.x >= -0.5 && p.x + t.width <= bar.width + 0.5, n + " stane u karticu za " + f + ": " + p.x + " " + t.width + " " + bar.width)
          verify(!t.truncated, n + " nije skraćen")
        })
        var o = findByName(bar, "forecastOut"), r = findByName(bar, "forecastReset")
        var o0 = o.mapToItem(bar, 0, 0).x, r0 = r.mapToItem(bar, 0, 0).x
        verify(o0 + o.width <= r0 + 0.5 || o.mapToItem(bar, 0, 0).y !== r.mapToItem(bar, 0, 0).y, "nestaje oko ne prekriva obnovu: " + f)
        island.destroy()
        svc.shown = null
        svc.buffer = []
        wait(30)
      })
      svc.destroy()
    }

    function test_04_a_card_without_a_forecast_is_as_before() {
      var svc = loadRealService()
      var j = five({ title: "Claude Max 5 h: ostalo 20 %", text: "Obnova za 1 h" })
      delete j.forecast
      var island = card(svc, j)
      verify(!findByName(island, "forecastBar") || !findByName(island, "forecastBar").visible)
      verify(findAllByName(island, "rowLine").some(function(l) { return l.visible && l.text === "Obnova za 1 h" }))
      island.destroy(); svc.destroy()
    }

    function test_05_do_not_disturb_keeps_the_card_back() {
      var svc = loadRealService()
      svc.hushed = true
      svc.queue([{ k: "limit", job: five() }])
      wait(900)
      verify(!svc.shown)
      verify(!!svc.pending.limit, "čeka kraj Ne ometaj")
      svc.destroy()
    }

    // 1.73.0: the overview draws the active Claude as a big card (LimitCard.qml) with a bar for Week and one for 5h, so the mark and the
    // words on the mouse are the bar's. The extra limit (Fable) is a word in the head of the card and has no forecast.
    function meters(view) { return findAllByName(view, "limitMeter").filter(function(m) { return m.visible }).sort(function(a, b) { return a.mapToItem(view, 0, 0).y - b.mapToItem(view, 0, 0).y }) }
    function test_06_the_overview_marks_the_bar_and_says_it_on_the_mouse() {
      var svc = loadRealService()
      var f = five().forecast, w = week().forecast
      svc.takeNews({ limits: [five({ pct: 62, forecast: f }), week({ forecast: w, pct: 63 }),
        { key: "limit:claude:Fable Weekly", provider: "claude", group: "Claude Fable", short: "tj", rowLabel: "Fable", pct: 10, active: true, stale: false, resets: "pon" }], prs: [], open: [], events: [] })
      var view = overviewComp.createObject(root, { otok: svc })
      wait(50)
      var bars = meters(view)
      compare(bars.length, 2, "Week i 5h; Fable nije traka")
      var marks = findAllByName(view, "meterRuns").filter(function(m) { return m.visible })
      compare(marks.length, 2, "samo trake s procjenom")
      compare(marks[0].text, "\u25B2")
      compare(bars[0].short, "5h")
      compare(bars[1].short, "tj")
      compare(bars[0].tipText, "Nestaje oko 15:40 · obnova 17:00")
      compare(bars[1].tipText, "Nestaje oko sub · obnova pon 21:00")
      var fable = findByName(view, "cardFable")
      verify(fable && fable.visible && fable.text.indexOf("Fable") === 0, "Fable je riječ u glavi kartice")
      verify(fable.text.indexOf("\u25B2") < 0 && fable.text.indexOf("Nestaje") < 0, "Fable nema procjenu")
      var tip = findByName(bars[0], "meterTip")
      verify(tip && !tip.visible, "riječi tek na miš")
      // postotak je i dalje tu
      compare(bars[0].shown, 38)
      compare(bars[0].pctText.replace(/\s/g, " "), "38 %")
      view.destroy(); svc.destroy()
    }

    function test_07_every_bar_fits_in_the_card_and_the_card_in_the_right_column() {
      var svc = loadRealService()
      svc.takeNews({ limits: [five(), week()], prs: [], open: [], events: [] })
      var view = overviewComp.createObject(root, { otok: svc })
      wait(50)
      var card = findByName(view, "limitCard"), area = findByName(view, "limitsArea")
      verify(card && area)
      var at = card.mapToItem(area, 0, 0).x
      verify(at >= -0.5 && at + card.width <= area.width + 0.5, "kartica stane u područje: " + at + " " + card.width + " " + area.width)
      meters(view).forEach(function(m) {
        var x = m.mapToItem(card, 0, 0).x
        verify(x >= -0.5 && x + m.width <= card.width + 0.5, "traka stane u karticu: " + x + " " + m.width + " " + card.width)
        var mark = findByName(m, "meterRuns"), time = findByName(m, "meterTime"), label = findByName(m, "meterLabel")
        verify(!mark.visible || mark.text !== "", "znak ima oblik")
        verify(label.x + label.width <= time.mapToItem(m, 0, 0).x + 0.5 || label.y + label.height <= time.y + 0.5, "natpis ne prekriva vrijeme")
      })
      compare(view.factsWidth, Style.space(470))
      view.destroy(); svc.destroy()
    }

    function test_08_the_mark_follows_the_mode_but_not_the_color() {
      var svc = loadRealService()
      svc.takeNews({ limits: [five()], prs: [], open: [], events: [] })
      svc.limitsMode = "used"
      var view = overviewComp.createObject(root, { otok: svc })
      wait(50)
      var bar = meters(view)[0]
      compare(bar.shown, 62)
      compare(bar.pctText.replace(/\s/g, " "), "62 %")
      verify(findByName(bar, "meterRuns").visible, "znak ostaje i u prikazu potrošeno")
      compare(String(bar.tone), String(svc.limitTint(bar.rest)), "boja je po ostatku, ne po prikazu")
      view.destroy(); svc.destroy()
    }
  }
}
