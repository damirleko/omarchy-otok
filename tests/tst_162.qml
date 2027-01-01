import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "izvor.js" as Izvor

// Otok 1.62.0: jedna ikona po alatu u piluli, oštri znakovi Claudea i Ampa, dozvola uvijek prva, stara pitanja u jednom retku,
// i razlika izmjene datoteke na kartici. Pravi Service, Island, IslandRow, PillFace i PillEnd.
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
  function walk(item, fn) {
    if (!item) return
    fn(item)
    var kids = item.children || []
    for (var i = 0; i < kids.length; i++) walk(kids[i], fn)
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

  readonly property double t0: Date.now()
  // Posao koji radi: njegovo mjesto u popisu je po `since` (stariji prvi).
  function act(key, app, ageMin, over) {
    var names = { amp: "Amp", claude: "Claude", terminal: "Claude", orca: "Doktor" }
    return Object.assign({ key: key, app: app, name: names[app] || app, avatar: "", text: "radi", since: t0 - ageMin * 60000, kind: "work" }, over || {})
  }
  function ask(key, app, ageMin, over) {
    return Object.assign(act(key, app, ageMin), { kind: "need", ask: "Što?", to: "", options: [], notes: [], best: -1 }, over || {})
  }
  function perm(id, text, over) {
    return Object.assign({ kind: "bash", text: text, rows: String(text).split("\n"), diff: [], lines: "", fits: true, why: "", limit: 8, long: "Ovo otvori u Claudeu", id: id }, over || {})
  }
  // Može li se dopustiti: nudi li se "Dozvoli" ili bi točna riječ ipak prošla.
  function allows(svc, j) {
    svc.answer(j, "Dozvoli")
    var went = svc.replies[j.key] === "sending"
    svc.setReply(j.key, "")
    return went || (j.options || []).indexOf("Dozvoli") >= 0
  }
  function permJob(id, ageMin, over) {
    return ask("cc:s1:100:" + id, "terminal", ageMin, Object.assign({ ask: "Želi pokrenuti naredbu", perm: perm(id, "git status"), to: "ask:" + id, options: ["Dozvoli", "Odbij"] }, over || {}))
  }
  function setup(svc, active, waiting) {
    svc.active = active
    svc.rawWait = waiting || []
    svc.applyWait()
  }
  function lead(svc) { return svc.face.line.job.key }
  function second(svc) { return svc.face.second ? svc.face.second.job.key : "" }

  TestCase {
    name: "Otok162"
    when: windowShown

    // ---- 2. jedna ikona po alatu u piluli

    function test_01_two_tools_are_both_there_and_do_not_turn() {
      var svc = loadRealService()
      setup(svc, [act("a1", "amp", 30), act("c1", "claude", 20)])
      compare(lead(svc), "a1")
      compare(second(svc), "c1")
      compare(svc.face.more, 0)
      verify(!svc.face.rotates, "dvoje različitih koji su oboje vidljivi ne mijenjaju mjesta")
      svc.destroy()
    }

    function test_02_the_same_tool_twice_is_one_icon_and_a_number() {
      var svc = loadRealService()
      setup(svc, [act("c1", "claude", 30), act("c2", "terminal", 20)])  // terminal i claude su isto lice
      compare(lead(svc), "c1")
      compare(second(svc), "", "nema druge ikone")
      compare(svc.face.more, 1)
      verify(svc.face.rotates, "i onaj skriven u +1 dolazi na red")
      svc.turn = 1
      compare(lead(svc), "c2")
      compare(svc.face.more, 1)
      svc.destroy()
      // I "Claude Code" po imenu.
      svc = loadRealService()
      setup(svc, [act("c1", "claude", 30), act("c2", "x", 20, { name: "Claude Code" })])
      compare(second(svc), "")
      compare(svc.face.more, 1)
      svc.destroy()
    }

    function test_03_two_of_one_tool_and_one_of_another() {
      var svc = loadRealService()
      setup(svc, [act("a1", "amp", 50), act("a2", "amp", 40), act("c1", "claude", 30)])
      compare(lead(svc), "a1")
      compare(second(svc), "c1")
      compare(svc.face.more, 1, "a2 je u +1")
      verify(svc.face.rotates)
      svc.turn = 1
      compare(lead(svc), "a2")
      compare(second(svc), "c1")
      compare(svc.face.more, 1)
      svc.turn = 2
      compare(lead(svc), "c1")
      compare(second(svc), "a1", "prvi iz drugog alata")
      compare(svc.face.more, 1)
      svc.destroy()
    }

    function test_04_each_orca_bot_with_its_picture_is_a_face_of_its_own() {
      var svc = loadRealService()
      setup(svc, [act("b1", "orca", 50, { avatar: "Doktor" }), act("b2", "orca", 40, { avatar: "Doktor", name: "Doktor" }), act("b3", "orca", 30, { avatar: "Dizajner", name: "Dizajner" })])
      compare(lead(svc), "b1")
      compare(second(svc), "b3", "drugi bot je drugo lice")
      compare(svc.face.more, 1)
      svc.destroy()
      svc = loadRealService()
      setup(svc, [act("b1", "orca", 50, { avatar: "Doktor" }), act("w1", "orca", 40, { avatar: "Doktor", worker: true }), act("c1", "claude", 30)])
      compare(second(svc), "w1", "radnik ima svoju oznaku, pa je drugo lice")
      compare(svc.face.more, 1)
      svc.destroy()
    }

    function test_05_the_number_is_always_exact_and_never_the_same_tool_twice() {
      var apps = ["amp", "claude", "terminal", "orca"], avatars = ["", "", "", "Doktor"], seed = 7
      function rnd(n) { seed = (seed * 1103515245 + 12345) % 2147483648; return seed % n }
      for (var round = 0; round < 60; round++) {
        var svc = loadRealService(), active = [], waiting = [], n = 1 + rnd(7)
        for (var i = 0; i < n; i++) {
          var a = rnd(4), age = 5 + rnd(500)
          if (rnd(3) === 0) waiting.push(ask("w" + i, apps[a], age, { avatar: avatars[a] }))
          else active.push(act("k" + i, apps[a], age, { avatar: avatars[a] }))
        }
        if (rnd(4) === 0 && active.length) svc.pinKey = active[rnd(active.length)].key
        setup(svc, active, waiting)
        svc.turn = rnd(9)
        var f = svc.face, total = waiting.length + active.length
        if (f.idle) { svc.destroy(); continue }
        var shown = 1 + (f.second ? 1 : 0)
        compare(f.more, total - shown, JSON.stringify({ active: active.map(function(j) { return j.key + j.app }), waiting: waiting.map(function(j) { return j.key + j.app }), turn: svc.turn }))
        if (f.second) verify(f.second.tool !== f.line.tool, "dvije iste ikone")
        svc.destroy()
      }
    }

    function test_06_waiting_ones_are_looked_at_first_then_those_who_work() {
      var svc = loadRealService()
      setup(svc, [act("a1", "amp", 30)], [ask("q2", "amp", 20), ask("q1", "claude", 10)])
      compare(lead(svc), "q1", "najnovije pitanje prvo")
      compare(second(svc), "q2", "drugi alat iz popisa koji čeka, ne onaj koji radi")
      compare(svc.face.more, 1)
      svc.destroy()
      svc = loadRealService()
      setup(svc, [act("a1", "amp", 30)], [ask("q2", "claude", 20), ask("q1", "claude", 10)])
      compare(second(svc), "a1", "inače netko tko radi")
      compare(svc.face.more, 1)
      svc.destroy()
      svc = loadRealService()
      setup(svc, [act("c1", "claude", 30)], [ask("q2", "claude", 20), ask("q1", "claude", 10)])
      compare(second(svc), "")
      compare(svc.face.more, 2)
      svc.destroy()
    }

    function test_07_asking_in_the_middle_of_its_turn_counts_once() {
      var svc = loadRealService()
      setup(svc, [act("cc:s9", "claude", 30)], [ask("cc:s9:1", "claude", 5)])
      compare(svc.busy.length, 0)
      compare(svc.face.more, 0)
      compare(second(svc), "")
      svc.destroy()
    }

    function test_08_the_pinned_one_stays_and_the_other_tool_is_beside_it() {
      var svc = loadRealService()
      setup(svc, [act("c1", "claude", 50), act("c2", "claude", 40), act("a1", "amp", 30)])
      svc.pinKey = "c1"
      compare(lead(svc), "c1")
      verify(svc.face.line.pin === true)
      compare(second(svc), "a1")
      compare(svc.face.more, 1)
      verify(!svc.face.rotates, "prikvačeni ne mijenja mjesto")
      svc.pinKey = "a1"
      compare(lead(svc), "a1")
      compare(second(svc), "c1")
      compare(svc.face.more, 1)
      svc.pinKey = "c2"
      setup(svc, [act("c1", "claude", 50), act("c2", "claude", 40)])
      compare(second(svc), "")
      compare(svc.face.more, 1)
      svc.destroy()
    }

    function test_09_who_just_finished_is_never_beside_the_same_icon() {
      var svc = loadRealService()
      setup(svc, [act("c2", "claude", 30), act("a1", "amp", 20)])
      svc.nudge([act("c1", "claude", 40, { ms: 90000 })])
      var f = svc.face
      verify(f.line.nudge === true)
      compare(f.second.job.key, "a1", "drugi alat, ne drugi Claude")
      compare(f.more, 1, "ostaje Claude koji radi")
      svc.destroy()
      svc = loadRealService()
      setup(svc, [act("c2", "claude", 30), act("c3", "claude", 20)])
      svc.nudge([act("c1", "claude", 40, { ms: 90000 })])
      compare(svc.face.second, null)
      compare(svc.face.more, 2)
      svc.destroy()
      svc = loadRealService()
      setup(svc, [act("a1", "amp", 30), act("a2", "amp", 20), act("c2", "claude", 10)])
      svc.nudge([act("a0", "amp", 40, { ms: 90000 })])
      compare(svc.face.second.job.key, "c2")
      compare(svc.face.more, 2)
      verify(!svc.face.rotates, "drugi alat je samo jedan, pa je ovaj vidljivo u paru")
      svc.destroy()
      svc = loadRealService()
      setup(svc, [])
      svc.nudge([act("c1", "claude", 40, { ms: 90000 })])
      compare(svc.face.second, null)
      compare(svc.face.more, 0)
      svc.destroy()
    }

    function test_10_the_turns_of_the_small_island_visit_everybody_who_can_lead() {
      var svc = loadRealService()
      setup(svc, [act("c1", "claude", 50), act("c2", "claude", 40), act("c3", "claude", 30), act("a1", "amp", 20)])
      var seen = {}
      for (var i = 0; i < 8; i++) { svc.turn = i; seen[lead(svc)] = true }
      compare(Object.keys(seen).sort().join(), "a1,c1,c2,c3", "i skriveni u +N dolaze na red")
      svc.destroy()
    }

    // ---- 3. dozvola je uvijek prva

    function test_11_a_permission_is_first_the_newest_of_them_first() {
      var svc = loadRealService()
      setup(svc, [], [ask("q1", "claude", 5), permJob("p1", 40), ask("q2", "amp", 3), permJob("p2", 20)])
      compare(svc.wait.map(function(j) { return j.key }).join(), "q1,q2,cc:s1:100:p1,cc:s1:100:p2", "dozvole su na kraju, odakle se čita najnovije prvo")
      var rows = svc.askRows({})
      compare(rows.map(function(r) { return r.jobs[0].key }).join(), "cc:s1:100:p2,cc:s1:100:p1,q2,q1")
      compare(lead(svc), "cc:s1:100:p2", "lijevo u piluli")
      compare(svc.lines.alarm, "cc:s1:100:p2")
      svc.destroy()
    }

    function test_12_while_a_permission_waits_the_pill_stays_on_it() {
      var svc = loadRealService()
      setup(svc, [act("a1", "amp", 30)], [permJob("p1", 5), ask("q1", "amp", 3), ask("q2", "claude", 2)])
      verify(!svc.face.rotates)
      svc.turn = 0
      compare(lead(svc), "cc:s1:100:p1")
      svc.stir([{ k: "alert", job: svc.wait[0] }])
      compare(svc.turn, 0, "novi događaj ne miče pilulu s dozvole")
      compare(lead(svc), "cc:s1:100:p1")
      // Bez dozvole se izmjenjuju i oni skriveni u +N.
      setup(svc, [act("a1", "amp", 30)], [ask("q1", "amp", 3), ask("q2", "claude", 2), ask("q3", "claude", 1)])
      verify(svc.face.rotates)
      svc.destroy()
    }

    function test_13_the_counts_the_sound_and_the_notifications_do_not_know_the_group() {
      var svc = loadRealService()
      setup(svc, [], [permJob("p1", 5), ask("q1", "amp", 3 * 60), ask("q2", "amp", 4 * 60)])
      compare(svc.wait.length, 3)
      compare(svc.waitText, "3 te trebaju")
      compare(svc.askRows({}).length, 2, "kartica ih skuplja")
      compare(svc.askRows({})[1].jobs.length, 2)
      compare(svc.lines.list.length, 3, "pilula računa sve koji čekaju")
      svc.destroy()
    }

    function test_14_older_questions_group_only_with_two_and_something_fresher() {
      var svc = loadRealService()
      var HOURS = 60
      setup(svc, [], [ask("q1", "amp", 3 * HOURS), ask("q2", "amp", 2 * HOURS), ask("q3", "claude", 10)])
      var rows = svc.askRows({})
      compare(rows.length, 2)
      verify(rows[1].group === true)
      compare(rows[1].jobs.map(function(j) { return j.key }).join(), "q2,q1", "najnovije prvo")
      compare(rows[0].jobs[0].key, "q3")
      // Samo jedno staro: ostaje kako je.
      setup(svc, [], [ask("q1", "amp", 3 * HOURS), ask("q3", "claude", 10)])
      compare(svc.askRows({}).length, 2)
      verify(!svc.askRows({})[1].group)
      // Dva stara, ništa svježije od njih: nema skupine.
      setup(svc, [], [ask("q1", "amp", 3 * HOURS), ask("q2", "amp", 2 * HOURS)])
      compare(svc.askRows({}).length, 2)
      verify(!svc.askRows({})[0].group && !svc.askRows({})[1].group)
      // Dva stara i svježija dozvola.
      setup(svc, [], [ask("q1", "amp", 3 * HOURS), ask("q2", "amp", 2 * HOURS), permJob("p1", 1)])
      compare(svc.askRows({}).length, 2)
      verify(svc.askRows({})[1].group === true)
      svc.destroy()
    }

    function test_15_the_limit_is_more_than_an_hour() {
      var svc = loadRealService()
      var fresh = ask("q3", "claude", 1)
      var at = Date.now()
      function old(age) { return ask("o" + age, "amp", 0, { since: at - age }) }
      setup(svc, [], [old(svc.olderMs), old(svc.olderMs), fresh])
      compare(svc.askRows({}, at).length, 3, "točno sat nije starije")
      setup(svc, [], [old(svc.olderMs + 1), old(svc.olderMs + 1), fresh])
      compare(svc.askRows({}, at).length, 2)
      compare(svc.olderMs, 3600000)
      svc.destroy()
    }

    function test_16_errors_and_permissions_are_never_hidden() {
      var svc = loadRealService()
      var err = ask("e1", "amp", 5 * 60, { kind: "error", ask: "greška" })
      setup(svc, [], [err, permJob("p0", 6 * 60), ask("q1", "amp", 3 * 60), ask("q2", "amp", 4 * 60), ask("q3", "claude", 1)])
      var rows = svc.askRows({})
      var single = rows.filter(function(r) { return !r.group }).map(function(r) { return r.jobs[0].key })
      verify(single.indexOf("e1") >= 0 && single.indexOf("cc:s1:100:p0") >= 0 && single.indexOf("q3") >= 0)
      compare(rows.filter(function(r) { return r.group })[0].jobs.length, 2)
      // Samo greške i dozvole, sve staro: ništa se ne skuplja.
      setup(svc, [], [err, permJob("p0", 6 * 60), permJob("p1", 7 * 60), ask("q3", "claude", 1)])
      compare(svc.askRows({}).length, 4)
      svc.destroy()
    }

    function test_17_what_damir_has_open_never_goes_into_the_group() {
      var svc = loadRealService()
      var q1 = ask("q1", "amp", 3 * 60, { to: "x", options: ["A", "B"] }), q2 = ask("q2", "amp", 4 * 60, { to: "y", options: ["A"] }), q3 = ask("q3", "amp", 5 * 60)
      setup(svc, [], [q3, q2, q1, ask("n", "claude", 1)])
      compare(svc.askRows({}).filter(function(r) { return r.group })[0].jobs.length, 3)
      svc.replyKey = "q2"
      var rows = svc.askRows({})
      compare(rows.filter(function(r) { return r.group })[0].jobs.map(function(j) { return j.key }).join(), "q1,q3")
      verify(rows.some(function(r) { return !r.group && r.jobs[0].key === "q2" }), "otvoreno ostaje svoj redak")
      svc.replyKey = ""
      svc.typingKey = "q1"
      verify(svc.askRows({}).some(function(r) { return !r.group && r.jobs[0].key === "q1" }), "piše odgovor")
      svc.typingKey = ""
      svc.setReply("q3", "sending")
      verify(svc.askRows({}).some(function(r) { return !r.group && r.jobs[0].key === "q3" }), "šalje")
      svc.setReply("q3", "")
      // Dva ostaju dva: s jednim viška skupine nema.
      svc.replyKey = "q2"
      svc.typingKey = "q1"
      verify(!svc.askRows({}).some(function(r) { return r.group }), "ostao je samo jedan")
      svc.destroy()
    }

    function test_18_show_opens_them_one_by_one_and_hide_closes() {
      var svc = loadRealService()
      setup(svc, [], [ask("q2", "amp", 4 * 60), ask("q1", "amp", 3 * 60), ask("n", "claude", 1)])
      compare(svc.askRows({}).length, 2)
      svc.olderOpen = true
      var rows = svc.askRows({})
      compare(rows.map(function(r) { return r.group ? "G" : r.jobs[0].key }).join(), "n,G,q1,q2")
      svc.olderOpen = false
      compare(svc.askRows({}).length, 2)
      svc.olderOpen = true
      setup(svc, [], [ask("n", "claude", 1)])
      verify(!svc.olderOpen, "skupine više nema: nema ni otvorene")
      svc.destroy()
    }

    function test_19_the_words_of_the_group_count_in_croatian() {
      var svc = loadRealService()
      function jobs(n) { var l = []; for (var i = 0; i < n; i++) l.push(ask("q" + i, "amp", 3 * 60 + i)); return l }
      var want = { 2: "starija pitanja", 3: "starija pitanja", 4: "starija pitanja", 5: "starijih pitanja", 11: "starijih pitanja", 12: "starijih pitanja", 14: "starijih pitanja",
                   21: "starije pitanje", 22: "starija pitanja", 24: "starija pitanja", 25: "starijih pitanja", 31: "starije pitanje" }
      Object.keys(want).forEach(function(n) { compare(svc.olderTitle(jobs(Number(n))), n + " " + want[n], "n = " + n) })
      compare(svc.olderLine([ask("q1", "amp", 3 * 60), ask("q2", "amp", 4 * 60 + 30)], t0), "Amp · najstarije prije 4 h")
      compare(svc.olderLine([ask("q1", "amp", 3 * 60), ask("q2", "amp", 2 * 60)], t0), "Amp · najstarije prije 3 h")
      compare(svc.olderLine([ask("q1", "amp", 3 * 60), ask("q2", "claude", 2 * 60)], t0), "Amp i Claude · najstarije prije 3 h")
      svc.destroy()
    }

    function test_20_keys_go_to_the_card_with_the_numbers_and_the_first_is_the_permission() {
      var svc = loadRealService()
      var p = permJob("p1", 2)
      var q1 = ask("q1", "amp", 3 * 60, { to: "x", options: ["A", "B"] }), q2 = ask("q2", "amp", 4 * 60, { to: "y", options: ["A", "B"] })
      setup(svc, [], [q2, q1, p])
      svc.nextAsk()
      compare(svc.replyKey, p.key, "dozvola je otvorena prva")
      verify(svc.asked && svc.asked.key === p.key)
      svc.replyAt = Date.now() - 5000
      svc.pick(2)
      compare(svc.replies[p.key], "sending", "tipka 2 je Odbij te dozvole")
      compare(svc.replies["q1"] || "", "")
      compare(svc.replies["q2"] || "", "")
      svc.destroy()
      // Bez dozvole: najnovije pitanje s odgovorima, ne ono u skupini.
      svc = loadRealService()
      var fresh = ask("n", "claude", 1, { to: "z", options: ["A", "B"] })
      setup(svc, [], [q2, q1, fresh])
      svc.nextAsk()
      compare(svc.replyKey, "n")
      svc.destroy()
    }

    function test_21_the_card_has_the_permission_first_and_one_row_for_the_older() {
      var svc = loadRealService()
      var p = permJob("p1", 2)
      var q1 = ask("q1", "amp", 3 * 60, { to: "x", options: ["A"] }), q2 = ask("q2", "amp", 4 * 60 + 30, { to: "y", options: ["A"] })
      setup(svc, [], [q2, q1, p])
      svc.queue([{ k: "alert", job: p }])
      tryVerify(function() { return !!svc.shown }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000)
      wait(80)
      compare(island.rows.length, 2)
      compare(island.rows[0].jobs[0].key, p.key)
      verify(island.rows[1].group === true)
      var titles = findAllByName(island, "rowTitle").map(function(t) { return t.text })
      compare(titles.join("|"), "Claude traži dozvolu|2 starija pitanja")
      compare(findAllByName(island, "rowLine")[1].text, "Amp · najstarije prije 4 h")
      verify(findByName(island, "permBlock").visible, "dozvola je otvorena: vidi se što traži")
      var toggle = findByName(island, "olderToggle")
      verify(toggle && toggle.enabled)
      compare(findAllByName(island, "rowAction").filter(function(a) { return a.visible && a.text === "Pokaži" }).length, 1)
      mouseClick(toggle, toggle.width / 2, toggle.height / 2)
      verify(svc.olderOpen)
      tryVerify(function() { return island.rows.length === 4 }, 2000, "klik sam osvježi retke")
      compare(island.rows.length, 4, "Pokaži otvara pitanja jedno po jedno")
      compare(findAllByName(island, "rowAction").filter(function(a) { return a.visible && a.text === "Sakrij" }).length, 1)
      compare(svc.wait.length, 3)
      island.destroy(); svc.destroy()
    }

    function test_21b_the_overview_has_the_same_group_and_counts_the_same() {
      var svc = loadRealService()
      var p = permJob("p1", 2)
      setup(svc, [act("a1", "amp", 5)], [ask("q2", "amp", 4 * 60), ask("q1", "amp", 3 * 60), p])
      svc.toggleAll("")
      tryVerify(function() { return !!svc.shown && svc.shown.k === "all" }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 }, 2000)
      wait(100)
      compare(island.rows.map(function(r) { return r.group ? "G" + r.jobs.length : r.kind === "work" ? "W" : r.jobs[0].key }).join(), "cc:s1:100:p1,G2,W")
      compare(island.more, 0, "skupina je pokazana, ne skrivena: Još N računa pokazane")
      verify(findAllByName(island, "rowTitle").map(function(t) { return t.text }).indexOf("2 starija pitanja") >= 0)
      island.destroy(); svc.destroy()
    }

    function test_21c_show_in_the_overview_shows_the_older_ones_or_counts_them_exactly() {
      var svc = loadRealService()
      var p = permJob("p1", 2)
      setup(svc, [act("a1", "amp", 5)], [ask("q2", "amp", 4 * 60, { to: "y", options: ["A"] }), ask("q1", "amp", 3 * 60, { to: "x", options: ["A"] }), p])
      svc.toggleAll("")
      tryVerify(function() { return !!svc.shown && svc.shown.k === "all" }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 }, 2000)
      wait(100)
      var toggle = findByName(island, "olderToggle")
      mouseClick(toggle, toggle.width / 2, toggle.height / 2)
      verify(svc.olderOpen)
      var keys = function() { return island.rows.map(function(r) { return r.group ? "G" : r.jobs[0].key }).join() }
      tryVerify(function() { return keys().indexOf("q1") >= 0 }, 2000, "klik sam osvježi pregled: " + keys())
      verify(keys().indexOf("q2") >= 0, keys())
      var shownJobs = island.rows.reduce(function(n, r) { return n + (r.group ? 0 : r.jobs.length) }, 0)
      compare(island.more, svc.wait.length + svc.busy.length - shownJobs, "Još N točno")
      island.destroy(); svc.destroy()
    }

    function test_30_a_permission_that_arrives_beside_an_open_answer_is_shown_and_the_answer_stays() {
      var svc = loadRealService()
      var q = [ask("f1", "amp", 5, { to: "x", options: ["A", "B"] }), ask("f2", "amp", 4), ask("f3", "claude", 3)]
      setup(svc, [], q)
      svc.queue([{ k: "alert", job: svc.wait[svc.wait.length - 1] }])
      tryVerify(function() { return !!svc.shown }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000)
      wait(100)
      svc.startReply(svc.wait[0])
      wait(200)
      var keysOf = function() { return island.rows.map(function(r) { return r.jobs[0].key }).join() }
      var before = keysOf()
      var y0 = rowTop(island, "f1") - rowTop(island, "f3")
      setup(svc, [], q.concat([permJob("p1", 0)]))
      tryVerify(function() { return keysOf().indexOf("cc:s1:100:p1") >= 0 }, 2000, "dozvola je među prikazanima: " + keysOf() + " (+" + island.more + ")")
      compare(keysOf().split(",").indexOf("f1"), before.split(",").indexOf("f1"), "otvoreno pitanje je na istom mjestu u popisu")
      tryVerify(function() { return Math.abs(rowTop(island, "f1") - rowTop(island, "f3") - y0) < 0.01 }, 2000, "gumbi se ne miču pod mišem")
      island.destroy(); svc.destroy()
    }
    function rowTop(is, key) {
      var y = -1
      walk(is, function(it) { if (it.hasOwnProperty("askShown") && it.jobs[0].key === key && !it.group) y = it.mapToItem(is, 0, 0).y })
      return y
    }

    function test_31_an_answer_in_an_open_group_keeps_the_group_and_the_order() {
      var svc = loadRealService()
      var l = [ask("q2", "amp", 240, { to: "y", options: ["A", "B"] }), ask("q1", "amp", 180, { to: "x", options: ["A", "B"] }), ask("n", "claude", 1)]
      setup(svc, [], l)
      svc.queue([{ k: "alert", job: svc.wait[svc.wait.length - 1] }])
      tryVerify(function() { return !!svc.shown }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000)
      wait(100)
      var toggle = findByName(island, "olderToggle")
      mouseClick(toggle, toggle.width / 2, toggle.height / 2)
      tryVerify(function() { return island.rows.length === 4 }, 2000)
      wait(600)
      var order = island.rows.map(function(r) { return r.group ? "G" : r.jobs[0].key }).join()
      var y0 = rowTop(island, "q1") - rowTop(island, "n")
      svc.startReply(svc.wait.find(function(j) { return j.key === "q1" }))
      wait(500)
      setup(svc, [], l)
      wait(500)
      compare(island.rows.map(function(r) { return r.group ? "G" : r.jobs[0].key }).join(), order, "skupina i redoslijed ostaju")
      verify(svc.olderOpen, "skupina ostaje otvorena dok je odgovor otvoren")
      compare(rowTop(island, "q1") - rowTop(island, "n"), y0, "q1 se ne miče u kartici")
      svc.replyKey = ""
      setup(svc, [], l)
      wait(300)
      verify(svc.olderOpen, "nakon odustajanja skupina ostaje otvorena")
      compare(island.rows.length, 4)
      island.destroy(); svc.destroy()
    }

    function openCard(svc) {
      svc.queue([{ k: "alert", job: svc.wait[svc.wait.length - 1] }])
      tryVerify(function() { return !!svc.shown }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000)
      wait(100)
      return island
    }
    function openOverview(svc) {
      svc.toggleAll("")
      tryVerify(function() { return !!svc.shown && svc.shown.k === "all" }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 }, 2000)
      wait(100)
      return island
    }
    function olds(n) {
      var l = []
      for (var i = n; i >= 1; i--) l.push(ask("o" + i, "amp", 60 + 10 * i, { to: "x", options: ["A"] }))
      return l
    }
    function rowKeys(island) { return island.rows.map(function(r) { return r.group ? "G" : r.jobs[0].key }).join() }

    function test_33_more_on_the_card_counts_jobs_and_not_rows() {
      var svc = loadRealService()
      setup(svc, [], olds(5).concat([ask("f1", "amp", 3), ask("f2", "amp", 2), ask("f3", "claude", 1)]))
      var island = openCard(svc)
      compare(rowKeys(island), "f3,f2,f1")
      compare(island.more, 5, "5 starih pitanja u skupini koja se ne vidi")
      island.destroy(); svc.destroy()
      svc = loadRealService()
      setup(svc, [], olds(5).concat([ask("f1", "amp", 3), ask("f2", "amp", 2), permJob("p1", 1)]))
      island = openCard(svc)
      compare(rowKeys(island), "cc:s1:100:p1,f2,f1")
      compare(island.more, 5)
      island.destroy(); svc.destroy()
    }

    function test_34_the_overview_shows_every_permission() {
      var svc = loadRealService()
      setup(svc, [act("a1", "amp", 5), act("a2", "amp", 6)], [ask("f1", "amp", 3), permJob("p1", 3), permJob("p2", 2), permJob("p3", 1)])
      var island = openOverview(svc)
      var keys = rowKeys(island)
      ;["p1", "p2", "p3"].forEach(function(p) { verify(keys.indexOf("cc:s1:100:" + p) >= 0, p + " je vidljiva: " + keys) })
      var seen = {}
      island.rows.forEach(function(r) { r.jobs.forEach(function(j) { seen[j.key] = 1 }) })
      compare(island.more, svc.wait.length + svc.busy.length - Object.keys(seen).length, "Još N točno")
      island.destroy(); svc.destroy()
    }

    function test_35_closing_puts_the_group_back_and_the_open_overview_keeps_some_work() {
      var svc = loadRealService()
      setup(svc, [act("a1", "amp", 5), act("a2", "amp", 6), act("a3", "claude", 7)], olds(3).concat([ask("f1", "amp", 3)]))
      var island = openOverview(svc)
      var toggle = findByName(island, "olderToggle")
      mouseClick(toggle, toggle.width / 2, toggle.height / 2)
      tryVerify(function() { return island.rows.length > 4 || island.rows.some(function(r) { return !r.group && r.jobs[0].key === "o3" }) }, 2000)
      var works = island.rows.filter(function(r) { return r.kind === "work" }).length
      verify(works >= 2, "Radi sada ne nestaje: " + works)
      var seen = {}
      island.rows.forEach(function(r) { r.jobs.forEach(function(j) { seen[j.key] = 1 }) })
      compare(island.more, svc.wait.length + svc.busy.length - Object.keys(seen).length)
      svc.close()
      verify(!svc.olderOpen, "zatvaranje vraća skupinu")
      island.destroy(); svc.destroy()
      svc = loadRealService()
      setup(svc, [], olds(2).concat([ask("f1", "amp", 3)]))
      island = openCard(svc)
      toggle = findByName(island, "olderToggle")
      mouseClick(toggle, toggle.width / 2, toggle.height / 2)
      verify(svc.olderOpen)
      svc.close()
      verify(!svc.olderOpen, "i kartica")
      island.destroy(); svc.destroy()
    }

    function test_36_the_group_keeps_its_place_when_its_first_member_changes() {
      var svc = loadRealService()
      var young = ask("y1", "amp", 59, { to: "x", options: ["A"] })
      var l = olds(2).concat([young, ask("n", "claude", 1, { to: "z", options: ["A", "B"] })])
      setup(svc, [], l)
      var island = openCard(svc)
      var toggle = findByName(island, "olderToggle")
      mouseClick(toggle, toggle.width / 2, toggle.height / 2)
      tryVerify(function() { return island.rows.length === 5 }, 2000)
      wait(300)
      svc.startReply(svc.wait.find(function(j) { return j.key === "n" }))
      wait(300)
      var ids = island.rows.map(function(r) { return r.id })
      var g = island.rows.findIndex(function(r) { return r.group })
      var m0 = svc.movedAt
      var aged = ask("y1", "amp", 61, { to: "x", options: ["A"] })
      setup(svc, [], olds(2).concat([aged, l[3]]))
      wait(500)
      var after = island.rows.findIndex(function(r) { return r.group })
      compare(island.fresh[island.rows[after].id].jobs.length, 2, "dok je odgovor otvoren, y1 ne ulazi u skupinu")
      compare(island.rows[0].jobs[0].key, "n", "otvoreno pitanje ostaje na vrhu")
      compare(after, g, "skupina ostaje na svom mjestu")
      compare(rowKeys(island), "n,y1,G,o1,o2", "redoslijed ostaje")
      compare(island.rows[after].id, ids[g], "stalan ključ skupine")
      compare(svc.movedAt, m0, "ništa se nije pomaklo pod mišem")
      svc.replyKey = ""
      tryVerify(function() { var i = island.rows.findIndex(function(r) { return r.group }); return i >= 0 && (island.fresh[island.rows[i].id] || island.rows[i]).jobs.length === 3 }, 2000, "nakon zatvaranja y1 ulazi u skupinu: " + rowKeys(island))
      compare(island.rows[island.rows.findIndex(function(r) { return r.group })].id, ids[g], "ključ skupine je isti i s novim članom")
      island.destroy(); svc.destroy()
    }

    function openList(svc) {
      // The list of rows is the card the mouse brings (a left click opens drops since 1.115.0).
      svc.looking = true
      svc.lookJob = { key: "" }
      svc.open("list", [])
      tryVerify(function() { return !!svc.shown && svc.shown.k === "list" }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 }, 2000)
      wait(100)
      return island
    }
    function seenKeys(island) {
      var seen = {}
      island.rows.forEach(function(r) { r.jobs.forEach(function(j) { seen[j.key] = 1 }) })
      return seen
    }

    function test_37_the_overview_keeps_the_open_answer_and_every_permission() {
      [1, 2].forEach(function(n) {
        var svc = loadRealService()
        var q = [ask("f1", "amp", 5, { to: "x", options: ["A", "B"] })]
        if (n === 2) q.push(ask("f2", "amp", 4, { to: "y", options: ["A", "B"] }))
        setup(svc, [act("a1", "amp", 5)], q)
        svc.toggleKeys()
        tryVerify(function() { return !!svc.shown && svc.shown.k === "all" }, 2000)
        svc.at = "T"
        var island = loadIsland(svc)
        tryVerify(function() { return island.up && island.rows.length > 0 }, 2000)
        wait(100)
        verify(svc.replyKey !== "", "odgovor je otvoren")
        var open = svc.replyKey
        var top = island.rows.findIndex(function(r) { return r.jobs[0].key === open })
        setup(svc, [act("a1", "amp", 5)], q.concat([permJob("p1", 2), permJob("p2", 1)]))
        wait(400)
        var keys = rowKeys(island)
        ;["p1", "p2"].forEach(function(p) { verify(keys.indexOf("cc:s1:100:" + p) >= 0, p + " je vidljiva: " + keys) })
        verify(keys.split(",").indexOf(open) >= 0, "otvoreno pitanje je vidljivo: " + keys)
        compare(island.rows.findIndex(function(r) { return r.jobs[0].key === open }), top, "otvoreno pitanje na istom mjestu")
        compare(island.more, svc.wait.length + svc.busy.length - Object.keys(seenKeys(island)).length, "Još N točno")
        island.destroy(); svc.destroy()
      })
    }

    function test_38_the_list_keeps_the_open_answer_and_every_permission_and_counts_the_group_by_its_jobs() {
      var svc = loadRealService()
      var b = []
      for (var i = 0; i < 6; i++) b.push(act("a" + i, "amp", 5 + i))
      var q = [ask("f1", "amp", 5, { to: "x", options: ["A", "B"] }), ask("f2", "amp", 4), ask("f3", "amp", 3), ask("f4", "amp", 2)]
      setup(svc, b, q)
      var island = openList(svc)
      svc.startReply(svc.wait[0])
      wait(300)
      var open = island.rows.findIndex(function(r) { return r.jobs[0].key === "f1" })
      verify(open >= 0)
      setup(svc, b, q.concat([permJob("p1", 1)]))
      wait(400)
      var keys = rowKeys(island)
      verify(keys.indexOf("cc:s1:100:p1") >= 0, "dozvola je vidljiva: " + keys)
      compare(island.rows.findIndex(function(r) { return r.jobs[0].key === "f1" }), open, "otvoreno pitanje na istom mjestu")
      island.destroy(); svc.destroy()
      svc = loadRealService()
      var fresh = []
      for (var k = 1; k <= 8; k++) fresh.push(ask("g" + k, "claude", k))
      setup(svc, [act("a1", "amp", 5), act("a2", "amp", 6)], olds(3).concat(fresh))
      island = openList(svc)
      compare(island.rows.length, 8)
      compare(island.more, 3, "skupina od 3 iza 8. retka")
      compare(island.running.items.length, 2, "poslovi su linije ispod pitanja (1.124.0)")
      island.destroy(); svc.destroy()
    }

    function test_39_the_line_of_the_group_is_one_line_and_the_open_answer_stays_put() {
      var svc = loadRealService()
      var q = [ask("o2", "amp", 200, { to: "y", options: ["A", "B"] }), ask("o1", "amp", 190, { to: "x", options: ["A", "B"] }), ask("n", "amp", 1)]
      setup(svc, [], q)
      var island = openCard(svc)
      var toggle = findByName(island, "olderToggle")
      mouseClick(toggle, toggle.width / 2, toggle.height / 2)
      tryVerify(function() { return island.rows.length === 4 }, 2000)
      svc.startReply(svc.wait.find(function(j) { return j.key === "o2" }))
      wait(500)
      var y0 = rowTop(island, "o2") - rowTop(island, "n")
      var line = function() { return findAllByName(island, "rowLine").filter(function(t) { return t.text.indexOf("najstarije") >= 0 })[0] }
      var h0 = line().implicitHeight
      setup(svc, [], [ask("o3", "claude", 180, { to: "z", options: ["A"] })].concat(q.slice(0, 2)).concat([q[2]]))
      wait(500)
      compare(line().lineCount, 1, "podnaslov skupine je u jednom retku")
      compare(line().implicitHeight, h0)
      compare(rowTop(island, "o2") - rowTop(island, "n"), y0, "otvoreni odgovor se ne miče")
      island.destroy(); svc.destroy()
    }

    function test_40_an_ordinary_line_still_elides_and_the_group_line_is_one_line() {
      var svc = loadRealService()
      var island = null
      setup(svc, [], olds(2).concat([ask("n", "amp", 1, { where: "x".repeat(200) })]))
      island = openCard(svc)
      var lines = findAllByName(island, "rowLine")
      // 1.123.0: on the card of a question the name of its job is the title.
      var plain = findAllByName(island, "rowTitle").filter(function(t) { return t.text.indexOf("xxxx") === 0 })[0]
      verify(plain, "običan redak s dugim tekstom")
      compare(plain.elide, Text.ElideRight)
      compare(plain.lineCount, 1)
      var grp = lines.filter(function(t) { return t.text.indexOf("najstarije") >= 0 })[0]
      compare(grp.lineCount, 1)
      island.destroy(); svc.destroy()
    }

    function test_41_no_new_group_forms_while_an_answer_is_open() {
      var svc = loadRealService()
      var o = [ask("o3", "amp", 200, { to: "z", options: ["A", "B"] }), ask("o2", "amp", 190), ask("o1", "amp", 180)]
      setup(svc, [], o)
      var island = openCard(svc)
      compare(rowKeys(island), "o1,o2,o3")
      svc.startReply(svc.wait.find(function(j) { return j.key === "o3" }))
      wait(300)
      var f = ask("f", "claude", 0)
      setup(svc, [], o.concat([f]))
      wait(500)
      compare(rowKeys(island).split(",").slice(0, 3).join(), "o1,o2,o3", "iznad otvorenog ništa se ne mijenja")
      verify(!island.rows.some(function(r) { return r.group }), "nema nove skupine dok je odgovor otvoren")
      svc.replyKey = ""
      tryVerify(function() { return island.rows.some(function(r) { return r.group }) }, 2000, "nakon zatvaranja skupina nastaje sama: " + rowKeys(island))
      island.destroy(); svc.destroy()
    }

    function test_42_an_open_group_beyond_the_list_counts_each_job_once() {
      var svc = loadRealService()
      var fresh = []
      for (var k = 1; k <= 9; k++) fresh.push(ask("g" + k, "claude", k))
      setup(svc, [], olds(3).concat(fresh))
      svc.olderOpen = true
      var island = openList(svc)
      compare(island.rows.length, 8)
      compare(island.more, svc.wait.length - 8, "skriveno je 9. svježe pitanje i 3 stara, svaki jednom")
      compare(island.more, 4)
      island.destroy(); svc.destroy()
    }

    // ---- 1. oštri znakovi u piluli

    function test_22_claude_and_amp_are_drawn_without_a_picture() {
      var claude = Qt.createQmlObject('import QtQuick; import "../src/"; MiniFace { cut: "#000000"; d: ({ sign: "claude", tone: "#ff5a1f", appIcon: "file:///nema.png" }) }', root, "c.qml")
      var amp = Qt.createQmlObject('import QtQuick; import "../src/"; MiniFace { cut: "#000000"; d: ({ sign: "amp", tone: "#ff5a1f", appIcon: "file:///nema.png" }) }', root, "a.qml")
      wait(30)
      ;[claude, amp].forEach(function(f) {
        var pictures = []
        walk(f, function(it) { if (it.hasOwnProperty("fillMode") && it.visible && String(it.source) !== "") pictures.push(it) })
        compare(pictures.length, 0, "nijedna slika")
      })
      compare(claude.width, 20); compare(claude.height, 20)
      compare(amp.height, 20); verify(amp.width >= 28)
      compare(claude.border.width, 1); compare(String(claude.border.color), "#ff5a1f", "prsten je u boji stanja")
      compare(String(claude.color), "#000000", "unutra je podloga kapsule")
      compare(String(amp.border.color), "#ff5a1f")
      var spokes = findAllByName(claude, "claudeSpoke")
      compare(spokes.length, 4)
      compare(spokes.map(function(s) { return s.rotation }).sort(function(a, b) { return a - b }).join(), "0,45,90,135")
      compare(String(spokes[0].color), "#e08a6c")
      var word = findByName(amp, "ampWord")
      compare(word.text, "amp"); verify(word.font.bold); compare(word.renderType, Text.NativeRendering); compare(word.font.pixelSize, 10)
      verify(word.width <= amp.width - 4, "riječ stane u prsten")
      ;[claude, amp].forEach(function(f) {
        walk(f, function(it) {
          if (!it.visible || it.objectName === "claudeSpoke") return  // zakrenuta crta je glatka, ali joj je središte na cijeloj točki
          ;["x", "y", "width", "height"].forEach(function(p) { if (it[p] !== undefined && typeof it[p] === "number") compare(it[p], Math.round(it[p]), (it.objectName || String(it)) + "." + p) })
        })
        compare(f.mapToItem(root, 0, 0).x % 1, 0)
      })
      spokes.forEach(function(s) { var c = s.mapToItem(root, s.width / 2, s.height / 2), o = claude.mapToItem(root, claude.width / 2, claude.height / 2); compare(c.x, o.x); compare(c.y, o.y) })
      claude.destroy(); amp.destroy()
    }

    function test_23_the_sign_is_dark_enough_on_a_light_capsule() {
      var f = Qt.createQmlObject('import QtQuick; import "../src/"; MiniFace { cut: "#eff1f5"; d: ({ sign: "claude", tone: "#ff5a1f" }) }', root, "l.qml")
      var spoke = findAllByName(f, "claudeSpoke")[0]
      verify(spoke.color.hslLightness < 0.5, "na svijetloj kapsuli znak je tamniji")
      f.destroy()
    }

    function test_24_orca_bots_and_workers_keep_their_picture_and_the_drop_its_look() {
      var bot = Qt.createQmlObject('import QtQuick; import "../src/"; MiniFace { cut: "#000000"; d: ({ avatar: "Doktor", worker: true, tone: "#ff5a1f" }) }', root, "b.qml")
      compare(bot.width, 18)
      verify(!findAllByName(bot, "claudeSpoke").some(function(x) { return x.visible }) && !findByName(bot, "ampWord").visible)
      var drop = Qt.createQmlObject('import QtQuick; import "../src/"; MiniFace { cut: "#000000"; d: ({ avatar: "", appIcon: "file:///nema.png" }) }', root, "d.qml")
      compare(drop.width, 18, "kapljica (AgentDrop) nema sign, pa je kao prije")
      verify(!findAllByName(drop, "claudeSpoke").some(function(x) { return x.visible }) && !findByName(drop, "ampWord").visible)
      bot.destroy(); drop.destroy()
    }

    // The second place empties when only one works: the face is told null while it still has its ring (1.62.1).
    function test_24b_a_face_that_goes_away_reads_nothing_of_null() {
      failOnWarning(/TypeError/)
      var kinds = [{ sign: "claude", tone: "#ff5a1f" }, { sign: "amp", tone: "#ff5a1f" }, { avatar: "Doktor", worker: true, tone: "#ff5a1f" }]
      kinds.forEach(function(d) {
        var f = Qt.createQmlObject('import QtQuick; import "../src/"; MiniFace { cut: "#000000" }', root, "n.qml")
        f.d = d
        tryCompare(f.border, "color", "#ff5a1f")
        f.d = null
        tryCompare(f.border, "color", "#00000000")
        tryCompare(f, "color", "#00000000")
        f.d = d
        tryCompare(f.border, "color", "#ff5a1f")
        f.destroy()
      })
    }

    function test_25_the_pill_is_wide_enough_for_either_sign() {
      var cut = "#000000"
      function face(sign, name) { return { idle: false, rhythm: "work", rhythmTone: "#ff5a1f", more: 0, second: null, line: { id: sign + name, icon: "face", avatar: "", sign: sign, tone: "#ff5a1f", name: "x", tool: sign } } }
      var left = Qt.createQmlObject('import QtQuick; import "../src/"; PillFace { live: false; cut: "#000000" }', root, "pf.qml")
      left.face = face("claude", "1")
      wait(40)
      var claudeW = left.implicitWidth
      left.face = face("amp", "2")
      wait(40)
      var ampW = left.implicitWidth
      verify(ampW > claudeW, "širina prati znak")
      var m = findAllByName(left, "pillName")[0]
      var faces = []
      walk(left, function(it) { if (it.hasOwnProperty("ringed") && it.visible) faces.push(it) })
      verify(faces.length > 0)
      faces.forEach(function(f) { verify(f.mapToItem(left, f.width, 0).x <= left.implicitWidth, "znak ne smije biti odrezan") })
      left.destroy()
      var right = Qt.createQmlObject('import QtQuick; import "../src/"; PillEnd { live: false; cut: "#000000" }', root, "pe.qml")
      var f1 = face("claude", "1"); f1.second = f1.line
      right.face = f1
      wait(40)
      var w1 = right.implicitWidth
      f1 = face("claude", "1"); f1.second = face("amp", "2").line
      right.face = f1
      wait(40)
      verify(right.implicitWidth > w1, "desna ikona Ampa je šira")
      var visibleFaces = []
      walk(right, function(it) { if (it.hasOwnProperty("ringed") && it.visible) visibleFaces.push(it) })
      verify(visibleFaces.length > 0)
      visibleFaces.forEach(function(f) { verify(f.mapToItem(right, f.width, 0).x <= right.implicitWidth, "znak desno nije odrezan") })
      right.destroy()
    }

    function test_26_lines_of_the_pill_carry_the_sign_and_the_tool() {
      var svc = loadRealService()
      setup(svc, [act("a1", "amp", 30), act("c1", "claude", 20), act("b1", "orca", 10, { avatar: "Doktor" })])
      var byKey = {}
      svc.lines.list.forEach(function(l) { byKey[l.id] = l })
      compare(byKey["a1"].sign, "amp")
      compare(byKey["c1"].sign, "claude")
      compare(byKey["b1"].sign, "")
      verify(byKey["a1"].tool !== byKey["c1"].tool && byKey["c1"].tool !== byKey["b1"].tool)
      svc.destroy()
    }

    // ---- 4. izmjena datoteke na kartici dozvole

    function editPerm(over) {
      return perm("e1", "/p/a.py", Object.assign({ kind: "edit", rows: ["/p/a.py"], lines: "+2 −1", diff: [{ k: "-", t: "if ($a > 0) {" }, { k: "+", t: "if ($a > 0 && !$b) {" }, { k: "+", t: "    check();" }] }, over || {}))
    }
    function editJob(p) { return permJob("e1", 1, { ask: "Želi urediti datoteku", perm: p }) }
    function shown(svc, j) { setup(svc, [], [j]); return svc.wait[0] }

    function test_27_a_change_that_fits_is_answerable_and_a_tampered_one_is_not() {
      var svc = loadRealService()
      verify(allows(svc, shown(svc, editJob(editPerm()))))
      verify(!allows(svc, shown(svc, editJob(editPerm({ diff: [] })))), "izmjena bez razlike nema odgovora")
      verify(!allows(svc, shown(svc, editJob(editPerm({ diff: undefined })))))
      verify(!allows(svc, shown(svc, editJob(editPerm({ diff: [{ k: "x", t: "a" }] })))), "nepoznata vrsta retka")
      verify(!allows(svc, shown(svc, editJob(editPerm({ diff: [{ k: "+", t: 5 }] })))))
      verify(!allows(svc, shown(svc, editJob(editPerm({ diff: ["+ a"] })))))
      verify(!allows(svc, shown(svc, editJob(editPerm({ diff: [{ k: "+", t: "a\nb" }] })))), "redak s prijelomom")
      verify(!allows(svc, shown(svc, editJob(editPerm({ diff: [{ k: "+", t: "a", extra: 1 }] })))), "višak podataka")
      var nine = []
      for (var i = 0; i < 8; i++) nine.push({ k: "+", t: "r" + i })
      verify(!allows(svc, shown(svc, editJob(editPerm({ diff: nine })))), "put i razlika zajedno preko granice")
      nine.pop()
      verify(allows(svc, shown(svc, editJob(editPerm({ diff: nine })))), "7 redaka uz 1 put stane")
      verify(!allows(svc, shown(svc, editJob(editPerm({ diff: [{ k: "+", t: "x".repeat(60) }] })))), "redak koji se lomi u kartici")
      verify(!allows(svc, shown(svc, editJob(editPerm({ fits: false, why: "other" })))))
      // Što nije izmjena ne nosi razliku.
      verify(!allows(svc, shown(svc, permJob("b1", 1, { perm: perm("b1", "ls", { diff: [{ k: "+", t: "a" }] }) }))), "naredba s razlikom je sumnjiva")
      verify(!allows(svc, shown(svc, editJob(editPerm({ kind: "write" })))), "write s razlikom je sumnjiv")
      ;["constructor", "toString", "__proto__", "valueOf", "hasOwnProperty"].forEach(function(k) {
        var d = JSON.parse('[{"k":' + JSON.stringify(k) + ',"t":"x"}]')
        verify(!allows(svc, shown(svc, editJob(editPerm({ diff: d })))), "vrsta retka " + k)
        verify(svc.permRow(d[0]) === null, "permRow: " + k)
      })
      ;["a\rb", "a\tb", "a\u000bb", "a\u0085b", "a\u202eb", "a\u200bb", "a\u2066b", "a\u00adb", "a\ufeffb", "a\u0000b", "a\u2028b"].forEach(function(t) {
        verify(!allows(svc, shown(svc, editJob(editPerm({ diff: [{ k: "+", t: t }] })))), "znak u retku: " + JSON.stringify(t))
      })
      svc.destroy()
    }

    function test_28_the_card_draws_each_row_in_the_color_its_data_say() {
      var svc = loadRealService()
      var j = shown(svc, editJob(editPerm({ diff: [{ k: "…", t: "29 nepromijenjenih redaka" }, { k: " ", t: "- stoji" }, { k: "-", t: "- ide" }, { k: "+", t: "+ dolazi" }, { k: " ", t: "+ stoji" }] })))
      svc.queue([{ k: "alert", job: j }])
      tryVerify(function() { return !!svc.shown }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000)
      wait(80)
      var rows = findAllByName(island, "diffRow")
      compare(rows.length, 5)
      compare(rows.map(function(r) { return r.kind }).join(","), "…, ,-,+, ")
      var texts = rows.map(function(r) { return findByName(r, "diffSign").text + findByName(r, "diffText").text.slice(1) })
      compare(texts.join("|"), "⋯ 29 nepromijenjenih redaka|  - stoji|− - ide|+ + dolazi|  + stoji")
      compare(findByName(rows[2], "diffText").text.charAt(0), " ", "znak ima svoj stupac")
      verify(findByName(rows[2], "diffSign").font.bold && !Qt.colorEqual(findByName(rows[2], "diffSign").color, findByName(rows[1], "diffSign").color), "znak je podebljan i u boji retka")
      var tint = function(r) { return r.tint }
      verify(tint(rows[2]) !== tint(rows[3]), "crveno i zeleno se razlikuju")
      verify(tint(rows[1]) === tint(rows[4]) && Qt.colorEqual(rows[1].color, "transparent"), "nepromijenjeni bez boje")
      verify(rows[2].color.r > rows[2].color.g && rows[3].color.g > rows[3].color.r, "− crveno, + zeleno")
      compare(findByName(island, "permLines").text, "+2 −1")
      compare(findByName(island, "permCode").text, "/p/a.py")
      island.destroy(); svc.destroy()
    }

    function test_29_a_change_that_is_too_long_can_be_allowed_and_one_that_cannot_be_shown_not() {
      var svc = loadRealService()
      var j = shown(svc, editJob(editPerm({ fits: false, why: "long", rows: [], diff: [], lines: "+40 · sadržaj nije prikazan" })))
      verify(allows(svc, j))
      compare(j.ask, "Želi urediti datoteku")
      j = shown(svc, editJob(editPerm({ fits: false, why: "other", rows: [], diff: [], long: "Ovo otvori u Claudeu" })))
      compare(j.options.join("|"), "Odbij")
      verify(!allows(svc, j))
      compare(j.ask, "Ovo otvori u Claudeu")
      svc.destroy()
    }

    function test_32_the_code_is_drawn_without_ligatures_and_the_probe_measures_the_same() {
      var svc = loadRealService()
      var j = shown(svc, editJob(editPerm({ diff: [{ k: "+", t: "$this->a() => b !== c" }] })))
      svc.queue([{ k: "alert", job: j }])
      tryVerify(function() { return !!svc.shown }, 2000)
      svc.at = "T"
      var island = loadIsland(svc)
      tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000)
      wait(80)
      var t = findByName(island, "diffText")
      compare(t.font.features["liga"], 0)
      compare(t.font.features["calt"], 0)
      var probe = null
      walk(svc, function(it) { if (it.hasOwnProperty("lineCount") && it.visible === false && it.width === Style.space(300)) probe = it })
      verify(probe !== null)
      compare(probe.font.features["liga"], 0)
      compare(probe.font.features["calt"], 0)
      island.destroy(); svc.destroy()
    }
  }
}
