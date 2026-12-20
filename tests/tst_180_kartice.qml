import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import ".."

// 1.80.0 (cjelina 2): kartice Lineara (skica 14). Pravi Service, Island, IslandRow, LinearCard, TrailCard, PillFace, PillEnd i BarWidget; lažan samo Quickshell.
// Trag drži news.py; ovdje se provjerava što Service piše njemu (stdin) i što pokazuje.
Item {
  id: root
  width: 1920
  height: 900

  property var testOtok: null
  property var fakeBar: null
  property var testScreen: ({ name: "DP-1", width: 1920, height: 1080 })
  readonly property string avatarFile: Qt.resolvedUrl("karlo-avatar.png").toString().replace("file://", "")
  readonly property string pr: "https://github.com/karlocicko/horvind-admin/pull/"

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shownOf(item, name) { return find(item, name).filter(function(t) { return t.visible }) }
  function service() {
    var src = read("Service.qml").replace("Island { otok: root }", "Item {}")
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../Service.qml"))
    s.at = "DP-1"
    var n = s.data.find(function(o) { return o && o.command && String(o.command[o.command.length - 1]).endsWith("news.py") })
    n.running = true
    s.demo = false
    return { s: s, news: n }
  }
  function island(svc) {
    testOtok = svc
    var i = Qt.createQmlObject(read("Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: root.testScreen"), root, Qt.resolvedUrl("../Island.qml"))
    i.backingWindowVisible = true  // as on the screen: the card is drawn, and the capsule that waited for it follows
    return i
  }
  function bar(svc) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var src = read("BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "DP-1"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw")
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../BarWidget.qml"))
  }
  function sent(x) { return x.news.writes.filter(function(w) { return w.indexOf("trail ") === 0 }) }
  function ev(j) { return { k: "linear", job: j } }
  function ljob(kind, n, over) {
    var id = (over && over.team === "MUL" ? "MUL-" : over && over.team === "X" ? "X-" : "H-") + n
    return Object.assign({ key: "linear:" + id + ":" + kind + ":" + n, app: "news", kind: kind, ident: id, number: n, title: "Zadatak " + n, url: "https://linear.app/horvind/issue/" + id + "/zadatak",
      priority: 2, state: "unstarted", stateName: "Todo", team: "H", author: "Ana Babić", initials: "AB", avatar: "", text: "", made: Date.now() - 60000 - n, critical: false, since: 0 }, over || {})
  }
  function lrow(j) {
    return { id: "linear:" + j.ident, kind: j.kind, ident: j.ident, number: j.number, team: j.team, url: j.url, title: j.title, text: j.text, priority: j.priority, state: j.state, stateName: j.stateName,
      author: j.author, initials: j.initials, avatar: j.avatar, made: j.made, at: j.made }
  }
  function feed(x, jobs) { x.s.takeNews({ events: jobs.map(ev), trail: jobs.map(lrow) }) }
  function karlo(kind, n) {
    return { key: "karlo:" + kind + ":" + root.pr + n, app: "news", kind: kind, url: root.pr + n, title: "Karlo: " + kind + " #" + n, text: "Naslov PR-a " + n, critical: false, number: n, repo: "horvind-admin",
      adds: 6, dels: 1, files: 2, author: "karlocicko", avatar: root.avatarFile, made: Date.now() - 60000, since: 0 }
  }
  function ghrow(n) {
    return { id: "karlocicko/horvind-admin#" + n, kind: "karloopen", number: n, repo: "horvind-admin", url: root.pr + n, title: "t", text: "Naslov " + n, adds: 6, dels: 1, files: 2, author: "karlocicko", avatar: root.avatarFile,
      made: Date.now() - 600000, at: Date.now() - 600000 }
  }
  function execs(url) { return Quickshell.execLog.filter(function(a) { return a[0] === "xdg-open" && (!url || a[1] === url) }) }

  FontMetrics { id: columns }
  TestCase {
    name: "Kartice180"
    when: windowShown
    function init() { Style.reduceMotion = false; Commons.Color.background = "#08090A"; Quickshell.execLog = [] }
    function cleanup() { Quickshell.execLog = [] }
    function open(x, isl, jobs) { feed(x, jobs); wait(900); verify(x.s.shown && x.s.shown.k === "linear", "kartica Lineara") }

    function test_01_one_new_task_is_a_card_with_signs_and_both_buttons() {
      var x = service(), isl = island(x.s)
      var j = ljob("linearnew", 101, { priority: 1, state: "started", title: "Tablica prikaza manjka" })
      open(x, isl, [j])
      compare(x.s.shown.jobs.length, 1)
      compare(shownOf(isl, "linearIdent")[0].text, "H-101")
      compare(shownOf(isl, "linearTitle")[0].text, "Tablica prikaza manjka")
      compare(shownOf(isl, "linearPrio")[0].level, 1)
      compare(shownOf(isl, "linearState")[0].stateType, "started")
      compare(shownOf(isl, "karloInitials")[0].text, "AB", "bez slike: početna slova")
      compare(shownOf(isl, "karloBadgeText")[0].text, "\u{F0415}", "plus")
      compare(shownOf(isl, "linearClose").length, 1)
      compare(shownOf(isl, "linearGo").length, 1)
      compare(shownOf(isl, "linearClose")[0].Accessible.name, "Zatvori")
      compare(shownOf(isl, "linearGo")[0].Accessible.name, "Kreni H-101")
      compare(shownOf(isl, "linearText").length, 0)
      isl.destroy(); x.s.destroy()
    }
    function test_02_a_comment_is_a_card_with_its_words_and_only_the_x() {
      var x = service(), isl = island(x.s)
      open(x, isl, [ljob("linearcomment", 102, { text: "Može, provjerit ću sutra", title: "Nemogućnost brisanja paleta" })])
      compare(shownOf(isl, "linearText")[0].text, "Može, provjerit ću sutra")
      compare(shownOf(isl, "linearText")[0].maximumLineCount, 2)
      compare(shownOf(isl, "karloBadgeText")[0].text, "\u{F017A}", "oblačić")
      compare(shownOf(isl, "linearClose").length, 1)
      compare(shownOf(isl, "linearGo").length, 0)
      compare(shownOf(isl, "linearFooter").length, 0)
      isl.destroy(); x.s.destroy()
    }
    // Qt leaves the last word out, and draws no "…", where a line is as wide as a whole number of letters (seen in the real shell at 400 px).
    function test_02b_a_comment_that_is_cut_fills_its_line_to_the_dots_at_every_width() {
      var x = service(), isl = island(x.s)
      open(x, isl, [ljob("linearcomment", 102, { text: "Može, provjerit ću sutra kad budu na stroju pa ti javim kako je prošlo i šaljem sliku čim stignem natrag u ured." })])
      var card = shownOf(isl, "linearCardItem")[0], t = shownOf(isl, "linearText")[0], bad = []
      t.font.family = "IBM Plex Mono"  // a font that shows it; the widths below hold for any other
      columns.font = t.font
      var letter = columns.advanceWidth("0")
      for (var w = 380; w <= 420; w += 0.5) {
        card.width = w
        t.forceLayout()
        verify(t.truncated, "predugačak je na " + w)
        if (t.width - t.contentWidth > 1.3 * letter || t.parent.width - t.width > letter + 1) bad.push(w)
      }
      compare(bad, [], "širine na kojima riječ nestane bez znaka")
      isl.destroy(); x.s.destroy()
    }
    function test_03_several_at_once_are_one_card_newest_on_top_three_lines_and_the_number_of_all() {
      var x = service(), isl = island(x.s)
      var t = Date.now()
      open(x, isl, [ljob("linearnew", 1, { made: t - 4000 }), ljob("linearnew", 2, { made: t - 3000 }), ljob("linearcomment", 3, { made: t - 2000, text: "x" }), ljob("linearnew", 4, { made: t - 1000 })])
      compare(x.s.shown.jobs.length, 4)
      var lines = shownOf(isl, "linearLineText").sort(function(a, b) { return a.mapToItem(isl, 0, 0).y - b.mapToItem(isl, 0, 0).y })
      compare(lines.map(function(l) { return l.text }), ["Zadatak 4", "Zadatak 3", "Zadatak 2"])
      compare(shownOf(isl, "karloBadgeText")[0].text, "4")
      compare(shownOf(isl, "linearClose").length, 1)
      compare(shownOf(isl, "linearGo").length, 0)
      isl.destroy(); x.s.destroy()
    }
    function test_04_earlier_ones_that_nobody_looked_at_come_with_the_new_one() {
      var x = service(), isl = island(x.s)
      var a = ljob("linearnew", 11, { made: Date.now() - 600000 }), b = ljob("linearnew", 12)
      open(x, isl, [a])
      x.s.close()                                    // otišla bez klika
      compare(x.s.trailRows.length, 1)
      x.s.takeNews({ events: [ev(b)], trail: [lrow(b), lrow(a)] })
      wait(900)
      verify(x.s.shown && x.s.shown.k === "linear")
      compare(x.s.shown.jobs.map(function(j) { return j.ident }), ["H-12", "H-11"], "najnoviji prvi")
      compare(shownOf(isl, "karloBadgeText")[0].text, "2")
      compare(x.s.trailRows.length, 0, "što je na kartici ne broji se uz sat")
      isl.destroy(); x.s.destroy()
    }
    function test_05_a_click_on_a_line_opens_that_task_and_only_that_one_is_looked_at() {
      var x = service(), isl = island(x.s)
      var t = Date.now(), js = [ljob("linearnew", 1, { made: t - 3000 }), ljob("linearnew", 2, { made: t - 2000 }), ljob("linearnew", 3, { made: t - 1000 })]
      open(x, isl, js)
      var lines = shownOf(isl, "linearLineOpen").sort(function(a, b) { return a.mapToItem(isl, 0, 0).y - b.mapToItem(isl, 0, 0).y })
      compare(lines.length, 3)
      mouseClick(lines[1])
      compare(execs().length, 1)
      compare(execs(js[1].url).length, 1, "H-2")
      compare(sent(x).filter(function(w) { return w.indexOf("trail seen") === 0 }), ["trail seen linear:H-2 linearnew " + js[1].made + "\n"])
      compare(x.s.trail.map(function(r) { return r.ident }).sort(), ["H-1", "H-3"])
      verify(!x.s.shown || x.s.shown.k !== "linear")
      compare(x.s.trailRows.length, 2, "ostali su uz sat")
      isl.destroy(); x.s.destroy()
    }
    function test_06_a_click_on_the_card_of_one_event_opens_the_task_and_it_is_looked_at() {
      var x = service(), isl = island(x.s)
      var j = ljob("linearcomment", 7, { text: "bok" })
      open(x, isl, [j])
      mouseClick(shownOf(isl, "linearOpen")[0], 150, 5)
      compare(execs(j.url).length, 1)
      compare(sent(x).filter(function(w) { return w.indexOf("trail seen") === 0 }), ["trail seen linear:H-7 linearcomment " + j.made + "\n"])
      compare(x.s.trail.length, 0)
      isl.destroy(); x.s.destroy()
    }
    function test_07_the_x_of_one_closes_and_looks_without_opening_and_of_several_takes_all_of_linear() {
      var x = service(), isl = island(x.s)
      var j = ljob("linearnew", 5)
      open(x, isl, [j])
      mouseClick(shownOf(isl, "linearCloseMouse").length ? shownOf(isl, "linearCloseMouse")[0] : shownOf(isl, "linearClose")[0])
      compare(execs().length, 0, "nije otvoreno")
      compare(sent(x).filter(function(w) { return w.indexOf("trail seen") === 0 }), ["trail seen linear:H-5 linearnew " + j.made + "\n"])
      verify(!x.s.shown, "zatvoreno")
      compare(x.s.trailRows.length, 0, "bez slike uz sat")
      x.news.writes = []
      var a = ljob("linearnew", 21), b = ljob("linearnew", 22), g = karlo("karloopen", 30)
      x.s.takeNews({ events: [ev(a), ev(b)], trail: [lrow(a), lrow(b), ghrow(30)] })
      wait(900)
      compare(x.s.shown.jobs.length, 2)
      mouseClick(shownOf(isl, "linearClose")[0])
      compare(sent(x).sort(), ["trail seen linear:H-21 linearnew " + a.made + "\n", "trail seen linear:H-22 linearnew " + b.made + "\n"].sort(), "po retku s vrstom i vremenom, ne cijeli Linear")
      compare(x.s.trail.map(function(r) { return r.id }), ["karlocicko/horvind-admin#30"], "GitHub ostaje")
      compare(execs().length, 0)
      isl.destroy(); x.s.destroy()
    }
    function test_08_a_new_comment_after_the_x_comes_again() {
      var x = service(), isl = island(x.s)
      var c1 = ljob("linearcomment", 8, { text: "prvi", made: Date.now() - 5000 })
      open(x, isl, [c1])
      mouseClick(shownOf(isl, "linearClose")[0])
      verify(!x.s.shown)
      var c2 = ljob("linearcomment", 8, { text: "drugi", made: Date.now(), key: "linear:H-8:c2" })
      x.s.takeNews({ events: [ev(c2)], trail: [lrow(c2)] })
      wait(900)
      verify(x.s.shown && x.s.shown.k === "linear")
      compare(shownOf(isl, "linearText")[0].text, "drugi")
      isl.destroy(); x.s.destroy()
    }
    function test_09_kreni_only_for_h_and_mul_and_it_looks_at_the_task() {
      var x = service(), isl = island(x.s)
      var j = ljob("linearnew", 31, { title: "Naslov zadatka" })
      open(x, isl, [j])
      mouseClick(shownOf(isl, "linearGo")[0])
      var draft = Quickshell.execLog.filter(function(a) { return a[0] === "bash" })
      compare(draft.length, 1)
      compare(draft[0][2], "draft"); compare(draft[0][3], "H")
      compare(draft[0][4], "H-31 Naslov zadatka\n" + j.url)
      compare(sent(x).filter(function(w) { return w.indexOf("trail seen") === 0 }).length, 1)
      verify(!x.s.shown)
      isl.destroy(); x.s.destroy()
      var y = service(), isl2 = island(y.s)
      open(y, isl2, [ljob("linearnew", 32, { team: "MUL" })])
      compare(shownOf(isl2, "linearGo").length, 1, "MUL")
      isl2.destroy(); y.s.destroy()
      var z = service(), isl3 = island(z.s)
      open(z, isl3, [ljob("linearnew", 33, { team: "X", ident: "X-33" })])
      compare(shownOf(isl3, "linearGo").length, 0, "drugi timovi nemaju Kreni")
      compare(shownOf(isl3, "linearClose").length, 1)
      isl3.destroy(); z.s.destroy()
    }
    function test_09b_kreni_text_has_no_invisible_or_direction_characters() {
      var x = service()
      var t = { id: "H-7", team: "H", url: "https://linear.app/horvind/issue/H-7/x", title: "a\u202eb\u200bc\u2066d\u2069e\ufeff[H-7] a_b" }
      x.s.linearGo(t)
      var draft = Quickshell.execLog.filter(function(a) { return a[0] === "bash" && a[2] === "draft" })
      compare(draft.length, 1)
      compare(draft[0][4], "H-7 a b c d e [H-7] a_b\n" + t.url)
      x.s.destroy()
    }
    function test_10_do_not_disturb_keeps_the_card_back_and_the_trail_keeps_the_event() {
      var x = service(), isl = island(x.s)
      x.s.hushed = true
      feed(x, [ljob("linearnew", 41)])
      wait(900)
      verify(!x.s.shown, "Ne ometaj")
      compare(x.s.trailRows.length, 1, "slika uz sat")
      x.s.hushed = false
      wait(900)
      verify(x.s.shown && x.s.shown.k === "linear")
      compare(x.s.trailRows.length, 0)
      isl.destroy(); x.s.destroy()
    }
    function test_10b_a_linear_event_that_waited_over_an_hour_is_no_card_any_more_as_with_github() {
      var x = service(), isl = island(x.s), now = Date.now()
      verify(x.s.tooOldForCard(ljob("linearnew", 1, { made: now - 3700000 }), now))
      verify(x.s.tooOldForCard(ljob("linearcomment", 1, { made: now - 3700000 }), now))
      verify(!x.s.tooOldForCard(ljob("linearnew", 1, { made: now - 3500000 }), now))
      verify(!x.s.tooOldForCard(ljob("linearnew", 1, { made: 0 }), now), "bez vremena nije staro")
      x.s.hushed = true
      feed(x, [ljob("linearnew", 45, { made: now - 2 * 3600000 })])
      wait(900)
      x.s.hushed = false
      wait(900)
      verify(!x.s.shown, "stari događaj nema karticu")
      compare(x.s.trailRows.length, 1, "trag uz sat ostaje")
      isl.destroy(); x.s.destroy()
    }
    function test_11_the_questions_of_agents_and_urgent_notifications_keep_their_place_before_the_cards() {
      var r = service().s.rank
      verify(r.alert > r.linear && r.urgent > r.linear && r.note > r.linear && r.limit > r.linear)
      compare(r.linear, r.pr)
    }
    function test_12_the_trails_of_github_and_linear_work_together_and_are_counted_apart() {
      var x = service()
      var rows = [], i
      for (i = 0; i < 25; i++) rows.push(ghrow(100 + i))
      for (i = 0; i < 14; i++) rows.push(lrow(ljob("linearnew", 200 + i)))
      x.s.takeNews({ events: [], trail: rows })
      compare(x.s.trail.filter(function(r) { return r.kind === "karloopen" }).length, 20)
      compare(x.s.trail.filter(function(r) { return r.kind === "linearnew" }).length, 10)
      compare(x.s.trailRows.length, 30)
      // Sve pogledano: GitHub row by row, Linear's with one line
      x.s.trailAll()
      compare(x.s.trail.length, 0)
      compare(sent(x).filter(function(w) { return w.indexOf("alllinear") >= 0 }).length, 0, "ne cijeli Linear, nego što je otok pokazao")
      compare(sent(x).filter(function(w) { return w.indexOf("trail seen linear:") === 0 }).length, 10)
      compare(sent(x).filter(function(w) { return w.indexOf("trail seen karlocicko") === 0 }).length, 20)
      x.s.destroy()
    }
    function test_13_both_cards_and_both_trails_at_once_and_the_github_card_is_as_before() {
      var x = service(), isl = island(x.s)
      var g = karlo("karloopen", 50), l = ljob("linearnew", 51)
      x.s.takeNews({ events: [{ k: "pr", job: g }, ev(l)], trail: [lrow(l), Object.assign(ghrow(50), { made: g.made })] })
      wait(900)
      verify(x.s.shown)
      var first = x.s.shown.k
      verify(first === "pr" || first === "linear")
      x.s.close(); wait(500)
      verify(x.s.shown, "druga kartica dolazi")
      verify(x.s.shown.k !== first)
      compare(x.s.shown.k === "pr" ? shownOf(isl, "karloCard").length : shownOf(isl, "linearCardItem").length, 1)
      x.s.close()
      compare(x.s.trailRows.length, 2, "oba traga uz sat")
      isl.destroy(); x.s.destroy()
    }
    function test_14_the_trail_card_holds_both_and_a_click_on_a_linear_row_opens_its_task() {
      var x = service(), isl = island(x.s)
      var l = ljob("linearnew", 61)
      x.s.takeNews({ events: [], trail: [lrow(l), ghrow(60)] })
      x.s.openFor("trail", "DP-1", false)
      wait(500)
      compare(shownOf(isl, "trailRow").length, 2)
      compare(shownOf(isl, "trailTitle")[0].text.indexOf("Nepogledano"), 0)
      var nums = shownOf(isl, "trailNumber").map(function(n) { return n.text }).sort()
      compare(nums, ["#60", "H-61"])
      var opens = shownOf(isl, "trailOpen")
      mouseClick(opens[0].parent.objectName === "trailRow" && shownOf(isl, "trailNumber")[0].text === "H-61" ? opens[0] : opens[1])
      compare(execs(l.url).length, 1)
      compare(x.s.trail.map(function(r) { return r.id }), ["karlocicko/horvind-admin#60"])
      isl.destroy(); x.s.destroy()
    }
    function test_15_somebody_elses_words_are_plain_text() {
      var x = service(), isl = island(x.s)
      var t = "<b>Podebljano</b> <img src=x> naslov"
      open(x, isl, [ljob("linearnew", 71, { title: t })])
      var title = shownOf(isl, "linearTitle")[0]
      compare(title.textFormat, Text.PlainText)
      compare(title.text, t)
      isl.destroy(); x.s.destroy()
      var y = service(), isl2 = island(y.s)
      var c = "<b>pogledaj</b> <a href='x'>ovdje</a>"
      open(y, isl2, [ljob("linearcomment", 72, { text: c })])
      var tx = shownOf(isl2, "linearText")[0]
      compare(tx.textFormat, Text.PlainText)
      compare(tx.text, c)
      isl2.destroy(); y.s.destroy()
    }
    function test_16_a_job_that_is_not_a_task_of_linear_is_not_drawn() {
      var x = service()
      x.s.takeNews({ events: [ev(ljob("linearnew", 81, { url: "https://evil.example/issue/H-81" })), ev(ljob("linearnew", 82, { ident: "../x" })), { k: "linear", job: null }], trail: [] })
      wait(900)
      verify(!x.s.shown)
      compare(x.s.buffer.length, 0)
      x.s.destroy()
    }
    function test_17_the_capsule_says_it_while_the_card_is_open() {
      var x = service(), isl = island(x.s), bw = bar(x.s)
      verify(x.s.face.idle)
      open(x, isl, [ljob("linearnew", 91)])
      compare(x.s.face.linear, "linearnew")
      verify(!x.s.face.idle)
      verify(shownOf(bw, "pillLinear").length === 1, "logo prije sata")
      var sign = shownOf(bw, "pillLinearSign")
      compare(sign.length, 1)
      compare(sign[0].text, "\u{F0415}")
      x.s.close()
      verify(x.s.face.idle)
      compare(x.s.face.linear, undefined)
      bw.destroy(); isl.destroy(); x.s.destroy()
      var y = service(), isl2 = island(y.s), bw2 = bar(y.s)
      open(y, isl2, [ljob("linearcomment", 92, { text: "x" })])
      compare(shownOf(bw2, "pillLinearSign")[0].text, "\u{F017A}")
      bw2.destroy(); isl2.destroy(); y.s.destroy()
    }
    function test_18_unseen_ones_stay_by_the_clock_as_the_logo_with_a_number() {
      var x = service(), bw = bar(x.s)
      x.s.takeNews({ events: [], trail: [lrow(ljob("linearnew", 1)), lrow(ljob("linearcomment", 2, { text: "x" })), lrow(ljob("linearnew", 3))] })
      wait(300)
      compare(shownOf(bw, "trailLinearLogo").length, 1)
      compare(shownOf(bw, "trailCount")[0].text, "3")
      x.s.takeNews({ events: [], trail: [lrow(ljob("linearnew", 1)), ghrow(5)] })
      wait(100)
      compare(shownOf(bw, "trailLinearLogo").length, 0, "pomiješano: znak GitHuba")
      compare(shownOf(bw, "trailCount")[0].text, "2")
      bw.destroy(); x.s.destroy()
    }
    function test_19_the_motion_is_once_and_none_with_reduced_motion() {
      var x = service(), isl = island(x.s)
      open(x, isl, [ljob("linearnew", 101, { priority: 1 })])
      var card = shownOf(isl, "linearCardItem")[0]
      wait(1600)
      verify(!card.moving, "ništa se ne vrti stalno")
      compare(card.reveal, 1)
      compare(card.glow, 1)
      compare(shownOf(isl, "linearFace")[0].badgeScale, 1)
      isl.destroy(); x.s.destroy()
      var y = service(), isl2 = island(y.s)
      isl2.destroy()
      Style.reduceMotion = true
      var z = service(), isl3 = island(z.s)
      open(z, isl3, [ljob("linearnew", 102, { priority: 1 })])
      var c3 = shownOf(isl3, "linearCardItem")[0]
      verify(!c3.moving)
      compare(c3.reveal, 1)
      compare(c3.glow, 0)
      compare(shownOf(isl3, "linearFace")[0].badgeScale, 1)
      compare(shownOf(isl3, "linearPrio")[0].reveal, 1)
      isl3.destroy(); z.s.destroy(); y.s.destroy()
    }
    function test_20_motion_runs_once_as_the_card_comes_and_the_number_turns_when_it_changes() {
      var x = service(), isl = island(x.s)
      var a = ljob("linearnew", 111, { priority: 2 })
      open(x, isl, [a])
      var card = shownOf(isl, "linearCardItem")[0]
      verify(card.reveal <= 1)
      var b = ljob("linearnew", 112), c = ljob("linearnew", 113)
      x.s.takeNews({ events: [ev(b)], trail: [lrow(b), lrow(a)] })
      wait(3000)
      verify(x.s.shown && x.s.shown.k === "linear")
      compare(x.s.shown.jobs.length, 2)
      var many = shownOf(isl, "linearCardItem")[0]
      compare(many.count, 2)
      x.s.takeNews({ events: [ev(c)], trail: [lrow(c), lrow(b), lrow(a)] })
      wait(3000)
      many = shownOf(isl, "linearCardItem")[0]
      compare(many.count, 3)
      compare(shownOf(isl, "karloBadgeText")[0].text, "3")
      wait(700)
      verify(!many.moving)
      isl.destroy(); x.s.destroy()
    }
    function seenIds(x) { return sent(x).filter(function(w) { return w.indexOf("trail seen linear:") === 0 }).map(function(w) { return w.split(" ")[2] }).sort() }
    function test_21_the_x_of_the_card_takes_only_what_the_card_showed() {
      var x = service(), isl = island(x.s)
      var a = ljob("linearnew", 21), b = ljob("linearnew", 22), c = ljob("linearcomment", 23)
      open(x, isl, [a, b])
      compare(x.s.shown.jobs.length, 2)
      x.s.takeNews({ events: [ev(c)], trail: [lrow(c), lrow(b), lrow(a)] })
      x.s.linearDismissAll()
      compare(seenIds(x), ["linear:H-21", "linear:H-22"])
      compare(x.s.trail.map(function(r) { return r.id }), ["linear:H-23"])
      wait(3000)
      verify(x.s.shown && x.s.shown.k === "linear", "H-23 dolazi kao kartica")
      compare(x.s.shown.jobs.map(function(j) { return j.ident }), ["H-23"])
      isl.destroy(); x.s.destroy()
    }
    function test_22_a_newer_comment_of_a_shown_task_stays() {
      var x = service(), isl = island(x.s)
      var a = ljob("linearnew", 21), b = ljob("linearnew", 22)
      open(x, isl, [a, b])
      var nb = ljob("linearcomment", 22, { made: Date.now() + 5000, key: "linear:H-22:linearcomment:new" })
      x.s.takeNews({ events: [ev(nb)], trail: [lrow(nb), lrow(a)] })
      x.s.linearDismissAll()
      compare(seenIds(x), ["linear:H-21", "linear:H-22"])
      compare(x.s.trail.map(function(r) { return r.id + "|" + r.kind }), ["linear:H-22|linearcomment"])
      isl.destroy(); x.s.destroy()
    }
    function test_23_sve_pogledano_of_the_trail_takes_only_the_rows_it_shows() {
      var x = service(), isl = island(x.s)
      var a = ljob("linearnew", 21), b = ljob("linearnew", 22), c = ljob("linearcomment", 23)
      x.s.takeNews({ events: [], trail: [lrow(b), lrow(a), ghrow(60)] })
      x.s.openFor("trail", "DP-1", false)
      wait(500)
      verify(x.s.shown && x.s.shown.k === "trail")
      x.s.takeNews({ events: [ev(c)], trail: [lrow(c), lrow(b), lrow(a), ghrow(60)] })
      x.s.trailAll()
      compare(seenIds(x), ["linear:H-21", "linear:H-22"])
      compare(x.s.trail.map(function(r) { return r.id }), ["linear:H-23"])
      isl.destroy(); x.s.destroy()
    }
  }
}
