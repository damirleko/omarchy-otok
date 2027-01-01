import QtQuick
import QtTest
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/Wave.js" as W
import "izvor.js" as Izvor

// 1.77.0: ritam glazbe. Prvo čisti dio (Wave.js, "Wave177"), zatim Sound.qml i Wave.qml s lažnim PipeWireom ("Sound177"), pilula s pravim
// Serviceom i BarWidgetom ("Pill177") i kartica glazbe u pravom Overviewu ("Card177").
Item {
  id: root
  width: 1000
  height: 800

  property var fakeBar: null
  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function find(item, name, out) { out = out || []; if (!item) return out; if (item.objectName === name) out.push(item); var k = item.children || []; for (var i = 0; i < k.length; i++) find(k[i], name, out); return out }
  function findByName(item, name) { var r = find(item, name); return r.length ? r[0] : null }
  function service() {
    var src = Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text
    var s = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    return s
  }
  function bar(svc) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: 26; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "DP-1"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/BarWidget.qml"))
  }
  function setWait(s, l) { s.rawWait = l; s.applyWait() }
  function need(key, kind) { return { key: key, kind: kind || "need", app: "terminal", name: "Claude", avatar: "", text: key, where: key, ask: "Što s " + key + "?", to: "ask:" + key, options: ["A", "B"], notes: ["", ""], best: -1, said: "", since: Date.now() - 60000, pids: [] } }
  function job(i) { return { key: "w" + i, kind: "work", app: "terminal", name: "Claude " + i, text: "radi", since: Date.now(), pids: [] } }

  Component {
    id: playerComp
    QtObject {
      property string trackTitle: "Noćna vožnja"
      property string trackArtist: "Izvođač"
      property string identity: "Google Chrome"
      property string desktopEntry: ""
      property string dbusName: "org.mpris.MediaPlayer2.chromium.instance4242"
      property string trackArtUrl: ""
      property bool isPlaying: true
      property bool lengthSupported: true
      property bool positionSupported: true
      property real length: 210
      property real position: 80
      property bool canGoPrevious: true
      property bool canTogglePlaying: true
      property bool canGoNext: true
      function previous() {}
      function togglePlaying() {}
      function next() {}
    }
  }
  function player(over) { return playerComp.createObject(root, over || {}) }
  // A stream of PipeWire as Quickshell shows it: it plays sound (isStream, isSink) and says what it is in its properties.
  Component { id: nodeComp; QtObject { property bool isStream: true; property bool isSink: true; property var audio: ({}); property var properties: ({}) } }
  function stream(app, pid, extra) { return nodeComp.createObject(root, { properties: Object.assign({ "application.name": app, "application.process.id": pid, "media.class": "Stream/Output/Audio" }, extra || {}) }) }
  Component { id: soundComp; Sound { } }
  Component { id: waveComp; Wave { } }
  readonly property string cover: Qt.resolvedUrl("../src/assets/Doktor.png")
  readonly property color orange: Qt.rgba(0.82, 0.33, 0.17, 1)


  function work(n, app, since) {
    var list = []
    for (var i = 0; i < n; i++) list.push({ id: "a" + i, kind: "work", jobs: [{ key: "a" + i, name: "Agent " + i, text: "Posao " + i, app: app || "orca", said: "Zadnja riječ " + i, since: since || Date.now() - 60000 }] })
    return list
  }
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
      property var jots: []
      property string typingKey: ""
      property int longMs: 30 * 60000
      property var openedJobs: []
      function openJob(j) { openedJobs = openedJobs.concat([j]) }
      property var activeTools: []
      property var wait: []
      property var music: null
      property var sound: null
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
      function tick(n) {}
      function percent(n) { return n + " %" }
      function limitLeft(l) { return 100 }
      function limitShown(l) { return l.pct || 0 }
      function brief(j) { return "" }
      function renewsIn(l) { return "" }
      function runsOut(l) { return false }
      function limitTint(l) { return Commons.Color.accent }
      function duration(ms) { return Math.max(1, Math.round(ms / 60000)) + " min" }
      function appIcon(j) { return "" }
      function appBadge(j) { return "" }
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
      function openLabel(j, pr) { return "Otvori" }
      function startTitle(js) { return js[0].name }
      function permShown(k) {}
      function snooze(j) {}
      function settle(j, o) {}
      function click(j, t) {}
    }
  }  Component { id: overviewComp; Overview { width: 940; rows: []; fresh: ({}); more: 0; live: true } }
  function setup(props, rows) {
    var otok = mockOtokComp.createObject(root, props || {})
    var view = overviewComp.createObject(root, { otok: otok, rows: rows || [] })
    return { otok: otok, view: view }
  }
  function gone(s) { s.view.destroy(); s.otok.destroy() }
  function cards(view) { return find(findByName(view, "strip"), "actCard").sort(function(a, b) { return a.x - b.x }) }
  function near(a, b, eps) { return Math.abs(a - b) <= (eps || 0.01) }
  function lum(c) { return W.lum(c) }
  function contrast(a, b) { return W.contrast(a, b) }
  function peaks(snd, v) { for (var i = 0; i < snd.meters.count; i++) snd.meters.objectAt(i).peak = v }

  // ---- the arithmetic
  TestCase {
    name: "Wave177"

    function test_the_middle_dash_is_the_newest_and_the_outer_ones_are_late() {
      var h = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0.2, 0.4, 0.6, 0.8, 1]
      var l = W.levels(h, 5, W.STEP)
      compare(l[2], 1, "sredina je najnovija")
      compare(l[1], l[3], "krajevi su jednaki")
      verify(l[1] < l[2] && l[0] < l[2])
      compare(W.levels([], 5, W.STEP), [0, 0, 0, 0, 0])
    }
    function test_under_the_floor_all_stand_still_and_a_quiet_song_moves_as_much_as_a_loud_one() {
      compare(W.levels([0.001, 0.003, 0.002, 0.001], 5, W.STEP), [0, 0, 0, 0, 0])
      compare(W.levels([0.01, 0.01], 5, W.STEP)[2], 1)
      compare(W.levels([0.9, 0.9], 5, W.STEP)[2], 1)
    }
    function test_a_dash_is_never_under_the_rest_height() {
      compare(W.height(0, 2, 5, 3, 17), 3)
      compare(W.height(1, 2, 5, 3, 17), 17)
      verify(W.height(1, 0, 5, 3, 17) < 17, "krajnja je malo niža")
    }
    function test_the_program_that_plays_is_found_by_its_name_not_by_its_pid() {
      var chrome = { application_name: 1 }
      var list = [
        { node: 1, props: { "application.name": "Google Chrome", "application.process.id": 50 } },
        { node: 2, props: { "application.name": "Firefox", "application.process.id": 60 } }]
      var got = W.streamsOf(list, W.namesOf({ identity: "Google Chrome", desktopEntry: "" }))
      compare(got.length, 1)
      compare(got[0].node, 1)
    }
    function test_our_own_meter_and_other_programs_are_never_the_sound() {
      var meter = { node: 3, props: { "application.name": "Quickshell Peak Detect", "node.name": "quickshell" } }
      compare(W.streamsOf([meter], ["quickshell"]).length, 0, "mjerač nije program")
      compare(W.streamsOf([{ node: 2, props: { "application.name": "Firefox" } }], W.namesOf({ identity: "Google Chrome" })).length, 0)
      compare(W.streamsOf([{ node: 2, props: { "application.name": "Firefox" } }], []).length, 0, "bez imena nema ničega")
    }
    function test_two_programs_with_the_same_name_are_not_clear_so_nothing() {
      var list = [{ node: 1, props: { "application.name": "Chromium", "application.process.id": 50 } }, { node: 2, props: { "application.name": "Chromium", "application.process.id": 51 } }]
      compare(W.streamsOf(list, ["chromium"]).length, 0)
      list[1].props["application.process.id"] = 50
      compare(W.streamsOf(list, ["chromium"]).length, 2, "dva toka istog programa su oba zvuk pjesme")
    }
    function test_only_the_same_name_is_the_same_program_not_a_part_of_it() {
      var chromeBeta = { node: 4, props: { "application.name": "Google Chrome Beta" } }
      var electron = { node: 5, props: { "application.name": "Chromium", "application.process.binary": "electron" } }
      compare(W.streamsOf([chromeBeta], W.namesOf({ identity: "Google Chrome", desktopEntry: "" })).length, 0, "Chrome Beta nije Chrome")
      compare(W.streamsOf([electron], W.namesOf({ identity: "", desktopEntry: "", dbusName: "org.mpris.MediaPlayer2.chromium.instance5459" })).length, 0, "ime na D-Busu ne nalazi Electron")
      compare(W.streamsOf([{ node: 6, props: { "application.name": "Music Player Daemon" } }], W.namesOf({ identity: "Music" })).length, 0, "opće ime ne nalazi ništa")
    }
    function test_chrome_on_this_machine_is_found_by_its_checked_names() {
      var stream = { node: 7, props: { "application.name": "Google Chrome", "application.process.binary": "chrome", "application.process.id": 16301 } }
      compare(W.streamsOf([stream], W.namesOf({ identity: "Chrome", desktopEntry: "google-chrome", dbusName: "org.mpris.MediaPlayer2.chromium.instance5459" })).length, 1, "Chrome s oba imena")
      compare(W.streamsOf([stream], W.namesOf({ identity: "Chrome", desktopEntry: "" })).length, 1, "Chrome samo s imenom Chrome")
      compare(W.streamsOf([stream], W.namesOf({ identity: "", desktopEntry: "google-chrome" })).length, 1, "Chrome samo s desktopEntry")
    }
    function test_names_of_the_player() {
      compare(W.namesOf(null), [])
      compare(W.namesOf({ identity: "Spotify", desktopEntry: "spotify" }), ["spotify", "spotify"])
      compare(W.namesOf({ identity: "VLC", desktopEntry: "", dbusName: "org.mpris.MediaPlayer2.vlc.instance77" }), ["vlc"].filter(function(n) { return n.length >= 4 }), "prekratko ime se ne koristi")
      compare(W.namesOf({ identity: "", desktopEntry: "", dbusName: "org.mpris.MediaPlayer2.chromium.instance77" }), [], "samo ime na D-Busu dijele svi Electron programi: ne vrijedi")
      compare(W.namesOf({ identity: "Music", desktopEntry: "", dbusName: "" }), [], "opće ime ne određuje program")
      compare(W.namesOf({ identity: "Audio Player", desktopEntry: "" }), [], "opće ime ne određuje program")
    }
    function test_a_picture_only_from_this_machine() {
      compare(W.artOf({ trackArtUrl: "file:///tmp/a.png" }), "file:///tmp/a.png")
      compare(W.artOf({ trackArtUrl: "https://example.com/a.png" }), "")
      compare(W.artOf(null), "")
    }
    function test_grey_and_black_and_white_covers_have_no_color() {
      compare(W.pick([]), null)
      compare(W.pick([Qt.rgba(0.5, 0.5, 0.5, 1), Qt.rgba(0, 0, 0, 1), Qt.rgba(1, 1, 1, 1)]), null)
      var c = W.pick([Qt.rgba(0.5, 0.5, 0.5, 1), orange, Qt.rgba(0.05, 0.05, 0.05, 1)])
      verify(c !== null && near(c.r, orange.r))
    }
    function test_the_color_is_light_enough_on_dark_and_dark_enough_on_light_at_least_four_and_a_half_to_one() {
      var dark = [Qt.rgba(0, 0, 0, 1), Qt.rgba(0.06, 0.07, 0.08, 1)], light = [Qt.rgba(0.96, 0.95, 0.92, 1), Qt.rgba(1, 1, 1, 1)]
      var colors = [orange, Qt.rgba(0.05, 0.1, 0.5, 1), Qt.rgba(0.1, 0.4, 0.1, 1), Qt.rgba(0.97, 0.9, 0.1, 1), Qt.rgba(0.6, 0.1, 0.5, 1), Qt.rgba(0.2, 0.2, 0.2, 1), Qt.rgba(0.9, 0.9, 0.9, 1)]
      colors.forEach(function(c) {
        dark.forEach(function(g) { verify(contrast(W.ink(c, g), g) >= 4.5, "tamna tema " + c) })
        light.forEach(function(g) { verify(contrast(W.ink(c, g), g) >= 4.5, "svijetla tema " + c) })
      })
      var fine = Qt.rgba(1, 0.8, 0.2, 1)
      compare(W.ink(fine, dark[0]).r, fine.r, "dovoljno svijetla ostaje kakva je")
      verify(lum(W.ink(Qt.rgba(0.05, 0.1, 0.5, 1), dark[0])) > lum(Qt.rgba(0.05, 0.1, 0.5, 1)), "na tamnom posvijetli")
      verify(lum(W.ink(Qt.rgba(0.97, 0.9, 0.1, 1), light[0])) < lum(Qt.rgba(0.97, 0.9, 0.1, 1)), "na svijetlom potamni")
    }
    function test_a_dark_blue_and_a_dark_red_are_light_on_black_and_keep_their_hue() {
      ;[Qt.rgba(0.1, 0.25, 0.82, 1), Qt.rgba(0.55, 0.0, 0.0, 1), Qt.rgba(0.0, 0.0, 0.3, 1)].forEach(function(c) {
        var out = W.ink(c, Qt.rgba(0, 0, 0, 1)), a = W.hsl(c), b = W.hsl(out)
        verify(contrast(out, Qt.rgba(0, 0, 0, 1)) >= 4.5, "crna pilula " + c + ": " + contrast(out, Qt.rgba(0, 0, 0, 1)))
        verify(b.l >= W.DARK_L - 0.001, "svijetao ton, ne gola granica: " + b.l)
        verify(Math.abs(a.h - b.h) < 0.01, "ista nijansa " + a.h + " / " + b.h)
      })
    }
    function test_a_ground_that_is_not_one_color_is_met_at_both_its_ends() {
      var c = Qt.rgba(0.1, 0.25, 0.82, 1), light = Qt.rgba(0.35, 0.2, 0.15, 1), black = Qt.rgba(0, 0, 0, 1)
      var out = W.ink(c, [light, black])
      verify(contrast(out, light) >= 4.5 && contrast(out, black) >= 4.5, "na oba kraja")
    }
    function test_the_ground_of_the_card_goes_from_the_color_of_the_cover_into_the_dark_and_the_words_read_on_it() {
      var bg = Qt.rgba(0.04, 0.05, 0.08, 1), text = Qt.rgba(0.95, 0.95, 0.93, 1)
      ;[orange, Qt.rgba(0.1, 0.25, 0.82, 1), Qt.rgba(0.97, 0.9, 0.1, 1), Qt.rgba(0.9, 0.2, 0.1, 1), Qt.rgba(0.2, 0.9, 0.6, 1)].forEach(function(c) {
        var w = W.wash(c, bg, text, 0.72)
        verify(contrast(text, w.from) >= 4.5, "naslov na lijevom rubu " + c + ": " + contrast(text, w.from))
        verify(contrast(Qt.rgba(0.72 * text.r + 0.28 * w.from.r, 0.72 * text.g + 0.28 * w.from.g, 0.72 * text.b + 0.28 * w.from.b, 1), w.from) >= 4.5, "izvođač na lijevom rubu " + c)
        verify(lum(w.to) < lum(w.mid) && lum(w.mid) < lum(w.from), "slijeva nadesno sve tamnije " + c)
        for (var t = 0; t <= 1.001; t += 0.1) verify(contrast(text, W.washAt(w, t)) >= 4.5, "svugdje se čita, t=" + t)
        compare(W.washAt(w, 0).r, w.from.r); compare(W.washAt(w, 1).b, w.to.b)
      })
      // the same hue as the cover: a red one stays red, it is not made grey
      var r = W.wash(Qt.rgba(0.9, 0.2, 0.1, 1), bg, text, 0.72)
      verify(W.hsl(r.from).s > 0.3 && Math.abs(W.hsl(r.from).h - W.hsl(Qt.rgba(0.9, 0.2, 0.1, 1)).h) < 0.02, "boja omota")
    }
  }

  // ---- the meter: which sound, and when it is measured
  TestCase {
    name: "Sound177"
    when: windowShown

    function cleanup() { Pipewire.nodes.values = [] }
    function make(over) {
      return soundComp.createObject(root, Object.assign({ player: player(), plays: true, allowed: true, viewers: 1 }, over || {}))
    }

    function test_the_stream_of_the_program_that_plays_is_measured_and_the_dashes_follow_it() {
      Pipewire.nodes.values = [stream("Google Chrome", 50), stream("Firefox", 60)]
      var s = make()
      wait(50)
      compare(s.meters.count, 1, "samo tok Chromea")
      compare(s.meters.objectAt(0).node.properties["application.name"], "Google Chrome")
      peaks(s, 0.3)
      wait(400)
      compare(s.levels[2], 1, "sredina je najnovija i najglasnija")
      peaks(s, 0)
      wait(400)
      verify(s.levels[2] < 1, "tišina spusti sredinu")
      s.destroy()
    }
    function test_the_sound_of_another_program_never_moves_the_dashes() {
      Pipewire.nodes.values = [stream("Firefox", 60), stream("Quickshell Peak Detect", 1000)]
      var s = make()
      wait(300)
      compare(s.meters.count, 0, "nema toka glazbe: nema mjerača")
      verify(!s.found)
      compare(s.levels, [0, 0, 0, 0, 0])
      s.destroy()
    }
    function test_two_different_programs_with_the_player_name_are_not_clear_so_nothing_is_measured() {
      Pipewire.nodes.values = [stream("Chromium", 50), stream("Chromium", 51)]
      var s = make({ player: player({ identity: "Chromium" }) })
      wait(50)
      compare(s.meters.count, 0)
      s.destroy()
    }
    function test_nothing_is_measured_unless_it_plays_it_is_seen_and_it_is_allowed() {
      Pipewire.nodes.values = [stream("Google Chrome", 50)]
      var s = make()
      wait(50)
      compare(s.meters.count, 1)
      s.plays = false; wait(30); compare(s.meters.count, 0, "pauza")
      s.plays = true; wait(30); compare(s.meters.count, 1)
      s.allowed = false; wait(30); compare(s.meters.count, 0, "zaključano, cijeli zaslon ili reduceMotion")
      s.allowed = true; wait(30); compare(s.meters.count, 1)
      s.viewers = 0; wait(30); compare(s.meters.count, 0, "nijedna crtica se ne vidi")
      s.destroy()
    }
    function test_after_the_pause_the_dashes_settle_and_the_clock_stops() {
      Pipewire.nodes.values = [stream("Google Chrome", 50)]
      var s = make()
      wait(50)
      peaks(s, 0.5)
      wait(400)
      verify(s.levels[2] > 0.5)
      s.plays = false
      wait(60)
      verify(s.fading, "spuštaju se")
      tryVerify(function() { return !s.fading }, 3000, "i smire se")
      compare(s.levels, [0, 0, 0, 0, 0])
      compare(s.history.length, 0)
      wait(200)
      compare(s.levels, [0, 0, 0, 0, 0], "sat ne radi pa se ništa ne miče")
      s.destroy()
    }
    function test_with_no_stream_found_no_clock_runs_and_it_starts_when_one_appears_and_stops_when_it_is_gone() {
      var s = make()
      var clock = s.sampler
      wait(150)
      compare(s.found, false)
      compare(clock.running, false, "nema toka: sat ne radi")
      compare(s.history.length, 0, "i ništa se ne računa")
      Pipewire.nodes.values = [stream("Google Chrome", 50)]
      tryCompare(clock, "running", true, 1000, "tok se pojavio: sat kreće")
      peaks(s, 0.3)
      wait(300)
      verify(s.levels[2] > 0.5)
      Pipewire.nodes.values = []
      tryCompare(clock, "running", false, 3000, "tok je nestao: crtice se slegnu i sat staje")
      compare(s.levels, [0, 0, 0, 0, 0])
      s.destroy()
    }
    function test_streams_are_followed_only_while_it_would_be_measured() {
      Pipewire.nodes.values = [stream("Google Chrome", 50)]
      var s = make({ allowed: false })
      wait(50)
      compare(s.candidates.length, 0, "zaključano, cijeli zaslon ili smanjeno kretanje: tokovi se ne prate")
      s.allowed = true
      tryCompare(s, "found", true, 1000)
      s.viewers = 0
      compare(s.candidates.length, 0, "nitko ne gleda crtice: tokovi se ne prate")
      s.viewers = 1
      tryCompare(s, "found", true, 1000, "gleda se opet: tok se nađe")
      s.destroy()
    }
    function test_a_sound_under_the_floor_is_still() {
      Pipewire.nodes.values = [stream("Google Chrome", 50)]
      var s = make()
      wait(50)
      peaks(s, 0.001)
      wait(300)
      compare(s.levels, [0, 0, 0, 0, 0])
      s.destroy()
    }
    function test_a_grey_cover_or_none_is_the_themes_color_a_colored_one_is_its_own() {
      var s = make()
      compare(s.hue, null, "bez omota")
      s.destroy()
      s = make({ player: player({ trackArtUrl: cover }) })
      s.quantizer.colors = [Qt.rgba(0.5, 0.5, 0.5, 1), Qt.rgba(0.02, 0.02, 0.02, 1), Qt.rgba(0.98, 0.98, 0.98, 1)]
      compare(s.hue, null, "siva slika")
      s.quantizer.colors = [Qt.rgba(0.5, 0.5, 0.5, 1), orange]
      verify(s.hue !== null && near(s.hue.r, orange.r))
      var dark = Qt.rgba(0, 0, 0, 1), light = Qt.rgba(0.96, 0.95, 0.92, 1)
      verify(contrast(s.toneOn(dark, Commons.Color.accent), dark) >= 3)
      verify(contrast(s.toneOn(light, Commons.Color.accent), light) >= 3)
      s.destroy()
      s = make({ player: player() })
      verify(contrast(s.toneOn(light, Commons.Color.accent), light) >= 3, "boja teme na svijetloj podlozi")
      s.destroy()
    }
    function test_a_dash_counts_as_seen_only_while_it_is_on_a_screen() {
      var s = make({ viewers: 0 })
      var w = waveComp.createObject(root, { sound: s, seen: false })
      compare(s.viewers, 0)
      w.seen = true; compare(s.viewers, 1)
      w.seen = false; compare(s.viewers, 0)
      w.seen = true
      w.destroy(); wait(10)
      compare(s.viewers, 0, "nestala crtica se ne broji")
      s.destroy()
    }
    function test_the_dashes_on_a_ground_are_seen_on_it_in_both_themes() {
      var s = make({ player: player({ trackArtUrl: cover }) })
      s.quantizer.colors = [orange]
      var w = waveComp.createObject(root, { sound: s })
      ;[Qt.rgba(0, 0, 0, 1), Qt.rgba(0.06, 0.07, 0.08, 1), Qt.rgba(0.96, 0.95, 0.92, 1)].forEach(function(g) {
        w.ground = g
        verify(contrast(w.tone, g) >= 4.5, "podloga " + g)
      })
      w.destroy(); s.destroy()
    }
  }

  // ---- the pill, with the real service and the real widget
  TestCase {
    name: "Pill177"
    when: windowShown

    function cleanup() { Pipewire.nodes.values = [] }
    function music(s) { s.demoMusic = player() }
    function mini(b) { return { on: b.musicOn, cover: find(b, "pillCover").some(function(c) { return c.visible }), dashes: find(b, "pillWave").some(function(c) { return c.visible }) } }

    function test_it_plays_and_nobody_works_the_cover_and_five_dashes() {
      var s = service(); music(s)
      var b = bar(s); wait(900)
      compare(mini(b), { on: true, cover: true, dashes: true })
      compare(find(b, "waveDash").length, 5, "pet crtica")
      b.destroy(); s.destroy()
    }
    function test_an_agent_a_question_an_error_a_pr_and_a_job_just_ended_each_keep_the_pill_as_it_was() {
      var cases = {
        agent: function(s) { s.active = [job(0)] },
        question: function(s) { setWait(s, [need("q1")]) },
        error: function(s) { setWait(s, [need("e1", "error")]) },
        pr: function(s) { s.prs = [{ url: "https://github.com/o/r/pull/1", repo: "r", text: "PR", kind: "pr" }] },
        ended: function(s) { s.nudge([{ key: "x", name: "Doktor", app: "orca", kind: "work", text: "gotovo", ms: 90000, since: Date.now() - 90000 }]) }
      }
      Object.keys(cases).forEach(function(k) {
        var s = service(); music(s)
        var b = bar(s); wait(500)
        compare(mini(b).on, true, k + ": prije")
        cases[k](s)
        wait(500)
        compare(mini(b), { on: false, cover: false, dashes: false }, k + ": pilula kao prije, bez glazbe")
        b.destroy(); s.destroy()
      })
    }
    function test_when_the_work_is_over_the_music_comes_back() {
      var s = service(); music(s)
      var b = bar(s); wait(500)
      s.active = [job(0)]; wait(400)
      compare(b.musicOn, false)
      s.active = []; wait(400)
      compare(b.musicOn, true)
      b.destroy(); s.destroy()
    }
    // What the face said must be gone when the work is over, also while the cover keeps the place open (the width then never falls to 0).
    function said(b) { var f = findByName(b, "pillFace"); return !!f && !!f.line && f.line.icon !== "" }
    function test_when_the_work_is_over_nothing_of_it_is_left_over_the_cover() {
      var ends = {
        agent: [function(s) { s.active = [job(0)] }, function(s) { s.active = [] }],
        question: [function(s) { setWait(s, [need("q1")]) }, function(s) { setWait(s, []) }],
        pr: [function(s) { s.prs = [{ url: "https://github.com/o/r/pull/1", repo: "r", text: "PR", kind: "pr" }] }, function(s) { s.prs = [] }]
      }
      Object.keys(ends).forEach(function(k) {
        var s = service(); music(s)
        var b = bar(s); wait(500)
        ends[k][0](s); wait(600)
        compare(said(b), true, k + ": dok radi, lice govori")
        ends[k][1](s); wait(1500)
        compare(said(b), false, k + ": kad završi, od lica nije ostalo ništa")
        compare(b.musicOn, true, k + ": glazba se vraća")
        compare(mini(b).cover, true, k + ": omot je tu")
        b.destroy(); s.destroy()
      })
    }
    function test_the_face_that_just_ended_the_work_leaves_the_cover_too() {
      var s = service(); music(s)
      var b = bar(s); wait(500)
      s.nudge([{ key: "x", name: "Doktor", app: "orca", kind: "work", text: "gotovo", ms: 90000, since: Date.now() - 90000 }]); wait(600)
      compare(said(b), true, "tek završen posao govori")
      s.ended = null; wait(1500)
      compare(said(b), false, "kad prođe, ništa ne ostaje preko omota")
      b.destroy(); s.destroy()
    }
    function test_a_pause_leaves_the_pill_for_two_seconds_and_a_new_song_does_not_shrink_it() {
      var s = service(), p = player(); s.demoMusic = p
      var b = bar(s); wait(500)
      compare(b.musicOn, true)
      p.isPlaying = false
      wait(1500)
      compare(b.musicOn, true, "i 1,5 s poslije pauze")
      wait(1000)
      compare(b.musicOn, false, "nakon 2 s je opet samo sat")
      p.isPlaying = true; wait(100)
      compare(b.musicOn, true)
      // between two songs: it ends and the next one begins within a second
      p.isPlaying = false; wait(600)
      s.demoMusic = player({ trackTitle: "Druga pjesma" }); wait(1800)
      compare(b.musicOn, true, "pilula se nije skupila između dvije pjesme")
      b.destroy(); s.destroy()
    }
    function test_the_meter_runs_only_while_a_dash_is_on_the_screen() {
      Pipewire.nodes.values = [stream("Google Chrome", 50)]
      var s = service(); music(s)
      var b = bar(s); wait(900)
      compare(s.sound.meters.count, 1, "svira i crtice se vide")
      s.active = [job(0)]; wait(400)
      compare(s.sound.meters.count, 0, "radi agent: crtice nema pa ni mjerenja")
      s.active = []; wait(400)
      compare(s.sound.meters.count, 1)
      s.demoMusic.isPlaying = false; wait(300)
      compare(s.sound.meters.count, 0, "pauza")
      s.demoMusic.isPlaying = true; wait(300)
      compare(s.sound.meters.count, 1)
      b.destroy(); wait(100)
      compare(s.sound.meters.count, 0, "nijedna crtica se ne vidi")
      s.destroy()
    }
    function test_a_locked_screen_a_full_screen_and_reduced_motion_measure_nothing() {
      Pipewire.nodes.values = [stream("Google Chrome", 50)]
      var s = service(); music(s)
      var b = bar(s); wait(900)
      compare(s.sound.meters.count, 1)
      s.shell = { sessionLocked: true }; wait(100)
      compare(s.sound.meters.count, 0, "zaključan zaslon")
      s.shell = { sessionLocked: false }; wait(100)
      compare(s.sound.meters.count, 1)
      var mon = Hyprland.focusedMonitor, tops = Hyprland.toplevels
      Hyprland.toplevels = { values: [{ workspace: { id: 7 }, lastIpcObject: { fullscreen: 2 } }] }
      Hyprland.focusedMonitor = { name: "DP-1", activeWorkspace: { id: 7, hasFullscreen: true } }
      wait(100)
      compare(s.sound.meters.count, 0, "cijeli zaslon")
      Hyprland.focusedMonitor = mon; Hyprland.toplevels = tops; wait(100)
      compare(s.sound.meters.count, 1)
      Style.reduceMotion = true; wait(100)
      compare(s.sound.meters.count, 0, "smanjeno kretanje")
      Style.reduceMotion = false
      b.destroy(); s.destroy()
    }
  }

  // ---- the card of the music in the big overview
  TestCase {
    name: "Card177"
    when: windowShown

    function cleanup() { Pipewire.nodes.values = [] }
    function withSound(p, over) {
      var snd = soundComp.createObject(root, Object.assign({ player: p, plays: true, allowed: true }, over || {}))
      return snd
    }
    function row(view) { return cards(view) }
    function musicCard(view) { return cards(view)[0] }

    function test_alone_it_is_the_whole_width_beside_others_it_is_300_with_three_at_most_a_third() {
      var s = setup({ music: player() }, [])
      wait(250)
      var c = cards(s.view)
      compare(c.length, 1)
      verify(near(c[0].width, s.view.width - 20, 0.5), "sama: cijela širina (1.91.0): " + c[0].width)
      compare(c[0].height, 86)
      gone(s)
      s = setup({ music: player() }, work(1)); wait(250)
      c = cards(s.view)
      compare(c.length, 2)
      verify(near(c[0].width, 300, 0.5), "uz jednu: 300 px")
      verify(near(c[1].width, 610, 0.5), "druga dobije ostatak")
      verify(near(c[0].x + c[0].width + 10, c[1].x), "razmak 10")
      gone(s)
      s = setup({ music: player() }, work(2)); wait(250)
      c = cards(s.view)
      compare(c.length, 3)
      c.forEach(function(k) { verify(near(k.width, 300, 0.5), "uz dvije: svaka 300, najviše trećina: " + k.width) })
      gone(s)
    }
    function test_with_more_than_three_the_plus_is_beside_them_and_the_music_is_no_wider_than_300() {
      var s = setup({ music: player() }, work(3)); wait(250)
      var c = cards(s.view), more = findByName(s.view, "actMore")
      compare(c.length, 3)
      verify(more.visible, "+N")
      verify(near(c[0].width, (940 - 40 - 62) / 3, 0.5), "uz + je jednaka ostalima, manja od 300: " + c[0].width)
      verify(near(c[1].width, c[0].width, 0.5) && near(c[2].width, c[0].width, 0.5))
      verify(near(c[2].x + c[2].width + 10, more.x), "kartice i + stanu u red")
      verify(near(more.x + more.width, 930, 0.5), "+ završava na desnom rubu")
      gone(s)
    }
    function test_the_row_is_64_without_the_music_and_100_with_it_and_the_overview_grows_by_the_difference() {
      var s0 = setup({}, work(1)); wait(250)
      compare(cards(s0.view)[0].height, 64)
      var h0 = s0.view.implicitHeight
      var s1 = setup({ music: player() }, work(1)); wait(250)
      compare(musicCard(s1.view).height, 100)
      compare(cards(s1.view)[1].height, 100, "i druga kartica u redu je 100")
      compare(s1.view.implicitHeight, h0 + 36)
      gone(s0); gone(s1)
    }
    function test_cover_on_the_left_words_and_dashes_above_three_buttons_in_the_middle_in_a_row_of_their_own() {
      var s = setup({ music: player(), sound: withSound(null) }, work(1)); wait(250)
      var c = musicCard(s.view)
      var icon = findByName(c, "cardIcon"), title = findByName(c, "cardTitle"), wave = findByName(c, "cardWave"), keys = findByName(c, "cardKeys")
      verify(wave.visible && keys.visible)
      var iy = icon.mapToItem(c, 0, 0), ky = keys.mapToItem(c, 0, 0), wy = wave.mapToItem(c, 0, 0), ty = title.mapToItem(c, 0, 0)
      verify(iy.y + icon.height <= ky.y, "omot je iznad gumba")
      verify(wy.y + wave.height <= ky.y, "crtice su iznad gumba")
      verify(near(ky.x + keys.width / 2, c.width / 2, 1), "gumbi su u sredini")
      verify(ky.x >= 0 && ky.x + keys.width <= c.width, "gumbi ne izlaze")
      verify(ty.x + title.width <= wy.x, "naslov ne ide pod crtice")
      verify(wy.x + wave.width <= c.width, "crtice stanu")
      ;["cardPrev", "cardPlay", "cardNext"].forEach(function(n) {
        var k = findByName(c, n), p = k.mapToItem(c, 0, 0)
        verify(k.visible && p.y >= 64 - 1 && p.y + k.height <= c.height, n + " je u svom redu")
      })
      gone(s)
    }
    function test_a_long_title_does_not_go_under_the_dashes_or_over_the_buttons() {
      var p = player({ trackTitle: "Vrlo dugačak naziv pjesme koji se nikako ne bi smio uvući pod crtice na kartici glazbe, dugo dugo dugo", trackArtist: "Izvođač s jednako dugim imenom" })
      var s = setup({ music: p }, work(1)); wait(250)
      var c = musicCard(s.view), title = findByName(c, "cardTitle"), wave = findByName(c, "cardWave"), keys = findByName(c, "cardKeys")
      var ty = title.mapToItem(c, 0, 0), wy = wave.mapToItem(c, 0, 0), ky = keys.mapToItem(c, 0, 0)
      verify(ty.x + title.width <= wy.x, "desni rub naslova je lijevo od crtica")
      verify(ty.y + title.height <= ky.y, "naslov završava iznad gumba: " + (ty.y + title.height) + " / " + ky.y)
      verify(ty.y >= 0)
      compare(title.lineCount <= 2, true)
      gone(s)
    }
    function test_the_ground_has_the_color_of_the_cover_and_no_cover_or_a_grey_one_gives_the_themes() {
      var p = player({ trackArtUrl: cover })
      var snd = withSound(p)
      snd.quantizer.colors = [orange]
      var s = setup({ music: p, sound: snd }, work(1)); wait(250)
      var c = musicCard(s.view)
      var g = findByName(c, "cardGradient"), wash = findByName(c, "cardWash"), pg = Commons.Color.popups
      verify(g.visible, "prijelaz boje omota")
      verify(!wash.visible && String(wash.source) === "", "nema slike od 3 x 2 točke")
      var stops = g.gradient.stops
      compare(stops.length, 3)
      compare(g.gradient.orientation, Gradient.Horizontal)
      verify(lum(stops[2].color) < lum(stops[1].color) && lum(stops[1].color) < lum(stops[0].color), "slijeva nadesno u tamno")
      verify(W.hsl(stops[0].color).s > 0.3 && Math.abs(W.hsl(stops[0].color).h - W.hsl(orange).h) < 0.02, "lijevo je boja omota")
      var title = findByName(c, "cardTitle"), datum = findByName(c, "cardDatum")
      stops.forEach(function(st, i) {
        verify(contrast(title.color, st.color) >= 4.5, "naslov, stop " + i + ": " + contrast(title.color, st.color))
        var a = datum.color.a, f = Qt.rgba(a * datum.color.r + (1 - a) * st.color.r, a * datum.color.g + (1 - a) * st.color.g, a * datum.color.b + (1 - a) * st.color.b, 1)
        verify(contrast(f, st.color) >= 4.5, "izvođač, stop " + i + ": " + contrast(f, st.color))
      })
      // the dashes are clear on the lightest of what is under them
      var wv = findByName(c, "cardWave")
      ;[0, 1].forEach(function(e) { var at = W.washAt(c.wash, (wv.x + e * wv.width) / c.width); verify(contrast(wv.tone, at) >= 4.5, "crtice na podlozi " + e + ": " + contrast(wv.tone, at)) })
      gone(s)
      // grey cover: the theme's accent as before
      var p2 = player({ trackArtUrl: cover }), snd2 = withSound(p2)
      snd2.quantizer.colors = [Qt.rgba(0.5, 0.5, 0.5, 1)]
      s = setup({ music: p2, sound: snd2 }, work(1)); wait(250)
      c = musicCard(s.view)
      var acc = Commons.Color.accent
      verify(!findByName(c, "cardGradient").visible, "siva slika: bez prijelaza")
      verify(near(c.color.r, acc.r) && near(c.color.g, acc.g) && near(c.color.b, acc.b), "siva slika: boja teme")
      verify(near(c.color.a, 0.1))
      gone(s)
      // no cover at all
      s = setup({ music: player(), sound: withSound(player()) }, work(1)); wait(250)
      c = musicCard(s.view)
      verify(near(c.color.r, acc.r) && near(c.color.g, acc.g) && near(c.color.b, acc.b), "bez omota: boja teme")
      verify(near(c.color.a, 0.2))
      gone(s)
    }
    function test_alone_it_is_one_row_with_the_cover_the_words_the_buttons_and_a_long_wave() {
      var s = setup({ music: player(), sound: withSound(player()) }, []); wait(250)
      var c = musicCard(s.view)
      var icon = findByName(c, "cardIcon"), title = findByName(c, "cardTitle"), keys = findByName(c, "cardKeys"), wave = findByName(c, "cardLongWave")
      verify(wave.visible && keys.visible && !findByName(c, "cardWave").visible, "duga crta umjesto pet crtica")
      compare(icon.width, 66)
      var ty = title.mapToItem(c, 0, 0), ky = keys.mapToItem(c, 0, 0), wy = wave.mapToItem(c, 0, 0)
      verify(ty.x + title.width <= ky.x, "naslov ne ide pod gumbe")
      verify(ky.x + keys.width < wy.x, "gumbi su prije crte")
      verify(wy.x + wave.width <= c.width, "crta stane")
      verify(near(ky.y + keys.height / 2, c.height / 2, 1), "gumbi su u istom redu")
      verify(findByName(c, "cardPlayDisc").visible, "krug iza gumba za pokretanje")
      compare(find(wave, "waveDash").length, 50)
      gone(s)
      s = setup({ music: player() }, work(1)); wait(250)
      c = musicCard(s.view)
      verify(!findByName(c, "cardLongWave").visible && !findByName(c, "cardPlayDisc").visible, "uz druge je kartica kakva je bila")
      gone(s)
    }
    function test_the_long_wave_is_the_last_samples_with_the_newest_on_the_right() {
      compare(W.trail([], 4), [0, 0, 0, 0])
      compare(W.trail([0.5, 1], 4), [0, 0, 0.5, 1])
      compare(W.trail([1, 0.5, 0.25, 0.5, 1], 4), [0.5, 0.25, 0.5, 1])
      compare(W.trail([0.001, 0.002], 2), [0, 0])
    }
    function test_the_dashes_of_the_card_count_as_seen_only_while_the_overview_is_open() {
      var snd = withSound(player())
      var s = setup({ music: player(), sound: snd }, work(1)); wait(250)
      compare(snd.viewers, 1)
      gone(s); wait(50)
      compare(snd.viewers, 0)
      // no card of the music: nobody counts
      s = setup({ sound: snd }, work(1)); wait(250)
      compare(snd.viewers, 0)
      gone(s)
    }
    function test_a_player_that_ended_has_no_buttons_and_the_other_cards_stay_as_they_were() {
      var s = setup({}, work(2)); wait(250)
      var c = cards(s.view)
      compare(c.length, 2)
      compare(c[0].height, 64)
      verify(!findByName(c[0], "cardWave").visible, "agentova kartica nema crtica")
      verify(!findByName(c[0], "cardKeys").visible, "ni gumba glazbe")
      gone(s)
    }
  }
}
