import QtQuick
import QtTest
import Quickshell
import qs.Commons
import "../src"
import "izvor.js" as Izvor

// 1.115.0: a left click on the pill opens separate drops instead of one card (Drops.qml). Real Service and Island, real clicks.
Item {
  id: root
  width: 4000
  height: 900

  property var testOtok: null

  // What lies under the island: a window or the bar. A click the island uses up never gets here.
  MouseArea { id: under; anchors.fill: parent; acceptedButtons: Qt.AllButtons; property int clicks: 0; onClicked: clicks++ }

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name) { if (!item) return null; if (item.objectName === name) return item; var k = item.children || []; for (var i = 0; i < k.length; i++) { var f = find(k[i], name); if (f) return f } return null }
  function mini() {
    return { withClock: true, screenName: "DP-1", calendarOpen: false, clock: null,
      spout: function() { return Qt.point(960, 26) }, box: function() { return Qt.rect(900, 0, 120, 26) } }
  }
  function service() {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}")
      .replace('ShellIpc {\n    target: "otok"', 'ShellIpc {\n    id: otokIpc\n    target: "otok"')
      .replace("function openJob(job) {", "property alias ipc: otokIpc\n  function openJob(job) {")
      .replace("function openJob(job) {", "property int jobsOpened: 0\n  function openJob(job) { jobsOpened++").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.at = "DP-1"
    return s
  }
  function island(svc, screen) {
    testOtok = svc
    var i = Qt.createQmlObject(Izvor.strict(read("Island.qml"), "Island.qml").replace(/^.*(WlrLayershell|BackgroundEffect)\..*$/mg, "").replace("anchors { top: true; left: true; right: true }", "width: 1920")
      .replace("required property var otok", "property var otok: root.testOtok").replace("required property var modelData", "property var modelData: ({ name: '" + screen + "', width: 1920, height: 900 })").text, root, Qt.resolvedUrl("../src/Island.qml"))
    i.backingWindowVisible = true
    return i
  }
  // Whether the window takes the pointer there, as Quickshell's Region says.
  function takes(region, x, y) {
    var i = region.item
    if (i) { var p = i.mapToItem(null, 0, 0), o = region.win.mapToItem(null, 0, 0); if (x >= p.x - o.x && x < p.x - o.x + i.width && y >= p.y - o.y && y < p.y - o.y + i.height) return true }
    var k = region.regions || []
    for (var n = 0; n < k.length; n++) if (takes({ item: k[n].item, regions: k[n].regions, win: region.win }, x, y)) return true
    return false
  }
  function masked(isl, x, y) { return takes({ item: isl.mask.item, regions: isl.mask.regions, win: isl }, x, y) }

  function find_(item, name, out) { if (!item) return out; if (item.objectName === name && item.visible) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find_(k[i], name, out); return out }
  function all(isl, name) { return find_(isl, name, []) }
  function typed(item) { if (!item) return null; if (item.maximumLength === 2000 && item.visible) return item; var k = item.children || []; for (var i = 0; i < k.length; i++) { var f = typed(k[i]); if (f) return f } return null }
  function job(key, over) {
    return Object.assign({ app: "claude", avatar: "", bot: "", selector: "", chat: "", text: "posao " + key, said: "", to: "", options: [], about: "",
      key: key, name: "Claude", since: Date.now() - 60000, url: "", made: 0 }, over || {})
  }
  function question(key, over) { return job(key, Object.assign({ kind: "need", ask: "Koji oblik?", where: "Tema " + key, to: "chat-" + key, options: ["Prvi", "Drugi"], best: 0 }, over || {})) }
  function failed(key) { return job(key, { kind: "error", where: "Izvoz", text: "Prekinuta veza" }) }
  function song() {
    return { trackTitle: "Zadnji vlak za more", trackArtist: "Sjeverni Grad", trackArtUrl: "", isPlaying: true, identity: "Player", dbusName: "demo",
      lengthSupported: true, positionSupported: true, length: 200, position: 100, canGoNext: true, canGoPrevious: true, canTogglePlaying: true,
      previous: function() {}, next: function() {}, togglePlaying: function() {} }
  }

  Component { id: infoComp; MusicInfo { active: false } }

  TestCase {
    name: "Kapljice1115"
    when: windowShown

    property var s: null
    property var a: null

    function init() {
      Style.reduceMotion = true
      s = root.service()
      s.demo = true
      a = root.island(s, "DP-1")
      mouseMove(root, 1960, 890)
    }
    function cleanup() { a.destroy(); s.destroy(); wait(1); Style.reduceMotion = false }

    function waits(list) { s.rawWait = list; s.applyWait() }
    function click() { s.toggleList("DP-1", true); wait(150) }
    function kinds() {
      var d = root.find(a, "islandPill")
      var out = []
      ;["ask", "older", "error", "work", "rec", "timer", "music", "more"].forEach(function(k) { root.all(a, "drop-" + k).forEach(function(c) { out.push({ k: k, y: c.y, x: c.x, mid: c.y + c.height / 2, item: c }) }) })
      // by row (the drops of one row share its middle), then from the left
      return out.sort(function(p, q) { return Math.abs(p.mid - q.mid) > 2 ? p.mid - q.mid : p.x - q.x })
    }
    function names() { return kinds().map(function(d) { return d.k }).join(",") }
    function press(item, button) { mouseClick(item, item.width / 2, item.height / 2, button || Qt.LeftButton); wait(60) }
    function busy(n) { var l = []; for (var i = 0; i < n; i++) l.push(root.job("w" + i)); return l }

    function test_01_nothing_opens_the_overview_and_pull_requests_alone_too() {
      click()
      compare(s.shown.k, "all")
      s.close(); wait(50)
      s.prs = [{ key: "p", kind: "prfail", url: "https://github.com/o/r/pull/1", repo: "r", text: "PR" }]
      click()
      compare(s.shown.k, "all")
    }
    function test_02_the_number_of_drops_from_one_to_six_and_back() {
      s.active = busy(1)
      click()
      compare(names(), "work")
      var first = kinds()[0].item
      ;[[2, "work,work"], [4, "work,work,work,work"], [5, "work,work,work,work,more"], [6, "work,work,work,work,more"], [4, "work,work,work,work"], [1, "work"]].forEach(function(c) {
        s.active = busy(c[0]); wait(120)
        compare(names(), c[1], c[0] + " poslova")
      })
      compare(kinds()[0].item, first, "ostala kapljica se ne pravi iznova")
      s.active = busy(6); wait(120)
      compare(root.all(a, "dropMore")[0].text, "+2")
      s.active = []; s.closeEmpty(); wait(200)  // as take() does after it sets them
      compare(s.shown, null, "zadnja nestane: zatvara se")
    }
    function test_03_the_order_and_the_big_first_one() {
      s.demoMusic = root.song()
      s.film.take({ rec: Date.now() - 42000 })
      s.startTimer(5)
      s.active = busy(1)
      waits([root.failed("e1"), root.question("q1")])
      click()
      compare(names(), "ask,error,work,rec,more")
      compare(root.all(a, "dropMore")[0].text, "+2")
      waits([]); wait(150)
      compare(names(), "work,rec,timer,music")
      compare(kinds()[0].item.height, 60, "prva je veća")
      compare(kinds()[kinds().length - 1].item.height, 46)
    }
    function test_04_questions_are_never_behind_the_number() {
      waits([root.question("q1"), root.question("q2"), root.question("q3"), root.question("q4"), root.question("q5")])
      s.active = busy(2)
      click()
      compare(names(), "ask,ask,ask,ask,ask,more")
      compare(root.all(a, "answer").length, 2, "samo je prvo rastvoreno")
      compare(root.all(a, "dropReply").length, 4)
    }
    function test_05_two_in_a_row_when_they_fit() {
      s.active = [root.job("w0"), root.job("w1", { text: "kratko" }), root.job("w2", { text: "kratko" })]
      click()
      var d = kinds()
      compare(d[1].mid, d[2].mid, "dvije male u redu")
      verify(d[1].item.x + d[1].item.width < d[2].item.x, "razmak među njima")
      s.active = [root.job("w0"), root.job("w1", { text: "vrlo dugačak naslov razgovora koji ne stane u pola retka" }), root.job("w2", { text: "kratko" })]
      wait(150)
      d = kinds()
      verify(d[1].mid !== d[2].mid)
      d.forEach(function(c) { verify(c.item.width <= 400, "širina " + c.item.width) })
      var title = root.all(d[1].item, "dropTitle")[0]
      verify(title.truncated, "dug naslov je odrezan")
    }
    function test_06_an_agent_comes_asks_ends_and_fails_while_it_is_open() {
      s.active = busy(1)
      click()
      var first = kinds()[0].item
      s.active = busy(2); wait(120)
      compare(names(), "work,work")
      waits([root.question("w1:q", { since: Date.now() })]); wait(150)
      compare(names(), "ask,work", "agent koji pita je samo pitanje")
      waits([root.failed("w1:e")]); wait(150)
      compare(names(), "error,work")
      waits([]); s.active = busy(1); wait(150)
      compare(names(), "work")
      compare(kinds()[0].item, first)
    }
    function test_07_a_click_on_each_kind() {
      s.active = busy(1)
      click()
      press(kinds()[0].item)
      compare(s.jobsOpened, 1)
      s.close(); wait(50)
      waits([root.failed("e1")])
      click()
      press(root.all(a, "drop-error")[0])
      compare(s.jobsOpened, 2)
      s.close(); wait(50); waits([]); s.active = []
      s.startTimer(5); s.film.take({ rec: Date.now() - 1000 }); s.demoMusic = root.song()
      click()
      compare(names(), "rec,timer,music")
      press(root.all(a, "dropTimerPause")[0])
      verify(s.timerPaused)
      compare(names(), "rec,timer,music", "pauzirana štoperica ostaje")
      press(root.all(a, "dropTimerClose")[0])
      wait(100)
      compare(names(), "rec,music")
      var toggled = 0
      s.demoMusic.togglePlaying = function() { toggled++ }
      press(root.all(a, "dropPlay")[0])
      compare(toggled, 1)
      press(root.all(a, "dropStop")[0])
      compare(s.shown, null, "zaustavljanje zatvara, kao u kartici")
    }
    function test_08_a_paused_timer_alone_is_no_drop() {
      s.startTimer(5); s.pauseTimer()
      click()
      compare(s.shown.k, "all")
    }
    function test_09_the_number_opens_the_overview() {
      s.active = busy(6)
      click()
      press(root.all(a, "drop-more")[0])
      compare(s.shown.k, "all")
    }
    function test_10_a_click_between_two_drops_closes_and_so_does_a_second_click_on_the_pill() {
      s.active = [root.job("w0"), root.job("w1", { text: "kratko" }), root.job("w2", { text: "kratko" })]
      click()
      var d = kinds(), gapX = d[1].item.x + d[1].item.width + 4, gapY = d[1].item.y + d[1].item.height / 2
      verify(root.masked(a, d[1].item.x + 20, gapY))
      verify(root.masked(a, gapX, gapY), "prozor drži i klik u razmak")
      mouseClick(a, gapX, gapY); wait(60)
      compare(s.shown, null)
      compare(s.jobsOpened, 0)
      click(); click()
      compare(s.shown, null)
    }
    function test_11_only_the_drops_take_the_pointer_and_blur_when_nothing_else_closes() {
      s.active = [root.job("w0")]
      click()
      var d = kinds()[0].item
      var boxes = a.mask.regions[0].regions
      compare(boxes.length, 1)
      compare(boxes[0].item, d)
      verify(!a.mask.item, "kartica ne hvata ništa")
      compare(a.blurred.regions[0].regions.length, 1)
      compare(a.blurred.item, null)
      s.close(); tryVerify(function() { return !a.up })
      compare(a.blurred.regions[0].regions.length, 0, "zamućenja nema kad su zatvorene")
      compare(a.mask.regions[0].regions.length, 0)
    }
    function test_12_one_answer_goes_with_a_click() {
      waits([root.question("q1")])
      click()
      press(root.all(a, "answer")[1])
      compare(s.picks["q1"], "Drugi")
    }
    function test_13_what_is_written_stays_when_something_changes_and_when_another_question_is_opened() {
      waits([root.question("q1"), root.question("q2")])
      click()
      press(root.all(a, "dropOwn")[0])
      compare(s.typingKey, "q2", "newest first")
      var field = root.typed(a)
      verify(field)
      field.text = "moje riječi"
      s.active = busy(2); wait(150)
      waits([root.question("q1"), root.question("q2"), root.question("q3")]); wait(150)
      compare(root.typed(a), field, "isto polje")
      compare(field.text, "moje riječi")
      press(root.all(a, "dropReply")[0])
      compare(root.typed(a), field, "pitanje s tekstom ostaje rastvoreno")
      compare(s.typed, "moje riječi")
    }
    function test_14_another_question_closes_the_one_before() {
      waits([root.question("q1"), root.question("q2")])
      click()
      press(root.all(a, "dropOwn")[0])
      press(root.all(a, "dropReply")[0])
      compare(s.typingKey, "", "prazno polje se zatvara")
      compare(root.all(a, "answer").length, 2)
      compare(root.all(a, "dropReply").length, 1)
    }
    function test_15_a_permission_and_several_questions_are_todays_row_in_a_wider_drop() {
      var p = root.question("p1", { perm: { text: "rm -rf build", lines: "", fits: true, rows: ["rm -rf build"] }, options: ["Dozvoli", "Odbij"] })
      waits([p])
      click()
      compare(root.all(a, "drop-ask")[0].width, 400)
      compare(root.all(a, "permButtons").length, 1)
    }
    function test_16_without_reduced_motion_the_drops_come_out_of_the_pill() {
      Style.reduceMotion = false
      s.active = busy(2)
      s.toggleList("DP-1", true)
      wait(80)
      var d = root.all(a, "drop-work")
      verify(d.length === 2 && d[0].t < 1)
      tryVerify(function() { return d[0].t === 1 && d[1].t === 1 }, 2000)
    }
    // ---- the findings of the first review; what watch.py reads comes in through take(), as from its line
    function read(snap) { s.take(JSON.parse(JSON.stringify(Object.assign({ active: [], wait: [], events: [] }, snap)))); wait(150) }
    function boxOf(name) { var b = root.all(a, name)[0].parent; while (b && b.total === undefined) b = b.parent; return b }
    function at(item, x, y) { return item.mapToItem(a.contentItem || a, x === undefined ? item.width / 2 : x, y === undefined ? item.height / 2 : y) }
    function hintOf() { var t = root.find(boxOf("drop-" + kinds()[0].k), "dropHint"); return t && t.open ? t.text : "" }

    function test_17_a_question_that_takes_the_place_of_another_takes_no_click_at_once() {
      read({ wait: [root.question("q1")] })
      click(); s.movedAt = 0
      read({ wait: [root.question("q2", { options: ["Obriši", "Ne"] })] })
      press(root.all(a, "answer")[0])
      compare(JSON.stringify(s.picks), "{}")
      s.movedAt = 0
      press(root.all(a, "answer")[0])
      compare(s.picks["q2"], "Obriši", "poslije stanke prima")
    }
    function test_18_the_second_click_of_a_double_click_on_odgovori_does_nothing() {
      read({ wait: [root.question("q1"), root.question("q2")] })
      click(); s.movedAt = 0
      var p = at(root.all(a, "dropReply")[0])
      mouseClick(a, p.x, p.y); wait(60)
      mouseClick(a, p.x, p.y); wait(60)
      compare(s.jobsOpened, 0)
      compare(s.typingKey, "")
      compare(JSON.stringify(s.picks), "{}")
      verify(Date.now() - s.movedAt <= 1200, "kapljice su se pomaknule")
      press(root.all(a, "dropOpen")[0])
      compare(s.jobsOpened, 0, "ni znak u zaglavlju odmah")
    }
    function test_19_a_drop_partly_out_is_cut_and_what_is_written_stays() {
      var l = []
      for (var i = 0; i < 16; i++) l.push(root.question("q" + i))
      read({ wait: l })
      click()
      var box = boxOf("drop-ask"), first = root.all(a, "drop-ask")[0], whole = first.height
      box.roll(-60); wait(100)
      verify(first.visible, "ostaje vidljiva")
      compare(first.y, box.firstY, "odrezana na rubu")
      compare(first.height, whole - 60)
      box.roll(100000); wait(100)
      press(root.all(a, "dropOwn")[0])
      var field = root.typed(a)
      field.text = "dugačak odgovor"
      box.roll(-100000); wait(100)
      box.roll(100000); wait(100)
      compare(field.text, "dugačak odgovor")
      compare(s.typed, "dugačak odgovor")
    }
    function test_20_odgovori_without_offered_answers_opens_the_field() {
      read({ wait: [root.question("q3", { options: [] }), root.question("q4")] })
      click()
      press(root.all(a, "dropReply")[0])
      compare(s.typingKey, "q3")
      verify(root.typed(a))
    }
    function test_21_only_the_face_the_title_and_the_sign_of_an_opened_question_open_its_chat() {
      read({ wait: [root.question("q1", { options: ["Prvi"] })] })
      click(); s.movedAt = 0
      var answer = root.all(a, "answer")[0], p = at(answer, 30, answer.height + 3)
      mouseClick(a, p.x, p.y); wait(60)
      compare(s.jobsOpened, 0, "ispod odgovora")
      press(root.all(a, "dropOwn")[0])
      var field = root.typed(a)
      field.text = "pola"
      p = at(field, -6)
      mouseClick(a, p.x, p.y); wait(60)
      compare(s.jobsOpened, 0, "lijevo od polja")
      compare(s.typed, "pola")
      var title = root.all(a, "dropTitle")[0]
      mouseClick(title, 5, 5); wait(60)
      compare(s.jobsOpened, 1, "naslov")
    }
    function test_22_the_number_leaves_the_mouse_off_the_pill() {
      s.active = busy(6)
      click()
      press(root.all(a, "drop-more")[0])
      compare(s.shown.k, "all")
      compare(s.onMini, false)
    }
    function test_23_the_last_words_of_the_agent_are_on_the_mouse_over_a_question_and_an_error() {
      read({ wait: [root.question("q1", { said: "Zadnje riječi pitanja" })] })
      click()
      var d = root.all(a, "drop-ask")[0]
      mouseMove(d, 20, d.height - 4); wait(500)
      verify(hintOf().indexOf("Zadnje riječi pitanja") >= 0, "pitanje: " + hintOf())
      read({ wait: [root.failed("e1")].map(function(j) { j.said = "Zadnje riječi greške"; return j }) })
      d = root.all(a, "drop-error")[0]
      mouseMove(d, 20, 20); wait(500)
      verify(hintOf().indexOf("Zadnje riječi greške") >= 0, "greška: " + hintOf())
    }
    function test_24_the_older_questions_are_one_small_drop_as_in_the_card() {
      var old = Date.now() - 2 * 3600000
      var o1 = root.question("o1", { since: old }), o2 = root.question("o2", { since: old }), n1 = root.question("n1", { since: Date.now() })
      read({ wait: [o1] })
      read({ wait: [o1, n1] })
      click()
      compare(names(), "ask,ask", "jedno staro ima svoju")
      read({ wait: [o1, o2, n1] })
      compare(names(), "ask,older")
      compare(root.all(a, "dropOlder")[0].text, "2 starija pitanja")
      press(root.all(a, "drop-older")[0])
      compare(names(), "ask,older,ask,ask")
      press(root.all(a, "drop-older")[0])
      compare(names(), "ask,older")
      read({ wait: [n1] })
      compare(names(), "ask")
    }
    function test_25_a_reopening_while_it_closes_shows_what_there_is_now() {
      Style.reduceMotion = false
      read({ active: busy(2) })
      s.toggleList("DP-1", true); wait(900)
      s.close(); wait(20)
      s.take({ active: busy(3), wait: [], events: [] }); wait(10)  // while they are still on the way out
      s.toggleList("DP-1", true); wait(900)
      compare(names(), "work,work,work")
    }
    function test_26_the_demo_leaves_the_real_timer_and_takes_its_own_without_a_word() {
      s.startTimer(30)
      var end = s.timerEnd, total = s.timerTotal
      s.ipc.demo(JSON.stringify({ timer: { minutes: 1 } }))
      compare([s.timerEnd, s.timerTotal], [end, total])
      s.ipc.demo("")
      compare([s.timerEnd, s.timerTotal], [end, total], "prava ostaje")
      s.closeTimer()
      s.ipc.demo(JSON.stringify({ timer: { minutes: 1, ran: 1000 } }))
      verify(s.timerOn, "probna")
      s.ipc.demo("")
      verify(!s.timerOn, "probna je uklonjena")
    }
    function test_27_a_cut_title_is_whole_on_the_mouse_and_the_buttons_say_their_name() {
      var long = "vrlo dugačak naslov razgovora koji sigurno ne stane u jednu kapljicu ni kad je najšira"
      read({ active: [root.job("w0", { text: long })] })
      click()
      var d = root.all(a, "drop-work")[0]
      mouseMove(d, 60, 20); wait(500)
      verify(hintOf().indexOf(long) >= 0, hintOf())
      read({ active: [root.job("w0", { text: "kratko" })] })
      mouseMove(d, 60, 21); wait(500)
      verify(hintOf().indexOf("kratko") < 0, "cijeli naslov se ne ponavlja: " + hintOf())
      s.close(); wait(50)
      s.active = []
      s.startTimer(5); s.film.take({ rec: Date.now() - 1000 })
      click()
      ;[["dropStop", "Zaustavi"], ["dropTimerPause", "Pauza"], ["dropTimerClose", "Zatvori"]].forEach(function(c) {
        var chip = root.all(a, c[0])[0]
        mouseMove(chip, chip.width / 2, chip.height / 2); wait(500)
        compare(hintOf(), c[1])
      })
      s.close(); wait(50); s.closeTimer(); s.film.take({ rec: 0 })
      read({ wait: [root.failed("e1")] })
      click()
      var look = root.all(a, "dropLook")[0]
      mouseMove(look, look.width / 2, look.height / 2); wait(500)
      compare(hintOf(), "Pogledaj")
    }
    // ---- the drop of the music: what the checks of the small card (Music.qml, removed in 1.115.0) still mean for it
    function cover() { return root.find(root.all(a, "dropArt")[0], "dropCover") }
    function bar() { return root.all(a, "dropTrack")[0] }
    function test_28_the_drop_of_the_music_the_cover_the_buttons_and_the_line() {
      s.demoMusic = Object.assign(root.song(), { lengthSupported: false, canGoPrevious: false })
      click()
      var art = root.all(a, "dropArt")[0]
      verify(String(art).indexOf("ClippingRectangle") === 0, String(art))
      compare([art.width, art.height], [48, 48])
      verify(art.radius > 0)
      compare(bar(), undefined, "bez duljine nema crte")
      compare(root.all(a, "dropPlay")[0].opacity, 0.8)
      compare(root.all(a, "dropPrev")[0].opacity, 0.35, "gumb koji svirač ne nudi ostaje, blijed")
      s.demoMusic = Object.assign(root.song(), { length: 504, position: 192 }); wait(150)
      verify(bar())
      fuzzyCompare(bar().width, bar().parent.width * 192 / 504, 1)
      s.demoMusic = Object.assign(root.song(), { length: 9223372036854.775, position: 54 }); wait(150)
      compare(bar(), undefined, "prijenos uživo nema crte")
      var info = infoComp.createObject(root, { otok: s })
      verify(info.counting && !info.timed, "uživo se broji proteklo")
      compare(info.position, 54)
      compare(info.clock(3725), "1:02:05")
      info.destroy()
    }
    function test_29_a_cover_that_is_not_a_file_is_not_loaded() {
      s.demoMusic = Object.assign(root.song(), { trackArtUrl: "https://example.org/cover.png" })
      click()
      compare(String(cover().source), "")
      var here = String(Qt.resolvedUrl("../src/assets/Doktor.png"))
      s.demoMusic = Object.assign(root.song(), { trackArtUrl: here }); wait(150)
      compare(String(cover().source), here)
    }
    // ---- the second review
    function ownOf(key) {
      return root.all(a, "drop-ask").filter(function(d) { return d.rid.slice(2) === key })[0]
    }
    function writeInTheOlder() {
      var old = Date.now() - 2 * 3600000
      var l = [root.question("o1", { since: old }), root.question("o2", { since: old }), root.question("n1", { since: Date.now() })]
      read({ wait: l })
      click()
      press(root.all(a, "drop-older")[0])
      s.movedAt = 0
      press(root.all(ownOf("o1"), "dropReply")[0])
      s.movedAt = 0
      press(root.all(ownOf("o1"), "dropOwn")[0])
      root.typed(a).text = "moj tekst"
      return l
    }
    function test_30_what_is_written_in_an_older_one_stays_when_the_other_is_answered_elsewhere() {
      var l = writeInTheOlder(), field = root.typed(a)
      read({ wait: [l[0], l[2]] })
      compare(root.typed(a), field, "isto polje")
      compare(field.text, "moj tekst")
      compare(s.typed, "moj tekst")
    }
    function test_31_what_is_written_in_an_older_one_stays_when_the_group_is_closed() {
      writeInTheOlder()
      var field = root.typed(a)
      press(root.all(a, "drop-older")[0]); wait(150)
      compare(root.typed(a), field, "isto polje")
      compare(field.text, "moj tekst")
      compare(s.typed, "moj tekst")
    }
    function test_32_an_opened_question_that_gets_old_keeps_its_drop_until_they_close() {
      var l = [root.question("o1", { since: Date.now() - 3600000 + 600 }), root.question("o2", { since: Date.now() - 2 * 3600000 }), root.question("n1", { since: Date.now() })]
      read({ wait: l })
      click(); s.movedAt = 0
      press(root.all(ownOf("o1"), "dropReply")[0])
      compare(root.all(a, "answer").length, 2)
      wait(700)
      read({ wait: l.slice() })
      compare(names(), "ask,ask,ask")
      verify(root.all(ownOf("o1"), "answer").length === 2, "ostaje rastvoreno")
      s.close(); wait(50)
      click()
      compare(names(), "ask,older", "poslije zatvaranja u skupini")
    }
  }
}
