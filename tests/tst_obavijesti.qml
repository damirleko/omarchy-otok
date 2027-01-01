import QtQuick
import QtTest
import Quickshell
import Quickshell.Hyprland
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Notes.js" as N
import "izvor.js" as Izvor

// Obavijesti sustava u Otoku (stavka 292, sve opcije A): primanje, grupiranje, povijest (50, danas), hitna, Ne ometaj
// i notify.sh bez duplikata. Pravi poslužitelj se ne pokreće: tests/mock_qs ima NotificationServer koji ne uzima
// org.freedesktop.Notifications, a obavijesti se predaju ručno (Notes.receive).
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

  // Kao Quickshellov Notification: signal closed, signali promjena polja, dismiss() i tracked.
  Component {
    id: fakeComp
    QtObject {
      property bool tracked: false
      property string appName: "Signal"
      property string appIcon: ""
      property string desktopEntry: ""
      property string image: ""
      property string summary: "Marko"
      property string body: "Stižem za 10 min"
      property int urgency: 1
      property var actions: []
      property var hints: ({})
      property bool resident: false
      property int dismissed: 0
      property int expired: 0
      property real expireTimeout: 0
      signal closed(int reason)
      function dismiss() { dismissed++; closed(1) }
      function expire() { expired++; closed(0) }
    }
  }
  function fake(props) { return fakeComp.createObject(root, props || {}) }

  Component { id: notesComp; Notes {} }
  Component { id: cardComp; NoteCard { width: 420 } }
  Component { id: liveFaceComp; LiveFace {} }

  Component {
    id: mockOtokComp
    QtObject {
      property double now: Date.now()
      property var ampOrbs: []
      property var ampRunner: []
      property int orbsMost: 2
      property var openPrs: []
      property var limits: []
      property var doneToday: []
      property string todayView: "rows"  // these tests look at the small cards of the whole width (1.75.0: the view of cards has its own tests in tst_175)
      property var activeTools: []
      property var wait: []
      property var music: null
      property var clock: null
      property var film: ({ some: false, rec: 0, recTime: "", reminders: [] })
      property bool hushed: false
      property color waitColor: "#FF5A1F"
      property color filledInk: "#0F1215"
      property color capsule: "#000000"
      property color cardGround: "#C70F1215"
      property bool limitsUsed: false
      property var notes: null
      property bool hideEchoes: false
      property bool orcaUp: false
      property var claudeNames: []
      function isEcho(n) { return N.echoes(n, orcaUp, claudeNames) }
      property var opened: []
      property var acted: []
      property var closed: []
      function dim(p) { return Util.alpha(Commons.Color.popups.text, p) }
      function ink(c) { return c }
      function isMainLimit(l) { return false }
      function percent(n) { return n + " %" }
      function limitLeft(l) { return 100 }
      function limitTint(l) { return Commons.Color.accent }
      function duration(ms) { return Math.max(1, Math.round(ms / 60000)) + " min" }
      function appIcon(j) { return "" }
      function toggleQuiet() {}
      function toggleAll(s, t) {}
      function settleAll() {}
      function noteOpen(g) { opened = opened.concat([g.key]) }
      function noteMain(g) { if (!g.sum) noteOpen(g) }
      function noteAct(g, a) { acted = acted.concat([a]) }
      function noteClose(g) { closed = closed.concat([g.key]) }
    }
  }
  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: false } }

  function loadRealService() {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../src/Service.qml"), false)
    xhr.send()
    // Otoci po zaslonima su PanelWindow; ovdje ih nema (kao u tst_poliranje.qml).
    var src = Izvor.strict(xhr.responseText, "Service.qml").replace("Island { otok: root }", "Item {}").text
    var svc = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    if (!svc) throw new Error("Service.qml se ne može učitati (QML_XHR_ALLOW_FILE_READ=1)")
    svc.todayView = "rows"  // these tests look at the small cards of the whole width (1.75.0: the view of cards has its own tests in tst_175)
    return svc
  }
  // Island.qml je PanelWindow s WlrLayershell i BackgroundEffect koji u testu ne postoje: bez tih redaka i sidara, a otok i zaslon dolaze iz roota.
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
  function note(app, summary, body, extra) {
    return Object.assign({ id: "x" + Math.random(), app: app, summary: summary, body: body, actions: [], urgency: 1, at: Date.now(),
      group: N.groupKey({ app: app, summary: summary }), icon: "" }, extra || {})
  }

  TestCase {
    name: "Obavijesti"
    when: windowShown

    function test_01_snapshot_keeps_words_buttons_and_urgency() {
      var s = N.snapshot({ appName: "Signal", summary: "<b>Marko</b>", body: "Stižem &amp; nosim<br>ključeve",
        urgency: 2, hints: {}, actions: [{ identifier: "default", text: "" }, { identifier: "reply", text: "Odgovori" }] })
      compare(s.summary, "Marko")
      // 1.83.0: words between < and > that are no tag stay (it lost "< b & c >" before)
      compare(N.snapshot({ appName: "x", summary: "Proba: a < b & c > d", body: "x <y> z <i>w</i> 1<2" }).summary, "Proba: a < b & c > d")
      compare(N.snapshot({ appName: "x", summary: "s", body: "x <y> z <i>w</i> 1<2" }).body, "x <y> z w 1<2")
      compare(N.snapshot({ appName: "x", summary: "ako je x<b and y>z", body: "<a href=\"https://x.y\">veza</a> <div class='k'>d</div><li>s</li>" }).summary, "ako je x<b and y>z")
      compare(N.snapshot({ appName: "x", summary: "s", body: "<a href=\"https://x.y\">veza</a> <div class='k'>d</div><li>s</li>" }).body, "veza ds")
      compare(s.body, "Stižem & nosim\nključeve")
      compare(s.urgency, N.CRITICAL)
      compare(s.actions.length, 2)
      compare(N.buttons(s).length, 1, "default nije gumb, to je klik na karticu")
      compare(N.buttons(s)[0].text, "Odgovori")
      compare(N.snapshot({ urgency: 7 }).urgency, N.NORMAL, "nepoznata hitnost je obična")
      verify(N.isOwn({ "x-damir-otok": "1" }), "notify.sh se prepoznaje po hintu")
      verify(!N.isOwn({}))
    }

    function test_02_shell_json_decides_who_receives() {
      verify(N.ownsNotifications('{"disabledPlugins":["omarchy.lock","omarchy.notifications"]}'))
      verify(!N.ownsNotifications('{"disabledPlugins":["omarchy.lock","omarchy.dock"]}'))
      verify(!N.ownsNotifications('{}'))
      verify(!N.ownsNotifications('nije json'))
    }

    function test_03_history_keeps_50_and_only_today() {
      var now = Date.now(), list = []
      for (var i = 0; i < 60; i++) list.push({ id: "n" + i, at: now - i * 1000, app: "A", summary: "s" })
      list.push({ id: "jucer", at: N.dayStart(now) - 1000, app: "A", summary: "s" })
      var kept = N.retain(list, now)
      compare(kept.length, 50, "najviše 50")
      compare(kept[0].id, "n0", "najnovija prva")
      verify(!kept.some(function(n) { return n.id === "jucer" }), "jučerašnja ne ostaje")
      // Datoteka povijesti: ista polja natrag, bez gumba (pošiljatelja više nema), jučerašnje van.
      var back = N.load(N.save(kept.slice(0, 3).concat([{ id: "j", at: N.dayStart(now) - 5, app: "A", summary: "s" }])), now)
      compare(back.length, 3)
      compare(back[0].actions.length, 0)
      compare(N.load("{", now).length, 0, "pokvarena datoteka je prazna povijest")
    }

    function test_04_groups_by_app_and_conversation() {
      var t = Date.now()
      var list = [note("Signal", "Marko", "3", { at: t }), note("Chromium", "Meet", "x", { at: t - 1 }),
                  note("Signal", "Marko", "2", { at: t - 2 }), note("Signal", "Ana", "a", { at: t - 3 }), note("Signal", "Marko", "1", { at: t - 4 })]
      var g = N.groups(list)
      compare(g.length, 3, "Signal·Marko, Chromium·Meet, Signal·Ana")
      compare(g[0].notes.length, 3)
      compare(g[0].notes[0].body, "3", "najnovija prva")
      compare(N.messages(3), "3 poruke")
      compare(N.messages(5), "5 poruka")
      compare(N.waiting(1), "1 obavijest čeka")
      compare(N.waiting(3), "3 obavijesti čekaju")
      compare(N.tally(list), "Signal 4 · Chromium 1")
      var j = N.join(N.join(null, list[4]), list[2])
      compare(j.notes.length, 2)
      compare(j.notes[0].body, "2")
      verify(!j.urgent)
      verify(N.join(j, note("Signal", "Marko", "!", { urgency: 2 })).urgent, "hitna čini grupu hitnom")
    }

    function test_05_notes_receives_keeps_and_answers_the_sender() {
      var box = notesComp.createObject(root, { demo: true })
      var came = [], gone = [], changed = []
      box.came.connect(function(n) { came.push(n) })
      box.gone.connect(function(id) { gone.push(id) })
      box.changed.connect(function(n) { changed.push(n) })
      verify(!box.owns, "bez shell.json Otok ne uzima obavijesti")
      var calls = []
      var f = fake({ actions: [{ identifier: "default", text: "", invoke: function() { calls.push("default") } },
                               { identifier: "reply", text: "Odgovori", invoke: function() { calls.push("reply") } }] })
      var n = box.receive(f)
      verify(n !== null)
      verify(f.tracked, "obavijest se drži dok je u povijesti")
      compare(box.history.length, 1)
      compare(came.length, 1)
      compare(n.group, N.groupKey({ app: "Signal", summary: "Marko" }))
      // replaces_id: isti objekt, nove riječi, isti id
      f.body = "Kasnim 5 min"
      tryCompare(changed, "length", 1)
      compare(changed[0].id, n.id)
      compare(box.history[0].body, "Kasnim 5 min")
      compare(box.history.length, 1)
      // gumb pošiljatelja
      verify(box.invoke(n.id, "reply"))
      compare(calls, ["reply"])
      // pošiljatelj je povukao drugu
      var f2 = fake({ summary: "Ana" })
      var n2 = box.receive(f2)
      f2.closed(3)
      compare(gone, [n2.id])
      compare(box.history.length, 2, "povučena ostaje u povijesti")
      // × u povijesti: van, i pošiljatelj čuje dismiss
      var f3 = fake({ summary: "Iva" })
      var n3 = box.receive(f3)
      box.forget([n3.id])
      compare(f3.dismissed, 1)
      compare(box.history.length, 2)
      verify(gone.indexOf(n3.id) < 0, "vlastito zatvaranje nije 'povučena'")
      box.clear()
      compare(box.history.length, 0)
      box.destroy()
    }

    function test_06_own_banner_and_transient_are_not_kept() {
      var box = notesComp.createObject(root, { demo: true })
      var own = fake({ hints: { "x-damir-otok": "1" } })
      compare(box.receive(own), null, "notify.sh se ne prikazuje drugi put")
      compare(own.dismissed, 1)
      compare(box.history.length, 0)
      box.receive(fake({ hints: { transient: true } }))
      compare(box.history.length, 0, "transient ne ide u povijest")
      box.destroy()
    }

    function test_07_history_of_51_lets_the_oldest_go() {
      var box = notesComp.createObject(root, { demo: true })
      var first = fake({ summary: "prva" })
      box.receive(first)
      for (var i = 0; i < 50; i++) box.receive(fake({ summary: "s" + i }))
      compare(box.history.length, 50)
      verify(!box.history.some(function(n) { return n.summary === "prva" }))
      verify(!first.tracked, "najstarija pušta pošiljatelja")
      box.destroy()
    }

    function test_08_card_one_note_buttons_at_once_and_open_without_buttons() {
      var otok = mockOtokComp.createObject(root)
      var n = note("Signal", "Marko", "Stižem za 10 min", { actions: [{ id: "default", text: "" }, { id: "reply", text: "Odgovori" }, { id: "open", text: "Otvori" }] })
      var card = cardComp.createObject(root, { otok: otok, group: N.join(null, n) })
      var buttons = findByName(card, "noteButtons")
      compare(buttons.list.length, 2, "dva gumba pošiljatelja, odmah")
      compare(buttons.list[0].text, "Odgovori")
      compare(findByName(card, "noteFrom").text, "Signal · sada")
      compare(findByName(card, "noteTitle").text, "Marko")
      verify(!findByName(card, "noteOlder").visible)
      card.destroy()
      var bare = cardComp.createObject(root, { otok: otok, group: N.join(null, note("Sustav", "Ažuriranje", "12")) })
      compare(findByName(bare, "noteButtons").list.length, 1)
      compare(findByName(bare, "noteButtons").list[0].text, "Otvori", "bez radnji ostaje samo Otvori")
      bare.destroy()
    }

    function test_09_card_of_a_conversation_counts_and_opens_the_older() {
      var otok = mockOtokComp.createObject(root)
      var t = Date.now(), g = null
      ;["1", "2", "3"].forEach(function(b, i) { g = N.join(g, note("Signal", "Marko", b, { id: "m" + i, at: t + i })) })
      var card = cardComp.createObject(root, { otok: otok, group: g })
      compare(findByName(card, "noteFrom").text, "Signal · 3 poruke")
      compare(findByName(card, "noteBody").text, "3", "vidi se zadnja poruka")
      var older = findByName(card, "noteOlder")
      verify(older.visible)
      var low = card.implicitHeight
      card.older = true
      tryVerify(function() { return card.implicitHeight > low }, 1000, "› Još 2 pokaže starije dvije")
      card.destroy()
    }

    function test_10_service_shows_groups_in_turn_and_in_place() {
      var svc = loadRealService()
      svc.notes.receive(fake({ summary: "Marko", body: "1" }))
      verify(svc.isNote, "obavijest otvara karticu")
      compare(svc.shown.k, "note")
      compare(svc.hold, 8000, "obična stoji 8 s")
      svc.notes.receive(fake({ summary: "Marko", body: "2" }))
      compare(svc.shown.jobs[0].notes.length, 2, "ista grupa se osvježi na mjestu")
      svc.notes.receive(fake({ appName: "Chromium", summary: "Meet", body: "Sastanak" }))
      compare(svc.shown.jobs[0].notes[0].body, "2", "druga aplikacija čeka red")
      compare(svc.pending.note.jobs.length, 1)
      // zatvori ×: sljedeća grupa dolazi na red
      svc.noteClose(svc.shown.jobs[0])
      tryVerify(function() { return svc.isNote && svc.shown.jobs[0].notes[0].app === "Chromium" }, 2000)
      svc.destroy()
    }

    function test_11_urgent_stays_and_goes_through_quiet() {
      var svc = loadRealService()
      svc.toggleQuiet()
      verify(svc.hushed)
      svc.notes.receive(fake({ summary: "Marko", body: "obična" }))
      verify(!svc.isNote, "u tišini se obična ne otvara")
      compare(svc.notesMissed.length, 1, "mjesec broji propuštene")
      compare(svc.notes.history.length, 1, "ali je u povijesti")
      verify(svc.quietText().indexOf("1 obavijest čeka") > 0)
      svc.notes.receive(fake({ summary: "Marko te zove", body: "Glasovni poziv", urgency: 2 }))
      verify(svc.isNote, "hitna prolazi kroz Ne ometaj")
      compare(svc.shown.k, "urgent")
      verify(svc.hold > 3600000, "hitna ostaje dok se ne zatvori")
      svc.noteClose(svc.shown.jobs[0])
      verify(!svc.shown)
      // kraj tišine: jedna kartica kaže što je stiglo
      svc.toggleQuiet()
      tryVerify(function() { return svc.isNote && svc.shown.jobs[0].sum === true }, 2000)
      compare(svc.shown.jobs[0].notes.length, 1)
      compare(svc.notesMissed.length, 0)
      svc.destroy()
    }

    function test_12_sender_withdraws_the_one_on_the_card() {
      var svc = loadRealService()
      var f = fake({ summary: "Marko", body: "1" })
      svc.notes.receive(f)
      verify(svc.isNote)
      f.closed(3)
      verify(!svc.shown, "povučena obavijest zatvori svoju karticu")
      compare(svc.notes.history.length, 1)
      svc.destroy()
    }

    function test_13_island_sends_no_second_copy_once_it_receives() {
      var svc = loadRealService()
      var job = { key: "bot:x", name: "Doktor", app: "orca", text: "gotovo", ms: 60000 }
      var before = Quickshell.execLog.length
      svc.notes.owns = true
      svc.finished = [job]
      svc.notifyDone(false)
      compare(Quickshell.execLog.length, before, "dok Otok prima obavijesti, notify.sh se ne zove")
      svc.notes.owns = false
      svc.finished = [job]
      svc.notifyDone(false)
      compare(Quickshell.execLog.length, before + 1, "dok ih prima Omarchy, oblačić ide kao prije")
      verify(String(Quickshell.execLog[before][1]).indexOf("notify.sh") >= 0)
      svc.destroy()
    }

    // Greška 5: gotovo za vrijeme cijelog zaslona se ne briše bez prikaza; Otok to kaže karticom.
    function test_18_done_during_fullscreen_comes_as_a_card() {
      var svc = loadRealService()
      svc.notes.owns = true
      var before = Quickshell.execLog.length
      svc.shell = { sessionLocked: true }
      verify(svc.covered)
      svc.finished = [{ key: "bot:x", name: "Doktor", app: "orca", text: "gotovo", ms: 60000 }]
      svc.notifyDone(false)
      compare(svc.finished.length, 1, "dok je zaslon pokriven popis ostaje")
      svc.shell = { sessionLocked: false }
      verify(!svc.covered)
      tryVerify(function() { return !!svc.shown && svc.shown.k === "sum" }, 2000, "sažetak je kartica u Otoku")
      compare(svc.shown.jobs.length, 1)
      compare(svc.finished.length, 0)
      compare(Quickshell.execLog.length, before, "bez bannera")
      // Podsjetnik „te treba”: umjesto bannera još jednom kartica, i samo jednom.
      svc.close()
      svc.rawWait = [{ key: "bot:q", kind: "need", name: "Doktor", text: "Koja grana?" }]
      svc.applyWait()
      svc.notify()
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "te treba je kartica")
      svc.notify()
      compare(Quickshell.execLog.length, before, "bez bannera")
      verify(svc.told["bot:q"] === true)
      svc.destroy()
    }

    // Greška 1: zamjena (replaces_id) kad kartice više nema: nova kartica, mjesec broji, povijest dobije novo vrijeme.
    function test_16_replaced_after_its_card_is_gone() {
      var svc = loadRealService()
      svc.toggleQuiet()
      var f = fake({ summary: "Marko", body: "1" })
      var n = svc.notes.receive(f)
      compare(svc.notesMissed.length, 1)
      var at = svc.notes.history[0].at
      wait(20)
      f.body = "2"
      tryVerify(function() { return svc.notesMissed.length === 1 && svc.notesMissed[0].body === "2" }, 1000, "zamijenjena se ne broji ponovno")
      verify(svc.notes.history[0].at > at, "povijest dobije novo vrijeme")
      compare(svc.notes.history[0].id, n.id)
      svc.toggleQuiet()  // kraj tišine: kartica sa sažetkom
      tryVerify(function() { return svc.isNote && svc.shown.jobs[0].sum === true }, 2000)
      svc.noteClose(svc.shown.jobs[0])
      verify(!svc.shown)
      compare(f.expired, 1, "zatvoren sažetak javi pošiljatelju")
      svc.destroy()
    }

    // Greška 2: kartica koja istekne javlja pošiljatelju expire(), po njegovu expire_timeout; hitna ne istječe.
    function test_17_card_that_goes_by_itself_expires() {
      var svc = loadRealService()
      var f = fake({ summary: "Marko" })
      svc.notes.receive(f)
      compare(svc.hold, 8000)
      svc.since = Date.now() - 9000
      svc.pump()
      verify(!svc.shown)
      compare(f.expired, 1, "pošiljatelj (notify-send -w) dobije odgovor")
      var slow = fake({ appName: "Kalendar", summary: "Sastanak", expireTimeout: 20000 })
      svc.notes.receive(slow)
      compare(svc.hold, 20000, "expire_timeout 20 s produlji karticu")
      svc.noteClose(svc.shown.jobs[0])
      var u = fake({ summary: "Poziv", urgency: 2 })
      svc.notes.receive(u)
      compare(svc.shown.k, "urgent")
      svc.since = Date.now() - 600000
      svc.pump()
      compare(svc.shown.k, "urgent", "hitna ne istječe sama")
      compare(u.expired, 0)
      svc.destroy()
    }

    // Greška 3: prolazne obavijesti se puste kad im kartica ode.
    function test_19_transient_ones_are_let_go() {
      var svc = loadRealService()
      for (var i = 0; i < 5; i++) svc.notes.receive(fake({ appName: "App" + i, summary: "s" + i, hints: { transient: true } }))
      compare(svc.notes.history.length, 0)
      compare(Object.keys(svc.notes.refs).length, 5)
      for (var t = 0; t < 20 && (svc.isNote || svc.pending.note); t++) {
        if (svc.isNote) { if (t % 2) svc.noteClose(svc.shown.jobs[0]); else { svc.since = Date.now() - 9000; svc.pump() } }
        wait(60)
      }
      verify(!svc.isNote)
      compare(Object.keys(svc.notes.refs).length, 0, "refs = 0")
      svc.destroy()
    }

    // Greška 4: hitna se vrati nakon zaključavanja, a preko cijelog zaslona se pokaže.
    function test_20_urgent_survives_the_lock_and_shows_over_fullscreen() {
      var svc = loadRealService()
      var u = fake({ summary: "Poziv", urgency: 2 })
      svc.notes.receive(u)
      compare(svc.shown.k, "urgent")
      svc.shell = { sessionLocked: true }
      verify(!svc.shown, "ne preko zaključanog zaslona")
      compare(u.expired + u.dismissed, 0)
      svc.shell = { sessionLocked: false }
      tryVerify(function() { return svc.isNote && svc.shown.k === "urgent" }, 2000, "vrati se kad se otključa")
      svc.noteClose(svc.shown.jobs[0])
      var mon = Hyprland.focusedMonitor, tops = Hyprland.toplevels
      Hyprland.toplevels = { values: [{ workspace: { id: 7 }, lastIpcObject: { fullscreen: 2 } }] }
      Hyprland.focusedMonitor = { name: "DP-1", activeWorkspace: { id: 7, hasFullscreen: true } }
      verify(svc.covered && !svc.locked)
      svc.notes.receive(fake({ summary: "Obična" }))
      verify(!svc.isNote, "obična čeka kraj cijelog zaslona")
      svc.notes.receive(fake({ appName: "Baterija", summary: "5 %", urgency: 2 }))
      verify(svc.isNote && svc.shown.k === "urgent", "hitna preko cijelog zaslona")
      Hyprland.focusedMonitor = mon
      Hyprland.toplevels = tops
      svc.destroy()
    }

    // Damir 14.12.2026.: pitanje agenta ide preko hitne, a hitna se poslije vrati (i ne istječe).
    function test_22_question_goes_over_urgent_which_comes_back() {
      var svc = loadRealService()
      var u = fake({ summary: "Poziv", urgency: 2 })
      svc.notes.receive(u)
      compare(svc.shown.k, "urgent")
      var job = { key: "bot:q", kind: "need", name: "Doktor", text: "Koja grana?" }
      svc.rawWait = [job]
      svc.applyWait()
      svc.queue([{ k: "alert", job: job }])
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "pitanje se otvara odmah")
      compare(svc.pending.urgent.jobs.length, 1, "hitna čeka svoj red")
      compare(u.expired + u.dismissed, 0, "hitna ne istječe")
      svc.close()
      tryVerify(function() { return svc.isNote && svc.shown.k === "urgent" }, 2000, "hitna se vrati")
      // A dok pitanje stoji, nova hitna ga ne gura.
      svc.close()
      svc.queue([{ k: "alert", job: job }])
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000)
      svc.notes.receive(fake({ appName: "Baterija", summary: "3 %", urgency: 2 }))
      svc.since = Date.now() - 5000
      svc.pump()
      compare(svc.shown.k, "alert", "hitna čeka kraj pitanja")
      svc.destroy()
    }

    // Damir 14.12.2026.: SUPER + zarez i ostale tipke rade na Otokovoj kartici (IPC otok note*).
    function test_23_keys_of_omarchy_on_the_island() {
      var svc = loadRealService()
      var calls = []
      var act = function(id) { return { identifier: id, text: id, invoke: function() { calls.push(id) } } }
      compare(svc.noteActKey(), "none", "bez kartice ništa")
      // jedan gumb (i klik na karticu): SUPER + zarez daje izbor, kao Omarchy; ništa se ne izvrši samo
      svc.notes.receive(fake({ summary: "Jedan", actions: [act("default"), act("ok")] }))
      compare(svc.noteActKey(), "on")
      compare(calls, [], "radnja pošiljatelja ne ide bez Damirova izbora")
      verify(svc.isNote && svc.keys)
      svc.pick(1)
      compare(calls, ["ok"])
      verify(!svc.isNote)
      // dva gumba: tipkovnica na kartici, broj 2 pritisne drugi
      svc.notes.receive(fake({ appName: "Signal", summary: "Dva", actions: [act("reply"), act("open")] }))
      compare(svc.noteActKey(), "on")
      verify(svc.keys)
      svc.pick(2)
      compare(calls, ["ok", "open"])
      verify(!svc.isNote && !svc.keys)
      // SUPER + CTRL + zarez uključi i isključi tipkovnicu; Esc samo vraća tipkovnicu
      svc.notes.receive(fake({ appName: "Mail", summary: "Tri" }))
      compare(svc.noteKeys(), "on")
      svc.giveUp()
      verify(svc.isNote && !svc.keys, "Esc ne zatvara karticu")
      // SUPER + ALT + zarez zatvori zadnju
      compare(svc.noteDismissOne(), "ok")
      verify(!svc.isNote)
      // SUPER + SHIFT + zarez zatvori sve, i one u redu; povijest ostaje
      var a = fake({ appName: "A", summary: "a" }), b = fake({ appName: "B", summary: "b" })
      svc.notes.receive(a); svc.notes.receive(b)
      verify(svc.isNote && !!svc.pending.note)
      compare(svc.noteDismissAll(), "ok")
      verify(!svc.isNote && !svc.pending.note)
      compare(a.dismissed + b.dismissed, 2)
      verify(svc.notes.history.length >= 2)
      // SUPER + SHIFT + ALT + zarez otvori povijest u pregledu
      compare(svc.noteHistory(), "ok")
      compare(svc.shown.k, "all")
      svc.close()
      // Pripremljene tipke zovu samo naredbe koje Otok ima.
      var xhr = new XMLHttpRequest()
      xhr.open("GET", Qt.resolvedUrl("../src/tipke-obavijesti.lua"), false); xhr.send()
      var lua = xhr.responseText
      xhr = new XMLHttpRequest()
      xhr.open("GET", Qt.resolvedUrl("../src/Service.qml"), false); xhr.send()
      var methods = lua.match(/ipc = "otok\.([A-Za-z]+)"/g).map(function(m) { return m.replace(/.*otok\.|"/g, "") })
      compare(methods.length, 6, "svih 6 tipki iz utilities.lua")
      methods.forEach(function(m) { verify(xhr.responseText.indexOf("function " + m + "(): string") >= 0, "Otok ima IPC " + m) })
      ;["SUPER + comma", "SUPER + SHIFT + comma", "SUPER + CTRL + comma", "SUPER + ALT + comma", "SUPER + SHIFT + ALT + comma", "SUPER + CTRL + ALT + comma"]
        .forEach(function(k) { verify(lua.indexOf('o.rebind("' + k + '"') >= 0, k) })
      svc.destroy()
    }

    // Greška 6: ponoć svaki dan, i povijest samo današnja kad se otvori pregled.
    function test_21_midnight_every_night_and_today_on_open() {
      var box = notesComp.createObject(root, { demo: true })
      verify(box.midnight.repeat && box.midnight.running)
      box.midnight.triggered()
      verify(box.midnight.running, "i sljedeće ponoći")
      box.destroy()
      var svc = loadRealService()
      var now = Date.now()
      svc.notes.history = [note("A", "danas", "x", { id: "d", at: now }), note("A", "jucer", "y", { id: "j", at: N.dayStart(now) - 60000 })]
      svc.toggleAll("")
      compare(svc.notes.history.length, 1, "otvaranje pregleda makne jučerašnje")
      compare(svc.notes.history[0].id, "d")
      svc.destroy()
    }

    // Nalaz 1: Omarchyjevi hintovi (--exec, --action, --sticky).
    function test_24_omarchy_exec_and_actions_run_on_the_click() {
      var svc = loadRealService()
      var calls = []
      var def = { identifier: "default", text: "", invoke: function() { calls.push("default") } }
      svc.notes.receive(fake({ summary: "Klik", actions: [def], hints: { "omarchy-exec-argv": '["touch","/tmp/a b;c"]' } }))
      var before = Quickshell.execLog.length
      svc.noteMain(svc.shown.jobs[0])
      compare(Quickshell.execLog.length, before + 1, "klik izvrši naredbu")
      compare(Quickshell.execLog[before], ["env", "-u", "MALLOC_CONF", "bash", "-lc", "exec \"$@\"", "bash", "touch", "/tmp/a b;c"])
      compare(calls, [], "naredba ima prednost pred default, kao u Omarchyju")
      verify(!svc.isNote)
      // --action: gumbi s imenima, svaki svoja naredba; klik na karticu je prva
      var hints = { "omarchy-actions": JSON.stringify([{ label: "Prvi", argv: ["echo", "1"] }, { label: "Drugi", argv: ["echo", "2"] }]),
                    "omarchy-exec-argv": '["echo","1"]' }
      svc.notes.receive(fake({ summary: "Gumbi", hints: hints }))
      var g = svc.shown.jobs[0]
      compare(svc.noteButtons(g).map(function(b) { return b.text }), ["Prvi", "Drugi"])
      before = Quickshell.execLog.length
      svc.noteAct(g, svc.noteButtons(g)[1].id)
      compare(Quickshell.execLog.length, before + 1)
      compare(Quickshell.execLog[before].slice(-2), ["echo", "2"])
      // neispravan hint se ne izvršava
      var bad = N.snapshot({ hints: { "omarchy-exec-argv": '["-rf"]', "omarchy-actions": "nije JSON" } })
      compare(bad.exec, null)
      compare(bad.execActions.length, 0)
      compare(N.snapshot({ hints: { "omarchy-exec-argv": 'rm -rf x' } }).exec, null)
      // iz spremljene povijesti se nikad ne pokreće
      var kept = note("A", "s", "b", { exec: ["echo", "3"], execActions: [{ label: "x", argv: ["echo", "4"] }] })
      var text = N.save([kept])
      verify(text.indexOf("exec") < 0, "naredba se ne sprema")
      var forged = N.load(JSON.stringify({ notes: [kept] }), Date.now())[0]
      verify(!forged.exec && !forged.execActions, "ni podmetnuta se ne učita")
      compare(N.buttons(forged).length, 0)
      svc.destroy()
    }

    function onCard(svc, summary) { return svc.isNote && svc.shown.jobs[0].notes[0].summary === summary }
    function test_25_sticky_stays_and_lets_the_others_by() {
      var svc = loadRealService()
      var s = fake({ summary: "Prijava", hints: { "omarchy-sticky": true } })
      svc.notes.receive(s)
      verify(svc.hold > 3600000, "sticky ne istječe")
      svc.since = Date.now() - 600000
      svc.pump()
      verify(onCard(svc, "Prijava"))
      // druga čeka: sticky joj nakon 8 s pusti mjesto i vrati se iza nje
      var other = fake({ appName: "Chromium", summary: "Meet" })
      svc.since = Date.now()
      svc.notes.receive(other)
      verify(onCard(svc, "Prijava"), "prvih 8 s ostaje")
      svc.since = Date.now() - 9000
      svc.pump()
      tryVerify(function() { return onCard(svc, "Meet") }, 2000, "druga dođe na red")
      svc.noteClose(svc.shown.jobs[0])
      tryVerify(function() { return onCard(svc, "Prijava") }, 2000, "sticky se vrati")
      // pregled i zaključavanje je ne izgube
      svc.toggleAll("")
      svc.close()
      tryVerify(function() { return onCard(svc, "Prijava") }, 2000)
      compare(s.expired + s.dismissed, 0)
      svc.noteClose(svc.shown.jobs[0])
      wait(100)
      verify(!svc.isNote, "zatvorena ostaje zatvorena")
      svc.destroy()
    }

    // Nalaz 2 i 3: u tišini.
    function test_26_quiet_ones_expire_and_transient_are_let_go() {
      var svc = loadRealService()
      svc.toggleQuiet()
      var a = fake({ summary: "A" }), t = fake({ summary: "T", hints: { transient: true } })
      var st = fake({ summary: "S", hints: { "omarchy-sticky": true } })
      svc.notes.receive(a); svc.notes.receive(t); svc.notes.receive(st)
      verify(svc.quietAge.running, "istek se čeka")
      compare(a.expired + t.expired, 0)
      svc.notesMissed.forEach(function(n) { n.at = Date.now() - 9000 })
      svc.quietExpire()
      compare(a.expired, 1)
      compare(t.expired, 1)
      compare(st.expired, 0, "sticky ne istječe")
      compare(Object.keys(svc.notes.refs).length, 1)
      compare(svc.notesMissed.length, 3, "mjesec ih i dalje broji")
      // sažetak koji sam istekne, pa onaj koji Damir pregleda ili makne sa svime
      var ways = [function() { svc.since = Date.now() - 60000; svc.pump() }, function() { svc.noteClose(svc.shown.jobs[0]) },
                  function() { svc.noteDismissAll() }, function() { svc.noteMain(svc.shown.jobs[0]); svc.close() }]
      svc.toggleQuiet()
      tryVerify(function() { return svc.isNote && svc.shown.jobs[0].sum === true }, 2000)
      svc.noteClose(svc.shown.jobs[0])
      ways.forEach(function(way, i) {
        svc.toggleQuiet()
        var f = fake({ appName: "App" + i, summary: "s", hints: { transient: true } })
        svc.notes.receive(f)
        svc.toggleQuiet()
        tryVerify(function() { return svc.isNote && svc.shown.jobs[0].sum === true }, 2000)
        verify(svc.hold <= 30000, "sažetak ne ostaje zauvijek")
        way()
        tryVerify(function() { return f.expired === 1 }, 1000, "način " + i)
      })
      compare(Object.keys(svc.notes.refs).length, 1, "ostala je samo sticky")
      svc.destroy()
    }

    function test_27_replacements_in_quiet_count_once() {
      var svc = loadRealService()
      svc.toggleQuiet()
      var a = fake({ summary: "Preuzimanje", body: "0" }), b = fake({ summary: "Marko", body: "x" })
      svc.notes.receive(a); svc.notes.receive(b)
      for (var i = 1; i <= 5; i++) {
        a.body = String(i)
        tryVerify(function() { return svc.notes.history.some(function(n) { return n.body === String(i) }) }, 1000)
      }
      compare(svc.notesMissed.length, 2, "2 obavijesti i 5 zamjena")
      svc.toggleQuiet()
      tryVerify(function() { return svc.isNote && svc.shown.jobs[0].sum === true }, 2000)
      compare(svc.shown.jobs[0].notes.length, 2)
      compare(svc.shown.jobs[0].notes.filter(function(n) { return n.body === "5" }).length, 1)
      svc.destroy()
    }

    // Nalaz 4: pregled preko hitne.
    function test_28_urgent_comes_back_after_the_overview() {
      var svc = loadRealService()
      var u = fake({ summary: "Poziv", urgency: 2 })
      svc.notes.receive(u)
      svc.toggleAll("")
      compare(svc.shown.k, "all")
      svc.since = Date.now() - 3000
      svc.pump()
      compare(svc.shown.k, "all", "hitna ne gura pregled natrag")
      svc.close()
      tryVerify(function() { return svc.isNote && svc.shown.k === "urgent" }, 2000, "vrati se kad se pregled zatvori")
      compare(u.expired + u.dismissed, 0)
      // i kad pregled sam istekne
      svc.toggleAll("")
      svc.since = Date.now() - 20000
      svc.pump()
      tryVerify(function() { return svc.isNote && svc.shown.k === "urgent" }, 2000)
      // obrisana u pregledu se ne vraća
      svc.toggleAll("")
      svc.notes.forget(svc.notes.history.map(function(n) { return n.id }))
      svc.close()
      wait(100)
      verify(!svc.isNote)
      svc.destroy()
    }

    // Damir 14.12.2026.: Ne ometaj traje dok ga sam ne isključi, i preko ponovnog pokretanja shella.
    function test_29_quiet_lasts_until_damir_ends_it() {
      var prefsOf = function(svc) {
        for (var i = 0; i < svc.data.length; i++)
          if (svc.data[i] && String(svc.data[i].path || "").endsWith("/prefs.json")) return svc.data[i]
        return null
      }
      var svc = loadRealService()
      var prefs = prefsOf(svc)
      prefs.loaded()
      svc.toggleQuiet()  // gumb u pregledu i IPC quiet (SUPER + CTRL + ALT + zarez)
      verify(svc.hushed && svc.quiet)
      for (var i = 0; i < svc.data.length; i++)
        verify(!(svc.data[i] && svc.data[i].interval === 3600000 && svc.data[i].running), "ništa ga ne gasi nakon sata")
      compare(svc.quietText(), "Ne ometaj")
      svc.notes.receive(fake({ summary: "Marko" }))
      compare(svc.quietText(), "Ne ometaj · 1 obavijest čeka")
      compare(JSON.parse(prefs.text()).quiet, true)
      // novi shell: iz spremljenog ostaje utišan, dok ga Damir ne isključi
      var again = loadRealService(), stored = prefsOf(again)
      stored._content = prefs.text()
      stored.loaded()
      verify(again.hushed && again.quiet)
      compare(again.limitsMode, svc.limitsMode)
      again.toggleQuiet()
      verify(!again.hushed && !again.quiet)
      compare(JSON.parse(stored.text()).quiet, false)
      // ono što je Damir upravo kliknuo, kasno učitavanje ne gazi
      stored._content = '{"quiet":true}'
      stored.loaded()
      verify(!again.hushed)
      again.destroy(); svc.destroy()
      // pregled: isti gumb uključi i isključi
      var otok = mockOtokComp.createObject(root)
      var view = overviewComp.createObject(root, { otok: otok })
      var chip = findByName(view, "hush")
      compare(chip.tip, "Ne ometaj")
      compare(chip.glow, 0)
      otok.hushed = true
      compare(chip.tip, "Isključi Ne ometaj")
      verify(chip.glow > 0)
      view.destroy(); otok.destroy()
    }

    // Damir 14.12.2026.: „te treba” prolazi kroz Ne ometaj; utišani su obavijesti, limiti i PR-ovi.
    function test_30_questions_go_through_quiet() {
      var svc = loadRealService()
      svc.notes.owns = true
      svc.toggleQuiet()
      var ask = { key: "bot:q", kind: "need", name: "Doktor", app: "orca", text: "Koja grana?" }
      var say = function() { svc.rawWait = [ask]; svc.applyWait(); svc.queue([{ k: "alert", job: ask }]) }
      // limit, PR i obična obavijest ostaju utišani
      svc.queue([{ k: "limit", job: { key: "limit:x", kind: "limit", pct: 80 } }, { k: "pr", job: { key: "pr:1", kind: "prdone" } }])
      svc.notes.receive(fake({ summary: "Marko" }))
      wait(700)
      verify(!svc.shown, "utišano se ne otvara")
      say()
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "pitanje se otvara odmah")
      verify(svc.hushed)
      // i podsjetnik nakon kartice (kartica još jednom, kao bez utišavanja), samo jednom
      svc.since = Date.now() - 60000
      svc.pump()
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "podsjetnik prolazi")
      svc.since = Date.now() - 60000
      svc.pump()
      wait(200)
      verify(!svc.shown)
      verify(!!svc.pending.limit && !!svc.pending.pr, "limit i PR čekaju kraj")
      // preko hitne obavijesti
      var u = fake({ appName: "Baterija", summary: "3 %", urgency: 2 })
      svc.notes.receive(u)
      compare(svc.shown.k, "urgent")
      say()
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "ide preko hitne")
      compare(u.expired + u.dismissed, 0)
      svc.close()
      tryVerify(function() { return svc.isNote && svc.shown.k === "urgent" }, 2000)
      svc.noteClose(svc.shown.jobs[0])
      // dok se snima zaslon čeka, i dođe čim snimanje stane, iako je Ne ometaj i dalje uključen
      svc.film.take(Object.assign({}, svc.film.none, { rec: Date.now() }))
      verify(svc.filming)
      say()
      wait(700)
      verify(!svc.shown, "u snimku ne ulazi")
      svc.film.take(Object.assign({}, svc.film.none))
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "nakon snimanja")
      verify(svc.hushed)
      svc.destroy()
    }

    // Pregled krug 3: iza sticky kartice svi dolaze na red sami, po pravom satu (kartica ovdje 0,6 s umjesto 8 s).
    function test_31_cards_behind_a_sticky_one_get_their_turn() {
      var svc = loadRealService()
      compare(svc.holdMs.note, 8000)
      svc.holdMs.note = 600
      svc.notes.receive(fake({ appName: "A", summary: "prva" }))
      svc.notes.receive(fake({ appName: "B", summary: "sticky", hints: { "omarchy-sticky": true } }))
      svc.notes.receive(fake({ appName: "C", summary: "treća" }))
      verify(onCard(svc, "prva"))
      tryVerify(function() { return onCard(svc, "sticky") }, 1500)
      tryVerify(function() { return onCard(svc, "treća") }, 1500, "treća dođe na red")
      tryVerify(function() { return onCard(svc, "sticky") }, 1500, "sticky se vrati")
      wait(900)
      verify(onCard(svc, "sticky"), "i stoji dok nema drugih")
      svc.noteDismissAll()
      // dvije sticky: prva se vrati
      var st = { "omarchy-sticky": true }
      svc.notes.receive(fake({ appName: "S1", summary: "jedna", hints: st }))
      svc.notes.receive(fake({ appName: "S2", summary: "druga", hints: st }))
      tryVerify(function() { return onCard(svc, "druga") }, 1500)
      tryVerify(function() { return onCard(svc, "jedna") }, 1500, "prva se vrati")
      svc.destroy()
    }

    function test_32_sticky_blocks_nothing() {
      var prevReduce = Style.reduceMotion, prevScale = Style.durationScale
      Style.reduceMotion = false
      Style.durationScale = 0.02
      var svc = loadRealService()
      svc.holdMs.note = 600
      svc.holdMs.limit = 3500
      svc.holdMs.pr = 600
      var screen = Hyprland.focusedMonitor.name
      svc.addMini({ withClock: true, screenName: screen, calendarOpen: false,
        spout: function() { return Qt.point(100, 26) }, box: function() { return Qt.rect(80, 0, 100, 26) } })
      var s = fake({ summary: "sticky", hints: { "omarchy-sticky": true } })
      svc.notes.receive(s)
      var back = function(why) { tryVerify(function() { return onCard(svc, "sticky") }, 6000, why) }
      var is = function(k) { return !!svc.shown && svc.shown.k === k }
      // pao PR
      svc.queue([{ k: "pr", job: { key: "pr:1", kind: "prfail", app: "news", name: "PR #1", text: "pao" } }])
      tryVerify(function() { return is("pr") }, 2000, "pao PR se pokaže")
      back("sticky se vrati nakon PR-a")
      // limit 95 %: sticky ga ne gura natrag dok stoji
      svc.queue([{ k: "limit", job: { key: "limit:x", kind: "limit", app: "news", title: "Claude: ostalo 5 %", text: "", pct: 95, critical: false } }])
      tryVerify(function() { return is("limit") }, 2000, "limit se pokaže")
      wait(2900)
      verify(is("limit"), "i stoji svoje vrijeme")
      back("sticky se vrati nakon limita")
      // kapljice agenata: gotov i početak
      var drops = []
      svc.dropFaceChanged.connect(function() { if (svc.dropFace) drops.push(svc.dropKind) })
      var job = { key: "bot:d", app: "orca", avatar: "Doktor", name: "Doktor", text: "gotovo", ms: 5000 }
      wait(700)
      svc.queue([{ k: "done", job: job }])
      tryVerify(function() { return svc.dropping }, 2000, "kapljica za gotovo")
      verify(!svc.shown)
      back("sticky se vrati nakon kapljice")
      svc.queue([{ k: "start", job: job }])
      tryVerify(function() { return svc.dropping }, 2000, "kapljica za početak")
      back("i nakon nje")
      compare(s.expired + s.dismissed, 0)
      compare(svc.notes.history.length, 1, "u povijesti dok se ne zatvori")
      svc.noteClose(svc.shown.jobs[0])
      wait(700)
      verify(!svc.shown)
      svc.destroy()
      Style.reduceMotion = prevReduce
      Style.durationScale = prevScale
    }

    // Damir 15.12.2026.: kartica obavijesti (npr. snimka zaslona s gumbom Uredi) ne nestaje kad stigne pitanje agenta;
    // pitanje čeka u redu do klika na gumb ili do isteka kartice, i ne gubi se. Pod mišem kartica ne istječe.
    function test_33_question_waits_for_the_notification_card() {
      var svc = loadRealService()
      var ask = { key: "bot:q", kind: "need", name: "Doktor", app: "orca", text: "Koja grana?" }
      var say = function() { svc.rawWait = [ask]; svc.applyWait(); svc.queue([{ k: "alert", job: ask }]) }
      var shot = fake({ appName: "Snimka", summary: "Snimka zaslona spremljena", actions: ["edit", "Uredi"] })
      svc.notes.receive(shot)
      compare(svc.shown.k, "note")
      say()
      wait(700)
      // i nakon 2,5 s pitanje ne gura karticu; čeka u redu
      svc.since = Date.now() - 5000
      svc.pump()
      verify(onCard(svc, "Snimka zaslona spremljena"), "kartica ostaje")
      verify(!!svc.pending.alert, "pitanje čeka u redu")
      compare(shot.expired + shot.dismissed, 0, "kartica nije otpuštena")
      // miš na kartici: ne istječe ispod miša, ni nakon svojih 8 s
      svc.hovered = true
      svc.since = Date.now() - 9000
      svc.pump()
      verify(onCard(svc, "Snimka zaslona spremljena"), "pod mišem ostaje")
      svc.hovered = false
      // klik na gumb: pitanje se pokaže
      svc.noteAct(svc.shown.jobs[0], "edit")
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "nakon klika dolazi pitanje")
      compare(svc.pending.alert, undefined)
      svc.close()
      // kartica koja istekne sama: pitanje dolazi iza nje
      svc.notes.receive(fake({ appName: "Drugi", summary: "druga" }))
      verify(onCard(svc, "druga"))
      say()
      wait(700)
      verify(!!svc.pending.alert, "pitanje čeka u redu")
      svc.since = Date.now() - 5000
      svc.pump()
      verify(onCard(svc, "druga"), "druga kartica ostaje")
      svc.since = Date.now() - 9000
      svc.pump()
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "nakon isteka dolazi pitanje")
      svc.close()
      // poruke koje stalno stižu ne drže pitanje u nedogled: najkasnije 30 s nakon otvaranja kartice
      svc.notes.receive(fake({ appName: "Chat", summary: "Iva" }))
      verify(onCard(svc, "Iva"))
      say()
      wait(700)
      svc.since = Date.now() - 29000
      svc.notes.receive(fake({ appName: "Chat", summary: "Iva", body: "još jedna" }))
      verify(onCard(svc, "Iva"), "do 30 s kartica ostaje")
      verify(svc.hold <= svc.noteCap, "produljenje ima gornju granicu")
      svc.since = Date.now() - 31000
      svc.pump()
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "nakon 30 s dolazi pitanje")
      svc.close()
      // isto kad pitanje stigne nakon produljenja
      svc.notes.receive(fake({ appName: "Chat2", summary: "Ana" }))
      svc.since = Date.now() - 29000
      svc.notes.receive(fake({ appName: "Chat2", summary: "Ana", body: "još jedna" }))
      say()
      wait(700)
      svc.since = Date.now() - 31000
      svc.pump()
      tryVerify(function() { return !!svc.shown && svc.shown.k === "alert" }, 2000, "i kad pitanje stigne poslije")
      svc.destroy()
    }

    // Pregled: sticky kartica ostaje i kad je pitanje povučeno nakon nove poruke iste grupe (granica od 30 s ne vrijedi za nju).
    function test_34_sticky_card_keeps_standing_after_the_question_is_withdrawn() {
      var svc = loadRealService()
      var st = { "omarchy-sticky": true }
      var ask = { key: "bot:q", kind: "need", name: "Doktor", app: "orca", text: "Koja grana?" }
      svc.notes.receive(fake({ appName: "Prijava", summary: "Kod", hints: st }))
      verify(onCard(svc, "Kod"))
      svc.rawWait = [ask]; svc.applyWait(); svc.queue([{ k: "alert", job: ask }])
      wait(700)
      verify(!!svc.pending.alert, "pitanje čeka u redu")
      svc.notes.receive(fake({ appName: "Prijava", summary: "Kod", body: "nova", hints: st }))
      verify(onCard(svc, "Kod"))
      var blinks = 0
      svc.shownChanged.connect(function() { if (!svc.shown) blinks++ })
      svc.rawWait = []; svc.applyWait()
      svc.since = Date.now() - 31000
      svc.pump()
      wait(300)
      compare(blinks, 0, "kartica ne trepne")
      verify(onCard(svc, "Kod"), "sticky kartica stoji dok je Damir ne zatvori")
      svc.destroy()
    }

    // 1.69.0: the notifications are rows of the one line of the day (no pile, the count is in the bubble); the part is "Danas".
    function test_14_overview_timeline_shows_five_groups_and_scrolls_the_rest() {
      var box = notesComp.createObject(root, { demo: true })
      ;["Iva", "Ana", "Meet", "Sustav", "Luka", "Petra", "Ivo", "Eva", "Tea", "Marko", "Marko"].forEach(function(s) { box.receive(fake({ summary: s })) })
      var otok = mockOtokComp.createObject(root, { notes: box })
      var view = overviewComp.createObject(root, { otok: otok })
      var part = findByName(view, "timelinePart")
      verify(part.visible)
      var list = findByName(view, "timelineList")
      var entries = findAllByName(list, "noteEntry")
      compare(entries.length, 10, "skupina je jedan redak; ostali skrolom, bez retka Još")
      compare(list.height, 4 * entries[0].height + 3 * 6, "vide se 4 kartice od 36 u 162 (1.100.0)")
      verify(list.contentHeight > list.height)
      for (var w = 0; w < 10; w++) mouseWheel(list, list.width / 2, list.height / 2, 0, -120)
      verify(list.contentY > 0)
      compare(list.contentY, list.most, "kotačić stigne do zadnje")
      list.contentY = 0
      verify(!findByName(view, "moreNotesRow"))
      // The list clips at its top: the tip of the upper rows opens below, of the lower ones above.
      var crosses = findAllByName(list, "noteForget")
      verify(crosses[0].tipBelow)
      verify(!crosses[4].tipBelow)
      verify(list.clip)
      // A group is one row, no pile and no number in the words (the count is in the bubble, test_48).
      verify(!findByName(view, "noteMany"), "bez broja u tekstu")
      compare(findAllByName(view, "noteEdge").length, 0, "nema hrpe")
      // Fewer than eight: only those that are there, no empty rows.
      box.clear()
      ;["Iva", "Ana"].forEach(function(s) { box.receive(fake({ summary: s })) })
      wait(20)
      var two = findAllByName(list, "noteEntry")
      compare(two.length, 2)
      compare(list.height, two[0].height + 6 + two[1].height)
      box.clear()
      box.receive(fake({ summary: "Sama" }))
      wait(20)
      compare(findAllByName(list, "noteEntry").length, 1)
      verify(!list.clip)
      box.clear()
      verify(!part.visible, "prazna crta se ne pokazuje")
      view.destroy(); box.destroy()
    }

    // Damir 15.12.2026.: kartica otoka je uvijek 400 px, a dugi naslov ne širi prozor nego ide u 2 retka.
    function test_35_card_is_400_wide_whatever_the_title() {
      var svc = loadRealService()
      var island = loadIsland(svc)
      var pill = findByName(island, "islandPill")
      var longTitle = "Vrlo dugi naslov obavijesti koji bi prije raširio cijeli prozor otoka preko svih granica"
      var words = "Dugo tijelo poruke ".repeat(30)
      ;[["Kratki", "x"], [longTitle, words], ["Signal", "Marko"]].forEach(function(t) {
        svc.close()
        svc.notes.receive(fake({ summary: t[0], body: t[1], actions: ["edit", "Uredi", "open", "Otvori"] }))
        svc.at = "T"
        tryVerify(function() { return island.up && island.noting }, 2000, "kartica obavijesti se otvorila")
        wait(60)
        compare(pill.openWidth, 400, "širina kartice uz naslov: " + t[0].slice(0, 12))
        var card = findByName(island, "noteTitle")
        verify(card.width <= 400 - 16 - 38, "naslov stane u karticu")
        compare(card.lineCount, t[0] === longTitle ? 2 : 1, "dugi naslov ide u 2 retka, kratki u 1")
      })
      island.destroy(); svc.destroy()
    }

    // The same for a question of an agent: 400 px and a title of one line, also with much text (1.123.0);
    // 600 px comes only with the mouse (tst_1123_kartica).
    function test_36_agent_card_is_400_wide_also_when_wordy() {
      var svc = loadRealService()
      var island = loadIsland(svc)
      var pill = findByName(island, "islandPill")
      var longTitle = "Vrlo dugi naslov pitanja agenta koji bi prije raširio cijeli prozor otoka preko svih granica"
      ;[["Koja grana?", "", 400], [longTitle, "", 400], ["Koja grana?", "Dugo objašnjenje ".repeat(40), 400]].forEach(function(t) {
        svc.close()
        var ask = { key: "bot:q" + t[0].length + t[2], kind: "need", name: "Doktor", app: "orca", text: "Pitanje", title: t[0], ask: "Pitanje", said: t[1], to: "x", options: ["Ova", "Ona"] }
        svc.rawWait = [ask]; svc.applyWait(); svc.queue([{ k: "alert", job: ask }])
        tryVerify(function() { return !!svc.shown }, 2000, "pitanje stiglo: " + t[0])
        svc.at = "T"
        tryVerify(function() { return island.up && island.rows.length > 0 && !island.noting }, 2000, "kartica agenta se otvorila")
        wait(60)
        compare(pill.openWidth, t[2], "širina kartice agenta uz: " + t[0].slice(0, 12))
        var title = findByName(island, "rowTitle")
        compare(title.lineCount, 1, "naslov je u 1 retku")
        compare(title.truncated, t[0] === longTitle, "samo dugi naslov je skraćen")
      })
      island.destroy(); svc.destroy()
    }

    // 1.69.0 (replaces the 17.12.2026. test of the pile): the time is the head of the row, the bubble says what the row does not
    // (the body and how many there are); a group of many is ONE row without edges; over × speaks only ×.
    function test_48_a_notification_row_says_the_body_and_the_count_in_the_bubble() {
      var box = notesComp.createObject(root, { demo: true })
      ;["Iva", "Ana", "Meet", "Sustav", "Luka", "Petra"].forEach(function(s) { box.receive(fake({ summary: s, body: "Tijelo " + s })) })
      var otok = mockOtokComp.createObject(root, { notes: box })
      var view = overviewComp.createObject(root, { otok: otok })
      wait(20)
      var list = findByName(view, "timelineList"), row = findAllByName(list, "noteEntry")[1]
      compare(row.timeText, Qt.formatTime(new Date(row.newest.at), "HH:mm"), "sat je glava retka")
      var tip = findByName(view, "rowTip")
      verify(!tip.visible)
      mouseMove(row, 100, 10); mouseMove(row, 103, 11)
      wait(450)
      verify(tip.visible)
      compare(tip.text, row.timeText + " \u00B7 Tijelo " + row.newest.summary, "jedna obavijest: vrijeme i tijelo")
      // Five of one sender are ONE row, no edges; its bubble says the body and how many.
      ;["Ana", "Ana", "Ana", "Ana"].forEach(function(n) { box.receive(fake({ summary: n, body: "Opet" })) })
      wait(50)
      var rows = findAllByName(list, "noteEntry").filter(function(e) { return e.newest.summary === "Ana" })
      compare(rows.length, 1, "skupina je jedan redak")
      var pile = rows[0]
      compare(findAllByName(pile, "noteEdge").length, 0, "nema hrpe")
      mouseMove(pile, 100, 10); mouseMove(pile, 103, 11)
      wait(450)
      compare(tip.text, pile.timeText + " · Opet · 5 obavijesti")
      row = findAllByName(list, "noteEntry").filter(function(e) { return e.group.notes.length === 1 })[0]
      var cross = findByName(row, "noteForget"), at = cross.mapToItem(row, cross.width / 2, cross.height / 2)
      mouseMove(row, at.x, at.y); mouseMove(row, at.x + 1, at.y)
      wait(250)
      verify(cross.enabled && cross.opacity === 1, "× je tu")
      verify(!tip.visible, "nad × nema oblačića retka")
      mouseMove(row, 100, 10); mouseMove(row, 103, 11)
      wait(450)
      verify(tip.visible)
      ;["Ivo", "Eva", "Tea", "Maja"].forEach(function(n) { box.receive(fake({ summary: n })) })
      wait(50)
      verify(list.contentHeight > list.height, "ima što skrolati")
      row = findAllByName(list, "noteEntry").filter(function(e) { return e.group.notes.length === 1 })[0]
      mouseMove(row, 100, 10); mouseMove(row, 103, 11)
      wait(450)
      verify(tip.visible)
      mouseWheel(list, 100, 60, 0, -120)
      wait(250)
      verify(!tip.visible, "skrol ga makne")
      view.destroy(); box.destroy()
    }

    function test_15_moon_before_the_clock_counts_what_waits() {
      var f = liveFaceComp.createObject(root, { live: { rec: 0, recTime: "", reminders: [], mic: false, cam: false }, hush: false })
      compare(f.implicitWidth, 0)
      f.hush = true
      verify(f.implicitWidth > 0)
      verify(findByName(f, "quietMoon").visible)
      verify(!findByName(f, "quietMissed").visible, "bez broja dok ništa nije stiglo")
      f.missed = 3
      verify(findByName(f, "quietMissed").visible)
      compare(findByName(f, "quietMissed").text, "3")
      f.destroy()
    }

    // Otok 1.60.0: popis Obavijesti u pregledu ne ponavlja ono što otok već prati.
    function test_40_echoes_of_what_the_island_follows() {
      var names = ["Popravi gumb u pregledu", "x".repeat(89) + "\u2026"]
      var e = function(app, summary, extra) { return N.echoes(note(app, summary, "b", extra), true, names) }
      ;["Doktor - Claude finished", "Asistent - Antigravity finished", "Asistent - Claude needs input", "Doktor - Claude stopped", "Doktor asked you"].forEach(function(t) {
        verify(e("Orca", t), t)
      })
      verify(!N.echoes(note("Orca", "Doktor - Claude finished", ""), false, names), "Orca ne radi: ostaje")
      verify(!e("Orca", "Doktor - Claude finished", { urgency: 2 }), "hitna se ne skriva")
      verify(!e("Orca", "Nešto drugo"), "nepoznat oblik ostaje")
      verify(!e("Signal", "Doktor - Claude finished"), "samo Orca")
      verify(e("Claude", "Popravi gumb u pregledu"))
      verify(e("Claude", "x".repeat(89) + "kraj naslova duljeg od devedeset"), "skraćeni naziv")
      verify(!e("Claude", "x".repeat(40)), "kratki prefiks nije naziv")
      verify(!N.echoes(note("Claude", "Ana piše", ""), true, ["A\u2026"]), "kratko ime s tri točke nije skraćeno")
      verify(!e("Claude", "Session started from another device"))
      verify(!e("Claude", "Popravi gumb u pregledu", { urgency: 2 }))
      verify(!N.echoes(note("Claude", "Popravi gumb u pregledu", ""), true, []), "nepoznata sesija ostaje")
    }

    function test_41_overview_hides_echoes_only_when_the_watcher_speaks() {
      var box = notesComp.createObject(root, { demo: true })
      box.receive(fake({ appName: "Orca", summary: "Doktor - Claude finished" }))
      box.receive(fake({ appName: "Claude", summary: "Popravi gumb" }))
      box.receive(fake({ appName: "Signal", summary: "Marko" }))
      box.receive(fake({ appName: "Orca", summary: "Doktor asked you", urgency: 2 }))
      var otok = mockOtokComp.createObject(root, { notes: box, orcaUp: true, claudeNames: ["Popravi gumb"] })
      var view = overviewComp.createObject(root, { otok: otok })
      compare(findAllByName(view, "noteEntry").length, 4, "dok watcher ne radi, vidi se sve")
      otok.hideEchoes = true
      compare(findAllByName(view, "noteEntry").length, 2, "Signal i hitna")
      compare(box.history.length, 4, "povijest ostaje cijela")
      otok.orcaUp = false
      compare(findAllByName(view, "noteEntry").length, 3, "Orca ne radi: njene se vide")
      otok.claudeNames = []
      otok.orcaUp = true
      box.clear()
      box.receive(fake({ appName: "Claude", summary: "Popravi gumb" }))
      box.receive(fake({ appName: "Orca", summary: "Doktor - Claude finished" }))
      compare(findAllByName(view, "noteEntry").length, 1, "nepoznata Claude sesija ostaje")
      otok.claudeNames = ["Popravi gumb"]
      compare(findAllByName(view, "noteEntry").length, 0)
      verify(!findByName(view, "timelinePart").visible, "bez vidljivih crta nestaje")
      // Obriši sve briše i skrivene.
      otok.claudeNames = []
      box.receive(fake({ appName: "Signal", summary: "Marko" }))
      compare(box.history.length, 3)
      findByName(view, "clearNotes").clicked()
      compare(box.history.length, 0, "Obriši sve briše i skrivene")
      box.clear()
      view.destroy(); box.destroy()
    }

    function test_42_service_knows_when_the_watcher_has_spoken() {
      var svc = loadRealService()
      verify(!svc.hideEchoes, "prije prvog snimka")
      svc.take({ active: [{ key: "cc:1", app: "claude", name: "Claude", text: "Aktivna sesija", since: 1 }],
                 wait: [{ key: "cc:2:1", app: "claude", kind: "need", text: "Pitanje?", where: "Čeka odgovor" }],
                 done: [{ key: "cc:3", app: "claude", name: "Claude", text: "Gotova sesija", at: Date.now(), ms: 1000 },
                        { key: "cc:4", app: "terminal", name: "Claude", text: "terminalska", at: Date.now(), ms: 1000 }],
                 tools: { installed: {}, orcaUp: true } })
      verify(svc.hideEchoes)
      compare(svc.claudeNames.slice().sort(), ["Aktivna sesija", "Gotova sesija", "Čeka odgovor"].sort())
      verify(svc.isEcho(note("Claude", "Gotova sesija", "")))
      verify(svc.isEcho(note("Orca", "Doktor - Claude finished", "")))
      svc.destroy()
    }
    // 1.101.0: T3 Code's "Thread completed", "Input needed" and "Approval needed" about a conversation the island follows.
    function test_42b_echoes_of_t3_code() {
      var names = ["Popravi gumb u pregledu", "a".repeat(89) + "\u2026"]
      var t = function(title, body, app, extra) { return N.echoes(note(app || "T3 Code Beta", title, body, Object.assign({ entry: "com.t3tools.T3Code" }, extra || {})), false, [], names) }
      ;["Thread completed", "Input needed", "Approval needed"].forEach(function(title) {
        verify(t(title, "Popravi gumb u pregledu"), title)
        verify(t(title, "Popravi gumb u pregledu", "T3 Code"), title + " bez Beta")
        verify(!t(title, "Neka druga nit"), title + ": nepoznata nit ostaje")
        verify(!t(title, "Popravi gumb u pregledu", "T3 Code Beta", { urgency: 2 }), title + ": hitna ostaje")
      })
      verify(t("Thread completed", "a".repeat(89) + "bcd"), "skraćeno ime niti")
      verify(N.echoes(note("T3 Code", "Thread completed", "Popravi gumb u pregledu"), false, [], names), "ime aplikacije dovoljno je i bez entry")
      verify(!t("Thread failed", "Popravi gumb u pregledu"), "svaki drugi naslov ostaje")
      verify(!t("Thread completed", ""), "bez imena ostaje")
      verify(!t("Thread completed", "Popravi gumb u pregledu", "Signal", { entry: "signal" }), "druga aplikacija ostaje")
      verify(!N.echoes(note("T3 Code", "Thread completed", "Popravi gumb u pregledu"), false, names, []), "Claudeova imena nisu T3 niti")
    }

    function test_42c_service_knows_the_threads_of_t3_code() {
      var svc = loadRealService()
      svc.take({ active: [{ key: "cc:1", app: "t3", name: "Claude", text: "Nit koja radi", since: 1 }],
                 wait: [{ key: "cc:2:1", app: "t3", kind: "need", text: "Pitanje?", where: "Nit koja pita" }],
                 done: [{ key: "cc:3", app: "t3", name: "Claude", text: "Gotova nit", at: Date.now(), ms: 1000 },
                        { key: "cc:4", app: "claude", name: "Claude", text: "Desktop sesija", at: Date.now(), ms: 1000 }],
                 tools: { installed: {}, orcaUp: false } })
      var t3 = function(title, body) { return note("T3 Code Beta", title, body, { entry: "com.t3tools.T3Code" }) }
      verify(svc.isEcho(t3("Thread completed", "Gotova nit")))
      verify(svc.isEcho(t3("Input needed", "Nit koja pita")))
      verify(svc.isEcho(t3("Approval needed", "Nit koja radi")))
      verify(!svc.isEcho(t3("Thread completed", "Desktop sesija")), "Claudeova sesija nije T3 nit")
      verify(!svc.isEcho(note("Claude", "Gotova nit", "")), "a T3 nit nije Claudeova sesija")
      svc.notes.receive(fake({ appName: "T3 Code Beta", desktopEntry: "com.t3tools.T3Code", summary: "Thread completed", body: "Gotova nit" }))
      svc.notes.receive(fake({ appName: "T3 Code Beta", desktopEntry: "com.t3tools.T3Code", summary: "Thread failed", body: "Gotova nit" }))
      var view = overviewComp.createObject(root, { otok: svc, rows: [], fresh: ({}), more: 0, live: false })
      wait(20)
      compare(view.noteList.map(function(n) { return n.summary }), ["Thread failed"], "popis pregleda")
      compare(svc.notes.history.length, 2, "povijest ostaje cijela")
      view.destroy(); svc.destroy()
    }
    // Isti sadržaj u novom snimku ne gradi popis obavijesti iznova (klik se ne izgubi).
    function test_43_same_snapshot_does_not_rebuild_the_notes_list() {
      var svc = loadRealService()
      var snap = function() { return { active: [{ key: "cc:1", app: "claude", name: "Claude", text: "Sesija", since: 1 }], wait: [], done: [], tools: { installed: {}, orcaUp: true } } }
      svc.take(snap())
      svc.notes.receive(fake({ appName: "Signal", summary: "Marko" }))
      var view = overviewComp.createObject(root, { otok: svc, rows: [], fresh: ({}), more: 0, live: false })
      wait(20)
      var list = view.noteList, entry = findByName(view, "noteEntry"), names = svc.claudeNames
      verify(!!entry)
      svc.take(snap())
      wait(20)
      verify(view.noteList === list, "noteList je isti objekt")
      verify(findByName(view, "noteEntry") === entry, "redak je isti objekt")
      verify(svc.claudeNames === names, "claudeNames je isti niz")
      svc.take(Object.assign(snap(), { active: [{ key: "cc:2", app: "claude", name: "Claude", text: "Druga", since: 1 }] }))
      compare(svc.claudeNames.join(), "Druga")
      view.destroy(); svc.destroy()
    }

    // Preko ponoći: posao s jučerašnjim i današnjim koracima pokaže samo današnje i njihovo vrijeme.
    function test_44_job_across_midnight_has_only_todays_steps() {
      var svc = loadRealService()
      var start = N.dayStart(Date.now())
      var step = function(at, ms) { return { key: "k" + at, app: "orca", name: "Doktor", text: "H-102: korak", at: at, ms: ms } }
      var steps = [step(start + 5000, 2000), step(start + 1000, 3000), step(start - 1000, 40000), step(start - 9000, 50000)]
      svc.take({ active: [], wait: [], done: [{ key: "k", app: "orca", name: "Doktor", text: "H-102: korak", at: start + 5000, ms: 95000, id: "mark:h-102", steps: steps },
                                               { key: "old", app: "orca", name: "Doktor", text: "Jucer", at: start - 5, ms: 1, steps: [step(start - 5, 1)] }] })
      compare(svc.doneToday.length, 1, "jučerašnji posao ne ulazi")
      compare(svc.doneToday[0].steps.length, 2)
      compare(svc.doneToday[0].ms, 5000)
      compare(svc.doneToday[0].id, "mark:h-102")
      svc.destroy()
    }

    // Oblačić "Danas gotovo" i novi snimci: isti sadržaj ne dira ništa, a promjena drugog posla ne gasi oblačić na mirnom mišu.
    property double snapAt: Date.now()
    function doneSnap(extra) {
      var t = snapAt
      var step = function(k, at, said) { return { key: k, app: "orca", name: "Doktor", text: "H-102: " + k, at: at, ms: 1000, said: said } }
      var a = [step("a2", t - 1000, "Prvi odgovor"), step("a1", t - 60000, "Raniji")]
      var jobs = [{ id: "mark:h-102", key: "a2", app: "orca", name: "Doktor", text: "H-102: posao", at: t - 1000, ms: 2000, said: "Prvi odgovor", steps: a },
                  { id: "chat:b", key: "b", app: "orca", name: "Drugi", text: "Drugi posao", at: t - 90000, ms: 500, said: "Odgovor drugog", steps: [step("b", t - 90000, "Odgovor drugog")] }]
      return { active: [], wait: [], done: extra ? extra(jobs) : jobs, tools: { installed: {}, orcaUp: true } }
    }
    function hoverDone(view, i) {
      var rows = findAllByName(findByName(view, "timelineList"), "doneJob")
      mouseMove(rows[i], 200, 10); mouseMove(rows[i], 203, 11)
      wait(450)
    }
    function test_45_same_snapshot_keeps_the_done_bubble_and_the_rows() {
      var svc = loadRealService()
      svc.take(doneSnap())
      var view = overviewComp.createObject(root, { otok: svc })
      wait(20)
      hoverDone(view, 0)
      var tip = findByName(view, "rowTip"), row = findAllByName(view, "doneJob")[0], today = svc.doneToday
      verify(tip.visible)
      compare(tip.text, row.timeText + " · 2 s · Prvi odgovor")
      var changes = 0
      svc.doneTodayChanged.connect(function() { changes++ })
      svc.take(doneSnap())  // the same words, new objects
      svc.take(doneSnap())
      wait(250)
      compare(changes, 0, "isti sadržaj ne mijenja doneToday")
      verify(svc.doneToday === today)
      verify(findAllByName(view, "doneJob")[0] === row, "red nije izgrađen iznova")
      verify(tip.visible, "oblačić stoji")
      view.destroy(); svc.destroy()
    }

    function test_46_changed_snapshot_with_the_same_job_keeps_or_brings_back_the_bubble() {
      var svc = loadRealService()
      svc.take(doneSnap())
      var view = overviewComp.createObject(root, { otok: svc })
      wait(20)
      hoverDone(view, 0)
      var tip = findByName(view, "rowTip"), at = findAllByName(view, "doneJob")[0].timeText + " · "
      compare(tip.text, at + "2 s · Prvi odgovor")
      // The same job with a new reply while the mouse stays on its row: the bubble says the new one.
      svc.take(doneSnap(function(jobs) { return jobs.map(function(j) { return j.id === "mark:h-102" ? Object.assign({}, j, { said: "Novi odgovor" }) : j }) }))
      wait(300)
      compare(tip.text, at + "2 s · Novi odgovor")
      verify(tip.visible, "oblačić ostaje na poslu koji postoji")
      // Another agent finished: a new job on top; the mouse stands on the row of the old first job, now the second.
      svc.take(doneSnap(function(jobs) {
        var t = Date.now() + 60000  // another minute than the first job: the bubble must say the time of its own row
        var top = { id: "chat:c", key: "c", app: "orca", name: "Treći", text: "Treći posao", at: t, ms: 100, said: "Treći kaže", steps: [{ key: "c", app: "orca", name: "Treći", text: "Treći posao", at: t, ms: 100, said: "Treći kaže" }] }
        return [top].concat(jobs)
      }))
      wait(450)
      var rows = findAllByName(findByName(view, "timelineList"), "doneJob")
      compare(rows.length, 3)
      verify(tip.visible, "oblačić je odmah opet na poslu pod mišem")
      var third = rows.filter(function(r) { return r.job.id === "chat:c" })[0]
      compare(tip.text, third.timeText + " · 1 s · Treći kaže")
      view.destroy(); svc.destroy()
    }

    function test_47_job_that_goes_takes_its_bubble() {
      var svc = loadRealService()
      svc.take(doneSnap())
      var view = overviewComp.createObject(root, { otok: svc })
      wait(20)
      hoverDone(view, 0)
      var tip = findByName(view, "rowTip")
      verify(tip.visible)
      svc.take(doneSnap(function(jobs) { return jobs.slice(1) }))
      wait(300)
      verify(tip.text.indexOf("Prvi odgovor") < 0, "njegov oblačić je otišao s njim (pod mišem je sad drugi posao)")
      view.destroy(); svc.destroy()
    }
  }
}
