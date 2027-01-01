pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Doing.js" as D
import "Lines.js" as L
import "Running.js" as R

// The look "Orbite" of the card the mouse on the small island opens (1.125.0), with the same interface as Lines.qml: the first
// job of `model` (Running.js) is the sun in the middle, the others and the pull requests stand on ellipses round it and the
// song is a ring of ticks. `picked` is the id of the job or the key of the pull request the mouse is on, `open` the one clicked.
// Nothing that can be clicked ever goes round: the planets stand, only sparks, helpers and glows move, while `live`. Canvases
// are painted once and again only when what they show changes.
Item {
  id: box
  objectName: "runLines"
  required property var otok
  required property var model
  property bool live: false  // on screen
  property string picked: ""
  signal open(string key)
  signal hold(string key)  // hold it by the clock, or let it go
  signal shifted()  // something is not where it was: a click meant for what was there is not for it

  readonly property bool moving: live && !Style.reduceMotion && model.items.length > 0
  property real phase: 0
  // 30 steps a second, as Lines.qml.
  Timer { interval: 33; repeat: true; running: box.moving; onTriggered: box.phase = (box.phase + interval / 3600) % 1 }
  function wave(turns, at) { return Math.sin((phase * turns + at) * 2 * Math.PI) }

  width: parent ? parent.width : 0
  height: Style.space(300)  // always: whatever comes or goes, nothing under the drawing moves

  readonly property real side: Style.space(16)
  readonly property real u: width / Style.space(540)  // the drawing is made for 540 and pressed together under a question
  readonly property real cx: width / 2
  readonly property real cy: Style.space(124)
  readonly property real squash: 0.56  // of an orbit: how flat the ellipse is
  // Where the planets stand, from the sun: left, upper right, lower right.
  readonly property var seats: [[-172, -22], [170, -50], [158, 72]].map(function(s) { return { x: s[0] * box.u, y: Style.space(s[1]) } })
  readonly property real labelWidth: Math.min(Style.space(104), width * 0.24)
  // The words under the sun end before the lower planet, whether one is there or not, so they never wrap anew.
  readonly property real blockWidth: Math.max(0, Math.min(Style.space(220), 2 * (seats[2].x - labelWidth / 2) - Style.space(8)))
  readonly property real blockY: cy + Style.space(62)

  // Who is the sun and who sits where; a planet keeps its seat and its color while it lives.
  property string sunId: ""
  property var seatOf: ({})
  property var slots: ({})
  function arrange(before, items) {
    var out = {}, taken = []
    var rest = items.slice(1)
    rest.forEach(function(i) { var s = before[i.id]; if (s !== undefined && !taken[s]) { out[i.id] = s; taken[s] = true } })
    rest.forEach(function(i) {
      if (out[i.id] !== undefined) return
      var s = 0
      while (taken[s]) s++
      out[i.id] = s
      taken[s] = true
    })
    return out
  }
  function place() {
    var items = model.items
    seatOf = arrange(seatOf, items)
    slots = L.paint(slots, items)
    sunId = items.length ? items[0].id : ""
    keyed.source = items  // last: a new item is made knowing its place
  }
  onModelChanged: place()
  Component.onCompleted: place()
  readonly property var colors: [Theme.accent, Theme.done, Theme.violet, Theme.write].map(function(c) { return otok.ink(c) })
  function checkColor(check) { return otok.ink(check === "fail" ? Theme.urgent : check === "ok" ? Theme.green : Theme.write) }
  function colorOf(it) { return it.job ? colors[slots[it.id] || 0] : checkColor(it.pr.check) }
  function checks(pr) { return pr.check === "fail" ? "palo" : pr.total > 0 ? pr.done + "/" + pr.total : "" }
  function checkWords(pr) { return pr.check === "fail" ? "provjere pale" : pr.total > 0 ? "provjere " + pr.done + "/" + pr.total : "provjere traju" }
  function prWords(pr) { return ["PR #" + pr.number, checks(pr)].filter(Boolean).join(" · ") }
  function lasted(since) { return since > 0 ? otok.duration(Math.max(60000, otok.now - since)) : "" }
  function testWords(it) {
    if (!it.testing) return ""
    var percent = R.testPercent(it.testing, otok.now)
    return "testovi" + (percent === null ? "" : " " + percent + " %")
  }

  function find(key) {
    return model.items.find(function(i) { return i.id === key || !!i.pr && i.pr.key === key }) || null
  }
  // As in Lines.qml: what is under the mouse is picked at once, its details open when the mouse rests there, and once open
  // follow it to the next one. Leaving counts a moment later.
  property var pickedNode: null  // the item that set `picked`
  property point last: Qt.point(0, 0)  // where the mouse was
  property bool told: false  // the mouse has rested: the details are open
  onPickedChanged: if (picked === "") { rest.stop(); told = false } else stirred()
  function stirred() { if (!told && picked !== "") rest.restart() }
  Timer { id: rest; interval: 300; onTriggered: box.told = true }
  function holds(node, key) {
    if (key !== "") { letGo.stop(); pickedNode = node; picked = key }
    else if (pickedNode === node) letGo.restart()
  }
  function drop(node) { if (pickedNode === node) { pickedNode = null; picked = "" } }
  Timer { id: letGo; interval: 150; onTriggered: { box.pickedNode = null; box.picked = "" } }
  readonly property var shown: told && picked !== "" ? find(picked) : null

  // The sky: a few stars, and the orbits with the trail behind each planet.
  readonly property var planets: model.items.slice(1).map(function(i) {
    var seat = box.seats[box.seatOf[i.id] || 0]
    var x = seat.x, y = seat.y / box.squash
    return { r: Math.hypot(x, y), angle: Math.atan2(y, x), tone: String(box.colorOf(i)) }
  })
  Canvas {
    id: sky
    objectName: "runSky"
    anchors.fill: parent
    opacity: box.picked === "" ? 1 : 0.4
    readonly property color ink: Theme.fg(1)
    readonly property string look: JSON.stringify(box.planets) + box.cx + ink
    onLookChanged: requestPaint()
    onPaint: {
      var c = getContext("2d"), turn = 2 * Math.PI
      c.reset()
      for (var i = 0; i < 60; i++) {
        c.fillStyle = Util.alpha(ink, 0.1 + 0.03 * (i % 7))
        c.beginPath()
        c.arc(box.side + (i * 97 + 31) % Math.max(1, width - 2 * box.side), box.side + (i * 53 + 17) % (height - 2 * box.side), i % 9 ? 0.8 : 1.4, 0, turn)
        c.fill()
      }
      c.translate(box.cx, box.cy)
      c.scale(1, box.squash)
      c.lineCap = "round"
      var ring = function(r, from, to, wide, style) { c.strokeStyle = style; c.lineWidth = wide; c.beginPath(); c.arc(0, 0, r, from, to); c.stroke() }
      if (!box.planets.length) for (var k = 0; k < 3; k++) ring((105 + k * 55) * box.u, 0, turn, 1, Util.alpha(ink, 0.08))
      box.planets.forEach(function(p) {
        ring(p.r, 0, turn, 1, Util.alpha(ink, 0.11))
        var tone = Qt.color(p.tone)
        for (var j = 0; j < 22; j++) ring(p.r, p.angle - 0.03 * (j + 1), p.angle - 0.03 * j, 3, Util.alpha(tone, 0.7 * (1 - j / 22)))
      })
    }
  }
  // Sparks that run round the orbits; they are not for the mouse.
  Repeater {
    model: box.planets.length * 2
    Rectangle {
      required property int index
      objectName: "runSpark"
      readonly property var p: box.planets[Math.floor(index / 2)] || null
      readonly property real at: p ? p.angle + 1.1 + (index % 2) * 2.4 + box.phase * 2 * Math.PI : 0
      visible: box.moving && !!p && box.picked === ""
      x: p ? box.cx + p.r * Math.cos(at) - width / 2 : 0
      y: p ? box.cy + p.r * Math.sin(at) * box.squash - height / 2 : 0
      width: Style.space(3); height: width; radius: width / 2
      color: p ? p.tone : "transparent"
      opacity: 0.6
    }
  }

  // The song: ticks on the outermost ellipse, its cover and words down on the left.
  readonly property var song: model.music
  Canvas {
    id: ticks
    objectName: "runTicks"
    visible: !!box.song
    anchors.fill: parent
    opacity: box.picked !== "" ? 0.25 : box.moving ? 0.8 + 0.2 * box.wave(4, 0) : 0.8
    readonly property color ink: box.otok.ink(Theme.urgent)
    onInkChanged: requestPaint()
    onWidthChanged: requestPaint()
    onVisibleChanged: requestPaint()
    onPaint: {
      var c = getContext("2d"), n = 140
      c.reset()
      c.lineCap = "round"
      c.lineWidth = Style.space(2)
      var rx = 257 * box.u, ry = Style.space(137), mid = Style.space(146)
      for (var i = 0; i < n; i++) {
        var a = i / n * 2 * Math.PI
        var high = Style.space(2) + Style.space(7) * Math.abs(Math.sin(a * 7) * Math.sin(a * 3 + 1))
        var nx = Math.cos(a) / rx, ny = Math.sin(a) / ry, len = Math.hypot(nx, ny) || 1
        var x = box.cx + rx * Math.cos(a), y = mid + ry * Math.sin(a)
        c.strokeStyle = Util.alpha(ink, 0.2 + high / Style.space(18))
        c.beginPath()
        c.moveTo(x - nx / len * high / 2, y - ny / len * high / 2)
        c.lineTo(x + nx / len * high / 2, y + ny / len * high / 2)
        c.stroke()
      }
    }
  }
  Item {
    visible: !!box.song
    opacity: box.picked === "" ? 1 : 0.25
    x: box.side
    y: box.height - height - Style.space(10)
    width: Math.max(0, box.cx - box.blockWidth / 2 - Style.space(8) - x)
    height: Style.space(28)
    ClippingRectangle {
      id: cover
      width: Style.space(28); height: width
      radius: Theme.radius(Style.space(7))
      color: Theme.fg(0.12)
      Image { anchors.fill: parent; source: box.song ? box.song.art : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true }
      Plain { anchors.centerIn: parent; visible: !box.song || !box.song.art; text: "\u{F075A}"; color: Theme.fg(0.7) }
    }
    Column {
      anchors { left: cover.right; leftMargin: Style.space(8); verticalCenter: cover.verticalCenter }
      width: Math.max(0, parent.width - x)
      Plain { objectName: "runSong"; width: parent.width; font.pixelSize: Style.font.bodySmall; font.bold: true; text: box.song ? box.song.title : "" }
      Plain { width: parent.width; visible: text !== ""; font.pixelSize: Style.font.caption; color: box.otok.dim(0.6); text: box.song ? box.song.artist : "" }
    }
  }

  KeyedModel { id: keyed }

  Repeater {
    model: keyed
    Item {
      id: node
      objectName: "runLine"
      required property string rid
      readonly property string itemId: rid
      readonly property var it: keyed.row(rid) || ({ id: rid, job: null, pr: { key: rid, job: { since: 0 }, check: "wait", number: "", title: "", done: 0, total: 0 }, title: "", since: 0, steps: null, agents: null, testing: null, doing: "", said: "" })
      readonly property bool sun: box.sunId === rid
      readonly property var seat: box.seats[box.seatOf[rid] || 0]
      readonly property color tone: box.colorOf(it)
      readonly property var pr: it.pr
      readonly property color prTone: pr ? box.checkColor(pr.check) : tone
      // The middle of its ring, in the card and in itself.
      readonly property real px: box.cx + (sun ? 0 : seat.x)
      readonly property real py: box.cy + (sun ? 0 : seat.y)
      readonly property real ox: width / 2
      readonly property real oy: Style.space(sun ? 78 : 26)
      readonly property real r: Style.space(sun ? 40 : 20)  // of the ring of progress
      x: px - ox
      y: py - oy
      width: sun ? Math.max(box.blockWidth, Style.space(124)) : box.labelWidth
      height: sun ? box.height - y - Style.space(8) : oy + Style.space(56)
      z: sun ? 0 : 1

      // What its ring shows: `of` parts, `done` of them passed and the next at work, or a plain part (0 to 1) of the way.
      // Nothing where nothing is known.
      readonly property var progress: {
        if (it.testing) {
          var percent = R.testPercent(it.testing, box.otok.now)
          return { of: 0, done: 0, part: percent === null ? 0 : percent / 100, now: -1 }
        }
        var s = it.steps
        if (s) return s.of > L.MOST_STATIONS ? { of: 0, done: 0, part: s.n / s.of, now: -1 } : { of: s.of, done: s.n - 1, part: 0, now: s.n - 1 }
        if (!it.job && pr.check === "fail") return { of: 0, done: 0, part: 1, now: -1 }
        if (!it.job && pr.total > 0 && pr.total <= L.MOST_STATIONS) return { of: pr.total, done: pr.done, part: 0, now: -1 }
        return { of: 0, done: 0, part: 0, now: -1 }
      }

      readonly property bool here: box.picked === rid || (!!pr && box.picked === pr.key)
      opacity: box.picked === "" || here ? 1 : 0.17
      Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
      // What of it the mouse is on: the job, or its pull request.
      readonly property string over: !hover.hovered ? "" : pr && prArea.containsMouse ? pr.key : rid
      onOverChanged: box.holds(node, over)
      Component.onDestruction: { box.drop(node); box.shifted() }
      readonly property string spot: [x, y, sun, !!pr].join()
      onSpotChanged: box.shifted()

      HoverHandler {
        id: hover
        onPointChanged: {
          var p = point.scenePosition
          if (!hovered || (p.x === box.last.x && p.y === box.last.y)) return
          box.last = p
          box.stirred()
        }
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: box.open(node.rid)
      }

      // A glow that breathes round the sun.
      Rectangle {
        visible: node.sun
        x: node.ox - width / 2; y: node.oy - height / 2
        width: node.r * 2 + Style.space(30); height: width; radius: width / 2
        color: node.tone
        opacity: box.moving ? 0.08 + 0.04 * box.wave(1, 0) : 0.08
      }
      Canvas {
        id: planet
        readonly property real glow: node.r * 2
        readonly property string look: [node.tone, node.r, JSON.stringify(node.progress), ink, ground].join()
        readonly property color ink: Theme.fg(1)
        readonly property color ground: Theme.solid
        x: node.ox - glow; y: node.oy - glow
        width: 2 * glow; height: width
        onLookChanged: requestPaint()
        onPaint: {
          var c = getContext("2d"), turn = 2 * Math.PI, m = width / 2, r = node.r, p = node.progress, tone = node.tone
          c.reset()
          var g = c.createRadialGradient(m, m, 0, m, m, m)
          g.addColorStop(0, Util.alpha(tone, 0.45)); g.addColorStop(0.5, Util.alpha(tone, 0.14)); g.addColorStop(1, Util.alpha(tone, 0))
          c.fillStyle = g
          c.beginPath(); c.arc(m, m, m, 0, turn); c.fill()
          var disc = r - Style.space(node.sun ? 7 : 4)
          c.fillStyle = ground
          c.beginPath(); c.arc(m, m, disc, 0, turn); c.fill()
          c.fillStyle = Util.alpha(tone, 0.16)
          c.fill()
          c.lineCap = "round"
          c.lineWidth = Style.space(node.sun ? 4 : 3)
          var arc = function(from, to, style) { c.strokeStyle = style; c.beginPath(); c.arc(m, m, r, from, to); c.stroke() }
          var top = -turn / 4, gap = (node.sun ? 0.09 : 0.14) * Math.min(1, 6 / (p.of || 1))
          if (p.of) {
            for (var i = 0; i < p.of; i++) {
              if (i === p.now) continue  // its own canvas, which pulses
              arc(top + i * turn / p.of + gap, top + (i + 1) * turn / p.of - gap, i < p.done ? tone : Util.alpha(ink, 0.17))
            }
          } else {
            arc(0, turn, Util.alpha(ink, 0.14))
            if (p.part > 0) arc(top, top + turn * p.part, tone)
          }
          if (node.sun) {
            c.lineWidth = 1
            c.strokeStyle = Util.alpha(tone, 0.25)
            c.beginPath(); c.arc(m, m, Style.space(55), 0, turn); c.stroke()
          }
        }
      }
      // The step at work.
      Canvas {
        id: current
        objectName: "runNow"
        readonly property string look: [visible, node.r, node.progress.of, node.progress.now, ink].join()
        readonly property color ink: Commons.Color.popups.text
        visible: node.progress.now >= 0
        x: planet.x; y: planet.y
        width: planet.width; height: width
        opacity: box.moving ? 0.75 + 0.25 * box.wave(1, 0) : 1
        onLookChanged: requestPaint()
        onPaint: {
          var c = getContext("2d"), turn = 2 * Math.PI, m = width / 2, p = node.progress
          c.reset()
          if (p.now < 0) return
          var gap = (node.sun ? 0.09 : 0.14) * Math.min(1, 6 / p.of), from = -turn / 4 + p.now * turn / p.of
          c.lineCap = "round"
          c.lineWidth = Style.space(node.sun ? 4 : 3)
          c.strokeStyle = ink
          c.beginPath(); c.arc(m, m, node.r, from + gap, from + turn / p.of - gap); c.stroke()
        }
      }
      // Helper agents: a point each on the ring round the sun, full when it is done, hollow while it works.
      Item {
        x: node.ox; y: node.oy
        rotation: 360 * box.phase
        Repeater {
          model: node.sun && node.it.agents ? Math.min(8, node.it.agents.n) : 0
          Rectangle {
            required property int index
            objectName: "runMoon"
            readonly property bool working: !!node.it.agents && index >= node.it.agents.done
            readonly property real at: 0.5 + index * 2 * Math.PI / Math.min(8, node.it.agents ? node.it.agents.n : 1)
            x: Style.space(55) * Math.cos(at) - width / 2; y: Style.space(55) * Math.sin(at) - height / 2
            width: Style.space(9); height: width; radius: width / 2
            color: working ? Theme.solid : node.tone
            border { width: Style.space(2); color: node.tone }
          }
        }
      }

      // In the middle of the sun the sign of what it does now; in a planet the tool, or the sign of a pull request.
      Plain {
        objectName: "runSign"
        readonly property string glyph: !node.it.job ? "\u{F04C2}" : node.it.testing ? D.MARKS.test.glyph : node.it.doing !== "" ? D.MARKS[node.it.doing].glyph : ""
        visible: glyph !== "" && (node.sun || !node.it.job)
        x: node.ox - width / 2; y: node.oy - height / 2
        elide: Text.ElideNone
        text: glyph
        color: node.tone
        font.pixelSize: Style.space(node.sun ? 28 : 16)
      }
      MiniFace {
        // The sun with a sign in its middle carries the tool up left on its ring.
        readonly property bool aside: node.sun && (!!node.it.testing || node.it.doing !== "")
        visible: !!node.it.job
        x: node.ox - width / 2 - (aside ? node.r - Style.space(2) : 0)
        y: node.oy - height / 2 - (aside ? node.r - Style.space(6) : 0)
        compact: true
        cut: Theme.ground
        d: node.it.job ? { avatar: node.it.job.avatar, worker: node.it.job.worker === true, sign: box.otok.tool(node.it.job) === "amp" ? "amp" : box.otok.tool(node.it.job) === "claude" ? "claude" : "", appIcon: box.otok.appIcon(node.it.job) } : null
      }

      // The words of a planet: a short name and one line.
      Column {
        visible: !node.sun
        y: node.oy + Style.space(24)
        width: node.width
        Plain {
          objectName: "runName"
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          font.pixelSize: Style.font.body
          font.bold: true
          text: node.it.job ? node.it.title : "PR #" + node.pr.number
        }
        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(6)
          Plain {
            objectName: "runTime"
            width: Math.min(implicitWidth, node.width - (full.visible ? full.width + parent.spacing : 0))
            font.pixelSize: Style.font.caption
            color: node.tone
            text: !node.it.job ? box.checkWords(node.pr) : box.testWords(node.it) || box.lasted(node.it.since)
          }
          // How full its conversation is, yellow from 80 % (1.72.0).
          Load { id: full; job: node.it.job }
        }
      }
      // The words of the sun: what it does, and under it whose it is, how far and how long.
      Column {
        visible: node.sun && !box.shown
        y: node.oy + Style.space(62)
        width: node.width
        spacing: Style.space(2)
        Plain {
          objectName: "runLabel"
          readonly property string step: node.it.steps ? String(node.it.steps.text || "") : box.testWords(node.it)
          width: parent.width
          horizontalAlignment: Text.AlignHCenter
          font.pixelSize: Style.font.subtitle
          font.bold: true
          text: step !== "" ? step : node.it.job ? node.it.title : "PR #" + node.pr.number
        }
        Row {
          id: meta
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(6)
          readonly property bool named: sunName.text !== ""
          readonly property real nameRoom: parent.width - facts.width - (sunLoad.visible ? sunLoad.width + spacing : 0) - spacing
          Plain {
            id: sunName
            objectName: "runName"
            visible: text !== "" && width > 0
            width: Math.min(implicitWidth, Math.max(0, meta.nameRoom))
            font.pixelSize: Style.font.caption
            color: box.otok.dim(0.75)
            text: !node.it.job ? node.it.title : node.it.steps || node.it.testing ? node.it.title : ""
          }
          Plain {
            id: facts
            objectName: "runTime"
            elide: Text.ElideNone
            font.pixelSize: Style.font.caption
            color: box.otok.dim(0.75)
            text: (meta.named ? "· " : "") + (!node.it.job ? box.checkWords(node.pr)
              : [node.it.steps ? box.testWords(node.it) : "", node.it.steps ? node.it.steps.n + "/" + node.it.steps.of : "", box.lasted(node.it.since)].filter(Boolean).join(" · "))
          }
          Load { id: sunLoad; job: node.it.job }
        }
      }

      // The pull request of a job: over the sun with its words, at a planet as a sign. A click there opens it.
      Rectangle {
        id: own
        objectName: "runPr"
        visible: !!node.pr && !!node.it.job
        x: node.sun ? node.ox - width / 2 : node.ox - node.r - width + Style.space(6)
        y: node.sun ? node.oy - Style.space(78) : node.oy + Style.space(2)
        width: node.sun ? prText.width + Style.space(16) : Style.space(20)
        height: Style.space(20)
        radius: Theme.radius(height / 2)
        color: Theme.solid
        border { width: 1; color: node.prTone }
        Plain {
          id: prText
          objectName: "runPrText"
          anchors.centerIn: parent
          elide: Text.ElideNone
          font.pixelSize: node.sun ? Style.font.caption : Style.space(11)
          font.bold: true
          color: node.prTone
          text: !own.visible ? "" : node.sun ? box.prWords(node.pr) : "\u{F04C2}"
        }
        MouseArea {
          id: prArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: box.open(node.pr.key)
        }
      }
      // Under the mouse the job can be held by the clock; a held one keeps its pin.
      Item {
        id: pin
        objectName: "runPin"
        readonly property bool on: !!node.it.job && box.otok.pinKey === node.it.job.key
        visible: !!node.it.job
        x: node.ox + node.r - Style.space(node.sun ? 10 : 6); y: node.oy - node.r - Style.space(node.sun ? 2 : 4)
        width: Style.space(22); height: width
        opacity: on || node.here ? 1 : 0
        Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; color: pin.on ? Theme.accent : Commons.Color.popups.text; text: pin.on ? "\u{F0403}" : "\u{F0931}" }
        MouseArea {
          id: pinArea
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: box.hold(node.rid)
        }
        Tip {
          open: pinArea.containsMouse
          anchors { left: parent.right; leftMargin: Style.space(4); verticalCenter: parent.verticalCenter }
          text: pin.on ? "Otkvači" : "Prikvači uz sat"
        }
      }
      // The round way there.
      Rectangle {
        objectName: "runOpen"
        x: node.ox + node.r - Style.space(node.sun ? 10 : 6); y: node.oy + node.r - Style.space(node.sun ? 20 : 18)
        width: Style.space(22); height: width; radius: Theme.dot(width)
        color: node.tone
        opacity: node.here ? 1 : 0
        Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; color: Theme.solid; text: "\u{F0054}" }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: box.open(node.rid)
        }
      }
    }
  }

  Plain {
    objectName: "runMore"
    visible: box.model.hidden > 0
    x: box.width - box.side - width
    y: box.height - height - Style.space(10)
    elide: Text.ElideNone
    font.pixelSize: Style.font.bodySmall
    color: box.otok.dim(0.6)
    text: "+" + box.model.hidden
  }

  // The details of the one under the mouse: all of its name over the drawing, the rest under the sun. They only show and take
  // no mouse.
  Item {
    id: tip
    objectName: "runTip"
    readonly property var it: box.shown
    readonly property bool ofPr: !!it && !!it.pr && it.pr.key === box.picked
    readonly property bool prOnly: ofPr || !!it && !it.job
    visible: !!it
    anchors.fill: parent
    z: 2
    Plain {
      objectName: "runTipTitle"
      x: box.side; y: Style.space(10)
      width: box.width - 2 * x
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
      maximumLineCount: 2
      font.pixelSize: Style.font.bodySmall
      font.bold: true
      text: !tip.it ? "" : tip.prOnly ? "PR #" + tip.it.pr.number : tip.it.title
    }
    Column {
      x: box.cx - width / 2; y: box.blockY
      width: box.blockWidth
      spacing: Style.space(3)
      Plain {
        objectName: "runTipStep"
        width: parent.width
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: Style.font.subtitle
        font.bold: true
        color: tip.it ? box.colorOf(tip.it) : Commons.Color.popups.text
        text: !tip.it ? "" : tip.prOnly ? tip.it.pr.title : tip.it.steps ? String(tip.it.steps.text || "") : box.testWords(tip.it)
      }
      Plain {
        objectName: "runTipMeta"
        width: parent.width
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: Style.font.caption
        color: box.otok.dim(0.85)
        text: {
          var it = tip.it
          if (!it) return ""
          if (tip.prOnly) return box.checkWords(it.pr)
          // Tests without steps stand as the step above. A count stays with its word.
          var does = it.testing ? (it.steps ? box.testWords(it) : "") : ({ write: "piše", read: "čita", run: "pokreće naredbu", test: "testira" })[it.doing] || ""
          return [it.steps ? it.steps.n + "/" + it.steps.of : "", does, box.lasted(it.since),
            it.agents ? "podagenti\u00a0" + it.agents.done + "/" + it.agents.n : "", it.pr ? box.prWords(it.pr) : ""].filter(Boolean).join(" · ")
        }
      }
      Plain {
        objectName: "runTipSaid"
        width: parent.width
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: Style.font.caption
        color: box.otok.dim(0.6)
        text: !tip.it || tip.prOnly ? "" : tip.it.said
      }
    }
  }

  component Load: Plain {
    objectName: "runLoad"
    property var job: null
    readonly property int load: D.isClaude(job) ? D.loadOf(job) : 0
    visible: load > 0
    elide: Text.ElideNone
    font.pixelSize: Style.font.caption
    font.bold: true
    color: box.otok.ink(Theme.warning)
    text: load + " %"
  }
}
