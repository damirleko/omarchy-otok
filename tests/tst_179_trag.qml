import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.79.0 (cjelina C): trag uz sat. Pravi Service, Island, TrailCard, PillEnd i BarWidget; lažan samo Quickshell (tests/mock_qs).
// Trag drži news.py (trail.json); ovdje se provjerava što Service piše njemu (stdin) i što pokazuje od onoga što news.py pošalje.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var fakeBar: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  readonly property string avatarFile: Qt.resolvedUrl("karlo-avatar.png").toString().replace("file://", "")  // JPEG po sadržaju, ime je .png
  readonly property string pr: "https://github.com/karlocicko/horvind-admin/pull/"

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shownOf(item, name) { return find(item, name).filter(function(t) { return t.visible }) }
  // Pravi Service kao u traci (ne demo): news.py je "pokrenut", pa se vidi što mu se piše.
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.at = "DP-1"
    var n = s.data.find(function(o) { return o && o.command && String(o.command[o.command.length - 1]).endsWith("news.py") })
    n.running = true
    s.demo = false
    return { s: s, news: n }
  }
  function island(svc) {
    testOtok = svc
    return Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
  }
  function bar(svc) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "DP-1"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/BarWidget.qml"))
  }
  function sent(x) { return x.news.writes.filter(function(w) { return w.indexOf("trail ") === 0 }) }
  function ev(j) { return { k: "pr", job: j } }
  // The line that tells news.py that one row was looked at: the row (id) and which event of it (kind, made).
  function seenLine(r) { return "trail seen " + r.id + " " + r.kind + " " + (r.made || 0) + "\n" }
  function seenSent(x) { return sent(x).filter(function(w) { return w.indexOf("trail seen") === 0 }) }
  function karlo(kind, n, over) {
    return Object.assign({ key: "karlo:" + kind + ":" + root.pr + n, app: "news", kind: kind, url: root.pr + n, title: "Karlo: " + kind + " #" + n, text: "Naslov PR-a " + n,
      critical: false, number: n, repo: "horvind-admin", adds: 6, dels: 1, files: 2, author: "karlocicko", avatar: root.avatarFile, made: Date.now() - 60000, since: 0 }, over || {})
  }
  function mainJob(kind, n) {
    return { key: kind + ":damir/otok", app: "news", kind: kind, url: "https://github.com/damir/otok/pull/" + n, title: "#" + n + " u mainu", text: "x", critical: kind === "mainfail",
      number: n, repo: "otok", since: Date.now() - 60000, made: Date.now() - 90000 }
  }
  function conf(n) { return { key: "prconf:https://github.com/damir/otok/pull/" + n, app: "news", kind: "prconf", url: "https://github.com/damir/otok/pull/" + n, title: "PR #" + n, text: "Sukob", critical: false, since: Date.now() - 60000 } }
  // Redak traga kako ga šalje news.py.
  function trow(kind, n, over) {
    var own = kind === "prconf" || kind === "mainok" || kind === "mainfail"
    var repo = own ? "otok" : "horvind-admin"
    return Object.assign({ id: (own ? "damir/otok" : "karlocicko/horvind-admin") + "#" + n, kind: kind, number: n, repo: repo, url: (own ? "https://github.com/damir/otok/pull/" : root.pr) + n, title: "t" + n, text: "Naslov PR-a " + n,
      adds: 6, dels: 1, files: 2, author: own ? "" : "karlocicko", avatar: own ? "" : root.avatarFile, made: Date.now() - 12 * 60000, at: Date.now() - 12 * 60000 }, over || {})
  }
  function feed(x, rows) { x.s.takeNews({ events: [], trail: rows }) }
  function idle() { return { idle: true, rhythm: "", rhythmTone: "transparent", checks: "", second: null, more: 0 } }

  TestCase {
    name: "TragPunjenje179"
    when: windowShown
    function init() { Style.reduceMotion = false; Commons.Color.background = "#08090A"; Quickshell.execLog = [] }
    function cleanup() { Quickshell.execLog = [] }

    function test_01_each_kind_of_the_trail_is_written_down_when_it_arrives_and_the_others_are_not() {
      var x = service()
      var yes = [karlo("karloopen", 1), karlo("karlomerged", 2), karlo("karloapproved", 3), karlo("karlochanges", 4), karlo("karloclosed", 5), conf(6), mainJob("mainok", 7), mainJob("mainfail", 8)]
      var no = [{ key: "prfail:x", app: "news", kind: "prfail", url: "https://github.com/damir/otok/pull/9", title: "PR #9", text: "x", critical: true, since: 0 },
        { key: "prnew:x", app: "news", kind: "prnew", url: "https://github.com/damir/otok/pull/10", title: "PR #10", text: "x", critical: false, since: 0, made: Date.now() },
        { key: "prdone:x", app: "news", kind: "prdone", url: "https://github.com/damir/otok/pull/11", title: "PR #11", text: "x", critical: false, since: 0 }]
      x.s.takeNews({ events: yes.concat(no).map(ev), trail: [] })
      var w = sent(x)
      compare(w.length, 8)
      for (var i = 0; i < 8; i++) {
        verify(w[i].indexOf("trail add ") === 0 && w[i].charAt(w[i].length - 1) === "\n", "jedan redak")
        compare(JSON.parse(w[i].slice(10)), yes[i])
        compare(w[i].slice(0, -1).indexOf("\n"), -1)
      }
      x.s.destroy()
    }
    function test_02_what_is_not_a_pull_request_event_or_has_no_pr_is_not_written() {
      var x = service()
      x.s.takeNews({ events: [{ k: "limit", job: { key: "l", kind: "limit", url: "x", critical: false } }, { k: "pr", job: { key: "k", kind: "karloopen", url: "https://evil.example/x", title: "t", text: "t" } }], trail: [] })
      compare(sent(x), [])
      x.s.destroy()
    }
    function test_03_the_demo_writes_nothing() {
      var x = service()
      x.s.demo = true
      x.s.takeNews({ events: [ev(karlo("karloopen", 1))], trail: [] })
      x.s.trailSeen(karlo("karloopen", 1)); x.s.trailAll()
      compare(sent(x), [])
      x.s.destroy()
    }
    function test_04_the_card_that_goes_without_a_click_leaves_the_event_in_the_trail_and_it_is_not_counted_twice() {
      var x = service(), isl = island(x.s)
      var e = karlo("karlomerged", 613)
      x.s.takeNews({ events: [ev(e)], trail: [] })
      feed(x, [trow("karlomerged", 613)])           // news.py kaže: u tragu je
      compare(x.s.trail.length, 1)
      compare(x.s.trailRows.length, 0, "dok čeka karticu ne broji se")
      wait(900)
      verify(x.s.shown && x.s.shown.k === "pr")
      compare(x.s.trailRows.length, 0, "dok je na kartici ne broji se")
      x.s.close()
      compare(x.s.trailRows.length, 1, "kartica je otišla bez klika: slika uz sat")
      compare(sent(x).length, 1, "bez ičeg novog za news.py")
      isl.destroy(); x.s.destroy()
    }
    function test_05_a_replaced_card_and_one_covered_by_a_list_lose_nothing() {
      var x = service(), isl = island(x.s)
      x.s.takeNews({ events: [ev(karlo("karlomerged", 613))], trail: [] }); feed(x, [trow("karlomerged", 613)])
      wait(900)
      x.s.openFor("list", "DP-1", false)      // Damir otvori popis preko kartice
      compare(x.s.shown.k, "list")
      compare(x.s.trailRows.length, 1)
      x.s.takeNews({ events: [ev(karlo("karloopen", 614))], trail: [] }); feed(x, [trow("karloopen", 614), trow("karlomerged", 613)])
      x.s.shown = null                         // zamijenjena drugom
      compare(x.s.trail.map(function(r) { return r.id }), ["karlocicko/horvind-admin#614", "karlocicko/horvind-admin#613"])
      compare(sent(x).filter(function(w) { return w.indexOf("trail seen") === 0 }), [], "ništa nije pogledano")
      isl.destroy(); x.s.destroy()
    }
    function test_06_a_click_on_one_of_three_takes_only_that_one_and_the_others_stay() {
      var x = service(), isl = island(x.s)
      var evs = [karlo("karlomerged", 613), karlo("karlomerged", 611, { made: Date.now() - 120000 }), karlo("karloopen", 614, { made: Date.now() - 180000 })]
      x.s.takeNews({ events: evs.map(ev), trail: [] })
      feed(x, [trow("karlomerged", 613, { made: evs[0].made }), trow("karlomerged", 611, { made: evs[1].made }), trow("karloopen", 614, { made: evs[2].made })])
      wait(900)
      var picks = shownOf(isl, "karloPick").sort(function(a, b) { return a.y - b.y })
      compare(picks.length, 3)
      mouseClick(picks[1])
      compare(seenSent(x), ["trail seen karlocicko/horvind-admin#611 karlomerged " + evs[1].made + "\n"])
      compare(x.s.trail.map(function(r) { return r.id }), ["karlocicko/horvind-admin#613", "karlocicko/horvind-admin#614"])
      compare(Quickshell.execLog.length, 1)
      x.s.close()
      compare(x.s.trailRows.length, 2, "ostali iz iste kartice su u tragu")
      isl.destroy(); x.s.destroy()
    }
    function test_07_a_click_also_takes_an_older_row_of_the_same_pull_request_whatever_its_kind() {
      var x = service()
      var row = trow("karloapproved", 592), e = karlo("karlomerged", 592)
      feed(x, [row])
      x.s.openJob(e)
      compare(x.s.trail.length, 0)
      compare(sent(x), [seenLine({ id: "karlocicko/horvind-admin#592", kind: "karlomerged", made: e.made }), seenLine(row)])
      // conflict has no number or repo: they come from the address
      feed(x, [trow("prconf", 7, { made: 0 })])
      x.s.openJob(conf(7))
      compare(sent(x)[2], "trail seen damir/otok#7 prconf 0\n")
      x.s.destroy()
    }
    function test_08_the_mouse_over_the_card_is_not_looking_at_it() {
      var x = service(), isl = island(x.s)
      x.s.takeNews({ events: [ev(karlo("karlomerged", 613))], trail: [] }); feed(x, [trow("karlomerged", 613)])
      wait(900)
      x.s.hovered = true
      wait(300)
      x.s.hovered = false
      x.s.close()
      compare(sent(x).filter(function(w) { return w.indexOf("trail seen") === 0 }), [])
      compare(x.s.trailRows.length, 1)
      isl.destroy(); x.s.destroy()
    }
    function test_09_do_not_disturb_and_an_old_event_wait_in_the_trail_and_are_shown_as_a_picture() {
      var x = service(), isl = island(x.s)
      x.s.hushed = true
      x.s.takeNews({ events: [ev(karlo("karlomerged", 613)), ev(karlo("karloopen", 614, { made: Date.now() - 3 * 3600000 })), ev(mainJob("mainok", 530)), ev(conf(7))], trail: [] })
      feed(x, [trow("karlomerged", 613), trow("karloopen", 614), trow("mainok", 530), trow("prconf", 7)])
      wait(900)
      verify(!x.s.shown, "Ne ometaj: nema kartice")
      compare(sent(x).length, 4, "sve je upisano odmah")
      compare(x.s.trailRows.length, 4, "uz sat se vidi dok čeka")
      x.s.hushed = false
      wait(900)
      verify(x.s.shown, "kartica dolazi")
      compare(x.s.shown.jobs.some(function(j) { return j.number === 614 }), false, "starije od 1 h ne iskače")
      compare(x.s.trailRows.map(function(r) { return r.number }), [614], "samo ono što nije na kartici")
      x.s.close()
      compare(x.s.trailRows.length, 4)
      isl.destroy(); x.s.destroy()
    }
    function test_10_an_old_new_pull_request_does_not_go_to_the_trail() {
      var x = service()
      x.s.takeNews({ events: [ev({ key: "prnew:x", app: "news", kind: "prnew", url: "https://github.com/damir/otok/pull/9", title: "PR #9", text: "x", critical: false, made: Date.now() - 2 * 3600000, since: 0 })], trail: [] })
      compare(sent(x), [])
      x.s.destroy()
    }
    function test_11_a_restart_of_the_bar_keeps_what_was_on_the_trail_and_what_was_waiting_for_news_py() {
      var x = service()
      x.news.running = false                   // news.py se ponovno pokreće
      var old = trow("karlomerged", 611), five = karlo("karloopen", 5)
      feed(x, [old])
      x.s.takeNews({ events: [ev(karlo("karlomerged", 613))], trail: [old] })
      x.s.trailSeen(five)
      x.s.trailAll()
      compare(sent(x), [], "ništa se ne gubi, ali ni ne piše mrtvom procesu")
      compare(x.s.unsentTrail.length, 3)
      x.news.running = true; x.news.started()
      var w = sent(x)
      compare(w.length, 3)
      compare([w[0].slice(0, 10), w[1], w[2]], ["trail add ", "trail seen karlocicko/horvind-admin#5 karloopen " + five.made + "\n", seenLine(old)], "istim redom")
      compare(x.s.unsentTrail.length, 0)
      x.s.destroy()
      // nova traka: trag je u news.py, događaja nema; kartica se ne pojavljuje a slika da
      var y = service()
      y.s.takeNews({ events: [], trail: [trow("karlomerged", 613), trow("mainfail", 530)] })
      compare(y.s.trailRows.length, 2)
      verify(!y.s.shown)
      compare(sent(y), [], "ne upisuje se ponovno")
      y.s.destroy()
    }
    function test_12_the_same_pull_request_twice_is_one_row_but_both_are_told_to_news_py() {
      var x = service()
      x.s.takeNews({ events: [ev(karlo("karloapproved", 592))], trail: [] })
      x.s.takeNews({ events: [ev(karlo("karlomerged", 592))], trail: [trow("karlomerged", 592)] })
      compare(sent(x).length, 2, "news.py drži jedan redak po PR-u")
      compare(x.s.trail.length, 1)
      x.s.destroy()
    }
    function test_13_a_line_without_a_trail_or_with_a_bad_one_changes_nothing() {
      var x = service()
      feed(x, [trow("karlomerged", 613)])
      x.s.takeNews({ events: [] })
      compare(x.s.trail.length, 1, "bez traga")
      x.s.takeNews({ events: [], trail: "nije niz" })
      x.s.takeNews({ events: [], trail: null })
      x.s.takeNews({ events: [], trail: { rows: [] } })
      compare(x.s.trail.length, 1)
      x.s.takeNews({ events: [], trail: [null, 5, "x", { id: 7, kind: "karloopen" }, { id: "x/a#1", kind: "prfail" }, trow("karloopen", 614)] })
      compare(x.s.trail.map(function(r) { return r.id }), ["karlocicko/horvind-admin#614"], "samo redovi koje trag prima")
      x.s.takeNews({ events: [], trail: [] })
      compare(x.s.trail.length, 0)
      x.s.destroy()
    }
    function test_14_a_stale_line_does_not_bring_back_what_was_just_taken_away() {
      var x = service()
      var r613 = trow("karlomerged", 613), r614 = trow("karloopen", 614)
      feed(x, [r613, r614])
      x.s.trailSeen(r613)
      feed(x, [r613, r614])  // redak koji je news.py ispisao prije naredbe
      compare(x.s.trail.map(function(r) { return r.id }), ["karlocicko/horvind-admin#614"])
      feed(x, [r614])                              // sad je i news.py makao
      compare(x.s.trailGone, {}, "oznaka je skinuta")
      x.s.takeNews({ events: [ev(karlo("karlomerged", 613))], trail: [trow("karlomerged", 613), trow("karloopen", 614)] })  // novi događaj istog PR-a
      compare(x.s.trail.length, 2, "novi događaj istog PR-a se vidi")
      x.s.destroy()
    }
    function test_16_a_click_on_an_older_event_does_not_take_a_newer_one_of_the_same_pull_request_that_waits() {
      var x = service(), isl = island(x.s)
      var e1 = karlo("karloapproved", 700, { made: Date.now() - 120000 }), e2 = karlo("karlomerged", 700, { made: Date.now() - 60000 })
      x.s.takeNews({ events: [ev(e1)], trail: [] }); feed(x, [trow("karloapproved", 700, { made: e1.made })])
      wait(900)
      verify(x.s.shown && x.s.shown.k === "pr", "kartica starijeg događaja")
      x.s.takeNews({ events: [ev(e2)], trail: [trow("karlomerged", 700, { made: e2.made })] })   // stigao dok je ta kartica pokazana: čeka
      x.s.openJob(e1)
      compare(x.s.trail.map(function(r) { return r.kind }), ["karlomerged"], "novijeg nije vidio")
      compare(seenSent(x).filter(function(w) { return w.indexOf(" karlomerged ") >= 0 }), [], "ni news.py ne dobiva da ga je vidio")
      wait(900)
      verify(x.s.shown && x.s.shown.k === "pr" && x.s.shown.jobs[0].kind === "karlomerged", "njegova kartica još dolazi")
      isl.destroy(); x.s.destroy()
    }
    function test_17_a_row_that_was_waiting_and_he_took_away_does_not_come_back_as_a_card() {
      var x = service(), isl = island(x.s)
      x.s.hushed = true
      var e = karlo("karlomerged", 701), f = karlo("karloopen", 702, { made: Date.now() - 50000 }), g = karlo("karloclosed", 703, { made: Date.now() - 40000 })
      var rows = [trow("karloclosed", 703, { made: g.made }), trow("karloopen", 702, { made: f.made }), trow("karlomerged", 701, { made: e.made })]
      x.s.takeNews({ events: [ev(e), ev(f), ev(g)], trail: [] }); feed(x, rows)
      wait(900)
      verify(!x.s.shown)
      compare(x.s.trailRows.length, 3, "dok čeka vidi se kao redak")
      x.s.trailSeen(rows[2])      // x ili klik na redak
      compare(x.s.trailRows.map(function(r) { return r.number }), [703, 702])
      x.s.trailAll()              // Sve pogledano
      compare(x.s.trail.length, 0)
      x.s.hushed = false
      wait(900)
      verify(!x.s.shown, "nijedna od njih ne iskače: " + (x.s.shown ? JSON.stringify(x.s.shown.jobs.map(function(j) { return j.number })) : ""))
      isl.destroy(); x.s.destroy()
    }
    function test_18_something_that_was_not_on_the_list_stays_after_all_seen_and_its_card_comes() {
      var x = service(), isl = island(x.s)
      var r = trow("karlomerged", 613)
      feed(x, [r])
      x.s.toggleTrail("DP-1", false)
      wait(900)
      compare(x.s.shown.k, "trail")
      var late = karlo("karloapproved", 700)
      x.s.takeNews({ events: [ev(late)], trail: [r] })            // written down, but news.py has not said so yet: not on the list
      x.s.trailAll()
      compare(sent(x).filter(function(w) { return w === "trail all\n" }), [], "ne prazni cijeli trag")
      compare(seenSent(x), [seenLine(r)])
      wait(900)
      verify(x.s.shown && x.s.shown.k === "pr" && x.s.shown.jobs[0].number === 700, "njegova kartica dolazi")
      isl.destroy(); x.s.destroy()
    }
    function test_19_the_owner_is_part_of_the_id_and_a_row_that_news_py_brings_back_is_not_hidden() {
      var x = service()
      var mine = "https://github.com/damirleko/horvind-admin/pull/12", his = root.pr + 12
      compare(x.s.trailId({ kind: "prconf", url: mine }), "damirleko/horvind-admin#12")
      compare(x.s.trailId({ kind: "karloapproved", url: his, number: 12, repo: "horvind-admin" }), "karlocicko/horvind-admin#12")
      compare(x.s.trailId({ kind: "mainfail", url: "https://github.com/damir/otok/actions/runs/1/job/2", number: 5, repo: "otok" }), "damir/otok#5")
      compare(x.s.trailId({ kind: "karloopen", url: "https://evil.example/karlocicko/horvind-admin/pull/12" }), "")
      var conflict = trow("prconf", 7, { id: "karlocicko/horvind-admin#7", url: root.pr + 7, repo: "horvind-admin" })
      feed(x, [conflict])
      x.s.trailSeen(trow("karloopen", 8))            // another row: nothing is hidden by it
      feed(x, [trow("karloapproved", 7)])           // the conflict mended itself: news.py brings the approval back under the same id
      compare(x.s.trail.map(function(r) { return r.kind }), ["karloapproved"])
      compare(x.s.trailRows.length, 1, "it is shown, not hidden")
      x.s.destroy()
    }
    function test_15_the_trail_keeps_the_last_twenty() {
      var x = service(), rows = []
      for (var i = 0; i < 25; i++) rows.push(trow("karloopen", 100 + i))
      feed(x, rows)
      compare(x.s.trail.length, 20)
      x.s.destroy()
    }
  }

  TestCase {
    name: "TragKartica179"
    when: windowShown
    function init() { Style.reduceMotion = false; Commons.Color.background = "#08090A"; Quickshell.execLog = [] }
    function open(rows) {
      var x = service(), isl = island(x.s)
      feed(x, rows)
      x.s.toggleTrail("DP-1", false)
      wait(900)
      x.isl = isl
      return x
    }
    function done(x) { x.isl.destroy(); x.s.destroy() }
    function one(x, name) { var r = shownOf(x.isl, name); compare(r.length, 1, name); return r[0] }

    function test_01_the_picture_opens_the_card_and_the_next_click_closes_it_and_it_is_opened_by_hand() {
      var x = open([trow("karlomerged", 613)])
      compare(x.s.shown.k, "trail")
      verify(x.s.browsing, "kao ostale koje Damir otvori rukom")
      compare(x.s.hold, 12000)
      verify(!x.s.soft)
      x.s.toggleTrail("DP-1", false)
      verify(!x.s.shown, "ponovni klik zatvara")
      done(x)
    }
    function test_02_with_an_empty_trail_nothing_opens() {
      var x = service()
      x.s.toggleTrail("DP-1", false)
      verify(!x.s.shown)
      x.s.destroy()
    }
    function test_03_all_of_them_karlos_the_head_has_his_picture_and_no_second_line() {
      var x = open([trow("karlomerged", 613), trow("karloopen", 614), trow("karloapproved", 615)])
      compare(one(x, "trailTitle").text, "Karlo: 3 događaja")
      compare(shownOf(x.isl, "trailSub").length, 0)
      tryVerify(function() { return one(x, "karloPhoto").status === Image.Ready }, 1000)
      done(x)
    }
    function test_04_mixed_the_head_is_github_and_says_whose_with_the_right_plural() {
      var cases = [
        [[trow("karlomerged", 613), trow("karloopen", 614), trow("prconf", 7)], "GitHub: 3 događaja", "2 Karlova, 1 tvoj"],
        [[trow("karlomerged", 613), trow("prconf", 7)], "GitHub: 2 događaja", "1 Karlov, 1 tvoj"],
        [[trow("prconf", 7), trow("mainok", 8)], "GitHub: 2 događaja", "2 tvoja"],
        [[trow("prconf", 7)], "GitHub: 1 događaj", "1 tvoj"],
        [[trow("karloopen", 1), trow("karloopen", 2), trow("karloopen", 3), trow("karloopen", 4), trow("karloopen", 5), trow("prconf", 7)], "GitHub: 6 događaja", "5 Karlovih, 1 tvoj"],
        [[trow("karloopen", 1), trow("prconf", 7), trow("prconf", 8), trow("prconf", 9), trow("prconf", 10), trow("prconf", 11)], "GitHub: 6 događaja", "1 Karlov, 5 tvojih"]
      ]
      cases.forEach(function(c) {
        var x = open(c[0])
        compare(one(x, "trailTitle").text, c[1])
        compare(one(x, "trailSub").text, c[2])
        compare(shownOf(x.isl, "karloPhoto").length, 0, "znak GitHuba, ne Karlova slika")
        compare(shownOf(x.isl, "karloSign").length, 1)
        done(x)
      })
      var y = open([trow("karloopen", 1)]); compare(one(y, "trailTitle").text, "Karlo: 1 događaj"); done(y)
      var z = open((function() { var r = []; for (var i = 0; i < 12; i++) r.push(trow("karloopen", i + 1)); return r })()); compare(one(z, "trailTitle").text, "Karlo: 12 događaja"); done(z)
    }
    function test_05_a_row_has_the_sign_the_number_the_title_and_how_long_ago_in_one_unit() {
      var now = Date.now()
      var x = open([trow("karlomerged", 613, { made: now - 12 * 60000 }), trow("karloapproved", 592, { made: now - 40 * 60000 }), trow("mainfail", 530, { made: now - 2 * 3600000 - 5 * 60000 }),
        trow("karloclosed", 400, { made: now - 3 * 86400000 }), trow("prconf", 7, { made: now - 9 * 86400000, at: now - 5 * 60000 })])
      compare(shownOf(x.isl, "trailNumber").map(function(t) { return t.text }), ["#613", "#592", "#530", "#400", "#7"])
      compare(shownOf(x.isl, "trailTime").map(function(t) { return t.text }), ["12 min", "40 min", "2 h", "3 d", "5 min"], "sukob računa od `at`, ne od `made`")
      compare(shownOf(x.isl, "trailText")[0].text, "Naslov PR-a 613")
      var signs = shownOf(x.isl, "trailKind")
      compare(signs.length, 5)
      verify(String(signs[0].color) !== String(signs[1].color), "boja po vrsti")
      compare(String(signs[2].color), String(x.s.kindTone("mainfail")))
      done(x)
    }
    function test_06_mixed_and_long_titles_stay_in_their_row() {
      var x = open([trow("karlomerged", 613, { text: "Allow ChatGPT and Claude crawlers to read the whole documentation of the project without a limit and without any end" }),
        trow("karloopen", 5, { text: "Č" }), trow("mainok", 8, { text: "" , title: "samo naslov" }), trow("prconf", 7, { text: "Sukob" })])
      var card = one(x, "trailList")
      shownOf(x.isl, "trailText").forEach(function(t) {
        var p = t.mapToItem(card, 0, 0)
        verify(p.x + t.width <= card.width, "unutar retka: " + t.text)
      })
      compare(shownOf(x.isl, "trailText")[2].text, "samo naslov")
      var rows = shownOf(x.isl, "trailRow")
      compare(rows.length, 4)
      rows.forEach(function(r) { compare(r.height, 36) })
      done(x)
    }
    function test_07_one_three_nine_and_twenty_rows_up_to_eight_in_view_and_the_rest_under_the_wheel() {
      [1, 3, 9, 20].forEach(function(n) {
        var rows = []
        for (var i = 0; i < n; i++) rows.push(trow("karloopen", 100 + i))
        var x = open(rows)
        var list = one(x, "trailList")
        compare(list.height, Math.min(n, 8) * 36, n + " redaka")
        compare(list.contentHeight, n * 36)
        compare(shownOf(x.isl, "trailTrack").length, n > 8 ? 1 : 0, "traka samo kad ima više")
        compare(x.isl.rows.length, 0)
        done(x)
      })
    }
    function test_08_the_wheel_scrolls_the_list_with_a_mouse_area_that_takes_no_button() {
      var rows = []
      for (var i = 0; i < 12; i++) rows.push(trow("karloopen", 100 + i))
      var x = open(rows)
      var list = one(x, "trailList"), wheel = one(x, "trailWheel")
      compare(wheel.acceptedButtons, Qt.NoButton)
      compare(list.contentY, 0)
      mouseWheel(wheel, wheel.width / 2, wheel.height / 2, 0, -120)
      verify(list.contentY > 0, "kotačić pomiče: " + list.contentY)
      mouseWheel(wheel, wheel.width / 2, wheel.height / 2, 0, -12000)
      compare(list.contentY, list.farthest, "do kraja i ne dalje")
      mouseWheel(wheel, wheel.width / 2, wheel.height / 2, 0, 12000)
      compare(list.contentY, 0)
      done(x)
    }
    function test_09_a_click_on_a_row_opens_its_pull_request_and_takes_it_the_card_stays_for_the_rest() {
      var x = open([trow("karlomerged", 613), trow("karloopen", 614), trow("prconf", 7)])
      var rows = shownOf(x.isl, "trailRow"), rows614 = x.s.trail[1]
      mouseClick(find(rows[1], "trailOpen")[0])
      compare(Quickshell.execLog.map(function(a) { return a.join(" ") }), ["xdg-open " + root.pr + "614"])
      compare(x.s.trail.map(function(r) { return r.id }), ["karlocicko/horvind-admin#613", "damir/otok#7"])
      compare(seenSent(x), [seenLine(rows614)])
      verify(x.s.shown && x.s.shown.k === "trail", "kartica ostaje")
      compare(shownOf(x.isl, "trailRow").length, 2)
      done(x)
    }
    function test_10_the_x_only_takes_it_away_and_the_last_one_closes_the_card_and_the_picture() {
      var x = open([trow("karlomerged", 613), trow("karloopen", 614)])
      mouseClick(find(shownOf(x.isl, "trailRow")[0], "trailDismiss")[0])
      compare(Quickshell.execLog.length, 0, "ništa se ne otvara")
      compare(x.s.trail.length, 1)
      verify(x.s.shown && x.s.shown.k === "trail")
      mouseClick(find(shownOf(x.isl, "trailRow")[0], "trailDismiss")[0])
      compare(x.s.trail.length, 0)
      verify(!x.s.shown, "zadnji maknuti zatvara karticu")
      compare(x.s.trailRows.length, 0, "i sliku")
      compare(sent(x).filter(function(w) { return w.indexOf("trail seen") === 0 }).length, 2)
      done(x)
    }
    function test_11_all_seen_is_a_small_button_28_high_as_wide_as_its_words_in_the_middle() {
      var x = open([trow("karlomerged", 613), trow("karloopen", 614), trow("prconf", 7)])
      var rowsBefore = x.s.trail.slice()
      var b = one(x, "trailAll"), card = x.isl.rows ? find(x.isl, "trailList")[0] : null
      compare(b.height, 28)
      var label = find(b, "")[0]
      verify(b.width > 60 && b.width < 160, "široko koliko riječi: " + b.width)
      var parent = b.parent
      compare(b.x + b.width / 2, parent.width / 2, "u sredini")
      mouseClick(b)
      compare(seenSent(x), rowsBefore.map(seenLine), "svaki redak sa svojim događajem, ne `trail all`")
      compare(sent(x).filter(function(w) { return w === "trail all\n" }).length, 0)
      compare(x.s.trail.length, 0)
      verify(!x.s.shown, "zatvara karticu")
      done(x)
    }
    function test_12_while_the_card_is_open_a_new_event_does_not_take_it_from_under_the_mouse() {
      var x = open([trow("karlomerged", 613)])
      x.s.hovered = true
      x.s.takeNews({ events: [ev(karlo("karloopen", 614))], trail: [trow("karloopen", 614), trow("karlomerged", 613)] })
      wait(900)
      compare(x.s.shown.k, "trail", "ostaje")
      compare(shownOf(x.isl, "trailRow").length, 2, "red je došao na popis")
      x.s.hovered = false
      done(x)
    }
    function test_13_the_lock_and_a_recording_close_it_and_keep_the_trail() {
      var x = open([trow("karlomerged", 613)])
      x.s.shell = { sessionLocked: true }
      wait(100)
      verify(!x.s.shown, "zaključano: nema kartice")
      x.s.shell = { sessionLocked: false }
      compare(x.s.trail.length, 1)
      done(x)
    }
    function test_13b_the_signs_of_the_kinds_are_the_ones_of_the_sketch() {
      var x = service()
      compare(x.s.kindGlyph("karlochanges"), "\u{F0156}", "križić, ne trokut")
      compare(x.s.kindGlyph("karloclosed"), "\u{F0156}")
      compare(x.s.kindGlyph("mainfail"), "\u{F0156}", "isti križić kao crveni main")
      compare(x.s.kindGlyph("prconf"), "\u{F0026}", "trokut samo za sukob")
      compare(x.s.kindGlyph("karloapproved"), "\u{F012C}")
      x.s.destroy()
    }
    function test_14_a_light_theme_reads_too() {
      Commons.Color.background = "#F5F5F0"
      var x = open([trow("karlomerged", 613), trow("prconf", 7)])
      verify(x.s.light)
      verify(shownOf(x.isl, "trailKind")[0].color.hslLightness < 0.7)
      done(x)
      Commons.Color.background = "#08090A"
    }
    function test_15_while_news_py_does_not_run_a_click_waits_for_it() {
      var row = trow("karlomerged", 613)
      var x = open([row])
      x.news.running = false
      mouseClick(find(shownOf(x.isl, "trailRow")[0], "trailDismiss")[0])
      compare(x.s.trail.length, 0)
      compare(sent(x), [])
      compare(x.s.unsentTrail, [seenLine(row).slice(0, -1)])
      x.news.running = true; x.news.started()
      compare(sent(x), [seenLine(row)])
      done(x)
    }
  }

  TestCase {
    name: "TragPilula179"
    when: windowShown
    function init() { Style.reduceMotion = false; Commons.Color.background = "#08090A"; Quickshell.execLog = [] }
    function pill(over) {
      var p = Qt.createQmlObject('import QtQuick; import "../src/"; PillEnd { live: false; cut: "#000000" }', root, "pe.qml")
      p.face = idle()
      Object.keys(over || {}).forEach(function(k) { p[k] = over[k] })
      wait(60)
      return p
    }
    function music(p) { p.music = true; p.sound = null }

    function test_01_nothing_is_there_without_a_trail() {
      var p = pill()
      compare(p.implicitWidth, 0)
      verify(!find(p, "trailPic")[0].visible)
      p.destroy()
    }
    function test_02_it_is_there_in_peace_and_with_the_number() {
      var p = pill({ trailCount: 2, trailAvatar: root.avatarFile, trailTone: "#A78BFA" })
      verify(p.implicitWidth > 0)
      var pic = find(p, "trailPic")[0]
      verify(pic.visible)
      compare(find(p, "trailCount")[0].text, "2")
      compare(String(find(p, "trailBadge")[0].color), String(Qt.color("#A78BFA")))
      verify(p.trailFrom >= 0 && p.trailFrom < p.implicitWidth)
      tryVerify(function() { return find(p, "karloPhoto")[0].status === Image.Ready }, 1000)
      verify(find(p, "karloPhoto")[0].visible)
      p.destroy()
    }
    function test_03_without_his_picture_or_with_another_owner_it_is_the_github_sign() {
      var a = pill({ trailCount: 1, trailAvatar: "" })
      verify(!find(a, "karloPhoto")[0].visible)
      verify(find(a, "karloSign")[0].visible)
      a.destroy()
      var b = pill({ trailCount: 1, trailAvatar: "/nema/slike.png" })
      verify(find(b, "karloSign")[0].visible, "slika se ne učita")
      b.destroy()
    }
    function test_03b_the_github_sign_by_the_clock_stands_alone_and_almost_as_big_as_the_picture() {
      var a = pill({ trailCount: 1, trailAvatar: "" })
      var ground = find(a, "karloGround")[0], sign = find(a, "karloSign")[0]
      compare(ground.color.a, 0, "bez sive podloge")
      verify(sign.font.pixelSize >= ground.width - 2 && sign.font.pixelSize < ground.width, "skoro kao slika: " + sign.font.pixelSize + " od " + ground.width)
      a.destroy()
      var b = pill({ trailCount: 1, trailAvatar: root.avatarFile })
      verify(find(b, "karloGround")[0].color.a > 0, "Karlova slika ima svoju podlogu")
      b.destroy()
    }
    function test_04_the_number_goes_to_twenty() {
      var p = pill({ trailCount: 20 }); compare(find(p, "trailCount")[0].text, "20"); p.destroy()
      var q = pill({ trailCount: 37 }); compare(find(q, "trailCount")[0].text, "20"); q.destroy()
      var r = pill({ trailCount: 9 }); compare(find(r, "trailCount")[0].text, "9"); r.destroy()
    }
    function test_05_with_an_agent_the_music_and_the_red_dot_it_stays_and_the_dot_is_after_it() {
      var job = { idle: false, rhythm: "work", rhythmTone: "#ffaa00", checks: "", second: null, more: 0 }
      var p = pill({ trailCount: 3 })
      var idleWidth = p.implicitWidth
      p.face = job; wait(40)
      verify(p.implicitWidth > idleWidth, "uz agenta")
      verify(find(p, "trailPic")[0].visible)
      p.face = idle(); p.music = true; wait(40)
      verify(find(p, "trailPic")[0].visible, "uz glazbu")
      verify(find(p, "pillWave")[0].visible)
      p.music = false
      p.blind = true; wait(40)
      verify(find(p, "trailPic")[0].visible && find(p, "blindDot")[0].visible, "uz crvenu točku")
      verify(p.trailFrom + 14 <= p.dotX + 4, "slika je prije točke: " + p.trailFrom + " " + p.dotX)
      verify(p.dotX + find(p, "blindDot")[0].width <= p.implicitWidth)
      p.destroy()
    }

    // ---- traka: klik na sliku i pored nje
    function setup(rows) {
      var x = service()
      var b = bar(x.s)
      feed(x, rows)
      wait(500)
      x.b = b
      return x
    }
    function test_06_a_click_on_the_picture_opens_the_trail_a_second_one_closes_it_the_rest_works_as_before() {
      var x = setup([trow("karlomerged", 613), trow("karloopen", 614)])
      var hit = find(x.b, "trailHit")[0]
      verify(hit, "mjesto za klik")
      verify(hit.pressable)
      hit.triggerPress(Qt.LeftButton)
      compare(x.s.shown && x.s.shown.k, "trail")
      hit.triggerPress(Qt.LeftButton)
      verify(!x.s.shown, "drugi klik zatvara")
      hit.triggerPress(Qt.RightButton)
      compare(x.s.shown && x.s.shown.k, "all", "desni klik kao na ostatak pilule")
      x.s.close()
      x.b.clicked(Qt.LeftButton, false)
      verify(!x.s.shown || x.s.shown.k !== "trail", "lijevi klik na ostatak ne otvara trag")
      x.b.destroy(); x.s.destroy()
    }
    function test_07_the_picture_has_its_own_small_place_and_the_rest_of_the_capsule_ends_where_it_begins() {
      var x = setup([trow("karlomerged", 613)])
      var hit = find(x.b, "trailHit")[0]
      var main = x.b.spots.find(function(s) { return s !== hit && s.pressable && s.x < hit.x && s.x + s.width > hit.x - 40 })
      verify(main, "ostatak kapsule ima svoje mjesto")
      compare(x.b.hitEnd, x.b.trailFrom, "ostatak završava gdje slika počinje")
      compare(hit.x - main.x, x.b.trailFrom, "slika počinje na svom mjestu u repu")
      verify(hit.width > 5 && hit.width < 40, "slika je mala meta: " + hit.width)
      x.b.destroy(); x.s.destroy()
    }
    function test_08_no_trail_no_place_to_click_and_the_picture_is_karlos_only_when_all_are_his() {
      var x = setup([])
      var hit = find(x.b, "trailHit")[0]
      verify(!hit.pressable)
      feed(x, [trow("karlomerged", 613)]); wait(60)
      compare(x.b.trailAvatar, root.avatarFile)
      feed(x, [trow("karlomerged", 613), trow("prconf", 7)]); wait(60)
      compare(x.b.trailAvatar, "")
      compare(String(find(x.b, "trailBadge")[0].color), String(x.s.kindTone("karlomerged")), "boja najnovijeg")
      x.b.destroy(); x.s.destroy()
    }
  }
}
