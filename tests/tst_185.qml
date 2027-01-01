import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// 1.85.0: Traži u pregledu, Agent zna zadatak, Grana jednim klikom.
// Uses real Service.qml, Island.qml (stripped of WlrLayershell/BackgroundEffect), Overview.qml, ActivityCard.qml, LinearChip.qml and Tip.qml.
Item {
  id: root
  width: 1050
  height: 950

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function shown(item, name) { return find(item, name).filter(function(x) { return x.visible }) }
  function one(item, name) { var r = shown(item, name); return r.length ? r[0] : null }

  property var testOtok: null
  property var testScreen: ({ name: "T", width: 1920, height: 1080 })
  function service() {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    return s
  }
  function loadIsland(s) {
    testOtok = s
    var src = Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "")
      .replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok")
      .replace("required property var modelData", "property var modelData: root.testScreen").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Island.qml"))
  }

  readonly property var stateList: [
    { id: "s-todo", name: "Todo", type: "unstarted", color: "#e2e2e2" },
    { id: "s-prog", name: "In Progress", type: "started", color: "#f2c94c" },
    { id: "s-rev", name: "In Review", type: "started", color: "#4cb782" },
    { id: "s-done", name: "Done", type: "completed", color: "#5e6ad2" }
  ]
  function task(id, title, prio, st, branch) {
    var s = stateList.find(function(x) { return x.id === st })
    return { id: id, number: Number(id.split("-")[1]), title: title,
      url: "https://linear.app/horvind/issue/" + id + "/zadatak", team: id.split("-")[0], teamId: "T1",
      state: s.type, stateId: s.id, stateName: s.name, priority: prio, updated: Date.now() / 1000 - 3600,
      pr: null, branchName: branch === undefined ? "" : branch }
  }
  function pr(num, text, kind) {
    return { key: "pr:" + num, kind: kind || "prdone", repo: "horvind-admin", text: text,
      url: "https://github.com/damir/horvind-admin/pull/" + num, since: Date.now() - 60000 }
  }
  function at(h, m) { var d = new Date(); d.setHours(h, m, 0, 0); return d.getTime() }
  function doneJob(id, text, branch, app) {
    var t = at(9, 50)
    return { id: "chat:" + id, key: id, at: t, app: app || "claude", name: app === "amp" ? "Amp" : "Claude",
      text: text, ms: 300000, branch: branch || "", steps: [{ key: id, at: t, app: app || "claude", name: app === "amp" ? "Amp" : "Claude", text: text, ms: 300000, branch: branch || "" }] }
  }

  readonly property var tasks: [
    task("H-100", "Potencijalna greška kod evidencije škarta", 1, "s-todo", "damir/h-100-potencijalna-greska"),
    task("H-101", "Tablica prikaza manjkova količina", 2, "s-todo", "damir/h-101-tablica-manjkova"),
    task("H-103", "Brisanje praznih paleta", 2, "s-prog", "damir/h-103-brisanje-paleta"),
    task("H-97", "Ispis etikete palete", 3, "s-rev", ""),
    task("MUL-7", "Panel za voditelja", 3, "s-todo", "feature/mul-panel")
  ]
  readonly property var prs: [
    pr(610, "Ispravak palete u skladištu", "prdone"),
    pr(611, "Novi filter za otpremnice", "prwait")
  ]
  readonly property var jots: [
    { id: "j1", text: "palete ostatka bez izvora, provjeriti #610", at: "2026-12-21 09:10" },
    { id: "j2", text: "provjeriti H-101 s Karlom", at: "2026-12-21 08:40" },
    { id: "j3", text: "kupiti kavu", at: "2026-12-21 08:00" }
  ]

  Component { id: overviewComp; Overview { width: 940; rows: []; fresh: ({}); more: 0; live: true } }
  function setup(opts) {
    opts = opts || {}
    Quickshell.execLog = []
    var s = service()
    s.listKind = opts.listKind || "linear"
    s.linearView = opts.linearView || "cards"
    s.todayView = opts.todayView || "cards"
    s.jots = opts.jots !== undefined ? opts.jots : root.jots
    s.done = opts.done !== undefined ? opts.done : [doneJob("d1", "Otok pregled", "", "claude")]
    s.takeNews({ open: opts.prs !== undefined ? opts.prs : root.prs,
      linear: { issues: opts.tasks !== undefined ? opts.tasks : root.tasks, at: Date.now(), why: "", states: { T1: root.stateList }, ops: [] } })
    var v = overviewComp.createObject(root, { otok: s, rows: opts.rows || [] })
    var n = s.data.find(function(o) { return o && o.command && String(o.command[o.command.length - 1]).endsWith("news.py") })
    if (n) n.running = true
    return { s: s, v: v, n: n }
  }
  function blend(fg, bg, a) {
    return Qt.rgba(fg.r * a + bg.r * (1 - a), fg.g * a + bg.g * (1 - a), fg.b * a + bg.b * (1 - a), 1)
  }
  function relLum(c) {
    function lin(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
  }
  function contrast(c1, c2) {
    var l1 = relLum(c1), l2 = relLum(c2)
    return (Math.max(l1, l2) + 0.05) / (Math.min(l1, l2) + 0.05)
  }
  function sameColor(a, b, eps) {
    eps = eps || 0.01
    return Math.abs(a.r - b.r) <= eps && Math.abs(a.g - b.g) <= eps && Math.abs(a.b - b.b) <= eps && Math.abs(a.a - b.a) <= eps
  }
  function cardOfTitle(titleItem) { return titleItem.parent.parent }
  function gone(x) { x.v.destroy(); x.s.destroy() }

  TestCase {
    name: "Trazi185"
    when: windowShown
    function init() { Style.reduceMotion = true }
    function click(item) { mouseClick(item, item.width / 2, item.height / 2); wait(80) }

    function test_01_search_filters_all_three_lists_by_title_and_id_case_insensitive_with_count() {
      var x = setup()
      wait(150)
      compare(x.v.linearAll.length, 5)
      compare(x.v.prsFiltered.length, 2)
      compare(x.v.jotsFiltered.length, 3)
      verify(one(x.v, "searchButton"), "povećalo je vidljivo")
      verify(!one(x.v, "searchField"), "polje je zatvoreno")

      click(one(x.v, "searchButton"))
      verify(one(x.v, "searchField"), "polje je otvoreno")
      verify(!one(x.v, "searchButton"))
      compare(x.s.typingKey, "search")

      // Word across all three lists (case-insensitive)
      var inp = one(x.v, "searchInput")
      inp.text = "PaLeT"; wait(80)
      compare(x.v.linearAll.length, 2, "H-103 i H-97")
      compare(x.v.prsFiltered.length, 1, "PR #610")
      compare(x.v.jotsFiltered.length, 1, "bilješka s palete")
      compare(x.v.searchHits, 4)
      compare(one(x.v, "searchCount").text, "4")

      // By Linear identifier (case-insensitive)
      inp.text = "h-101"; wait(80)
      compare(x.v.linearAll.map(function(t) { return t.id }), ["H-101"])
      compare(x.v.prsFiltered.length, 0)
      compare(x.v.jotsFiltered.length, 1, "bilješka spominje H-101")
      compare(one(x.v, "searchCount").text, "2")

      // By PR number (#610): Linear is empty while total hits > 0
      inp.text = "#610"; wait(80)
      compare(x.v.linearAll.length, 0)
      compare(x.v.prsFiltered.length, 1)
      compare(x.v.jotsFiltered.length, 1, "bilješka spominje #610")
      compare(one(x.v, "searchCount").text, "2")
      var linEmpty = one(x.v, "linearEmpty")
      verify(linEmpty, "prazna oznaka Lineara je vidljiva")
      compare(linEmpty.words, "Nema pogodaka u Linearu")
      compare(linEmpty.tipText, "Nema pogodaka u Linearu")
      compare(linEmpty.name, "Nema pogodaka u Linearu")
      compare(linEmpty.Accessible.name, "Nema pogodaka u Linearu")
      compare(one(linEmpty, "emptyWords").text, "Nema pogodaka u Linearu")

      // Zero hits shows Nema pogodaka u Linearu and keeps search field visible
      inp.text = "nepostoji-xyz"; wait(80)
      compare(x.v.searchHits, 0)
      compare(one(x.v, "searchCount").text, "0")
      verify(one(x.v, "searchField"), "polje ostaje vidljivo kod 0 pogodaka")
      verify(one(x.v, "linearEmpty"), "prazna oznaka s porukom")
      compare(one(one(x.v, "linearEmpty"), "emptyWords").text, "Nema pogodaka u Linearu")

      // Switch to PRs with query matching Linear & jot (h-101)
      x.s.setList("prs"); wait(80)
      inp.text = "h-101"; wait(80)
      compare(x.v.linearAll.length, 1)
      compare(x.v.prsFiltered.length, 0)
      compare(one(x.v, "searchCount").text, "2")
      var prEmpty = one(x.v, "prsEmpty")
      verify(prEmpty, "prazna oznaka PR-ova je vidljiva")
      compare(prEmpty.words, "Nema pogodaka u PR-ovima")
      compare(prEmpty.tipText, "Nema pogodaka u PR-ovima")
      compare(prEmpty.name, "Nema pogodaka u PR-ovima")
      compare(prEmpty.Accessible.name, "Nema pogodaka u PR-ovima")
      compare(one(prEmpty, "emptyWords").text, "Nema pogodaka u PR-ovima")
      gone(x)
    }

    function test_02_esc_and_clear_button_reset_and_restore_lists_with_same_overview_height() {
      var x = setup()
      wait(200)
      var h0 = x.v.implicitHeight
      verify(h0 > 0)

      click(one(x.v, "searchButton"))
      var inp = one(x.v, "searchInput")
      inp.text = "palet"; wait(120)
      compare(x.v.implicitHeight, h0, "visina ista s pogodcima")
      inp.text = "nepostoji-xyz"; wait(120)
      compare(x.v.implicitHeight, h0, "visina ista bez pogodaka")

      // × button clears and closes search
      click(one(x.v, "searchClear"))
      wait(120)
      compare(x.v.query, "")
      compare(x.v.searchOpen, false)
      compare(x.s.typingKey, "")
      compare(x.v.linearAll.length, 5)
      compare(x.v.prsFiltered.length, 2)
      compare(x.v.jotsFiltered.length, 3)
      compare(x.v.implicitHeight, h0, "visina ista nakon ×")

      // Esc clears and closes search
      click(one(x.v, "searchButton"))
      inp = one(x.v, "searchInput")
      inp.forceActiveFocus()
      inp.text = "h-101"; wait(80)
      keyClick(Qt.Key_Escape); wait(120)
      compare(x.v.query, "")
      compare(x.v.searchOpen, false)
      compare(x.s.typingKey, "")
      compare(x.v.linearAll.length, 5)
      compare(x.v.implicitHeight, h0, "visina ista nakon Esc")
      gone(x)
    }

    function test_03_keyboard_focus_only_after_clicking_magnifier_and_released_on_esc_or_close() {
      var s = service()
      s.listKind = "linear"
      s.takeNews({ open: root.prs, linear: { issues: root.tasks, at: Date.now(), why: "", states: { T1: root.stateList }, ops: [] } })
      var isl = loadIsland(s)
      s.at = "T"
      s.shown = { k: "all", jobs: [] }
      wait(150)

      verify(isl.wanted, "pregled je otvoren")
      compare(s.typingKey, "", "nema tipkanja pri otvaranju")
      compare(isl.typing, false, "nema exclusive tipkovnice bez klika na povećalo")

      // Click magnifier inside Island's loaded Overview
      var btn = one(isl, "searchButton")
      verify(btn, "povećalo u Islandu")
      click(btn)
      compare(s.typingKey, "search")
      compare(isl.typing, true, "exclusive tipkovnica aktivna tek nakon klika na povećalo")

      // Closing the overview gives keyboard back
      s.shown = null; wait(100)
      compare(s.typingKey, "")
      compare(isl.typing, false)

      // Opening again starts without keyboard focus; applyWait keeps search alive
      s.shown = { k: "all", jobs: [] }; wait(150)
      compare(isl.typing, false)
      click(one(isl, "searchButton"))
      compare(isl.typing, true)
      s.applyWait(); wait(50)
      compare(s.typingKey, "search", "applyWait ne gasi pretragu")
      compare(isl.typing, true)
      s.stopTyping(); wait(50)
      compare(isl.typing, false)
      isl.destroy(); s.destroy()
    }
  }

  TestCase {
    name: "AgentZadatak185"
    when: windowShown
    function init() { Style.reduceMotion = true }
    function click(item) { mouseClick(item, item.width / 2, item.height / 2); wait(80) }

    function test_01_matching_rules_for_exact_branch_prefix_and_main() {
      var x = setup()
      wait(100)
      compare(x.v.taskForBranch("damir/h-101-tablica-manjkova").id, "H-101")
      compare(x.v.taskForBranch("DAMIR/H-101-drugi-sufiks").id, "H-101")
      compare(x.v.taskForBranch("refs/heads/damir/h-103-brisanje-paleta").id, "H-103")
      compare(x.v.taskForBranch("FEATURE/MUL-PANEL").id, "MUL-7", "točan branchName bez obzira na velika/mala slova")
      verify(x.v.taskForBranch("damir/h-1010-nepostoji") === null, "h-1010 ne smije pogoditi H-101")
      verify(x.v.taskForBranch("main") === null, "main nema oznaku")
      verify(x.v.taskForBranch("master") === null)
      verify(x.v.taskForBranch("HEAD") === null)
      verify(x.v.taskForBranch("") === null)
      gone(x)
    }

    function test_02_claude_card_and_amp_day_row_show_lilac_chip_and_click_opens_details() {
      var rows = [
        { id: "c1", kind: "work", jobs: [{ key: "cc:1", name: "Claude", app: "claude", avatar: "", text: "Tablica manjkova: stupci", since: Date.now() - 120000, branch: "damir/h-101-tablica-manjkova" }] },
        { id: "c2", kind: "work", jobs: [{ key: "cc:2", name: "Claude", app: "claude", avatar: "", text: "Posao na mainu", since: Date.now() - 60000, branch: "main" }] },
        { id: "a1", kind: "work", jobs: [{ key: "amp:T-1", name: "Amp", app: "amp", avatar: "", text: "Brisanje praznih paleta", since: Date.now() - 90000, branch: "damir/h-103-brisanje-paleta" }] }
      ]
      var x = setup({ listKind: "prs", rows: rows, done: [doneJob("d1", "Otok 1.85", "main", "claude"), doneJob("d2", "Palete gotove", "damir/h-100-potencijalna-greska", "amp")] })
      wait(200)

      // Agent cards at top: only Claude on h-101 has a badge; Claude on main has none.
      var agentChips = shown(x.v, "agentTaskChip")
      compare(agentChips.length, 1, "samo agent na grani zadatka dobiva oznaku")
      compare(agentChips[0].ident, "H-101")

      // Day list: Amp working on h-103 and finished job on h-100 have badges; job on main has none.
      var dayChips = shown(x.v, "dayTaskChip").map(function(c) { return c.ident }).sort()
      compare(dayChips, ["H-100", "H-103"])

      // Clicking agent chip switches to Linear and opens task details
      click(agentChips[0])
      compare(x.s.listKind, "linear")
      compare(x.s.linearDetailId, "H-101")
      verify(one(x.v, "linearDetail"))
      compare(one(x.v, "linearDetail").modelData.id, "H-101")

      // Close details, click Amp day chip -> opens H-103 details
      x.s.linearDetailClose(); wait(80)
      var ampChip = shown(x.v, "dayTaskChip").find(function(c) { return c.ident === "H-103" })
      verify(ampChip)
      click(ampChip)
      compare(x.s.linearDetailId, "H-103")
      gone(x)
    }

    function test_03_day_rows_view_also_shows_badge_beside_time() {
      var rows = [
        { id: "a1", kind: "work", jobs: [{ key: "amp:T-1", name: "Amp", app: "amp", avatar: "", text: "Brisanje praznih paleta", since: Date.now() - 90000, branch: "damir/h-103-brisanje-paleta" }] }
      ]
      var x = setup({ todayView: "rows", rows: rows })
      wait(150)
      var chips = shown(x.v, "dayTaskChip")
      compare(chips.length, 1)
      compare(chips[0].ident, "H-103")
      var card = chips[0].parent.parent, title = find(card, "entryText")[0]
      var sign = find(card, "daySign")[0]
      verify(title.x + title.width <= chips[0].x && chips[0].x + chips[0].width <= sign.x, "u retku dana oznaka stoji između naslova i znaka stanja")
      gone(x)
    }

    function test_04_chip_background_hover_border_and_contrast_dark_and_light() {
      var origBg = Commons.Color.background
      var origPopBg = Commons.Color.popups.background
      var origPopText = Commons.Color.popups.text
      var lilac = Qt.color("#8C95F0")
      var wantBg = Util.alpha(lilac, 0.12)
      var themes = [
        { name: "tamna", light: false, bg: "#08090A", pop: "#0F1215", txt: "#F1F1EC" },
        { name: "svijetla-tst170", light: true, bg: "#F5F3EC", pop: "#F7F5EF", txt: "#1B1D1F" },
        { name: "svijetla-latte", light: true, bg: "#eff1f5", pop: "#eff1f5", txt: "#4c4f69" }
      ]
      try {
        for (var i = 0; i < themes.length; i++) {
          var th = themes[i]
          Commons.Color.background = th.bg
          Commons.Color.popups.background = th.pop
          Commons.Color.popups.text = th.txt
          var rows = [
            { id: "c1", kind: "work", jobs: [{ key: "cc:1", name: "Claude", app: "claude", avatar: "", text: "Tablica manjkova", since: Date.now() - 60000, branch: "damir/h-101-tablica-manjkova" }] }
          ]
          var x = setup({ rows: rows, done: [doneJob("d1", "Prvi posao", "", "claude"), doneJob("d2", "Drugi posao", "damir/h-100-potencijalna-greska", "amp")] })
          wait(150)
          compare(x.s.light, th.light, th.name + " light flag")
          var chip = one(x.v, "dayTaskChip")
          var logo = one(chip, "taskChipLogo")
          verify(chip && logo, th.name + " chip i logo")

          // Rest state: pure lilac 0.12 background, border 0.22
          verify(sameColor(chip.color, wantBg), th.name + " mirna podloga mora biti lilac 0.12: " + chip.color)
          verify(Math.abs(chip.border.color.a - 0.22) <= 0.01, th.name + " mirni rub 0.22: " + chip.border.color.a)

          // Hover state: same lilac 0.12 background, only border rises to 0.45
          mouseMove(chip, chip.width / 2, chip.height / 2); wait(100)
          verify(chip.hovered, th.name + " chip je hovered")
          verify(sameColor(chip.color, wantBg), th.name + " hover podloga mora ostati lilac 0.12: " + chip.color)
          verify(Math.abs(chip.border.color.a - 0.45) <= 0.01, th.name + " hover rub 0.45: " + chip.border.color.a)

          // Contrast checks over popup bg, small DayCard (rest 7%, hover 12%) and ActivityCard base (dark & light)
          var pop = Qt.color(th.pop), txt = Qt.color(th.txt)
          var surfaces = [
            { name: "popups.bg", c: pop },
            { name: "DayCard rest", c: blend(txt, pop, 0.07) },
            { name: "DayCard hover", c: blend(txt, pop, 0.12) },
            { name: "ActivityCard base", c: blend(txt, blend(pop, blend(Commons.Color.accent, pop, 0.10), th.light ? 0.86 : 0.72), 0.06) }
          ]
          if (th.light) surfaces.push({ name: "ActivityCard black wash", c: blend(txt, blend(pop, Qt.color("#000000"), 0.86), 0.06) })
          for (var j = 0; j < surfaces.length; j++) {
            var composed = blend(chip.color, surfaces[j].c, chip.color.a)
            var cInk = contrast(chip.ink, composed)
            var cLogo = contrast(logo.tone, composed)
            var minLogo = th.light ? 4.5 : 3.0
            verify(cInk >= 4.5, th.name + " / " + surfaces[j].name + " kontrast teksta " + cInk.toFixed(2) + " < 4.5")
            verify(cLogo >= minLogo, th.name + " / " + surfaces[j].name + " kontrast znaka " + cLogo.toFixed(2) + " < " + minLogo)
          }
          mouseMove(x.v, 0, 0); wait(50)
          gone(x)
        }
      } finally {
        Commons.Color.background = origBg
        Commons.Color.popups.background = origPopBg
        Commons.Color.popups.text = origPopText
      }
    }

    function test_05_compact_day_chip_size_and_alignment_clear_of_title_and_bottom() {
      var rows = [
        { id: "c1", kind: "work", jobs: [{ key: "cc:1", name: "Claude", app: "claude", avatar: "", text: "Aktivni posao", since: Date.now() - 60000, branch: "damir/h-103-brisanje-paleta" }] }
      ]
      var j1 = doneJob("d1", "Najnoviji posao", "", "claude")
      j1.at = at(9, 55); j1.steps[0].at = j1.at
      var j2 = doneJob("d2", "Tablica prikaza manjkova količina", "damir/h-101-tablica-manjkova", "amp")
      j2.at = at(9, 52); j2.steps[0].at = j2.at
      var x = setup({ rows: rows, done: [j1, j2] })
      wait(150)

      compare(x.v.prCardH, 36, "mala kartica dana pod gornjim karticama je 36 px")
      var smallCard = one(x.v, "doneJob")
      verify(smallCard, "mala kartica dana postoji")
      var chip = one(smallCard, "dayTaskChip")
      var logo = one(chip, "taskChipLogo")
      var clk = one(smallCard, "dayClock")
      var title = one(smallCard, "entryText")
      verify(chip && logo && clk && title)
      compare(chip.compact, true)
      compare(chip.height, 14)
      compare(chip.iconSize, 9)
      compare(logo.size, 9)
      verify(Math.abs((chip.y + chip.height / 2) - (clk.y + clk.implicitHeight / 2)) <= 0.5, "sredina oznake poravnata na sredinu vremena")
      verify(chip.y >= title.y + title.height - 1, "oznaka ne dira naslov: chip.y=" + chip.y + " title.bottom=" + (title.y + title.height))
      verify(smallCard.height - (chip.y + chip.height) >= 2, "ostaje zraka do donjeg ruba kartice")

      var agentChip = one(x.v, "agentTaskChip")
      verify(agentChip)
      compare(agentChip.compact, false)
      compare(agentChip.height, 24)
      compare(agentChip.iconSize, 13)
      gone(x)
    }

    function test_06_day_card_stays_lit_on_task_chip_hover() {
      var x = setup({ done: [doneJob("d1", "Najnoviji posao", "", "claude"), doneJob("d2", "Tablica manjkova", "damir/h-101-tablica-manjkova", "amp")] })
      wait(150)
      var smallCard = one(x.v, "doneJob")
      var chip = one(smallCard, "dayTaskChip")
      verify(smallCard && chip)
      compare(smallCard.lit, false)
      mouseMove(chip, chip.width / 2, chip.height / 2); wait(80)
      compare(chip.hovered, true)
      compare(smallCard.lit, true)
      compare(smallCard.on, true)
      mouseMove(x.v, 0, 0); wait(80)
      compare(chip.hovered, false)
      compare(smallCard.lit, false)
      gone(x)
    }

    function test_07_truncated_agent_title_in_card_tooltip() {
      var longTitle = "Tablica prikaza manjkova količina po skladištima i regalima"
      var dupTitle = "Vrlo dugačak naslov zadatka koji se već nalazi u zadnjoj poruci"
      var rows = [
        { id: "c1", kind: "work", jobs: [{ key: "cc:1", name: "Claude", app: "claude", avatar: "", text: longTitle, said: "Pišem testove", since: Date.now() - 120000, branch: "damir/h-101-tablica-manjkova" }] },
        { id: "c2", kind: "work", jobs: [{ key: "cc:2", name: "Claude", app: "claude", avatar: "", text: "Kratki posao", said: "Radim", since: Date.now() - 90000, branch: "main" }] },
        { id: "c3", kind: "work", jobs: [{ key: "cc:3", name: "Claude", app: "claude", avatar: "", text: dupTitle, said: dupTitle, since: Date.now() - 60000, branch: "main" }] }
      ]
      var x = setup({ rows: rows })
      wait(200)
      var titles = shown(x.v, "cardTitle")
      compare(titles.length, 3)

      var t1 = titles.find(function(t) { return t.text === longTitle })
      var t2 = titles.find(function(t) { return t.text === "Kratki posao" })
      var t3 = titles.find(function(t) { return t.text === dupTitle })
      verify(t1 && t2 && t3)
      var c1 = cardOfTitle(t1), c2 = cardOfTitle(t2), c3 = cardOfTitle(t3)

      // Card 1: truncated with badge -> full title is first line, original tip follows
      compare(t1.truncated, true, "dugi naslov s oznakom na 3 kartice je odrezan")
      var lines1 = c1.tipText.split("\n")
      compare(lines1[0], longTitle)
      verify(lines1[1] && lines1[1].indexOf("Pišem testove") >= 0, "drugi redak zadržava postojeći tip: " + c1.tipText)

      // Hovering card 1 shows rowTip with full title; hovering chip shows chip tip
      mouseMove(c1, 20, 20); wait(360)
      var tip = one(x.v, "rowTip")
      verify(tip && tip.visible, "oblačić kartice je vidljiv")
      compare(tip.text, c1.tipText)
      var chip1 = one(c1, "agentTaskChip")
      verify(chip1)
      mouseMove(chip1, chip1.width / 2, chip1.height / 2); wait(80)
      compare(c1.tipText, chip1.tip)
      mouseMove(x.v, 0, 0); wait(60)

      // Card 2: short title -> not truncated, title not prepended
      compare(t2.truncated, false)
      compare(c2.tipText.indexOf("Kratki posao"), -1)

      // Card 3: truncated title already present in said -> not duplicated
      compare(t3.truncated, true)
      compare(c3.tipText.indexOf("\n"), -1)
      gone(x)
    }
  }

  TestCase {
    name: "Grana185"
    when: windowShown
    function init() { Style.reduceMotion = true }
    function click(item) { mouseClick(item, item.width / 2, item.height / 2); wait(80) }

    function test_01_button_position_copy_and_2s_toast_not_clipped() {
      var x = setup()
      wait(150)
      var big = one(x.v, "linearBig")
      var btn = one(big, "linearBranchButton")
      var openBtn = one(big, "linearOpenButton")
      verify(btn, "gumb grane postoji kad postoji branchName")
      verify(btn.x + btn.width <= openBtn.x, "gumb grane je lijevo od Linear gumba")
      compare(x.v.branchToastMs, 2000)

      // In demo mode nothing is copied, toast still appears
      click(btn)
      compare(Quickshell.execLog.length, 0, "u demo modu ništa se ne kopira")
      var toast = one(x.v, "branchToast")
      verify(toast && toast.opacity > 0, "oblačić se pojavio")
      compare(toast.text, "Kopirano: damir/h-100-potencijalna-greska")
      verify(toast.x >= x.v.pad - 1 && toast.x + toast.width <= x.v.width - x.v.pad + 1, "oblačić nije odrezan po širini")
      verify(toast.y >= 0 && toast.y + toast.height <= x.v.height, "oblačić nije odrezan po visini")

      // Outside demo mode wl-copy receives exact branchName
      x.s.demo = false
      click(btn)
      compare(Quickshell.execLog, [["wl-copy", "--", "damir/h-100-potencijalna-greska"]])

      // Toast disappears after 2 s
      wait(2200)
      compare(x.v.branchToastText, "")
      compare(x.v.branchToastOn, false)
      gone(x)
    }

    function test_02_task_without_branch_name_has_no_button() {
      var x = setup({ tasks: [task("H-97", "Ispis etikete palete", 1, "s-rev", "")] })
      wait(150)
      var big = one(x.v, "linearBig")
      verify(big)
      verify(!one(big, "linearBranchButton"), "bez branchName nema gumba")
      gone(x)
    }

    function test_03_branch_button_hover_keeps_card_lit_and_places_tip_over_it_unclipped() {
      var x = setup()
      wait(150)
      var big = one(x.v, "linearBig")
      var btn = one(big, "linearBranchButton")
      verify(big && btn)
      compare(big.lit, false)

      mouseMove(btn, btn.width / 2, btn.height / 2); wait(380)
      compare(btn.hovered, true)
      compare(big.lit, true)
      compare(big.on, true)

      var tip = one(x.v, "rowTip")
      verify(tip && tip.visible, "oblačić Kopiraj granu je vidljiv")
      compare(tip.text, "Kopiraj granu")
      compare(tip.parent, x.v)
      var btnPos = btn.mapToItem(x.v, 0, 0)
      // 1.92.0: the big card is narrower, so there is no room left of the button: the bubble stands over it and does not cover it
      verify(tip.y + tip.height <= btnPos.y, "oblačić je iznad gumba grane: tipBottom=" + (tip.y + tip.height) + " btnY=" + btnPos.y)
      verify(tip.x >= x.v.pad - 1 && tip.x + tip.width <= x.v.width - x.v.pad + 1, "oblačić je unutar širine pregleda")
      verify(tip.y >= 0 && tip.y + tip.height <= x.v.height, "oblačić je unutar visine pregleda")

      mouseMove(x.v, 0, 0); wait(80)
      compare(btn.hovered, false)
      compare(big.lit, false)
      gone(x)
    }
  }
}
