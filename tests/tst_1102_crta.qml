import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.102.0: koliko kartica još stoji. Miš stvarno zaustavlja vrijeme, a crta uz rub kartice se prazni.
// Pravi Service, Island i IslandRow; lažan samo Quickshell (tests/mock_qs). Trajanja su skraćena.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  readonly property string pr: "https://github.com/karlocicko/horvind-admin/pull/"

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shownOf(item, name) { return find(item, name).filter(function(t) { return t.visible }) }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    s.at = "DP-1"
    s.holdMs.pr = 2500
    s.holdMs.linear = 2500
    return s
  }
  function island(svc) {
    testOtok = svc
    var i = Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
    i.backingWindowVisible = true
    return i
  }
  function karlo(kind, n) {
    return { key: "karlo:" + kind + ":" + root.pr + n, app: "news", kind: kind, url: root.pr + n, title: "Karlo: " + kind + " #" + n, text: "Naslov PR-a " + n, critical: false, number: n, repo: "horvind-admin",
      adds: 6, dels: 1, files: 2, author: "karlocicko", avatar: "", made: Date.now() - 60000, since: 0 }
  }
  function ljob(n) {
    return { key: "linear:H-" + n, app: "news", kind: "linearnew", ident: "H-" + n, number: n, title: "Zadatak " + n, url: "https://linear.app/horvind/issue/H-" + n + "/z",
      priority: 2, state: "unstarted", stateName: "Todo", team: "H", author: "Ana Babić", initials: "AB", avatar: "", text: "", made: Date.now() - 60000 - n, critical: false, since: 0 }
  }
  function news(s, jobs, kind) { s.takeNews({ events: jobs.map(function(j) { return { k: kind || "pr", job: j } }), trail: [] }) }

  TestCase {
    name: "Crta1102"
    when: windowShown
    property var s: null
    property var isl: null

    function init() { Style.reduceMotion = false; Commons.Color.background = "#08090A"; s = root.service(); isl = null }
    function cleanup() { if (isl) isl.destroy(); s.destroy(); s = null; wait(10) }

    // The card is up and whole, without an island.
    function up(jobs, kind) {
      if (!isl) isl = root.island(s)
      root.news(s, jobs || [root.karlo("karlomerged", 1)], kind)
      tryVerify(function() { return !!s.shown }, 2000)
      s.cardWhole()
    }
    // Waits until the card goes and tells how long it stood since `from`.
    function gone(from) { tryVerify(function() { return !s.shown }, 8000); return Date.now() - from }

    function test_full_until_whole_then_drains_and_ends_empty() {
      root.news(s, [root.karlo("karlomerged", 1)])
      tryVerify(function() { return !!s.shown }, 2000)
      wait(300)
      compare(s.cardLeft, 1, "dok se otvara puna je")
      isl = root.island(s)
      s.cardWhole()
      var last = s.cardLeft, steps = 0
      for (var i = 0; i < 12; i++) {
        wait(50)
        verify(s.cardLeft <= last, "nikad ne naraste")
        if (s.cardLeft < last) steps++
        last = s.cardLeft
      }
      verify(steps >= 8 && s.cardLeft < 0.8 && s.cardLeft > 0.4, "prazni se linearno: " + s.cardLeft)
      tryVerify(function() { return !s.shown }, 4000)
      compare(s.cardLeft, 0, "prazna kad se počne zatvarati")
    }
    function test_mouse_stops_the_time_and_the_card_stands_that_much_longer() {
      var from = Date.now()
      up()
      var shownAt = s.since
      wait(400)
      s.hovered = true
      var held = s.cardLeft
      wait(1500)
      compare(s.cardLeft, held, "pod mišem stoji")
      verify(!!s.shown)
      s.hovered = false
      var stood = gone(shownAt)
      verify(stood > 3800 && stood < 4400, "2,5 s i 1,5 s pod mišem: " + stood)
    }
    function test_two_passes_add_up() {
      up()
      var shownAt = s.since
      for (var i = 0; i < 2; i++) { wait(300); s.hovered = true; wait(700); s.hovered = false }
      var stood = gone(shownAt)
      verify(stood > 3700 && stood < 4300, "2,5 s i dvaput 0,7 s: " + stood)
    }
    function test_at_least_a_second_is_left_and_the_rest_of_the_line_takes_it() {
      up()
      wait(2200)
      s.hovered = true
      var held = s.cardLeft
      verify(held > 0.02 && held < 0.25, "malo je ostalo: " + held)
      wait(300)
      s.hovered = false
      var left = Date.now()
      wait(500)
      verify(!!s.shown)
      fuzzyCompare(s.cardLeft, held / 2, held * 0.3)
      var stood = gone(left)
      verify(stood > 850 && stood < 1300, "još 1 s: " + stood)
      compare(s.cardLeft, 0)
    }
    function test_a_card_of_several_and_a_failed_pull_request_stand_under_the_mouse_too() {
      var cases = [[root.karlo("karlomerged", 1), root.karlo("karloopen", 2)],
        [{ key: "prfail:x", app: "news", kind: "prfail", url: "https://github.com/damir/otok/pull/9", title: "PR #9", text: "x", critical: false, since: 0 }]]
      for (var i = 0; i < cases.length; i++) {
        s.holdMs.pr = 1500
        up(cases[i])
        var shownAt = s.since, hold = s.hold
        wait(300)
        s.hovered = true
        wait(1000)
        s.hovered = false
        var stood = gone(shownAt)
        verify(stood > hold + 800 && stood < hold + 1400, i + ": " + hold + " i 1 s pod mišem: " + stood)
      }
    }
    // Every other card goes as before: under the mouse its time runs on, and after it at least 1 s is left.
    function other(k, job) {
      s.holdMs[k] = 3500
      s.open(k, [job])
      var shownAt = s.since, hold = s.hold
      wait(300)
      s.hovered = true
      wait(2000)
      s.hovered = false
      var stood = gone(shownAt)
      verify(stood > hold - 100 && stood < hold + 300, k + " kao na mainu (" + hold + "): " + stood)
    }
    function test_a_limit_card_goes_as_before_under_the_mouse() { other("limit", { key: "limit:a", app: "news", kind: "limit", title: "Limit", text: "x", critical: false, since: 0 }) }
    function question() { return { key: "q", kind: "need", app: "amp", name: "Amp", avatar: "", text: "x", where: "w", ask: "Može?", to: "", options: [], notes: [], best: -1, said: "", since: Date.now(), pids: [] } }
    function test_a_question_goes_as_before_under_the_mouse() {
      var q = question()
      s.wait = [q]
      other("alert", q)
    }
    function test_a_notification_goes_as_before_and_the_question_behind_it_does_not_wait_longer() {
      var q = question()
      s.holdMs.note = 3500
      s.open("note", [{ key: "n", app: "Chromium", kind: "note", title: "N", text: "x", critical: false, since: 0, notes: [{ at: Date.now(), expire: 0, app: "Chromium", summary: "N", body: "x", id: 1, urgency: 1, actions: [], hints: {} }] }])
      var shownAt = s.since, hold = s.hold
      s.take({ events: [{ k: "alert", job: q }], wait: [q], active: [] })
      wait(300)
      s.hovered = true
      wait(2000)
      s.hovered = false
      tryVerify(function() { return !!s.shown && s.shown.k === "alert" }, 8000)
      var stood = s.since - shownAt
      verify(stood > hold - 100 && stood < hold + 300, "kao na mainu (" + hold + "): " + stood)
    }
    function test_reduce_motion_keeps_the_line_full_but_stops_the_time() {
      Style.reduceMotion = true
      up()
      var shownAt = s.since
      wait(400)
      compare(s.cardLeft, 1)
      s.hovered = true
      wait(800)
      s.hovered = false
      var stood = gone(shownAt)
      verify(stood > 3100 && stood < 3700, String(stood))
      compare(s.cardLeft, 1)
    }
    function test_the_pill_holds_the_card_it_cannot_replace() {
      up([root.ljob(1)], "linear")
      var shownAt = s.since
      wait(300)
      s.look({ id: "linear", job: null }, "DP-1")
      verify(s.held, "na piluli nema ničega za otvoriti")
      compare(s.shown.k, "linear")
      wait(1000)
      s.unlook()
      var stood = gone(shownAt)
      verify(stood > 3300 && stood < 3900, String(stood))
    }
    function test_single_card_has_the_line_and_it_shrinks_over_its_track() {
      isl = root.island(s)
      root.news(s, [root.karlo("karlomerged", 1)])
      tryVerify(function() { return !!s.shown && s.cardIsWhole }, 4000, "otok javi da je kartica cijela")
      var line = root.shownOf(isl, "rowResultLine")[0], track = root.shownOf(isl, "rowResultTrack")[0]
      verify(!!line && !!track)
      wait(600)
      verify(line.width < track.width * 0.9 && line.width > 0, line.width + " od " + track.width)
      fuzzyCompare(line.width, track.width * s.cardLeft, 0.5)
      fuzzyCompare(track.color.a, 0.22, 0.01)
      compare(line.x, track.x, "prazni se zdesna")
    }
    function test_cards_of_several_have_no_line_of_time() {
      isl = root.island(s)
      root.news(s, [root.karlo("karlomerged", 1), root.karlo("karloopen", 2)])
      tryVerify(function() { return !!s.shown && s.cardIsWhole }, 4000)
      wait(100)
      compare(root.shownOf(isl, "rowResultLine").length, 0)
      compare(root.shownOf(isl, "rowResultTrack").length, 0)
    }

    // Under the card, inside it (sketch 1.102-izvedba/crta-uklapanje.png).
    function test_the_line_is_inside_the_card() {
      isl = root.island(s)
      root.news(s, [root.karlo("karlomerged", 1)])
      tryVerify(function() { return !!s.shown && s.cardIsWhole }, 4000)
      wait(500)
      var line = root.shownOf(isl, "rowResultLine")[0], track = root.shownOf(isl, "rowResultTrack")[0]
      var box = track.parent
      compare(track.x, Style.space(24))
      compare(track.width, box.width - 2 * Style.space(24))
      compare(track.y + track.height, box.height - Style.space(4))
      compare(track.height, Style.space(3))
      compare(track.radius, track.height / 2)
      compare(line.x, track.x)
      compare(line.y, track.y)
      compare(line.height, track.height)
      compare(line.radius, line.height / 2)
      fuzzyCompare(line.width, Math.max(line.height, track.width * s.cardLeft), 0.5)
    }
    function test_the_full_part_is_at_least_a_dot_and_nothing_at_zero() {
      isl = root.island(s)
      root.news(s, [root.karlo("karlomerged", 1)])
      tryVerify(function() { return !!s.shown && s.cardIsWhole }, 4000)
      s.hovered = true
      var line = root.shownOf(isl, "rowResultLine")[0]
      s.cardLeft = 0.001
      compare(line.width, line.height)
      s.cardLeft = 0
      compare(line.width, 0)
      s.cardLeft = 1
      compare(line.width, root.shownOf(isl, "rowResultTrack")[0].width)
    }
    function test_one_linear_event_has_the_same_line() {
      isl = root.island(s)
      root.news(s, [root.ljob(1)], "linear")
      tryVerify(function() { return !!s.shown && s.cardIsWhole }, 4000)
      var track = root.shownOf(isl, "rowResultTrack")[0]
      compare(track.x, Style.space(24))
      compare(track.radius, track.height / 2)
      wait(500)
      verify(root.shownOf(isl, "rowResultLine")[0].width < track.width)
    }
    function test_the_line_of_a_list_of_karlo_is_inside_too_and_in_round_parts() {
      isl = root.island(s)
      root.news(s, [root.karlo("karlomerged", 1), root.karlo("karloopen", 2), root.karlo("karloopen", 3)])
      tryVerify(function() { return !!s.shown && s.cardIsWhole }, 4000)
      wait(200)
      var bar = root.shownOf(isl, "karloLine").filter(function(i) { return i.text === undefined })[0]
      var box = bar.parent
      compare(bar.x, Style.space(24))
      compare(bar.width, box.width - 2 * Style.space(24))
      compare(bar.y + bar.height, box.height - Style.space(4))
      compare(bar.height, Style.space(3))
      var parts = bar.children.filter(function(c) { return c.radius !== undefined })
      compare(parts.length, 2)
      parts.forEach(function(p) { compare(p.radius, p.height / 2) })
      fuzzyCompare(parts[1].x - parts[0].x - parts[0].width, Style.space(2), 0.01)
      fuzzyCompare(parts[1].x + parts[1].width, bar.width, 0.5)
    }
    // Nothing is measured 30 times a second on a card that has no line.
    function test_a_card_without_the_line_is_not_measured() {
      isl = root.island(s)
      root.news(s, [root.karlo("karlomerged", 1), root.karlo("karloopen", 2)])
      tryVerify(function() { return !!s.shown && s.cardIsWhole }, 4000)
      wait(500)
      compare(s.cardLeft, 1)
    }
  }
}
