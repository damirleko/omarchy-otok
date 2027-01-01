pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Doing.js" as D
import "Lines.js" as L
import "Running.js" as R

// The look "Uspon" of the card the mouse on the small island opens (1.125.0), the same face as Lines.qml. A job with a plan or with
// tests of known length climbs its own mountain (camps are the steps, the sign of its tool stands where it is, helpers are dots
// beside it), one without walks the valley and shows no progress, a pull request is a flag on the summit and the song is the
// northern light. The mountains, the sky and the stars are painted once; only small things move, while `live`.
Item {
  id: box
  objectName: "runLines"
  required property var otok
  required property var model
  property bool live: false  // on screen
  property string picked: ""
  signal open(string key)
  signal hold(string key)  // hold it by the clock, or let it go
  signal shifted()  // a thing is not where it was: a click meant for what was there is not for it

  readonly property bool moving: live && !Style.reduceMotion && model.items.length > 0
  property real phase: 0
  // 15 steps a second: what moves is small, and every step draws the whole card anew.
  Timer { interval: 66; repeat: true; running: box.moving; onTriggered: box.phase = (box.phase + interval / 3600) % 1 }

  readonly property real side: Style.space(16)
  readonly property real pad: Style.space(10)
  readonly property real edge: Style.space(8)  // what the mountains stay clear of, for the round corners of the card
  readonly property var song: model.music
  width: parent ? parent.width : 0

  function mountOf(it) { return !it.job || !!it.steps || !!(it.testing && it.testing.expect) }
  // The mountains side by side, the walkers under them. The room of the song is always kept, so that a song that begins or ends
  // moves nothing.
  readonly property var plan: {
    var mounts = [], walks = [], items = model.items
    for (var i = 0; i < items.length; i++) (mountOf(items[i]) ? mounts : walks).push(items[i].id)
    var k = mounts.length
    var summit = pad + Style.space(40) + Style.space(54)
    var base = summit + Style.space(k === 1 ? 150 : 120)
    var valley = k === 0 ? pad + Style.space(68) : base + (k > 1 ? Style.space(58) : 0)
    var bottom = valley + walks.length * Style.space(32) + (model.hidden > 0 ? Style.space(20) : 0) + pad
    return { mounts: mounts, walks: walks, summit: summit, base: base, valley: valley, bottom: bottom }
  }
  // As high as its things. The bubble stands beside them; where it has no room, the card grows at the bottom.
  height: Math.max(plan.bottom, tip.visible ? tip.y + tip.height + pad : 0)

  property var slots: ({})
  function repaint() { slots = L.paint(slots, model.items) }
  onModelChanged: repaint()
  property bool ready: false
  Component.onCompleted: { repaint(); ready = true }
  readonly property var colors: [Theme.accent, Theme.done, Theme.violet, Theme.write].map(function(c) { return otok.ink(c) })
  function checkColor(check) { return otok.ink(check === "fail" ? Theme.urgent : check === "ok" ? Theme.green : Theme.write) }
  function colorOf(it) { return it.job ? colors[slots[it.id] || 0] : checkColor(it.pr.check) }
  function alpha(color, part) { return Util.alpha(color, part) }
  function mix(color, part) { return Qt.tint(Theme.solid, Util.alpha(color, part)) }
  function checks(pr) { return pr.check === "fail" ? "palo" : pr.total > 0 ? pr.done + "/" + pr.total : "" }
  function find(key) {
    return model.items.find(function(i) { return i.id === key || !!i.pr && i.pr.key === key }) || null
  }

  // The path up a mountain: parts of the way across (x) and of the height (y).
  readonly property var way: [[0, 0], [0.15, 0.12], [0.33, 0.3], [0.45, 0.4], [0.62, 0.63], [0.75, 0.74], [0.88, 0.9], [1, 1]]
  function rise(p) {
    for (var i = 1; i < way.length; i++) if (p <= way[i][0]) {
      var a = way[i - 1], b = way[i]
      return a[1] + (b[1] - a[1]) * (p - a[0]) / (b[0] - a[0])
    }
    return 1
  }

  // The thing under the mouse is picked at once; its bubble opens when the mouse rests there, and once open follows it to the
  // next one. Leaving counts a moment later, so the gap between two does not close the bubble.
  property var pickedSpot: null  // the item that set `picked`; one that leaves later takes nothing from the next
  property real pointer: 0  // where across the card the mouse is
  property point last: Qt.point(0, 0)  // where the mouse was: Qt tells of it again while the drawing moves under a still one
  property bool told: false  // the mouse has rested: the bubble is open
  onPickedChanged: if (picked === "") { rest.stop(); told = false } else stirred()
  function stirred() { if (!told && picked !== "") rest.restart() }
  Timer { id: rest; interval: 300; onTriggered: box.told = true }
  function holds(spot, key) {
    if (key !== "") { letGo.stop(); pickedSpot = spot; picked = key }
    else if (pickedSpot === spot) letGo.restart()
  }
  function drop(spot) { if (pickedSpot === spot) { pickedSpot = null; picked = "" } }
  Timer { id: letGo; interval: 150; onTriggered: { box.pickedSpot = null; box.picked = "" } }

  // The night: sky, stars, far ridges, the valley floor and, while a song plays, the northern light. Painted inside the round
  // corners of the card, once, and again only when one of these changes.
  Canvas {
    id: night
    x: 1; y: 1
    width: Math.max(1, box.width - 2)
    height: Math.max(1, box.height - 2)
    readonly property real horizon: box.plan.mounts.length ? box.plan.base : box.plan.valley
    readonly property color skyTop: box.mix(Theme.run, 0.08)
    readonly property color skyLow: box.mix(Theme.run, 0.22)
    readonly property color far: box.mix(Theme.run, 0.17)
    readonly property color floor: Theme.light ? Qt.tint(Theme.solid, Theme.fg(0.07)) : Qt.tint(Theme.solid, Qt.rgba(0, 0, 0, 0.35))
    readonly property color star: Theme.fg(0.5)
    readonly property string spec: [width, height, horizon, !!box.song, skyTop, skyLow, far, floor, star, Theme.violet, Theme.done, Theme.attention].join()
    onSpecChanged: requestPaint()
    onPaint: {
      var c = getContext("2d"), w = width, h = height, low = horizon
      c.reset()
      var r = Math.max(0, Theme.radius(Style.space(24)) - 1)
      c.beginPath(); c.roundedRect(0, 0, w, h, r, r); c.clip()
      var sky = c.createLinearGradient(0, 0, 0, low)
      sky.addColorStop(0, skyTop); sky.addColorStop(1, skyLow)
      c.fillStyle = sky; c.fillRect(0, 0, w, h)
      c.fillStyle = star
      var scatter = function(i, n) { var v = Math.sin(i * 12.9898 + n * 78.233) * 43758.5453; return v - Math.floor(v) }  // the same sky every time
      for (var i = 0; i < 70; i++) {
        c.globalAlpha = 0.3 + (i % 7) / 10
        c.beginPath(); c.arc(scatter(i, 1) * w, scatter(i, 2) * Math.max(1, low - 70), i % 11 === 0 ? 1.4 : 0.7, 0, 2 * Math.PI); c.fill()
      }
      c.globalAlpha = 1
      if (box.song) {
        var lights = [Theme.attention, Theme.violet, Theme.done]
        for (var j = 0; j < 3; j++) for (var x = 0; x < w; x += 3) {
          var top = 10 + j * 11 + 12 * Math.sin(x / 70 + j * 1.9)
          var len = 30 + 34 * Math.abs(Math.sin(x / 29 + j) * Math.sin(x / 83 + j * 2))
          var light = c.createLinearGradient(0, top, 0, top + len)
          light.addColorStop(0, box.alpha(lights[j], 0)); light.addColorStop(0.75, box.alpha(lights[j], 0.17)); light.addColorStop(1, box.alpha(lights[j], 0))
          c.fillStyle = light; c.fillRect(x, top, 3, len)
        }
      }
      var land = function(pts, fill) {
        c.beginPath(); c.moveTo(0, h)
        for (var k = 0; k < pts.length; k++) c.lineTo(pts[k][0] * w, low - pts[k][1])
        c.lineTo(w, h); c.closePath(); c.fillStyle = fill; c.fill()
      }
      land([[0, 40], [0.11, 80], [0.22, 58], [0.35, 122], [0.46, 70], [0.61, 134], [0.74, 64], [0.87, 100], [1, 80]].map(function(p) { return [p[0], p[1] * Math.min(1, low / 250)] }), far)
      land([[0, 4], [0.11, 10], [0.24, -2], [0.46, 5], [0.67, -4], [0.85, 7], [1, 0]], floor)
    }
  }

  // The song, at the top left.
  Item {
    visible: !!box.song
    x: box.side; y: box.pad
    width: box.width - 2 * box.side
    height: Style.space(30)
    opacity: box.picked === "" ? 1 : 0.3
    ClippingRectangle {
      id: cover
      width: Style.space(28); height: width
      radius: Theme.radius(Style.space(7))
      color: Theme.fg(0.12)
      Image { anchors.fill: parent; source: box.song ? box.song.art : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true }
      Plain { anchors.centerIn: parent; visible: !box.song || !box.song.art; text: "\u{F075A}"; color: Theme.fg(0.7) }
    }
    Column {
      anchors { left: cover.right; leftMargin: Style.space(10); verticalCenter: cover.verticalCenter }
      width: parent.width * 0.6 - x
      Plain { objectName: "runSong"; width: parent.width; font.pixelSize: Style.font.bodySmall; font.bold: true; text: box.song ? box.song.title : "" }
      Plain { width: parent.width; visible: text !== ""; font.pixelSize: Style.font.caption; color: box.otok.dim(0.6); text: box.song ? box.song.artist : "" }
    }
  }

  KeyedModel { id: keyed; source: box.model.items }

  Repeater {
    id: list
    model: keyed
    // One job or pull request: its mountain, a column of the card, or its path through the valley, a row of it.
    Item {
      id: spot
      objectName: "runLine"
      required property string rid
      readonly property string itemId: rid
      readonly property var it: keyed.row(rid) || ({ id: rid, job: null, pr: { key: rid, job: { since: 0 }, check: "wait", number: "", title: "", done: 0, total: 0 }, title: "", since: 0, steps: null, agents: null, testing: null, doing: "" })
      readonly property color tone: box.colorOf(it)
      readonly property var pr: it.pr
      readonly property color prTone: pr ? box.checkColor(pr.check) : tone
      readonly property bool dots: !!pr && pr.total > 0 && pr.total <= 8
      readonly property int column: box.plan.mounts.indexOf(rid)
      readonly property bool mount: column >= 0
      readonly property bool alone: box.plan.mounts.length === 1  // its words stand beside the path, not under the mountain
      readonly property var percent: R.testPercent(it.testing, box.otok.now)
      readonly property real progress: percent !== null ? percent / 100 : it.steps ? it.steps.n / (it.steps.of + 1) : 0
      // Where things stand in the column or row.
      readonly property real summit: box.plan.summit
      readonly property real base: box.plan.base
      readonly property real foot: Style.space(4)
      readonly property real peak: Math.round(width * (alone ? 0.7 : 0.62))
      function wayX(p) { return foot + p * (peak - foot) }
      function wayY(p) { return base - box.rise(p) * (base - summit) }
      readonly property real lx: mount ? wayX(progress) : box.side + Style.space(70)
      readonly property real ly: mount ? wayY(progress) - (it.job ? Style.space(6) : 0) : height / 2
      readonly property real textX: mount ? (alone ? box.side - x : Style.space(4)) : lx + Style.space(20)
      readonly property real textY: mount ? (alone ? summit + Style.space(22) : base + Style.space(6)) : height / 2 - Style.space(11)
      readonly property real textW: mount ? (alone ? width * 0.3 : width - Style.space(8)) : 0
      readonly property string words: {
        if (it.testing) return "testovi" + (percent === null ? "" : " " + percent + " %")
        return it.steps ? String(it.steps.text || "") : ""
      }
      readonly property string mark: it.testing ? D.MARKS.test.glyph : it.doing !== "" ? D.MARKS[it.doing].glyph : ""

      x: mount ? box.edge + column * width : 0
      y: mount ? 0 : box.plan.valley + Math.max(0, box.plan.walks.indexOf(rid)) * height
      width: mount ? (box.width - 2 * box.edge) / box.plan.mounts.length : box.width
      height: mount ? box.plan.valley : Style.space(32)
      readonly property bool here: box.picked === rid || (!!pr && box.picked === pr.key)
      opacity: box.picked === "" || here ? 1 : 0.2
      Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
      // What of it the mouse is on: the job, or the flag of its pull request.
      readonly property string over: !hover.hovered ? "" : pr && (flag.containsMouse || prArrow.hovered) ? pr.key : rid
      onOverChanged: box.holds(spot, over)
      // A pull request changes where a click goes, as a move does.
      readonly property string place: [x, y, width, height, !!pr].join()
      onPlaceChanged: box.shifted()
      Component.onCompleted: if (box.ready) box.shifted()
      Component.onDestruction: { box.drop(spot); box.shifted() }

      HoverHandler {
        id: hover
        onPointChanged: {
          var p = point.scenePosition
          if (!hovered || (p.x === box.last.x && p.y === box.last.y)) return
          box.last = p
          box.pointer = spot.x + point.position.x
          box.stirred()
        }
      }
      MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: box.open(spot.rid)
      }

      // The mountain with the way up it: walked in light, ahead in dots.
      Canvas {
        visible: spot.mount
        width: spot.width
        height: Math.max(1, spot.base)
        readonly property color rock: box.mix(Theme.run, 0.09)
        readonly property color ink: spot.tone
        readonly property string spec: [width, height, spot.summit, spot.peak, spot.progress, ink, rock, !!spot.it.job].join()
        onSpecChanged: requestPaint()
        onVisibleChanged: requestPaint()
        onPaint: {
          var c = getContext("2d"), w = width, low = height, top = spot.summit, high = low - top, px = spot.peak
          c.reset()
          var ridge = box.way.map(function(q) { return [spot.wayX(q[0]), spot.wayY(q[0])] })
          var down = [[px + (w - px) * 0.35, top + high * 0.3], [px + (w - px) * 0.6, top + high * 0.45], [w, low]]
          var line = function(pts) {
            c.moveTo(pts[0][0], pts[0][1])
            for (var k = 1; k < pts.length; k++) c.lineTo(pts[k][0], pts[k][1])
          }
          c.beginPath(); line([[0, low]].concat(ridge, down)); c.closePath(); c.fillStyle = rock; c.fill()
          c.beginPath(); line(ridge.concat(down)); c.lineWidth = 1; c.strokeStyle = box.alpha(ink, 0.3); c.stroke()
          if (!spot.it.job) return
          var p = spot.progress
          var walked = box.way.filter(function(q) { return q[0] < p }).map(function(q) { return [spot.wayX(q[0]), spot.wayY(q[0])] })
          if (p > 0) {
            walked.push([spot.wayX(p), spot.wayY(p)])
            c.lineCap = "round"; c.lineJoin = "round"
            c.beginPath(); line(walked); c.lineWidth = Style.space(7); c.strokeStyle = box.alpha(ink, 0.22); c.stroke()
            c.beginPath(); line(walked); c.lineWidth = Style.space(2); c.strokeStyle = ink; c.stroke()
          }
          c.fillStyle = box.alpha(ink, 0.55)
          for (var i = 1; i <= 18; i++) {
            var q = p + (1 - p) * i / 18
            c.beginPath(); c.arc(spot.wayX(q), spot.wayY(q), 1.3, 0, 2 * Math.PI); c.fill()
          }
        }
      }
      // The camps are the steps; more of them than would fit are only the way and its "n/of".
      Repeater {
        model: spot.mount && spot.it.steps && spot.percent === null && spot.it.steps.of <= L.MOST_STATIONS ? spot.it.steps.of : 0
        Canvas {
          objectName: "runStation"
          required property int index
          readonly property real at: (index + 1) / (spot.it.steps ? spot.it.steps.of + 1 : 1)
          readonly property bool passed: index + 1 < (spot.it.steps ? spot.it.steps.n : 0)
          readonly property color ink: spot.tone
          readonly property color empty: Theme.solid
          x: spot.wayX(at) - width / 2; y: spot.wayY(at) - height + Style.space(2)
          width: Style.space(13); height: Style.space(11)
          onPassedChanged: requestPaint()
          onInkChanged: requestPaint()
          onEmptyChanged: requestPaint()
          onPaint: {
            var c = getContext("2d")
            c.reset()
            c.beginPath(); c.moveTo(1, height - 1); c.lineTo(width / 2, 1); c.lineTo(width - 1, height - 1); c.closePath()
            c.fillStyle = passed ? ink : empty; c.fill()
            c.strokeStyle = passed ? ink : box.alpha(ink, 0.7); c.lineWidth = 1.4; c.stroke()
          }
        }
      }
      // A spark that runs up what is done.
      Rectangle {
        readonly property real at: spot.progress * box.phase
        visible: box.moving && spot.mount && !!spot.it.job && spot.progress > 0.1
        x: spot.wayX(at) - width / 2; y: spot.wayY(at) - height / 2
        width: Style.space(5); height: width; radius: width / 2
        color: Commons.Color.popups.text
        opacity: 0.7 * Math.sin(Math.PI * box.phase)
      }
      // Footprints behind one that walks: no end is marked.
      Repeater {
        model: !spot.mount ? 6 : 0
        Rectangle {
          required property int index
          x: spot.lx - Style.space(22) - index * Style.space(9); y: spot.ly + (index % 2) * Style.space(3)
          width: Style.space(4); height: width; radius: width / 2
          color: box.alpha(spot.tone, 0.65 - index * 0.1)
        }
      }
      // Where the job is: a light that breathes, and in it the sign of its tool.
      Item {
        objectName: "runTrain"
        visible: !!spot.it.job
        x: spot.lx
        y: spot.ly + (spot.mount || !box.moving ? 0 : Style.space(1.5) * Math.sin(4 * Math.PI * box.phase))
        Rectangle {
          anchors.centerIn: parent
          width: Style.space(44); height: width; radius: width / 2
          color: spot.tone
          opacity: 0.16 + 0.08 * Math.sin(2 * Math.PI * box.phase)
        }
        Rectangle {
          anchors.centerIn: parent
          width: Style.space(30); height: width; radius: width / 2
          color: Theme.solid
          border { width: Style.space(2); color: spot.tone }
        }
        MiniFace {
          anchors.centerIn: parent
          compact: true
          cut: Theme.solid
          d: spot.it.job ? { avatar: spot.it.job.avatar, worker: spot.it.job.worker === true, sign: box.otok.tool(spot.it.job) === "amp" ? "amp" : box.otok.tool(spot.it.job) === "claude" ? "claude" : "", appIcon: box.otok.appIcon(spot.it.job) } : null
        }
      }
      // Helper agents beside it: those at work circle, those done stand still.
      Repeater {
        model: spot.it.agents ? Math.min(2, spot.it.agents.n - spot.it.agents.done) : 0
        Rectangle {
          required property int index
          objectName: "runSidingLight"
          readonly property real turn: 2 * Math.PI * (box.phase + index / 2)
          x: spot.lx + (spot.mount ? Style.space(23) : -Style.space(25)) + Style.space(3) * Math.cos(turn) - width / 2
          y: spot.ly + (index ? Style.space(9) : -Style.space(11)) + Style.space(3) * Math.sin(turn) - height / 2
          width: Style.space(6); height: width; radius: width / 2
          color: Commons.Color.popups.text
        }
      }
      Repeater {
        model: spot.it.agents ? Math.min(2, spot.it.agents.done) : 0
        Rectangle {
          required property int index
          x: spot.lx - Style.space(spot.mount ? 24 : 34) - width / 2
          y: spot.ly + (index ? Style.space(9) : -Style.space(5)) - height / 2
          width: Style.space(7); height: width; radius: width / 2
          color: spot.tone
        }
      }

      Plain {
        id: name
        objectName: "runName"
        x: spot.textX; y: spot.textY + (spot.mount ? 0 : Style.space(3))
        width: Math.min(implicitWidth, spot.mount ? spot.textW
          : Math.max(0, (prArrow.visible ? prArrow.x - Style.space(8) : spot.width - box.side) - x - extras.width - Style.space(8)))
        font.pixelSize: Style.font.bodySmall
        font.bold: true
        color: spot.tone
        style: Text.Raised; styleColor: box.alpha(Theme.solid, 0.8)
        text: spot.it.title
      }
      Plain {
        objectName: "runLabel"
        visible: spot.mount && spot.words !== ""
        x: spot.textX; y: spot.textY + Style.space(16)
        width: Math.min(implicitWidth, spot.textW)
        font.pixelSize: Style.font.bodySmall
        style: Text.Raised; styleColor: box.alpha(Theme.solid, 0.8)
        text: (spot.mark !== "" ? spot.mark + " " : "") + spot.words
      }
      Row {
        id: extras
        x: spot.mount ? spot.textX : name.x + name.width + Style.space(8)
        y: spot.textY + (spot.mount ? Style.space(30) : 0)
        height: Style.space(22)
        spacing: Style.space(spot.mount ? 4 : 8)
        Plain {
          objectName: "runTime"
          anchors.verticalCenter: parent.verticalCenter
          // The pin and the arrow have their place even while they do not show.
          width: spot.mount ? Math.min(implicitWidth, Math.max(0, spot.textW - (load.visible ? load.width + extras.spacing : 0) - (spot.it.job ? 2 * (Style.space(22) + extras.spacing) : 0))) : implicitWidth
          font.pixelSize: Style.font.caption
          color: box.otok.dim(0.7)
          style: Text.Raised; styleColor: box.alpha(Theme.solid, 0.8)
          text: {
            var s = spot.it.steps
            return [spot.mount ? (s ? s.n + "/" + s.of : "") : spot.words && spot.it.testing ? "testovi" : "",
              spot.it.since > 0 ? box.otok.duration(Math.max(60000, box.otok.now - spot.it.since)) : ""].filter(Boolean).join(" · ")
          }
        }
        // How full its conversation is, yellow from 80 % (1.72.0).
        Plain {
          id: load
          objectName: "runLoad"
          readonly property int full: D.isClaude(spot.it.job) ? D.loadOf(spot.it.job) : 0
          anchors.verticalCenter: parent.verticalCenter
          visible: full > 0
          elide: Text.ElideNone
          font.pixelSize: Style.font.caption
          font.bold: true
          color: box.otok.ink(Theme.warning)
          text: full + " %"
        }
        // Under the mouse the job can be held by the clock; a held one keeps its pin.
        Item {
          id: pin
          objectName: "runPin"
          readonly property bool on: !!spot.it.job && box.otok.pinKey === spot.it.job.key
          visible: !!spot.it.job
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(22); height: width
          opacity: on || spot.here ? 1 : 0
          Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; color: pin.on ? Theme.accent : Commons.Color.popups.text; text: pin.on ? "\u{F0403}" : "\u{F0931}" }
          MouseArea {
            id: pinArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: box.hold(spot.rid)
          }
          Tip {
            open: pinArea.containsMouse
            anchors { right: parent.right; bottom: parent.top }
            text: pin.on ? "Otkvači" : "Prikvači uz sat"
          }
        }
        Arrow {
          objectName: "runOpen"
          visible: !!spot.it.job
          anchors.verticalCenter: parent.verticalCenter
          opacity: spot.here ? 1 : 0
          tone: spot.tone
          onClicked: box.open(spot.rid)
        }
      }

      // The pull request: a flag on the summit (in the valley at the end of the row) with a light for each of its checks.
      Item {
        visible: !!spot.pr && spot.mount
        x: spot.peak; y: spot.summit
        Rectangle { x: -width / 2; y: -height; width: Style.space(2); height: Style.space(28); color: Theme.fg(0.8) }
        Canvas {
          readonly property color ink: spot.prTone
          x: 1; y: -Style.space(28)
          width: Style.space(24); height: Style.space(13)
          transform: Scale { xScale: box.moving ? 1 + 0.1 * Math.sin(4 * Math.PI * box.phase) : 1 }
          onInkChanged: requestPaint()
          onPaint: {
            var c = getContext("2d")
            c.reset()
            c.beginPath(); c.moveTo(0, 0); c.lineTo(width, height * 0.55); c.lineTo(0, height); c.closePath()
            c.fillStyle = ink; c.fill()
          }
        }
      }
      Plain {
        id: prText
        objectName: "runPrText"
        visible: !!spot.pr
        // Beside the flag of the only mountain, over it among several.
        readonly property bool beside: spot.mount && spot.alone && spot.peak + Style.space(32) + implicitWidth <= spot.width
        x: !spot.mount ? spot.width - box.side - width : beside ? spot.peak + Style.space(32) : Math.max(0, Math.min(spot.peak - width / 2, spot.width - width))
        y: !spot.mount ? Style.space(spot.dots ? 4 : 9) : spot.summit - Style.space(beside ? 30 : 52)
        width: Math.min(implicitWidth, spot.width)
        font.pixelSize: Style.font.caption
        font.bold: true
        color: spot.prTone
        style: Text.Raised; styleColor: box.alpha(Theme.solid, 0.8)
        text: spot.pr ? ["PR #" + spot.pr.number, box.checks(spot.pr)].filter(Boolean).join(" · ") : ""
      }
      Row {
        visible: spot.dots
        x: !spot.mount ? spot.width - box.side - width : prText.beside ? prText.x : Math.max(0, Math.min(spot.peak - width / 2, spot.width - width))
        y: prText.y + Style.space(16)
        spacing: Style.space(3)
        Repeater {
          model: spot.dots ? spot.pr.total : 0
          Rectangle {
            required property int index
            objectName: "runDot"
            width: Style.space(6); height: width; radius: width / 2
            color: box.alpha(spot.prTone, index < spot.pr.done ? 1 : 0.25)
          }
        }
      }
      MouseArea {
        id: flag
        objectName: "runPr"
        visible: !!spot.pr
        x: spot.mount ? Math.min(prText.x, spot.peak - Style.space(8)) : prText.x
        y: spot.mount ? prText.y : 0
        width: (spot.mount ? Math.max(prText.x + prText.width, spot.peak + Style.space(26)) : prText.x + prText.width) - x
        height: spot.mount ? spot.summit - y + Style.space(4) : spot.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: box.open(spot.pr.key)
      }
      Arrow {
        id: prArrow
        objectName: "runPrOpen"
        visible: !!spot.pr
        x: (spot.mount ? spot.peak - Style.space(4) : prText.x - Style.space(2)) - width
        y: spot.mount ? spot.summit - Style.space(28) : (spot.height - height) / 2
        opacity: spot.here ? 1 : 0
        tone: spot.prTone
        onClicked: box.open(spot.pr.key)
      }
    }
  }
  Plain {
    objectName: "runMore"
    visible: box.model.hidden > 0
    y: box.plan.bottom - box.pad - height
    width: box.width
    height: Style.space(20)
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    font.pixelSize: Style.font.bodySmall
    color: box.otok.dim(0.6)
    text: "+" + box.model.hidden
  }

  component Arrow: Item {
    id: arrow
    required property color tone
    readonly property alias hovered: press.containsMouse
    signal clicked()
    width: Style.space(22); height: width
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; color: arrow.tone; text: "\u{F0054}" }
    MouseArea {
      id: press
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: arrow.clicked()
    }
  }

  // The bubble of the thing under the mouse: all of its name, what goes on and what the job said last. It only shows: it takes
  // no mouse, so what it covers is picked and clicked as if it were not there. It stands across the card from a mountain and
  // over a row of the valley, under it where there is no room over.
  Rectangle {
    id: tip
    objectName: "runTip"
    readonly property var it: box.picked === "" ? null : box.find(box.picked)
    readonly property bool ofPr: !!it && !!it.pr && it.pr.key === box.picked
    readonly property var at: {
      void box.plan; void list.count
      for (var i = 0; it && i < list.count; i++) {
        var l = list.itemAt(i)
        if (l && l.rid === it.id) return { mount: l.mount, top: l.y, bottom: l.y + l.height, x: l.x + l.lx, y: l.ly }
      }
      return null
    }
    visible: box.told && !!it && !!at
    z: 2
    width: Math.min(Style.space(270), box.width - 2 * box.side)
    height: bubble.implicitHeight + Style.space(20)
    x: !at ? 0 : at.mount ? (at.x < box.width / 2 ? box.width - box.side - width : box.side)
      : Math.max(box.side, Math.min(box.pointer - width / 2, box.width - box.side - width))
    y: !at ? 0 : at.mount ? Math.max(box.pad, Math.min(at.y - height / 2, box.plan.bottom - height - box.pad))
      : at.top - height - Style.space(4) >= box.pad ? at.top - height - Style.space(4) : at.bottom
    radius: Theme.radius(Style.space(12))
    color: Theme.solid
    border { width: 1; color: it ? box.alpha(box.colorOf(it), 0.6) : "transparent" }
    Column {
      id: bubble
      x: Style.space(14); y: Style.space(10)
      width: tip.width - 2 * x
      spacing: Style.space(3)
      Plain {
        objectName: "runTipTitle"
        width: parent.width
        wrapMode: Text.Wrap
        maximumLineCount: 3
        font.pixelSize: Style.font.bodySmall
        font.bold: true
        text: !tip.it ? "" : tip.ofPr ? "PR #" + tip.it.pr.number : tip.it.title
      }
      Plain {
        width: parent.width
        visible: text !== ""
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: Style.font.body
        font.bold: true
        color: tip.it ? box.colorOf(tip.it) : Commons.Color.popups.text
        text: !tip.it ? "" : tip.ofPr ? tip.it.pr.title : tip.it.steps ? String(tip.it.steps.text || "") : ""
      }
      Plain {
        objectName: "runTipSaid"
        width: parent.width
        visible: text !== ""
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: Style.font.caption
        color: box.otok.dim(0.6)
        text: !tip.it || tip.ofPr ? "" : tip.it.said
      }
      Plain {
        objectName: "runTipMeta"
        width: parent.width
        visible: text !== ""
        wrapMode: Text.Wrap
        maximumLineCount: 2
        font.pixelSize: Style.font.caption
        color: box.otok.dim(0.75)
        text: {
          var it = tip.it
          if (!it) return ""
          if (tip.ofPr || !it.job) return it.pr.check === "fail" ? "provjere pale" : it.pr.total > 0 ? "provjere " + it.pr.done + "/" + it.pr.total : "provjere traju"
          var does = it.testing ? "testira" : ({ write: "piše", read: "čita", run: "pokreće naredbu", test: "testira" })[it.doing] || ""
          return [it.steps ? it.steps.n + "/" + it.steps.of : "", does, box.otok.duration(Math.max(60000, box.otok.now - it.since)),
            it.agents ? "podagenti " + it.agents.done + "/" + it.agents.n : ""].filter(Boolean).join(" · ")
        }
      }
    }
  }
}
