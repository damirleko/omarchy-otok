import QtQuick
import QtTest
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.106.0: oblačić s detaljima retka traga (TrailTip.qml). Pravi Service, Island i TrailCard; lažan samo Quickshell (tests/mock_qs).
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  readonly property string avatarFile: Qt.resolvedUrl("karlo-avatar.png").toString().replace("file://", "")  // JPEG po sadržaju, ime je .png
  readonly property string pr: "https://github.com/karlocicko/horvind-admin/pull/"

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shownOf(item, name) { return find(item, name).filter(function(t) { return t.visible }) }
  // Pravi Service kao u traci (ne demo): news.py je "pokrenut".
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.at = "DP-1"
    var n = s.data.find(function(o) { return o && o.command && String(o.command[o.command.length - 1]).endsWith("news.py") })
    n.running = true
    s.demo = false
    return s
  }
  function island(svc) {
    testOtok = svc
    return Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen").text, root, Qt.resolvedUrl("../src/Island.qml"))
  }
  // Redak traga kako ga šalje news.py.
  function trow(kind, n, over) {
    var own = kind === "prconf" || kind === "mainok" || kind === "mainfail"
    var repo = own ? "otok" : "horvind-admin"
    return Object.assign({ id: (own ? "damir/otok" : "karlocicko/horvind-admin") + "#" + n, kind: kind, number: n, repo: repo, url: (own ? "https://github.com/damir/otok/pull/" : root.pr) + n, title: "t" + n, text: "Naslov PR-a " + n,
      adds: 6, dels: 1, files: 2, author: own ? "" : "karlocicko", avatar: own ? "" : root.avatarFile, made: Date.now() - 12 * 60000, at: Date.now() - 12 * 60000 }, over || {})
  }
  function twelve() { var rows = []; for (var i = 0; i < 12; i++) rows.push(trow("karlomerged", 100 + i)); return rows }  // više nego što kartica pokazuje (8)
  function feed(s, rows) { s.takeNews({ events: [], trail: rows }) }

  // Otvorena kartica traga s ovim redcima; vraća servis, otok i oblačić.
  function card(rows) {
    var s = service(), isl = island(s)
    feed(s, rows)
    s.toggleTrail("DP-1", false)
    return { s: s, isl: isl, tip: find(isl, "trailTip")[0] }
  }
  function rowsOf(c) { return shownOf(c.isl, "trailRow") }
  function drop(c) { c.isl.destroy(); c.s.destroy() }
  function words(c, name) { return shownOf(c.tip, name).map(function(t) { return t.text }) }
  // Another row in the open bubble: it starts the 0.3 s again, and its lines are there only once it shows.
  function put(t, row) { t.row = row; t.open = true; driver.tryVerify(function() { return t.opacity === 1 }, 1000) }
  function linear(kind, over) {
    return Object.assign({ id: "linear:H-102", kind: kind, ident: "H-102", number: 102, team: "H", url: "https://linear.app/horvind/issue/H-102", title: "Popravi prijavu",
      text: kind === "linearcomment" ? "Pogledaj i na mobitelu, molim te." : "", priority: 2, state: "started", stateName: "In Progress", author: "karlo", initials: "KA", avatar: "",
      made: Date.now() - 60000, at: Date.now() - 60000 }, over || {})
  }

  TestCase {
    id: driver
    name: "Oblacic1106"
    when: windowShown
    function init() { Style.reduceMotion = false; Commons.Color.background = "#08090A"; mouseMove(root, 5, 890) }
    function hover(c, i) { var r = root.rowsOf(c)[i]; mouseMove(r, 100, r.height / 2) }
    function ready(c) { tryVerify(function() { return c.isl.up === true }); c.isl.out = true  // the mock window never says it is on screen
      tryVerify(function() { return root.rowsOf(c).length > 0 }); wait(700) }
    function shown(c) { tryVerify(function() { return c.tip.opacity === 1 }, 1000) }
    function show(c, i) { ready(c); hover(c, i); shown(c) }

    function test_01_it_comes_after_a_stay_beside_the_card_at_the_height_of_the_row() {
      var c = root.card([root.trow("karlomerged", 647), root.trow("karlomerged", 648)])
      ready(c)
      hover(c, 1)
      wait(150)
      compare(c.tip.opacity, 0, "ne prije 0,3 s")
      shown(c)
      compare(root.words(c, "trailTipTitle"), ["Naslov PR-a 648"])
      verify(root.find(c.isl, "trailOpen")[1].containsMouse, "redak pod mišem ostaje istaknut")
      var pill = root.find(c.isl, "islandPill")[0], row = root.rowsOf(c)[1]
      compare(c.tip.x, Math.round(pill.x + pill.width + 6))
      verify(Math.abs(c.tip.y + c.tip.height / 2 - row.mapToItem(pill.parent, 0, row.height / 2).y) <= 1, "u visini retka")
      root.drop(c)
    }
    function test_02_another_row_starts_the_delay_again_and_leaving_takes_it_at_once() {
      var c = root.card([root.trow("karlomerged", 647), root.trow("karlomerged", 648)])
      show(c, 0)
      hover(c, 1)
      compare(c.tip.opacity, 0)
      shown(c)
      compare(root.words(c, "trailTipTitle"), ["Naslov PR-a 648"])
      mouseMove(root, 5, 890)
      tryCompare(c.tip, "opacity", 0, 100)
      compare(c.tip.row, null)
      root.drop(c)
    }
    function test_03_it_follows_the_row_that_is_under_a_still_mouse_scrolled_or_pushed_by_a_new_one() {
      var rows = root.twelve()
      var c = root.card(rows)
      show(c, 2)
      compare(root.words(c, "trailTipTitle"), ["Naslov PR-a 102"])
      var y = c.tip.y
      mouseWheel(root.rowsOf(c)[2], 100, 18, 0, -144)  // two rows down
      tryVerify(function() { return root.words(c, "trailTipTitle")[0] === "Naslov PR-a 104" }, 1000)
      shown(c)
      compare(c.tip.y, y)
      root.feed(c.s, [root.trow("karlomerged", 200)].concat(rows))
      tryVerify(function() { return c.tip.row && c.tip.row.number === 103 }, 1000)
      shown(c)
      root.drop(c)
    }
    function test_04_a_new_reading_of_the_same_rows_does_not_blink_and_a_gone_row_takes_it() {
      var c = root.card([root.trow("karlomerged", 647)])
      show(c, 0)
      root.feed(c.s, [root.trow("karlomerged", 647, { made: c.tip.row.made, adds: 9 })])
      compare(c.tip.opacity, 1)
      root.feed(c.s, [])
      tryCompare(c.tip, "opacity", 0, 200)
      root.drop(c)
    }
    function test_05_closing_the_card_takes_it() {
      var c = root.card([root.trow("karlomerged", 647)])
      show(c, 0)
      c.s.close()
      tryCompare(c.tip, "opacity", 0, 100)
      root.drop(c)
    }
    function test_06_a_merged_one_with_numbers_and_who_and_when_and_no_checks_even_if_the_list_still_has_it() {
      var c = root.card([root.trow("karlomerged", 647, { adds: 652, dels: 457, files: 98, made: new Date(2026, 11, 25, 11, 34).getTime() })])
      c.s.openPrs = [{ url: root.pr + 647, kind: "prfail", conflict: true, done: 1, total: 2 }]
      show(c, 0)
      c.s.now = new Date(2026, 11, 25, 17, 40).getTime()
      compare(root.words(c, "trailTipWhat"), ["Karlo spojio"])
      compare(root.words(c, "trailTipWhen"), ["danas u 11:34"])
      compare([root.words(c, "trailTipAdds")[0], root.words(c, "trailTipDels")[0], root.words(c, "trailTipFiles")[0]], ["+652", "\u2212457", "98 datoteka"])
      compare(root.words(c, "trailTipRepo"), ["horvind-admin"])
      compare(root.words(c, "trailTipCheck"), [])
      root.drop(c)
    }
    function test_07_yesterday_older_and_the_plural_of_files() {
      var c = root.card([root.trow("karlomerged", 647)])
      c.s.now = new Date(2026, 11, 25, 0, 10).getTime()
      c.tip.row = root.trow("karlomerged", 1, { made: new Date(2026, 11, 24, 23, 5).getTime() })
      compare(c.tip.when, "jučer u 23:05")
      c.tip.row = root.trow("karlomerged", 1, { made: new Date(2026, 11, 12, 9, 5).getTime() })
      compare(c.tip.when, "12.12. u 9:05")
      c.tip.row = root.trow("prconf", 7, { made: 0, at: new Date(2026, 11, 25, 0, 1).getTime() })
      compare(c.tip.when, "danas u 0:01")
      var files = [1, 2, 5, 21, 22, 98].map(function(n) { c.tip.row = root.trow("karlomerged", 1, { files: n }); return root.find(c.tip, "trailTipFiles")[0].text })
      compare(files, ["1 datoteka", "2 datoteke", "5 datoteka", "21 datoteka", "22 datoteke", "98 datoteka"])
      root.drop(c)
    }
    function test_08_what_is_not_known_leaves_no_line() {
      var c = root.card([root.trow("prconf", 7, { adds: 0, dels: 0, files: 0 })])
      show(c, 0)
      var tall = c.tip.height
      compare(root.shownOf(c.tip, "trailTipStats").length, 0)
      compare(root.words(c, "trailTipSaid"), [])
      compare(root.words(c, "trailTipRepo"), ["otok"])
      compare(root.words(c, "trailTipWhat"), ["Nastao sukob"])
      c.tip.row = root.trow("karlomerged", 647)
      tryVerify(function() { return c.tip.height > tall }, 500, "brojke zauzmu svoj red, a bez njih ga nema")
      root.drop(c)
    }
    function test_09_an_open_one_has_the_checks_and_the_conflict_of_the_fresh_list_not_of_the_row() {
      var c = root.card([root.trow("karloopen", 647, { check: "ok", done: 3, total: 3, conflict: false })])
      c.s.openPrs = [{ url: root.pr + 647, kind: "prwait", conflict: true, done: 1, total: 3 }]
      show(c, 0)
      compare(root.words(c, "trailTipCheck"), ["Provjere traju 1/3", "Sukob s mainom"])
      c.s.openPrs = [{ url: root.pr + 647, kind: "prfail", conflict: false }]
      compare(root.words(c, "trailTipCheck"), ["Provjere su pale"])
      c.s.openPrs = [{ url: root.pr + 647, kind: "prdone", conflict: false }]
      compare(root.words(c, "trailTipCheck"), ["Provjere su prošle"])
      c.s.openPrs = [{ url: root.pr + 647, kind: "pr", conflict: false }]
      compare(root.words(c, "trailTipCheck"), [])
      c.s.openPrs = [{ url: root.pr + 647, kind: "prmerged", conflict: true }]
      compare(root.words(c, "trailTipCheck"), [])
      c.s.openPrs = []
      compare(root.words(c, "trailTipCheck"), [])
      root.drop(c)
    }
    function test_10_a_linear_task_and_a_comment() {
      var c = root.card([root.linear("linearnew")])
      show(c, 0)
      compare(root.words(c, "trailTipTitle"), ["H-102 Popravi prijavu"])
      compare(root.words(c, "trailTipWhat"), ["Karlo · novi zadatak"])
      verify(root.words(c, "trailTipWhen")[0].indexOf(" u ") > 0)
      compare(root.words(c, "trailTipState"), ["In Progress"])
      compare(root.words(c, "trailTipPrio"), ["Visoka važnost"])
      compare(root.words(c, "trailTipSaid"), [])
      compare(root.words(c, "trailTipRepo"), [])
      compare(root.shownOf(c.tip, "trailTipStats").length, 0)
      root.put(c.tip, root.linear("linearcomment", { priority: 0, stateName: "", author: "antonijo.belina" }))
      compare(root.words(c, "trailTipWhat"), ["antonijo.belina · komentar"])
      compare(root.words(c, "trailTipSaid"), ["Pogledaj i na mobitelu, molim te."])
      compare(root.words(c, "trailTipState"), [])
      compare(root.words(c, "trailTipPrio"), [])
      root.put(c.tip, root.linear("linearcomment", { author: "" }))
      compare(root.words(c, "trailTipWhat"), ["komentar"])
      root.drop(c)
    }
    function test_11_it_stays_on_the_screen_to_the_left_when_there_is_no_room_on_the_right() {
      var c = root.card([root.trow("karlomerged", 647)])
      var t = c.tip
      t.row = root.trow("karlomerged", 647)
      t.screenWidth = 1000; t.screenHeight = 600; t.cardWidth = 400; t.cardX = 500; t.rowY = 300
      compare(t.x, 500 - 6 - t.width)
      t.cardX = 100
      compare(t.x, 506)
      t.screenWidth = 600  // no room on either side
      verify(t.x >= 12 && t.x + t.width <= 600 - 12)
      t.rowY = 590
      compare(t.y + t.height, 600 - 12)
      t.rowY = 5
      verify(t.y >= Style.bar.sizeHorizontal)
      root.drop(c)
    }
    function test_12_state_and_importance_are_those_of_the_task_now_the_row_only_without_it() {
      var c = root.card([root.linear("linearnew", { state: "unstarted", stateName: "Todo", priority: 2 })])
      c.s.linearTasks = [{ id: "H-7", title: "x", state: "completed", stateName: "Done", priority: 4 },
        { id: "H-102", title: "Popravi prijavu", state: "started", stateName: "In Progress", priority: 1 }]
      show(c, 0)
      compare(root.words(c, "trailTipState"), ["In Progress"])
      compare(root.words(c, "trailTipPrio"), ["Hitno"])
      c.s.linearTasks = [{ id: "H-102", title: "Popravi prijavu", state: "started", stateName: "In Review", priority: 0 }]
      compare(root.words(c, "trailTipState"), ["In Review"])
      compare(root.words(c, "trailTipPrio"), [])
      c.s.linearTasks = []
      compare(root.words(c, "trailTipState"), ["Todo"])
      compare(root.words(c, "trailTipPrio"), ["Visoka važnost"])
      // A reading after the event that no longer has the task (done, canceled): the state of the row is old.
      c.s.linearAt = c.s.trail[0].at + 1000
      compare(root.words(c, "trailTipState"), [])
      compare(root.words(c, "trailTipPrio"), [])
      root.drop(c)
    }
    function test_13_main_and_approved_say_what_happened() {
      var c = root.card([root.trow("mainok", 7, { title: "#7 u mainu", text: "Popravak sata" })])
      show(c, 0)
      compare(root.words(c, "trailTipTitle"), ["#7 u mainu"])
      compare(root.words(c, "trailTipSaid"), ["Popravak sata"])
      compare(root.words(c, "trailTipWhat"), ["Spojen · provjere prošle"])
      root.put(c.tip, root.trow("mainfail", 7))
      compare(root.words(c, "trailTipWhat"), ["Spojen · provjere pale"])
      root.put(c.tip, root.trow("karloapproved", 647))
      compare(root.words(c, "trailTipWhat"), ["Karlo odobrio"])
      root.drop(c)
    }
    function test_14_text_of_others_with_html_is_shown_as_it_is() {
      var html = "<b>hitno</b> <img src='https://example.com/a.png'>"
      var c = root.card([root.linear("linearcomment", { title: html, text: html })])
      show(c, 0)
      compare(root.words(c, "trailTipTitle"), ["H-102 " + html])
      compare(root.words(c, "trailTipSaid"), [html])
      compare([root.shownOf(c.tip, "trailTipTitle")[0].textFormat, root.shownOf(c.tip, "trailTipSaid")[0].textFormat], [Text.PlainText, Text.PlainText])
      root.drop(c)
    }
    function test_15_no_bubble_under_the_list_while_more_rows_wait_under_the_wheel() {
      var c = root.card(root.twelve())
      ready(c)
      var all = root.find(c.isl, "trailAll")[0]
      mouseMove(all, all.width / 2, all.height / 2)
      wait(600)
      compare(c.tip.row, null)
      compare(c.tip.opacity, 0)
      root.drop(c)
    }
  }
}
