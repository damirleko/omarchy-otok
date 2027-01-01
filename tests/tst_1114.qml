import QtQuick
import QtTest
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "../src"
import "../src/theme"
import "izvor.js" as Izvor

// 1.114.0: a bigger pill with bigger signs, and no rings. Real Service and BarWidget, on bars of 34, 28 and 26.
Item {
  id: root
  width: 1920
  height: 900

  property var fakeBar: null
  property real tall: 34

  function read(f) { var x = new XMLHttpRequest(); x.open("GET", Qt.resolvedUrl("../src/" + f), false); x.send(); return x.responseText }
  function service() {
    var s = Qt.createQmlObject(Izvor.strict(read("Service.qml"), "Service.qml").replace("Island { otok: root }", "Item {}").text, root, Qt.resolvedUrl("../src/Service.qml"))
    s.demo = true
    return s
  }
  function bar(svc) {
    fakeBar = { shell: { serviceFor: function() { return svc } } }
    var src = Izvor.strict(read("BarWidget.qml"), "BarWidget.qml").replace("import qs.Ui\n", "").replace("BarWidget {", "Item { property var bar: root.fakeBar; property bool vertical: false; property real barSize: root.tall; property string moduleName2")
      .replace("property string moduleName2\n", "\n").replace('moduleName: "damir.otok"', "")
      .replace(/readonly property string screenName:.*$/m, 'readonly property string screenName: "DP-1"').replace("id: root", "id: bw").replace(/\broot\./g, "bw.").replace(/target: root\b/g, "target: bw").replace(/bw\.fakeBar/g, "root.fakeBar").replace(/bw\.tall/g, "root.tall")
      .replace(/(add|remove)Mini\(root\)/g, "$1Mini(bw)").replace(/: root\b(?!\.)/g, ": bw").text
    return Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/BarWidget.qml"))
  }
  function all(item, name, out) {
    out = out || []
    if (!item) return out
    if (item.objectName === name) out.push(item)
    var k = item.children || []
    for (var i = 0; i < k.length; i++) all(k[i], name, out)
    return out
  }
  function need(key, over) { return Object.assign({ key: key, kind: "need", app: "claude", name: "Claude", avatar: "", text: key, where: key, ask: "Što s " + key + "?", to: "ask:" + key, options: ["A", "B"], notes: ["", ""], best: -1, said: "", since: Date.now(), pids: [] }, over || {}) }
  function job(key, app, since) { return { key: key, app: app, name: app, avatar: "", text: key, said: "", since: Date.now() - (since || 1000), ms: 120000, pids: [] } }

  TestCase {
    name: "Pilula1114"
    when: windowShown
    property var s: null
    property var b: null

    function init() { Style.reduceMotion = true }
    function cleanup() { if (b) b.destroy(); if (s) s.destroy(); b = s = null; Style.reduceMotion = false; wait(10) }
    function start(height) {
      root.tall = height
      s = root.service()
      b = root.bar(s)
      wait(50)
    }
    function part(name) { var f = root.all(b, name).filter(function(i) { return i.visible && i.width > 0 }); return f.length ? f[f.length - 1] : null }
    function face() { tryVerify(function() { return !!part("pillMini") }); return part("pillMini") }
    function pill() { return root.all(b, "barPill")[0] }

    function test_sizes_come_from_the_bar_data() {
      return [{ tag: "34", bar: 34, pill: 30, sign: 22 }, { tag: "28", bar: 28, pill: 24, sign: 18 }, { tag: "26", bar: 26, pill: 22, sign: 16 }]
    }
    function test_sizes_come_from_the_bar(d) {
      start(d.bar)
      s.active = [root.job("a", "claude"), root.job("b", "amp", 2000)]
      var lead = face()
      tryVerify(function() { return !!part("pillSecond") })
      compare(pill().height, d.pill, "pilula")
      compare(pill().y, (d.bar - d.pill) / 2, "u sredini trake")
      compare(pill().radius, d.pill / 2)
      ;[lead, part("pillSecond")].forEach(function(f) {
        compare(f.height, d.sign, "znak")
        compare(f.border.width, 0, "bez prstena")
        verify(Qt.colorEqual(f.color, "transparent"))
        var top = f.mapToItem(pill(), 0, 0).y
        compare(top, (d.pill - d.sign) / 2, "u sredini pilule")
      })
      // Claude's star: straight arms 2 px on whole pixels, as long as the sign
      var claude = lead.sign === "claude" ? lead : part("pillSecond")
      var spokes = root.all(claude, "claudeSpoke")
      compare(spokes.length, 4)
      compare(spokes[0].width, 2)
      compare(spokes[0].height, d.sign)
      compare(spokes[0].x, d.sign / 2 - 1)
      verify(spokes[1].width > 2, "kosi deblji")
      var word = claude === lead ? part("pillSecond") : lead
      verify(word.width >= 28 * d.sign / 22 - 1, "amp")
      var rhythm = part("pillRhythm")
      verify(rhythm.height <= d.pill, "ritam stane u pilulu")
    }

    // Without a ring the state is told by the rhythm for the first agent and by a dot for the second.
    function test_every_state_still_shows_data() {
      return [{ tag: "34", bar: 34 }, { tag: "26", bar: 26 }]
    }
    function test_every_state_still_shows(d) {
      start(d.bar)
      function first(kind, tone) {
        face()
        tryVerify(function() { return b.face.rhythm === kind }, 2000, kind)
        var r = part("pillRhythm")
        verify(!!r, "ritam se vidi: " + kind)
        verify(Qt.colorEqual(r.tint, tone), kind + ": " + r.tint + " / " + tone)
      }
      function second(tone) {
        tryVerify(function() { return !!part("stateDot") })
        var dot = part("stateDot")
        compare(dot.width, 8)  // 6 of the state and a black rim of 1
        compare(dot.border.width, 1)
        verify(Qt.colorEqual(dot.color, tone), "točka " + dot.color + " / " + tone)
        var f = part("pillSecond"), p = dot.mapToItem(f, 0, 0)
        verify(p.x + dot.width > f.width && p.y + dot.height > f.height, "dolje desno")
        verify(dot.mapToItem(b, 0, dot.height).y <= b.barSize, "nije odrezana")
      }
      s.active = [root.job("a", "claude"), root.job("c", "amp")]
      first("work", Theme.accent)
      second(Theme.accent)
      s.active = [root.job("a", "claude", s.longMs + 120000), root.job("c", "amp", s.longMs + 130000)]
      first("work", Theme.warning)
      second(Theme.warning)
      s.active = [root.job("c", "amp")]
      s.rawWait = [root.need("q")]; s.applyWait()
      first("ask", s.attention)
      second(Theme.accent)
      s.rawWait = [root.need("e", { kind: "error" })]; s.applyWait()
      first("error", Theme.urgent)
      s.rawWait = []; s.applyWait()
      s.active = [root.job("a", "claude")]
      tryVerify(function() { return !part("stateDot") })
    }

    // A long run of tests: the rhythm is the green ring of the tests, so the first agent keeps its yellow as a dot. Nowhere else.
    function test_the_first_agent_has_a_dot_only_when_the_rhythm_says_another_color_data() {
      return [{ tag: "34", bar: 34 }, { tag: "26", bar: 26 }]
    }
    function test_the_first_agent_has_a_dot_only_when_the_rhythm_says_another_color(d) {
      start(d.bar)
      function dot() { return root.all(face(), "stateDot")[0] }
      function none(kind) {
        tryVerify(function() { return b.face.rhythm === kind }, 2000, kind)
        tryVerify(function() { return !dot().visible }, 2000, "bez točke: " + kind)
      }
      function running(since) { return Object.assign(root.job("a", "claude", since), { testing: { since: Date.now() - 1000, expect: 0 } }) }
      s.active = [root.job("a", "claude")]
      none("work")
      s.active = [root.job("a", "claude", s.longMs + 120000)]
      none("work")
      s.active = [running(s.longMs + 120000)]
      tryVerify(function() { return b.face.rhythm === "test" }, 2000)
      tryVerify(function() { return dot().visible }, 2000, "točka uz duge testove")
      tryVerify(function() { return Qt.colorEqual(dot().color, Theme.warning) }, 2000, "žuta: " + dot().color)
      verify(Qt.colorEqual(part("pillRhythm").tint, Theme.green))
      // A short run keeps the blue of the work: it says nothing new.
      s.active = [running(1000)]
      none("test")
      s.active = []
      s.rawWait = [root.need("q")]; s.applyWait()
      none("ask")
      s.rawWait = [root.need("e", { kind: "error" })]; s.applyWait()
      none("error")
      s.rawWait = []; s.applyWait()
      s.nudge([root.job("z", "claude")])
      none("done")
    }

    // One width for every rhythm, so that the clock does not step aside when work turns into a question or tests.
    function test_the_rhythm_is_as_wide_whatever_it_says_data() { return [{ tag: "34", bar: 34, wide: 22 }, { tag: "28", bar: 28, wide: 18 }, { tag: "26", bar: 26, wide: 18 }] }
    function test_the_rhythm_is_as_wide_whatever_it_says(d) {
      var r = Qt.createQmlObject('import QtQuick; import "../src/"; Rhythm { live: false; property PillSize p: PillSize { bar: ' + d.bar + ' } k: p.k }', root, "r.qml")
      ;["work", "ask", "test", "error", "done"].forEach(function(kind) { r.kind = kind; compare(r.width, d.wide, kind) })
      r.destroy()
    }

    // The dot on the light capsule is dark enough to be seen (3 : 1), on the dark one it keeps its color.
    function test_the_dot_is_seen_on_both_themes() {
      var was = Commons.Color.background
      function contrast(a, b) { var x = Theme.luminance(a) + 0.05, y = Theme.luminance(b) + 0.05; return Math.max(x, y) / Math.min(x, y) }
      var make = 'import QtQuick; import "../src/"; MiniFace { property PillSize p: PillSize { bar: 34 } fit: p; compact: true; cut: "%1"; d: ({ sign: "claude", tone: "%2" }) }'
      var tones = ["#e5a50a", "#3584e4", "#ff5a1f", "#e01b24"]
      Commons.Color.background = "#fffcf0"
      tones.forEach(function(tone) {
        var f = Qt.createQmlObject(make.arg("#fffcf0").arg(tone), root, "l.qml")
        var c = root.all(f, "stateDot")[0].color
        verify(contrast(c, Qt.color("#fffcf0")) >= 3, tone + " na svijetloj: " + contrast(c, Qt.color("#fffcf0")).toFixed(2))
        f.destroy()
      })
      Commons.Color.background = "#08090a"
      tones.forEach(function(tone) {
        var f = Qt.createQmlObject(make.arg("#000000").arg(tone), root, "d.qml")
        verify(Qt.colorEqual(root.all(f, "stateDot")[0].color, tone), "tamna ista: " + tone)
        f.destroy()
      })
      Commons.Color.background = was
    }

    // A worker's own mark moves to the lower left in the pill: the dot of the state has the lower right.
    function test_the_dot_does_not_cover_the_mark_of_a_worker() {
      var make = 'import QtQuick; import "../src/"; MiniFace { %1 compact: true; cut: "#000000"; d: ({ avatar: "Doktor", worker: true, tone: "#ff5a1f" }) }'
      var inPill = Qt.createQmlObject(make.arg("property PillSize p: PillSize { bar: 34 } fit: p;"), root, "p.qml"), outside = Qt.createQmlObject(make.arg(""), root, "o.qml")
      var a = root.all(inPill, "workerMark")[0], b = root.all(outside, "workerMark")[0], dot = root.all(inPill, "stateDot")[0]
      var at = a.mapToItem(inPill, 0, 0)
      compare(at.x, 1, "dolje lijevo")
      verify(at.x + a.width <= dot.mapToItem(inPill, 0, 0).x, "točka ga ne prekriva")
      compare(b.x + b.width, b.parent.width - 1, "izvan pilule dolje desno")
      inPill.destroy(); outside.destroy()
    }

    // The cover and the dashes of the music grow with the pill and stay inside it.
    function test_the_music_stays_within_the_pill_data() { return [{ tag: "34", bar: 34, sign: 22 }, { tag: "26", bar: 26, sign: 16 }] }
    function test_the_music_stays_within_the_pill(d) {
      var make = 'import QtQuick; import "../src/"; %1 { live: false; music: true; fit: PillSize { bar: ' + d.bar + ' } }'
      var face = Qt.createQmlObject(make.arg("PillFace"), root, "f.qml"), end = Qt.createQmlObject(make.arg("PillEnd"), root, "e.qml")
      var cover = root.all(face, "pillCover")[0], wave = root.all(end, "pillWave")[0]
      compare(cover.height, d.sign)
      compare(face.implicitWidth, d.sign + 14)
      verify(wave.most <= d.sign && wave.implicitHeight <= end.implicitHeight, "crtice stanu: " + wave.most)
      face.destroy(); end.destroy()
    }

    // The face of the drops and the island is the same as before.
    function test_the_face_outside_the_pill_is_as_before() {
      var f = Qt.createQmlObject('import QtQuick; import "../src/"; MiniFace { cut: "#000000"; d: ({ sign: "claude", tone: "#ff5a1f" }) }', root, "c.qml")
      compare(f.width, 20)
      compare(f.height, 20)
      compare(f.border.width, 1)
      compare(root.all(f, "claudeSpoke")[1].width, 2)
      compare(root.all(f, "claudeSpoke")[1].height, 14)
      f.destroy()
    }
  }
}
