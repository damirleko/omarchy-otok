import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.79.0 (cjelina B): kartice Karlovih događaja (otvoren, spojen, odobren, traži izmjene, zatvoren), popis do 3 retka, red čekanja.
// Pravi Service, Island i IslandRow; lažni samo Quickshell (tests/mock_qs). Ne zaključava izgled: provjerava što piše i što klik otvara.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  readonly property string avatarFile: Qt.resolvedUrl("karlo-avatar.png").toString().replace("file://", "")  // JPEG po sadržaju, ime je .png

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  // Service sa špijunom: što je openPr dobio (u probnom načinu ništa ne otvara).
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").replace("function openPr(job) {", "property var spied: []\n  function openPr(job) { spied = spied.concat([job.url])\n   ").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    return s
  }
  function island(svc) {
    testOtok = svc
    return Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
  }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shownOf(item, name) { return find(item, name).filter(function(t) { return t.visible }) }
  function textsOf(item, name) { return shownOf(item, name).map(function(t) { return t.text }) }

  function karlo(kind, n, over) {
    var word = { karloopen: "otvoren", karlomerged: "spojen", karloapproved: "odobren", karlochanges: "traži izmjene", karloclosed: "zatvoren" }[kind]
    return Object.assign({ key: "karlo:" + kind + ":https://github.com/karlocicko/horvind-admin/pull/" + n, app: "news", kind: kind,
      url: "https://github.com/karlocicko/horvind-admin/pull/" + n, title: "Karlo: " + word + " #" + n, text: "Naslov PR-a " + n, critical: false,
      number: n, repo: "horvind-admin", adds: 68, dels: 13, files: 2, author: "karlocicko", avatar: root.avatarFile,
      made: Date.now() - 60000, since: 0, check: "", done: 0, total: 0, conflict: null }, over || {})
  }
  function mainJob(kind, n, over) {
    var bad = kind === "mainfail"
    return Object.assign({ key: kind + ":damir/otok", app: "news", kind: kind, url: "https://github.com/damir/otok/pull/" + n, title: "#" + n + " u mainu",
      text: bad ? "pala: shard 2/4" : "sve prolazi", critical: bad, number: n, repo: "otok", since: Date.now() - 60000, made: Date.now() - 90000 }, over || {})
  }
  function conf(n) {
    return { key: "prconf:https://github.com/damir/otok/pull/" + n, app: "news", kind: "prconf", url: "https://github.com/damir/otok/pull/" + n, title: "PR #" + n, text: "Sukob", critical: false, since: Date.now() - 60000 }
  }
  function ev(j) { return { k: "pr", job: j } }

  TestCase {
    name: "KarloKartice179"
    when: windowShown
    function init() { Style.reduceMotion = false; Commons.Color.background = "#08090A" }
    function open(events) {
      var s = service(), isl = island(s)
      s.at = "DP-1"
      s.takeNews({ events: events, prs: [] })
      wait(900)
      return { s: s, isl: isl }
    }
    function close(x) { x.isl.destroy(); x.s.destroy() }
    function one(x, name) { var r = shownOf(x.isl, name); compare(r.length, 1, name); return r[0] }

    // ---- jedna kartica
    function test_1_each_kind_says_who_what_and_the_title_of_the_pr() {
      var kinds = ["karloopen", "karlomerged", "karloapproved", "karlochanges", "karloclosed"], words = ["otvoren", "spojen", "odobren", "traži izmjene", "zatvoren"]
      for (var i = 0; i < kinds.length; i++) {
        var x = open([ev(karlo(kinds[i], 612))])
        compare(x.s.shown.k, "pr")
        compare(x.s.hold, 7000, "7 s")
        compare(x.isl.rows.length, 1)
        compare(x.isl.rows[0].kind, kinds[i])
        compare(one(x, "karloTitle").text, "Karlo: " + words[i] + " #612")
        compare(one(x, "karloLine").text, "Naslov PR-a 612")
        verify(!x.isl.alarm, "ni jedna nije crvena uzbuna")
        close(x)
      }
    }
    function test_2_files_use_the_right_plural() {
      var want = { 0: "", 1: "1 datoteka", 2: "2 datoteke", 4: "4 datoteke", 5: "5 datoteka", 11: "11 datoteka", 12: "12 datoteka", 21: "21 datoteka", 22: "22 datoteke", 111: "111 datoteka" }
      for (var n in want) {
        var x = open([ev(karlo("karloopen", 612, { files: Number(n) }))])
        var f = shownOf(x.isl, "karloFiles")
        if (want[n] === "") compare(f.length, 0, "0 datoteka se ne piše")
        else { compare(f.length, 1); compare(f[0].text, want[n]) }
        close(x)
      }
    }
    function test_3_the_lines_added_and_removed_are_numbers_with_signs() {
      var x = open([ev(karlo("karloopen", 612, { adds: 68, dels: 13 }))])
      compare(one(x, "karloAdds").text, "+68")
      compare(one(x, "karloDels").text, "\u221213")
      close(x)
      var y = open([ev(karlo("karloopen", 612, { adds: 0, dels: 0, files: 0 }))])
      compare(shownOf(y.isl, "karloAdds").length, 0, "bez brojki nema redka")
      close(y)
    }
    function test_4_an_approved_one_says_checks_and_conflict_and_only_what_is_known() {
      var rows = [
        [{ check: "ok", done: 6, total: 6, conflict: false }, ["provjere", "bez sukoba"]],
        [{ check: "wait", done: 4, total: 6, conflict: false }, ["provjere 4/6", "bez sukoba"]],
        [{ check: "fail", done: 6, total: 6, conflict: false }, ["provjere pale", "bez sukoba"]],
        [{ check: "ok", done: 6, total: 6, conflict: true }, ["provjere", "sukob"]],
        [{ check: "wait", done: 4, total: 6, conflict: null }, ["provjere 4/6"]],
        [{ check: "", done: 0, total: 0, conflict: false }, ["bez sukoba"]],
        [{ check: "", done: 0, total: 0, conflict: null }, []],
        [{ check: "wait", done: 0, total: 0, conflict: null }, ["provjere"]]
      ]
      for (var i = 0; i < rows.length; i++) {
        var x = open([ev(karlo("karloapproved", 592, rows[i][0]))])
        compare(textsOf(x.isl, "karloCheck"), rows[i][1], JSON.stringify(rows[i][0]))
        close(x)
      }
    }
    function test_5_other_kinds_never_show_checks_even_if_the_data_has_them() {
      var kinds = ["karloopen", "karlomerged", "karlochanges", "karloclosed"]
      for (var i = 0; i < kinds.length; i++) {
        var x = open([ev(karlo(kinds[i], 7, { check: "ok", done: 6, total: 6, conflict: true }))])
        compare(shownOf(x.isl, "karloCheck").length, 0, kinds[i])
        close(x)
      }
    }
    function test_6_a_click_opens_that_pr_and_there_is_no_merge_button() {
      var x = open([ev(karlo("karloapproved", 592, { check: "ok", done: 6, total: 6, conflict: false }))])
      compare(shownOf(x.isl, "rowMain").length, 0, "nema gumba")
      compare(shownOf(x.isl, "karloMerge").length, 0, "nema spajanja")
      mouseClick(one(x, "karloCard"))
      compare(x.s.spied, ["https://github.com/karlocicko/horvind-admin/pull/592"])
      verify(!x.s.shown, "kartica se zatvara")
      close(x)
    }
    function test_7_the_photo_is_read_from_a_jpeg_called_png_and_without_it_there_is_the_github_sign() {
      var x = open([ev(karlo("karloopen", 612))])
      var ph = one(x, "karloPhoto")
      tryCompare(ph, "status", Image.Ready)
      compare(shownOf(x.isl, "karloSign").length, 0, "sa slikom nema znaka")
      close(x)
      var bad = ["", "/nema/te/datoteke.png", root.avatarFile + ".nema"]
      for (var i = 0; i < bad.length; i++) {
        var y = open([ev(karlo("karloopen", 612, { avatar: bad[i] }))])
        compare(shownOf(y.isl, "karloPhoto").length, 0, "bez slike: " + bad[i])
        compare(shownOf(y.isl, "karloSign").length, 1, "znak GitHuba: " + bad[i])
        close(y)
      }
    }
    function test_8_the_photo_does_not_stick_in_the_cache() {
      var x = open([ev(karlo("karloopen", 612))])
      var ph = one(x, "karloPhoto")
      compare(ph.cache, false, "osvježena slika istog imena se mora ponovno učitati")
      close(x)
    }
    function test_9_a_light_theme_is_readable_and_the_badge_is_in_the_kind_color() {
      Commons.Color.background = "#F5F5F0"
      var x = open([ev(karlo("karloopen", 612))])
      verify(x.s.light, "tema je svijetla")
      var lightL = one(x, "karloBadge").color.hslLightness  // odmah: kartica prati temu dok živi
      close(x)
      Commons.Color.background = "#08090A"
      var y = open([ev(karlo("karloopen", 612))])
      var darkL = one(y, "karloBadge").color.hslLightness
      close(y)
      verify(lightL < darkL, "na svijetloj temi znak je tamniji: " + lightL + " < " + darkL)
    }

    // ---- više odjednom
    function test_10_three_events_are_one_card_with_three_lines_each_its_own_click() {
      var x = open([ev(karlo("karlomerged", 613)), ev(karlo("karlomerged", 611, { made: Date.now() - 120000 })), ev(karlo("karloopen", 614, { made: Date.now() - 180000 }))])
      compare(x.isl.rows.length, 1)
      compare(x.isl.rows[0].kind, "karlolist")
      compare(one(x, "karloTitle").text, "Karlo: 3 događaja")
      compare(one(x, "karloSub").text, "2 spojena, 1 otvoren")
      compare(shownOf(x.isl, "karloPick").length, 3)
      compare(shownOf(x.isl, "karloMore").length, 0)
      var picks = shownOf(x.isl, "karloPick").sort(function(a, b) { return a.y - b.y })
      mouseClick(picks[1])
      compare(x.s.spied, ["https://github.com/karlocicko/horvind-admin/pull/611"], "drugi redak otvara svoj PR")
      close(x)
      var y = open([ev(karlo("karlomerged", 613)), ev(karlo("karlomerged", 611, { made: Date.now() - 120000 })), ev(karlo("karloopen", 614, { made: Date.now() - 180000 }))])
      var p = shownOf(y.isl, "karloPick").sort(function(a, b) { return a.y - b.y })
      mouseClick(p[2])
      compare(y.s.spied, ["https://github.com/karlocicko/horvind-admin/pull/614"])
      close(y)
    }
    function test_11_nine_events_show_three_lines_and_the_rest_is_still_n() {
      var evs = []
      for (var i = 0; i < 9; i++) evs.push(ev(karlo("karlomerged", 600 + i, { made: Date.now() - i * 1000 })))
      var x = open(evs)
      compare(one(x, "karloTitle").text, "Karlo: 9 događaja")
      compare(shownOf(x.isl, "karloPick").length, 3)
      compare(one(x, "karloMore").text, "još 6")
      compare(textsOf(x.isl, "karloNumber"), ["#600", "#601", "#602"], "najnoviji prvi")
      close(x)
    }
    function test_12_the_same_pr_is_one_line_with_the_last_state() {
      var x = open([ev(karlo("karloapproved", 592, { made: Date.now() - 50000 })), ev(karlo("karlomerged", 592, { made: Date.now() - 10000 })), ev(karlo("karloopen", 614))])
      compare(one(x, "karloTitle").text, "Karlo: 2 događaja")
      var nums = textsOf(x.isl, "karloNumber").sort()
      compare(nums, ["#592", "#614"])
      compare(one(x, "karloSub").text, "1 spojen, 1 otvoren")
      close(x)
      // dva stanja istog PR-a su samo jedan događaj: kartica jednog, ne popisa
      var y = open([ev(karlo("karloapproved", 592, { made: Date.now() - 50000 })), ev(karlo("karlomerged", 592, { made: Date.now() - 10000 }))])
      compare(y.isl.rows.length, 1)
      compare(y.isl.rows[0].kind, "karlomerged")
      compare(one(y, "karloTitle").text, "Karlo: spojen #592")
      close(y)
    }
    function test_12_the_line_under_the_title_names_at_most_three_kinds() {
      var x = open([ev(karlo("karlomerged", 1, { made: Date.now() })), ev(karlo("karloopen", 2, { made: Date.now() - 1000 })), ev(karlo("karloapproved", 3, { made: Date.now() - 2000 })),
        ev(karlo("karlochanges", 4, { made: Date.now() - 3000 })), ev(karlo("karloclosed", 5, { made: Date.now() - 4000 }))])
      compare(one(x, "karloTitle").text, "Karlo: 5 događaja")
      compare(one(x, "karloSub").text, "1 spojen, 1 otvoren, 1 odobren, \u2026")
      compare(textsOf(x.isl, "karloNumber").length, 3)
      compare(one(x, "karloMore").text, "još 2")
      close(x)
    }
    function test_13_mixed_with_damirs_events_the_old_cards_keep_their_rows() {
      var x = open([ev(conf(7)), ev(karlo("karlomerged", 613)), ev(mainJob("mainok", 530)), ev(karlo("karloopen", 614))])
      compare(x.isl.rows.map(function(r) { return r.kind }), ["karlolist", "prconf", "mainok"])
      verify(!x.isl.rows[1].jobs.some(function(j) { return j.kind.indexOf("karlo") === 0 }))
      compare(one(x, "karloTitle").text, "Karlo: 2 događaja")
      close(x)
      var y = open([ev(mainJob("mainfail", 530)), ev(karlo("karloclosed", 588))])
      compare(y.isl.rows.map(function(r) { return r.kind }), ["mainfail", "karloclosed"], "neuspjeh vodi, Karlova kartica je jedna")
      verify(y.isl.alarm, "crveno zbog maina")
      close(y)
    }
    function test_14_a_damir_card_alone_is_what_it_was() {
      var x = open([ev(mainJob("mainok", 530))])
      compare(x.isl.rows.map(function(r) { return r.kind }), ["mainok"])
      compare(shownOf(x.isl, "karloCard").length, 0)
      compare(shownOf(x.isl, "karloList").length, 0)
      compare(find(x.isl, "rowTitle").filter(function(t) { return t.visible })[0].text, "#530 u mainu")
      close(x)
    }

    // ---- red čekanja
    function queued(events) {
      var s = service(), isl = island(s)
      s.hushed = true; s.at = "DP-1"
      s.takeNews({ events: events, prs: [] }); wait(700)
      verify(!s.shown, "utišano: nema kartice")
      s.hushed = false; wait(900)
      return { s: s, isl: isl }
    }
    function test_15_a_karlo_event_older_than_an_hour_does_not_pop_up_but_a_fresh_or_undated_one_does() {
      var old = queued([ev(karlo("karlomerged", 613, { made: Date.now() - 2 * 3600000 }))])
      verify(!old.s.shown, "starije od 1 h ne iskače")
      close(old)
      var fresh = queued([ev(karlo("karlomerged", 613, { made: Date.now() - 50 * 60000 }))])
      verify(fresh.s.shown && fresh.s.shown.jobs[0].kind === "karlomerged", "50 minuta još dolazi")
      close(fresh)
      var undated = queued([ev(karlo("karlomerged", 613, { made: 0 }))])
      verify(undated.s.shown, "bez vremena dolazi")
      close(undated)
    }
    function test_16_an_old_one_does_not_take_the_fresh_ones_with_it_and_old_damir_cards_still_follow_their_rule() {
      var x = queued([ev(karlo("karloopen", 614, { made: Date.now() - 3 * 3600000 })), ev(karlo("karloopen", 615)), ev(mainJob("mainok", 530, { made: Date.now() - 2 * 3600000 })), ev(conf(7))])
      compare(x.s.shown.jobs.map(function(j) { return j.kind }).sort(), ["karloopen", "prconf"])
      compare(x.s.shown.jobs.filter(function(j) { return j.kind === "karloopen" })[0].number, 615)
      close(x)
    }
    function test_17_new_kinds_do_not_fall_through_the_filters_of_the_old_ones() {
      // prnew i mainok stariji od sata otpadaju, a Karlov događaj istih godina ne smije otpasti zbog toga što nije jedan od njih (i obratno)
      var x = queued([ev({ key: "prnew:x", app: "news", kind: "prnew", url: "https://github.com/damir/otok/pull/9", title: "PR #9", text: "x", critical: false, made: Date.now() - 2 * 3600000, since: 0 }),
                      ev(karlo("karlochanges", 7))])
      compare(x.s.shown.jobs.map(function(j) { return j.kind }), ["karlochanges"])
      close(x)
    }
    function test_18_one_place_decides_what_is_too_old_for_a_card() {
      var s = service(), now = Date.now()
      verify(s.tooOldForCard(karlo("karlomerged", 1, { made: now - 3700000 }), now))
      verify(!s.tooOldForCard(karlo("karlomerged", 1, { made: now - 3500000 }), now))
      verify(!s.tooOldForCard(karlo("karlomerged", 1, { made: 0 }), now))
      verify(s.tooOldForCard(mainJob("mainok", 1, { made: now - 3700000 }), now))
      verify(s.tooOldForCard({ kind: "prnew", made: now - 3700000 }, now))
      verify(!s.tooOldForCard(mainJob("mainfail", 1, { made: now - 9 * 3600000 }), now), "crveno čeka")
      verify(!s.tooOldForCard(conf(7), now))
      s.destroy()
    }
    function test_19_the_url_of_a_karlo_card_is_a_safe_pr_address_and_the_click_goes_through_open_job() {
      var s = service()
      verify(s.prUrlOk(karlo("karloopen", 612)))
      verify(!s.prUrlOk(karlo("karloopen", 612, { url: "https://evil.example/pull/1" })))
      s.openJob(karlo("karlomerged", 613))
      compare(s.spied, ["https://github.com/karlocicko/horvind-admin/pull/613"])
      s.destroy()
    }
  }
}
