import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"

// 1.101.0: the limit cards after they grew in 1.100.0. The big card's 5h is the main one (a big percent over a thick bar), the week
// under it is smaller; an account with one limit has that one as the main, in the middle of the card. The small cards have a
// bigger ring, sign, name and time. Nothing goes over an edge or over a neighbour in any state. Uses the real LimitCard.qml.
Item {
  id: root
  width: 400
  height: 300

  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function one(item, name) { return find(item, name)[0] || null }

  readonly property double t0: Date.now() / 1000
  function limit(short, pct, o) { return Object.assign({ accountId: "max", group: "Claude", name: "Claude " + short, short: short, rowLabel: short === "5h" ? "5 h" : "Tj.", pct: pct, stale: false, resetsAt: t0 + 9420 }, o || {}) }
  function five(pct, o) { return limit("5h", pct === undefined ? 88 : pct, o) }
  function week(pct, o) { return limit("tj", pct === undefined ? 89 : pct, Object.assign({ resetsAt: t0 + 5 * 86400 + 3 * 3600 + 60 }, o || {})) }
  function fable() { return limit("tj", 37, { group: "Claude Fable", rowLabel: "Fable" }) }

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

  TestCase {
    name: "Limiti1101"
    when: windowShown

    function init() { Style.reduceMotion = true; mock.limitsUsed = false }

    function make(limits, o) {
      var c = createTemporaryObject(cardComp, root, Object.assign({ otok: mock, group: { name: "Claude Max", info: "", limits: limits } }, o || {}))
      wait(30)
      return c
    }
    function rows(c) { return find(c, "limitMeter").filter(function(m) { return m.visible }).sort(function(a, b) { return a.y - b.y }) }
    function track(m) { return one(m, "meterFill").parent }
    function box(i, c) { var p = i.mapToItem(c, 0, 0); return { x: p.x, y: p.y, r: p.x + i.width, b: p.y + i.height } }
    // The line of digits is taller than the digits: what is seen of a text of numbers is from its cap height to its baseline.
    function ink(t, c) {
      var p = t.mapToItem(c, 0, t.baselineOffset)
      return { x: p.x, y: p.y - t.font.pixelSize * 0.74, r: p.x + t.width, b: p.y + (/[A-Z a-z]/.test(t.text) ? t.font.pixelSize * 0.22 : 1) }
    }
    function pieces(m, c) {
      var out = []
      ;["meterLabel", "meterNumber", "meterSign", "meterLock", "meterTime", "meterRuns"].forEach(function(n) {
        var i = one(m, n)
        if (i && i.visible && i.text !== "" && (n !== "meterSign" && n !== "meterNumber" || one(m, "meterPct").visible)) out.push(Object.assign({ n: m.short + " " + n }, ink(i, c)))
      })
      var t = one(m, "meterTime")
      var tick = one(m, "meterMark")
      out.push(Object.assign({ n: m.short + " bar" }, box(track(m), c)))
      if (tick.visible) out.push(Object.assign({ n: m.short + " tick" }, box(tick, c)))
      return out
    }
    // Nothing outside the card, nothing over anything else (the tick stands on its bar).
    function fits(c, what) {
      var all = []
      ;["cardName", "cardPause", "cardFable"].forEach(function(n) { var i = one(c, n); if (i && i.visible) all.push(Object.assign({ n: n }, ink(i, c))) })
      rows(c).forEach(function(m) { all = all.concat(pieces(m, c)) })
      all.forEach(function(a) {
        verify(a.x >= 6 && a.r <= c.width - 6 && a.y >= 4 && a.b <= c.height - 6, what + ": " + a.n + " inside " + JSON.stringify(a))
      })
      for (var i = 0; i < all.length; i++) for (var j = i + 1; j < all.length; j++) {
        var a = all[i], b = all[j]
        if (/(bar|tick)$/.test(a.n) && /(bar|tick)$/.test(b.n) && a.n.split(" ")[0] === b.n.split(" ")[0]) continue
        verify(a.r <= b.x + 0.5 || b.r <= a.x + 0.5 || a.b <= b.y + 0.5 || b.b <= a.y + 0.5, what + ": " + a.n + " over " + b.n + " " + JSON.stringify(a) + " " + JSON.stringify(b))
      }
    }

    function test_01_the_5h_is_the_main_one() {
      var c = make([five(), week()]), r = rows(c)
      compare(c.height, 162)
      compare(r.map(function(m) { return m.short }), ["5h", "tj"])
      compare(one(r[0], "meterNumber").font.pixelSize, 44)
      compare(one(r[1], "meterNumber").font.pixelSize, 16)
      compare(track(r[0]).height, 10)
      compare(track(r[1]).height, 5)
      compare(one(r[0], "meterMark").height, 16)
      compare(one(r[1], "meterMark").height, 11)
      compare(box(track(r[0]), c).b, 102)
      compare(box(track(r[1]), c).b, 149)
      compare(one(r[0], "meterPct").x, one(r[1], "meterPct").x, "one column of percents")
      fits(c, "two limits")
    }
    function test_02_one_limit_alone_is_the_main_one_in_the_middle() {
      ;[[week()], [five()]].forEach(function(limits) {
        var c = make(limits), r = rows(c), what = r[0].short + " alone"
        compare(r.length, 1)
        compare(one(r[0], "meterNumber").font.pixelSize, 44, what)
        compare(track(r[0]).height, 10, what)
        var name = ink(one(c, "cardName"), c), digits = ink(one(r[0], "meterNumber"), c), bar = box(track(r[0]), c)
        var above = digits.y - name.b, below = c.height - bar.b
        verify(above >= 12 && below >= 12, what + ": room " + above + " " + below)
        verify(Math.abs(above - below) <= 14, what + ": in the middle " + above + " " + below)
        fits(c, what)
      })
    }
    function test_03_nothing_goes_over_an_edge_or_a_neighbour_in_any_state() {
      var forecast = { forecast: { text: "sub 15:40", tip: "" } }
      var states = {
        "100 %": [five(0), week(0)],
        "forecast": [five(88, forecast), week(89, forecast)],
        "100 % with forecast": [five(0, forecast), week(0, forecast)],
        "lock": [five(100), week(100)],
        "Fable": [five(0), week(0), fable()],
        "paused": [five(0, { paused: true }), week(0, { paused: true })],
        "paused with Fable": [five(0, { paused: true }), week(0, { paused: true }), fable()],
        "stale": [five(0, { stale: true }), week(0, { stale: true })],
        "long weekly name": [five(0), week(0, { rowLabel: "Claude/GPT" })],
        "long time": [five(0, { resetsAt: t0 + 23 * 3600 + 59 * 60 + 30 }), week(0, { resetsAt: t0 + 6 * 86400 + 23 * 3600 + 60 })],
        "word of the service": [five(0, { resetsAt: 0, resets: "sutra u 15:40" }), week(0)]
      }
      Object.keys(states).forEach(function(k) {
        var both = states[k]
        fits(make(both), k)
        fits(make(both.filter(function(l) { return l.short === "5h" || l.group === "Claude Fable" })), k + ", 5h alone")
        fits(make(both.filter(function(l) { return l.short === "tj" })), k + ", week alone")
      })
    }
    function test_04_100_percent_gets_smaller_only_where_it_would_not_fit() {
      var c = make([five(0), week(0)]), m = rows(c)[0], size = one(m, "meterNumber").font.pixelSize
      verify(size < 44 && size >= 24, "100 % beside the time: " + size)
      var bare = make([five(0, { resetsAt: 0 }), week()])
      compare(one(rows(bare)[0], "meterNumber").font.pixelSize, 44, "with no time there is room")
      compare(one(rows(make([five(0), week()], { group: { name: "Claude Max", info: "", limits: [five(1), week()] } }))[0], "meterNumber").font.pixelSize, 44, "99 %")
      compare(box(track(m), c).b, 102, "the bar stays where it was")
    }
    // The glyph of a lock fills its whole size, so it is smaller than the digits to stand as high as they do.
    function test_04b_the_lock_is_as_high_as_the_digits() {
      var r = rows(make([five(100), week(100)]))
      compare(one(r[0], "meterLock").font.pixelSize, 32)
      compare(one(r[1], "meterLock").font.pixelSize, 16)
    }
    // The same card object gets one limit and two again: the size is that of a fresh card (a method of FontMetrics is not watched).
    function test_04c_a_card_that_gets_other_limits_sizes_like_a_fresh_one() {
      var states = [[five(0), week(0)], [week(0)], [five(0), week(0)], [five(0)], [five(0, { paused: true }), week(0, { paused: true })]]
      var c = make(states[0])
      for (var i = 1; i < states.length; i++) {
        c.group = { name: "Claude Max", info: "", limits: states[i] }
        wait(30)
        var fresh = rows(make(states[i]))
        rows(c).forEach(function(m, k) {
          var what = "state " + i + " " + m.short
          compare(one(m, "meterNumber").font.pixelSize, one(fresh[k], "meterNumber").font.pixelSize, what)
          var f = one(m, "meterPct"), t = one(m, "meterTime")
          if (t.text !== "") verify(f.x + f.width <= t.x, what + ": beside the time " + (f.x + f.width) + " " + t.x)
        })
        fits(c, "state " + i)
      }
    }
    // While "99" turns to "100" (and back) the number that goes keeps its own size, on the line of the words, and whole.
    function test_04d_the_old_number_turns_away_at_its_own_size() {
      Style.reduceMotion = false
      var c = make([five(1), week()]), m = rows(c)[0], n = one(m, "meterNumber")
      ;[[0, "99", "100"], [1, "100", "99"]].forEach(function(k) {
        var was = n.font.pixelSize, baseline = n.mapToItem(c, 0, n.baselineOffset).y
        c.group = { name: "Claude Max", info: "", limits: [five(k[0]), week()] }
        wait(1)
        var what = k[1] + " to " + k[2], old = find(m, "digitOld").filter(function(d) { return d.visible && d.text !== "" })
        verify(n.font.pixelSize !== was, what + ": the size changes")
        compare(old.length, k[1].length, what)
        var roll = one(m, "digitRoll")
        old.forEach(function(d) {
          compare(d.font.pixelSize, was, what + ": the old size")
          verify(Math.abs(d.mapToItem(c, 0, d.baselineOffset).y + m.turn * roll.height - baseline) < 1.5, what + ": on the line")
        })
        verify(roll.height >= Math.max(was, n.font.pixelSize) * 0.7, what + ": not clipped " + roll.height)
        var xs = old.map(function(d) { return d.mapToItem(c, 0, 0).x }).sort(function(a, b) { return a - b })
        for (var i = 1; i < xs.length; i++) verify(xs[i] - xs[i - 1] >= was * 0.6 - 1, what + ": side by side " + xs)
        wait(600)
      })
    }
    function test_05_a_small_card_is_bigger_and_nothing_overlaps() {
      var c = createTemporaryObject(cardComp, root, { otok: mock, big: false, width: 218, group: { name: "Claude Pro", info: "", limits: [five(64), week(64)] } })
      wait(30)
      var ring = one(c, "limitRing"), mark = one(c, "miniMark"), name = one(c, "miniName"), time = one(c, "miniTime")
      compare(c.height, 50)
      compare(ring.size, 40)  // the ring drawn is 36 across
      compare(one(ring, "limitRingPct").font.pixelSize, 13)
      compare(mark.width, 20); compare(mark.height, 20)
      compare(name.font.pixelSize, 14)
      compare(time.font.pixelSize, 13)
      var r = box(ring, c), k = box(mark, c), n = box(name, c), t = box(time, c)
      verify(r.x >= 0 && r.y >= 0 && r.b <= c.height, "the ring inside")
      verify(r.r <= k.x && k.r <= n.x && n.r <= t.x && t.r <= c.width, "one after another")
      compare(name.text, "Pro"); verify(!name.truncated)
    }
    function test_06_a_row_keeps_its_small_numbers() {
      var c = createTemporaryObject(cardComp, root, { otok: mock, big: true, form: "row", width: 420, height: 36, group: { name: "Claude Max", info: "", limits: [five(0), week(0)] } })
      wait(30)
      find(c, "limitMeter").forEach(function(m) { compare(one(m, "meterNumber").font.pixelSize, 13) })
    }
  }
}
