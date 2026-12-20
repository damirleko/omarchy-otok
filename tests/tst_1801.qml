import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import ".."
import "../Notes.js" as N
import "../Timeline.js" as T
import "../Limits.js" as L

// 1.80.1: manje teksta u velikom pregledu: PR s Karlovom slikom, kartica agenta s naslovom, mjesec i sati, pitanje koje čeka, znakovi računa.
Item {
  id: root
  width: 1920
  height: 900

  property bool liveOn: false

  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function findByName(item, name) { var r = find(item, name); return r.length ? r[0] : null }
  function findAllByName(item, name) { return find(item, name) }
  Component {
    id: mockOtokComp
    QtObject {
      property double now: Date.now()
      property string t3Icon: ""
      property var ampOrbs: []
      property var ampRunner: []
      property int orbsMost: 2
      property var openPrs: []
      property var trail: []
      property string prsView: "cards"
      property string todayView: "cards"
      property string linearView: "cards"
      function setView(list, name) { var v = name === "rows" ? "rows" : "cards"; if (list === "linear") linearView = v; else prsView = v; return v }
      function toggleTodayView() { todayView = todayView === "rows" ? "cards" : "rows"; return todayView }
      property var openedPrs: []
      property var openedNotes: []
      function noteOpen(g) { openedNotes = openedNotes.concat([g.key]) }
      property var seenPrs: []
      function openPr(p) { openedPrs = openedPrs.concat([p.url]) }
      function seenPr(p) { seenPrs = seenPrs.concat([p.url]) }
      property var limits: []
      property var doneToday: []
      property var jots: []
      property var jotLost: []
      function jotDrop() {}
      property string typed: ""
      property bool looking: false
      function jot(t) {}
      function leaveField(t) {}
      property string typingKey: ""
      property int longMs: 30 * 60000
      property var openedJobs: []
      function openJob(j) { openedJobs = openedJobs.concat([j]) }
      property var activeTools: []
      property var wait: []
      property var music: null
      property double musicPausedAt: 0
      property var clock: null
      property int stops: 0
      property var dropped: []
      function setFilm(rec, reminders, time) { film = { some: rec > 0 || reminders.length > 0, rec: rec, recTime: rec > 0 ? time || "05:43" : "", reminders: reminders, part: function(r) { return r.part || 60 }, until: function(r) { return "10 min" } } }
      property var film: ({ some: false, rec: 0, recTime: "", reminders: [], part: function(r) { return 60 }, until: function(r) { return "10 min" } })
      function stopFilm() { stops++ }
      function dropReminder(r) { dropped = dropped.concat([r.timer]) }
      property bool hushed: false
      property color attention: "#FF5A1F"
      property color waitColor: "#FF5A1F"
      property color filledInk: "#0F1215"
      property color capsule: "#000000"
      property color cardGround: "#C70F1215"
      property bool limitsUsed: false
      function startJot() { typingKey = "jot" }
      property var notes: null
      property bool hideEchoes: false
      readonly property bool light: Commons.Color.background.hslLightness > 0.5
      function dim(p) { return Util.alpha(Commons.Color.popups.text, light ? Math.max(0.9, p) : p) }
      function ink(c) { return light ? Qt.darker(c, 1.7) : c }
      function isMainLimit(l) { return l.main === true }
      property double dayStart: 0
      function tick(n) { ticked = ticked.concat([n.id]) }
      function percent(n) { return n + " %" }
      function limitLabel(l) { return l.rowLabel || "" }
      function limitLeft(l) { return Math.max(0, 100 - l.pct) }
      function limitShown(l) { return limitsUsed ? Math.max(0, Math.min(100, l.pct)) : Math.max(0, 100 - l.pct) }
      function brief(j) { return "" }
      function renewsIn(l) { return "3 h 24 min" }
      property var ticked: []
      function runsOut(l) { return !!l && !!l.forecast && String(l.forecast.text || "") !== "" }
      function limitTint(left) { return left <= 5 ? Commons.Color.urgent : left <= 20 ? Commons.Color.warning : Commons.Color.accent }
      function duration(ms) { return Math.max(1, Math.round(ms / 60000)) + " min" }
      function appIcon(j) { return "" }
      function appBadge(j) { return j.app === "t3" ? t3Icon : "" }
      function toggleQuiet() {}
      function settleAll() {}
      // What a question of an agent asks of the service.
      property var picks: ({})
      property var replies: ({})
      property string replyKey: ""
      property double replyAt: 0
      property bool keys: false
      property string talked: ""
      property var permOptions: ["Dozvoli", "Odbij"]
      function talk(j) { return j }
      function view(j) { return null }
      function alertTitle(j) { return j.name }
      function openLabel(j, pr) { return pr ? "Otvori PR" : j.app === "t3" ? "Otvori T3 Code" : j.app === "amp" ? "Otvori nit" : "Otvori Claude" }
      function startTitle(js) { return js[0].name }
      function permShown(k) {}
      function snooze(j) {}
      function settle(j, o) {}
      function click(j, t) {}
    }
  }

  Component { id: overviewComp; Overview { width: 900; rows: []; fresh: ({}); more: 0; live: root.liveOn } }
  function setup(props, rows) {
    var otok = mockOtokComp.createObject(root, props || {})
    var view = overviewComp.createObject(root, { otok: otok, rows: rows || [] })
    return { otok: otok, view: view }
  }

  function gone(s) { s.view.destroy(); s.otok.destroy() }
  // A pull request as the service gives it; `author` is empty for Damir's own.
  function pr(n, o) { return Object.assign({ url: "https://github.com/o/r/pull/" + n, repo: "horvind-admin", text: "Naslov broj " + n, kind: "prdone", author: "", draft: false }, o || {}) }

  Component { id: fakeNotesComp; QtObject { property var groups: []; property var history: []; property var forgotten: []; property int cleared: 0
    function forget(ids) { forgotten = forgotten.concat([ids]) }
    function clear() { cleared++ } } }
  function group(key, summary) {
    return { key: key, icon: "", notes: [{ id: key + "-0", at: Date.now() - 120000, summary: summary, body: "Tijelo", app: "Claude" }] }
  }
  function noteRow(s) { return findByName(s.view, "noteEntry") || findByName(s.view, "dayBig") }

  TestCase {
    name: "ManjeTeksta1801"
    when: windowShown
    function init() { Style.reduceMotion = false; root.liveOn = false }

    function open(list, extra) {
      var s = setup(Object.assign({ openPrs: list }, extra || {}), [])
      wait(60)
      return s
    }

    // C: the quiet is the hours only (the row draws the moon).
    function test_c_the_pause_words_are_the_hours_only() {
      var h = 3600000
      compare(T.hoursText(5 * h), "5h")
      compare(T.hoursText(10.6 * h), "11h")
    }
    // D: the title of the conversation from the quotes of the summary; nothing else is taken for one.
    function test_d_the_title_is_taken_from_the_quotes_of_the_waiting_summary() {
      compare(N.askedTitle('Claude is waiting for you in "otok 1.79.0 Karlo"'), "otok 1.79.0 Karlo")
      compare(N.askedTitle("Claude is waiting for you in \u201Cdrugi naslov\u201D"), "drugi naslov")
      compare(N.askedTitle("Claude is waiting for your input"), "", "bez navodnika ostaje dosadašnji tekst")
      compare(N.askedTitle('Signal: "Marko"'), "", "tuđa obavijest se ne dira")
      compare(N.askedTitle(undefined), "")
      compare(N.askedTitle("Claude is waiting for you \u00B7 Work \u00B7 \u201CFix \"x\" bug\u201D"), "Fix \"x\" bug", "navodnik u naslovu")
    }
    function test_d_the_row_says_the_title_with_the_sign_and_the_bubble_has_the_old_words() {
      var words = 'Claude is waiting for you in "Naslov razgovora"'
      var box = fakeNotesComp.createObject(root, { groups: [group("g1", words)] })
      var s = setup({ notes: box }, [])
      wait(60)
      var card = noteRow(s)
      compare(findByName(card, "entryText").text, "Naslov razgovora")
      verify(findByName(card, "askMark").visible, "znak pitanja")
      verify(card.tipText.indexOf(words) === 0, card.tipText)
      gone(s); box.destroy()
    }
    function test_d_without_a_title_in_quotes_the_old_words_stay_and_no_sign() {
      var box = fakeNotesComp.createObject(root, { groups: [group("g1", "Claude is waiting for your input"), group("g2", "Marko")] })
      var s = setup({ notes: box }, [])
      wait(60)
      var cards = findAllByName(s.view, "noteEntry").concat(findAllByName(s.view, "dayBig"))
      verify(cards.length >= 1)
      cards.forEach(function(c) {
        verify(["Claude is waiting for your input", "Marko"].indexOf(findByName(c, "entryText").text) >= 0, findByName(c, "entryText").text)
        verify(!findByName(c, "askMark").visible)
      })
      gone(s); box.destroy()
    }
    // E: the sign of the account; other names stay words.
    function test_e_the_account_signs() {
      compare(L.accountMark("Claude Max").rest, "Max"); compare(L.accountMark("Claude Max").glyph, "\u273B")
      compare(L.accountMark("Claude").rest, "")
      compare(L.accountMark("Gemini").rest, ""); compare(L.accountMark("Gemini").glyph, "\u2726")
      compare(L.accountMark("Google").glyph, "G")
      compare(L.accountMark("Zbirni"), null)
      compare(L.accountMark("Claudette"), null, "samo riječ Claude")
    }
    // B: Karlo's picture in place of his name; without a picture, or for another author, the name.
    function test_b_Karlos_picture_replaces_his_name_and_the_name_is_in_the_bubble() {
      var s = open([pr(1, { author: "karlocicko" })], { trail: [{ avatar: Qt.resolvedUrl("karlo-avatar.png").toString().replace("file://", "") }] })
      var c = findAllByName(s.view, "prCard")[0] || findByName(s.view, "prBig")
      verify(c.face !== "", "slika je poznata")
      compare(findByName(c, "prFace").visible || findByName(c, "prTagBox").children[1].visible, true)
      verify(c.tipWords.indexOf("karlocicko") === 0, c.tipWords)
      gone(s)
    }
    function test_b_without_a_picture_or_for_another_author_the_name_stays() {
      var s = open([pr(1, { author: "karlocicko" }), pr(2, { author: "netko" })], { trail: [{ avatar: Qt.resolvedUrl("karlo-avatar.png").toString().replace("file://", "") }] })
      var cards = findAllByName(s.view, "prCard").concat(findAllByName(s.view, "prBig"))
      var other = cards.filter(function(c) { return c.author === "netko" })[0]
      compare(other.face, "")
      verify(!findByName(other, "prFace").visible)
      compare(other.tag, "netko")
      gone(s)
      s = open([pr(1, { author: "karlocicko" })], { trail: [] })
      var k = findAllByName(s.view, "prCard").concat(findAllByName(s.view, "prBig"))[0]
      compare(k.face, "", "nema slike: ime ostaje")
      gone(s)
    }
    // B: the picture falls back to the standing cache when the trail has none; no file, or one that does not load: the name.
    function test_b_the_picture_falls_back_to_the_cache_file() {
      var s = open([pr(1, { author: "karlocicko" })], { trail: [] })
      s.view.avatarCache = Qt.resolvedUrl("karlo-avatar.png").toString().replace("file://", "")
      wait(120)
      var c = findAllByName(s.view, "prCard").concat(findAllByName(s.view, "prBig"))[0]
      verify(c.face !== "", "slika iz predmemorije")
      gone(s)
      s = open([pr(1, { author: "karlocicko" })], { trail: [{ other: 1 }] })
      s.view.avatarCache = "/tmp/nema-nista.png"
      wait(120)
      compare(findAllByName(s.view, "prCard").concat(findAllByName(s.view, "prBig"))[0].face, "", "bez datoteke ostaje ime")
      gone(s)
    }
    // B: a small merged card of Karlo's: the picture and "spojeno" stand side by side.
    function test_b_the_small_merged_card_has_the_picture_and_the_word_apart() {
      var s = open([pr(1, { author: "karlocicko", kind: "prmerged" }), pr(2), pr(3), pr(4)], { trail: [] })
      s.view.avatarCache = Qt.resolvedUrl("karlo-avatar.png").toString().replace("file://", "")
      wait(120)
      var c = findAllByName(s.view, "prCard")[0]
      var f = findByName(c, "prFace"), w = findByName(c, "prWordSmall")
      verify(f.visible && w.visible, "oboje se vidi")
      verify(w.x >= f.x + f.width, "riječ je desno od slike: " + w.x + " < " + (f.x + f.width))
      gone(s)
    }
    // B: a conflict of somebody else's keeps the name under the title; Damir's own stays with the number only.
    function test_b_the_text_under_the_title_of_a_conflict_keeps_the_author() {
      var s = open([pr(9), pr(1, { author: "netko", conflict: true }), pr(2, { author: "karlocicko", conflict: true }), pr(3, { conflict: true }), pr(4)], { trail: [] })
      s.view.avatarCache = "/tmp/nema-nista.png"
      wait(120)
      var cards = findAllByName(s.view, "prCard")
      function text(n) { return findByName(cards.filter(function(c) { return c.number === "#" + n })[0], "prUnder").text }
      compare(text(1), "#1 \u00B7 netko")
      compare(text(2), "#2 \u00B7 karlocicko")
      compare(text(3), "#3", "Damirov ostaje samo broj")
      gone(s)
    }
    // D: in the wide view the sign of a question is wholly inside the card, beside the clock and clear of the title.
    function test_d_the_ask_mark_in_the_wide_view_stays_inside_the_card_and_clear_of_clock_and_title() {
      var box = fakeNotesComp.createObject(root, { groups: [group("g1", 'Claude is waiting for you in "Naslov razgovora koji je dosta dug da popuni red"')] })
      var s = setup({ notes: box, todayView: "rows" }, [])
      wait(100)
      var card = findByName(s.view, "noteEntry") || findByName(s.view, "dayBig") || findAllByName(s.view, "askMark")[0].parent
      var m = findByName(card, "askMark"), clock = findByName(card, "dayClock"), title = findByName(card, "entryText")
      verify(m.visible, "znak se vidi")
      verify(m.x >= 0 && m.x + m.width <= card.width, "unutar kartice: " + m.x + " + " + m.width + " / " + card.width)
      verify(m.x + m.width <= clock.x, "lijevo od sata")
      verify(title.x + title.width <= m.x, "naslov ne dodiruje znak: " + (title.x + title.width) + " > " + m.x)
      gone(s); box.destroy()
    }
    // B: no word "sukob", the sign and the tag of the project stay.
    function test_b_a_conflict_has_a_sign_and_no_word() {
      var s = open([pr(1, { conflict: true }), pr(2, { conflict: true })], {})
      var cards = findAllByName(s.view, "prCard").concat(findAllByName(s.view, "prBig"))
      cards.forEach(function(c) { compare(c.word, ""); compare(c.sign, "\u{F0026}") })
      compare(findByName(findByName(s.view, "prBig"), "prTagBox").children[0].text, "horvind-admin")
      gone(s)
    }
  }
}
