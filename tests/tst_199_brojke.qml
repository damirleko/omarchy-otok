import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.99.0: a percent of a limit that changes while the overview is open turns over (only the digit that changed, about
// 0.4 s) and its bar lights up shortly. Nothing moves on the first show, on another view or account, when the number
// only now arrives, or with animations off; at rest the number is where and as big as before.
// Uses the real LimitCard.qml, 202 wide as in the overview; the last tests the real Service under the real Overview.
Item {
  id: root
  width: 400
  height: 300

  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function one(item, name) { return find(item, name)[0] || null }

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() { return Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml")) }
  function accounts(max, pro, active) {
    function l(id, name, short, pct) { return { provider: "claude", accountId: id, account: name, group: "Claude", name: "Claude " + short, short: short, rowLabel: short === "5h" ? "5 h" : "Tj.", pct: pct, active: id === active, stale: false, resetsAt: t0 + 4350 } }
    return [l("max", "Max", "5h", max), l("max", "Max", "tj", 40), l("pro", "Pro", "5h", pro), l("pro", "Pro", "tj", 20)]
  }
  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: true } }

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
  function limit(short, pct, o) { return Object.assign({ accountId: "max", group: "Claude", name: "Claude " + short, short: short, rowLabel: short === "5h" ? "5 h" : "Tj.", pct: pct, stale: false, resetsAt: t0 + 4350 }, o || {}) }
  function group(five, week, o) { return { name: "Claude Max", info: "", limits: (five === null ? [] : [limit("5h", five, o)]).concat([limit("tj", week, o)]) } }

  TestCase {
    name: "Brojke199"
    when: windowShown

    function init() { Style.reduceMotion = false; mock.limitsUsed = false }

    function make(five, week, o, props) {
      var c = createTemporaryObject(cardComp, root, Object.assign({ otok: mock, group: root.group(five, week, o) }, props || {}))
      wait(30)
      return c
    }
    function rows(c) { return find(c, "limitMeter").filter(function(m) { return m.visible }).sort(function(a, b) { return a.y - b.y }) }
    function number(m) { return one(m, "meterNumber") }
    function turning(m) { var r = one(m, "digitRoll"); return !!r && r.visible }
    function slots(m) { return find(one(m, "digitRoll"), "digitSlot").sort(function(a, b) { return a.index - b.index }) }  // from the units
    function still(c, what) {
      rows(c).forEach(function(m) {
        verify(!turning(m), what + ": nothing turns in " + m.short)
        compare(number(m).opacity, 1, what + ": the number itself is drawn")
        compare(one(m, "meterGlow").visible, false, what + ": no light")
      })
    }
    function measures(m) {
      var f = one(m, "meterPct"), n = number(m), p = one(m, "meterSign")
      return [f.x, f.y, f.width, f.height, n.width, n.height, n.baselineOffset, p.x, p.y]
    }

    function test_01_only_the_digit_that_changed_turns() {
      var c = make(62, 40)  // 38 % and 60 % left
      c.group = root.group(59, 40)  // 41 %
      var five = rows(c)[0], week = rows(c)[1]
      verify(turning(five), "the 5h turns")
      compare(slots(five).map(function(s) { return [s.from, s.to, s.changed] }), [["8", "1", true], ["3", "4", true]])
      verify(!turning(week), "the week did not change")
      verify(one(five, "meterGlow").visible || (wait(100), one(five, "meterGlow").visible), "its bar lights up")
      verify(!one(week, "meterGlow").visible)
      wait(600)
      still(c, "after it")
      compare(number(five).text, "41")
      c.group = root.group(58, 40)  // 42 %: the tens stay
      compare(slots(five).map(function(s) { return s.changed }), [true, false])
      wait(100)
      var kept = slots(five)[1]
      compare(find(kept, "digitOld")[0].visible, false)
      compare(find(kept, "digitNew")[0].y, 0, "the unchanged one does not move")
      verify(find(slots(five)[0], "digitNew")[0].y !== 0, "the changed one does")
    }
    function test_13_a_digit_on_its_way_never_reaches_the_bar() {
      var c = make(62, 40), m = rows(c)[0]
      c.group = root.group(59, 40)
      var r = one(m, "digitRoll"), track = one(m, "meterFill").parent
      verify(r.clip)
      verify(r.mapToItem(m, 0, r.height).y <= track.y, "over the bar: " + r.mapToItem(m, 0, r.height).y + " / " + track.y)
      var n = number(m)
      verify(r.y < n.baselineOffset && r.y + r.height >= n.baselineOffset, "it holds the digits")
    }
    function test_02_nothing_moves_on_the_first_show() {
      var c = make(62, 40)
      still(c, "first show")
    }
    function test_03_a_number_that_only_now_arrives_does_not_turn() {
      var c = make(null, 40)
      c.group = { name: "Claude Max", info: "", limits: [] }
      wait(30)
      c.group = root.group(62, 40)
      still(c, "from nothing")
    }
    function test_04_another_account_and_used_instead_of_left_do_not_turn() {
      var c = make(62, 40)
      c.group = root.group(30, 10, { accountId: "pro" })
      still(c, "another account")
      mock.limitsUsed = true
      still(c, "used instead of left")
    }
    function test_05_another_view_does_not_turn() {
      var c = make(62, 40)
      c.form = "row"
      wait(30)
      still(c, "rows")
      c.form = "ring"
      c.group = root.group(30, 10)
      wait(30)
      c.form = "card"
      wait(30)
      still(c, "cards again")
      compare(number(rows(c)[0]).text, "70")
    }
    function test_06_reduced_motion() {
      Style.reduceMotion = true
      var c = make(62, 40)
      c.group = root.group(59, 41)
      still(c, "reduced")
      compare(number(rows(c)[0]).text, "41")
    }
    function test_07_more_or_fewer_digits_glide_without_a_jump() {
      // 9 to 10, 99 to 100, and 100 to 0 (a paused limit is never locked, so its 0 is a number).
      var cases = [[91, 90, "10", false], [1, 0, "100", false], [0, 100, "0", true]]
      for (var i = 0; i < cases.length; i++) {
        var k = cases[i], o = { stale: k[3] }
        var c = make(k[0], 40, o), m = rows(c)[0], sign = one(m, "meterSign"), from = sign.x
        c.group = root.group(k[1], 40, o)
        var rest = make(k[1], 40, o), to = one(rows(rest)[0], "meterSign").x
        c.group = root.group(k[0], 40, o); wait(600)
        c.group = root.group(k[1], 40, o)
        verify(Math.abs(sign.x - from) < 1, k[2] + ": the sign starts where it was, " + sign.x + " / " + from)
        var seen = []
        for (var t = 0; t < 6; t++) { wait(30); seen.push(sign.x) }
        verify(seen.some(function(x) { return x > Math.min(from, to) + 0.5 && x < Math.max(from, to) - 0.5 }), k[2] + ": it glides: " + seen)
        wait(400)
        compare(number(m).text, k[2])
        compare(measures(m), measures(rows(rest)[0]), k[2] + ": at rest as a fresh one")
        still(c, k[2])
      }
    }
    function test_08_at_rest_after_a_turn_the_measures_are_those_of_a_fresh_card() {
      var c = make(62, 40), fresh = make(59, 40)
      c.group = root.group(59, 40)
      wait(600)
      compare(measures(rows(c)[0]), measures(rows(fresh)[0]))
    }
    function test_09_a_new_value_in_the_middle_ends_on_the_last_one() {
      var c = make(62, 40), m = rows(c)[0]
      c.group = root.group(59, 40)
      wait(120)
      c.group = root.group(59, 40)  // the same again: it goes on
      verify(turning(m))
      c.group = root.group(55, 40)
      compare(slots(m)[0].to, "5")
      compare(slots(m)[0].from, "1")
      wait(600)
      compare(number(m).text, "45")
      still(c, "after it")
    }
    function test_10_closed_in_the_middle_it_stands_on_the_value() {
      var c = make(62, 40), m = rows(c)[0]
      c.group = root.group(59, 40)
      wait(100)
      c.onScreen = false
      still(c, "closed")
      compare(number(m).text, "41")
      c.group = root.group(30, 40)
      still(c, "a change while closed")
      c.onScreen = true
      still(c, "opened again")
    }
    function test_11_a_lock_does_not_turn() {
      var c = make(99, 40), m = rows(c)[0]
      c.group = root.group(100, 40)
      still(c, "to a lock")
      c.group = root.group(0, 40)
      still(c, "out of a lock")
    }
    function test_12_a_row_turns_too_and_has_no_bar_to_light() {
      var c = make(62, 40, null, { form: "row", height: 30 })
      c.group = root.group(59, 40)
      var five = rows(c).filter(function(x) { return x.short === "5h" })[0]
      verify(turning(five))
      verify(!one(five, "meterGlow").visible || !one(five, "meterGlow").parent.visible)
      wait(600)
      still(c, "row")
    }
    // Through the real Service and Overview: a new reading must not make the accounts anew, else nothing of them turns.
    function real(view) {
      var s = root.service()
      s.demo = true
      s.limitsView = view
      s.takeNews({ limits: root.accounts(38, 30, "max") })
      var v = createTemporaryObject(overviewComp, root, { otok: s, rows: [] })
      wait(150)
      return { s: s, v: v }
    }
    function tiles(x) { return find(x.v, "limitCard").filter(function(c) { return c.visible }) }
    function tileOf(x, id) { return tiles(x).filter(function(c) { return c.limits.length && c.limits[0].accountId === id })[0] }
    function fiveOf(tile) { return find(tile, "limitMeter").filter(function(m) { return m.visible && m.short === "5h" })[0] }
    function gone(x) { x.v.destroy(); x.s.destroy() }

    function test_14_real_rows_the_other_account_turns() {
      var x = real("rows")
      var tile = tileOf(x, "pro"), five = fiveOf(tile)
      verify(five)
      x.s.takeNews({ limits: root.accounts(38, 55, "max") })
      compare(tileOf(x, "pro"), tile, "the same row")
      compare(fiveOf(tile), five)
      compare(five.turning, true)
      compare(number(five).text, "45")
      gone(x)
    }
    function test_15_real_cards_and_rings_keep_their_tiles() {
      ;["cards", "rings"].forEach(function(view) {
        var x = real(view)
        var big = tileOf(x, "max"), small = tileOf(x, "pro")
        verify(big && small, view)
        x.s.takeNews({ limits: root.accounts(41, 55, "max") })
        compare(tileOf(x, "max"), big, view + ": the active one")
        compare(tileOf(x, "pro"), small, view + ": the other one")
        compare(tiles(x).length, 2, view)
        if (view === "cards") compare(fiveOf(big).turning, true, "the big card turns")
        gone(x)
      })
    }
    function test_16_real_another_active_account_does_not_turn() {
      ;["cards", "rows", "rings"].forEach(function(view) {
        var x = real(view)
        x.s.takeNews({ limits: root.accounts(38, 30, "pro") })
        compare(tiles(x).length, 2, view)
        compare(tiles(x)[0].limits[0].accountId, "pro", view + ": the active one first")
        tiles(x).forEach(function(t) { find(t, "limitMeter").forEach(function(m) { compare(m.turning, false, view + " " + m.short) }) })
        gone(x)
      })
    }
  }
}
