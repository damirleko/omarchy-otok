import QtQuick
import QtTest
import qs.Commons
import qs.Commons as Commons
import "../src"

// 1.95.0: the big limit card has two rows, the 5h above the week, each with its word, percent, time and a bar of its own.
// Uses the real LimitCard.qml, 202 wide as in the overview.
Item {
  id: root
  width: 400
  height: 300

  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function one(item, name) { return find(item, name)[0] || null }

  QtObject {
    id: mock
    property double now: Date.now()
    property bool limitsUsed: false
    function dim(p) { return Util.alpha(Commons.Color.popups.text, p) }
    function ink(c) { return c }
    function percent(n) { return n + " %" }
    function limitLeft(l) { return Math.max(0, 100 - l.pct) }
    function limitShown(l) { return limitsUsed ? l.pct : 100 - l.pct }
    function runsOut(l) { return !!l.forecast }
    function limitTint(left) { return left <= 5 ? Commons.Color.urgent : left <= 20 ? Commons.Color.warning : Commons.Color.accent }
  }
  Component { id: cardComp; LimitCard { width: 202; big: true } }

  readonly property double t0: Date.now() / 1000
  function five(o) { return Object.assign({ group: "Claude", short: "5h", rowLabel: "5 h", pct: 29, stale: false, resetsAt: t0 + 4350 }, o || {}) }
  function week(o) { return Object.assign({ group: "Claude", short: "tj", rowLabel: "Tj.", pct: 62, stale: false, resetsAt: t0 + 194430 }, o || {}) }

  TestCase {
    name: "Limiti195"
    when: windowShown

    function make(limits, opts) {
      var o = Object.assign({ name: "Claude Max", big: true }, opts || {})
      mock.limitsUsed = !!o.used
      var c = createTemporaryObject(cardComp, root, { otok: mock, big: o.big, group: { name: o.name, info: "", limits: limits } })
      wait(50)
      return c
    }
    // The shown rows of the card, from the top.
    function rows(c) { return find(c, "limitMeter").filter(function(m) { return m.visible }).sort(function(a, b) { return a.y - b.y }) }
    function topIn(item, c) { return item.mapToItem(c, 0, 0).y }
    function bottomIn(item, c) { return item.mapToItem(c, 0, item.height).y }
    function words(m) { return ["meterLabel", "meterPct", "meterLock", "meterTime", "meterRuns"].map(function(n) { return one(m, n) }).filter(function(i) { return i.visible }) }
    function track(m) { return one(m, "meterFill").parent }
    function spots(c) { return rows(c).map(function(m) { return [topIn(m, c), topIn(track(m), c), one(m, "meterLabel").y, one(m, "meterTime").y] }) }

    function test_the_5h_is_above_the_week_and_each_has_its_own_bar() {
      var c = make([week(), five()]), r = rows(c)
      compare(r.map(function(m) { return m.short }), ["5h", "tj"])
      compare(r.map(function(m) { return one(m, "meterLabel").text }), ["5h", "Week"])
      r.forEach(function(m) {
        var t = track(m)
        verify(t.visible && t.color.a > 0, "its own ground")
        compare(t.width, m.width)
        compare(one(m, "meterMark").visible, true, "the tick of the time")
        var time = one(m, "meterTime")
        compare(time.x + time.width, m.width, "the time at the right of the row")
        words(m).forEach(function(w) { verify(w.y + w.baselineOffset <= t.y || w.objectName === "meterPct", w.objectName + " stands above its bar") })
      })
      verify(bottomIn(track(r[0]), c) < topIn(track(r[1]), c), "two bars, one under the other")
      compare(String(one(r[0], "meterFill").color), String(Util.alpha(Commons.Color.popups.text, 0.92)), "the 5h is light")
      compare(String(one(r[1], "meterFill").color), String(Commons.Color.accent), "the week is accent")
    }
    // 1.101.0: one limit alone is drawn as the main one, in the middle of the card (not at the top with a gap under it).
    function test_one_limit_alone_stands_in_the_middle() {
      var both = spots(make([five(), week()])), alone = spots(make([week()]))
      compare(spots(make([five()])), alone, "the 5h alone as the week alone")
      verify(alone[0][1] > both[0][1] && alone[0][1] < both[1][1], "between the two rows: " + alone[0][1])
    }
    function test_a_long_word_is_cut_and_neither_moves_nor_covers_the_percent() {
      var x = one(rows(make([five(), week()]))[1], "meterPct").x
      var c = make([five(), week({ rowLabel: "Claude/GPT", pct: 0 })]), r = rows(c)
      compare(r.map(function(m) { return one(m, "meterPct").x }), [x, x], "one column of percents")
      var label = one(r[1], "meterLabel")
      compare(label.text, "Claude/GPT")
      verify(label.truncated, "cut with an ellipsis")
      verify(label.x + label.width <= x, "ends before the percent: " + (label.x + label.width) + " " + x)
      verify(!one(r[0], "meterLabel").truncated, "5h is whole")
      verify(!one(rows(make([week()]))[0], "meterLabel").truncated, "Week is whole")
    }
    function test_two_rows_fit_in_162_under_the_name_without_overlap() {
      var full = { pct: 0, forecast: { text: "sub 15:40", tip: "" } }
      ;[[five(), week()], [five(full), week(full)], [five({ pct: 100 }), week({ pct: 100 })]].forEach(function(limits) {
        var c = make(limits), r = rows(c), name = one(c, "cardName")
        compare(c.height, 162)
        compare(r.length, 2)
        words(r[0]).forEach(function(w) { verify(topIn(w, c) >= bottomIn(name, c), w.objectName + " under the name: " + topIn(w, c) + " " + bottomIn(name, c)) })
        var tick = one(r[0], "meterMark")
        var end = Math.max(bottomIn(track(r[0]), c), tick.visible ? bottomIn(tick, c) : 0)
        words(r[1]).forEach(function(w) { verify(topIn(w, c) >= end, w.objectName + " under the first bar and tick: " + topIn(w, c) + " " + end) })
        verify(bottomIn(track(r[1]), c) <= c.height - 6, "the second bar is inside")
        r.forEach(function(m) {
          var w = words(m).sort(function(a, b) { return a.x - b.x })
          for (var i = 1; i < w.length; i++) verify(w[i - 1].x + w[i - 1].width <= w[i].x, w[i - 1].objectName + " before " + w[i].objectName)
        })
      })
    }
    function test_a_used_up_limit_shows_a_lock_and_moves_nothing() {
      var before = spots(make([five(), week()]))
      var c = make([five({ pct: 100 }), week()]), r = rows(c)
      compare(spots(c), before)
      var lock = one(r[0], "meterLock"), digits = one(r[1], "meterPct")
      verify(lock.visible && !one(r[0], "meterPct").visible)
      compare(lock.x, digits.x, "in the column of the percents")
      compare(lock.y + lock.baselineOffset, one(r[0], "meterLabel").y + one(r[0], "meterLabel").baselineOffset, "on the line of the word")
      tryCompare(one(r[0], "meterFill"), "width", track(r[0]).width)
      compare(String(one(r[0], "meterFill").color), String(Commons.Color.urgent))
      compare(spots(make([five({ pct: 100 }), week({ pct: 100 })])), before, "both")
    }
    function test_left_and_used_and_zero_percent() {
      var left = rows(make([five({ pct: 0 }), week()]))
      compare(left.map(function(m) { return m.shown }), [100, 38])
      var used = rows(make([five({ pct: 0 }), week()], { used: true }))
      compare(used.map(function(m) { return m.short }), ["5h", "tj"])
      compare(used.map(function(m) { return m.shown }), [0, 62])
      verify(one(used[0], "meterPct").visible, "0 % is a number")
      compare(one(used[0], "meterFill").width, 0)
    }
    function test_paused_and_without_data_keep_the_rows_grey() {
      var before = rows(make([five(), week()])).map(function(m) { return [m.y, m.short] })
      compare(before.map(function(b) { return b[1] }), ["5h", "tj"])
      ;[{ paused: true }, { stale: true, pct: 0 }].forEach(function(o) {
        var c = make([five(o), week(o)]), r = rows(c)
        verify(c.muted && one(c, "cardPause").visible)
        compare(r.map(function(m) { return [m.y, m.short] }), before)
        r.forEach(function(m) {
          compare(String(one(m, "meterFill").color), String(Util.alpha(Commons.Color.popups.text, 0.28)))
          compare(one(m, "meterTime").text, "")
          compare(m.tipText, "Pauzirano")
        })
      })
    }
    function test_gemini_and_google_stay_a_sign_without_a_name() {
      ;["Gemini", "Google"].forEach(function(n) {
        var c = make([week({ group: n })], { name: n, big: false })
        compare(one(c, "miniName").text, "")
        verify(one(c, "miniMark").visible)
      })
    }
  }
}
