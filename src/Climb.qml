pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "CardLook.js" as C
import "Running.js" as R

// The look "Uspon" of the card the mouse on the small island opens (1.127.0), the same face as Lines.qml. A job with a plan or with
// tests of known length climbs its own mountain (camps are the steps, the sign of its tool stands where it is, helpers are dots
// beside it), one without walks the valley and shows no progress, a pull request is a flag on the summit and the song is the
// northern light. The mountains, the sky and the stars are painted once; only small things move, while `live`.
CardLook {
  id: box
  tick: 66  // 15 steps a second: what moves is small, and every step draws the whole card anew

  readonly property real pad: Style.space(10)
  readonly property real edge: Style.space(8)  // what the mountains stay clear of, for the round corners of the card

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

  property bool ready: false
  Component.onCompleted: ready = true
  function mix(color, part) { return Qt.tint(Theme.solid, Util.alpha(color, part)) }

  // The path up a mountain: parts of the way across (x) and of the height (y).
  readonly property var way: [[0, 0], [0.15, 0.12], [0.33, 0.3], [0.45, 0.4], [0.62, 0.63], [0.75, 0.74], [0.88, 0.9], [1, 1]]
  function rise(p) {
    for (var i = 1; i < way.length; i++) if (p <= way[i][0]) {
      var a = way[i - 1], b = way[i]
      return a[1] + (b[1] - a[1]) * (p - a[0]) / (b[0] - a[0])
    }
    return 1
  }

  // The night: sky, stars, far ridges, the valley floor and, while a song plays, the northern light. Painted to the edges of the
  // card and inside its round corners, once, and again only when one of these changes.
  Canvas {
    id: night
    objectName: "runNight"
    readonly property real up: box.atTop ? box.bleed : 0
    readonly property real down: box.atBottom ? box.bleed : 0
    x: 1; y: 1 - up
    width: Math.max(1, box.width - 2)
    height: Math.max(1, box.height + up + down - 2)
    readonly property real horizon: (box.plan.mounts.length ? box.plan.base : box.plan.valley) + up
    readonly property color skyTop: box.mix(Theme.run, 0.08)
    readonly property color skyLow: box.mix(Theme.run, 0.22)
    readonly property color far: box.mix(Theme.run, 0.17)
    readonly property color floor: Theme.light ? Qt.tint(Theme.solid, Theme.fg(0.07)) : Qt.tint(Theme.solid, Qt.rgba(0, 0, 0, 0.35))
    readonly property color star: Theme.fg(0.5)
    readonly property string spec: [width, height, horizon, box.atTop, box.atBottom, !!box.song, skyTop, skyLow, far, floor, star, Theme.violet, Theme.done, Theme.attention].join()
    onSpecChanged: requestPaint()
    onPaint: {
      var c = getContext("2d"), w = width, h = height, low = horizon
      c.reset()
      var r = Math.max(0, Theme.radius(Style.space(24)) - 1)
      // Round only where it meets a corner of the card.
      var top = box.atTop ? r : 0, bottom = box.atBottom ? r : 0
      c.beginPath(); c.moveTo(top, 0)
      c.arcTo(w, 0, w, h, top); c.arcTo(w, h, 0, h, bottom); c.arcTo(0, h, 0, 0, bottom); c.arcTo(0, 0, w, 0, top)
      c.closePath(); c.clip()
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
    CardParts.Song {
      card: box
      words: parent.width * 0.6 - width - gap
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
      readonly property var it: keyed.row(rid) || R.blank(rid)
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
      readonly property real textX: mount ? (alone ? box.side - x : Style.space(4)) : lx + Style.space(28)
      readonly property real textY: mount ? (alone ? summit + Style.space(22) : base + Style.space(6)) : height / 2 - Style.space(11)
      readonly property real textW: mount ? (alone ? width * 0.3 : width - Style.space(8)) : 0
      readonly property real pinY: !mount ? textY : alone ? textY + Style.space(52) : base - Style.space(26)  // of the pin and the arrow
      readonly property string words: {
        if (it.testing) return box.testWords(percent)
        return it.steps ? String(it.steps.text || "") : ""
      }
      readonly property string mark: box.markOf(it)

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
        onPointChanged: box.mouseOn(hover, spot.x)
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
        model: spot.mount && spot.it.steps && spot.percent === null && spot.it.steps.of <= C.MOST_STATIONS ? spot.it.steps.of : 0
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
          objectName: "runFace"
          anchors.centerIn: parent
          color: "transparent"  // the ring is its ground: a wide sign ("amp") would cover it
          compact: true
          cut: Theme.solid
          d: box.face(spot.it.job)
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
          : Math.max(0, (prArrow.visible ? prArrow.x - Style.space(8) : spot.width - box.side) - x - spot.after - Style.space(8)))
        font.pixelSize: Style.font.bodySmall
        font.bold: true
        color: spot.tone
        style: Text.Raised; styleColor: box.alpha(Theme.solid, 0.8)
        text: spot.it.title
      }
      Plain {
        id: label
        objectName: "runLabel"
        visible: spot.mount && spot.words !== ""
        x: spot.textX; y: spot.textY + Style.space(16)
        // How full the conversation is stands after it.
        width: Math.min(implicitWidth, Math.max(0, spot.textW - (load.visible ? load.width + Style.space(4) : 0)))
        font.pixelSize: Style.font.bodySmall
        style: Text.Raised; styleColor: box.alpha(Theme.solid, 0.8)
        text: (spot.mark !== "" ? spot.mark + " " : "") + spot.words
      }
      // The time, how full the conversation is, the pin and the arrow. In the valley one after another, after the name. On a
      // mountain the time stands alone under the step and says less where it must, how full is beside the step, and the pin and
      // the arrow are at the foot of the mountain (under the time where there is one mountain), where nothing else is.
      readonly property real after: time.width + (load.visible ? load.width + Style.space(8) : 0) + (it.job ? 2 * Style.space(30) : 0)
      Plain {
        id: time
        objectName: "runTime"
        x: spot.mount ? spot.textX : name.x + name.width + Style.space(8)
        y: spot.textY + (spot.mount ? Style.space(30) : 0) + (Style.space(22) - height) / 2
        width: spot.mount ? Math.min(implicitWidth, spot.textW) : implicitWidth
        font.pixelSize: Style.font.caption
        color: box.otok.dim(0.7)
        style: Text.Raised; styleColor: box.alpha(Theme.solid, 0.8)
        text: {
          var s = spot.it.steps, lasted = box.lasted(spot.it.since)
          if (!spot.mount) return [spot.words && spot.it.testing ? "testovi" : "", lasted].filter(Boolean).join(" · ")
          return box.fitting([[s ? s.n + "/" + s.of : "", lasted].filter(Boolean).join(" · "), lasted], spot.textW)
        }
      }
      CardParts.Load {
        id: load
        card: box
        job: spot.it.job
        x: spot.mount ? spot.textX + (label.visible ? label.width + Style.space(4) : 0) : time.x + time.width + Style.space(8)
        y: spot.mount ? label.y + (label.height - height) / 2 : time.y + (time.height - height) / 2
      }
      CardParts.Pin {
        id: pin
        card: box
        job: spot.it.job
        here: spot.here
        over: true
        x: !spot.mount ? (load.visible ? load.x + load.width : time.x + time.width) + Style.space(8)
          : spot.alone ? spot.textX : spot.textX + spot.textW - Style.space(48)
        y: spot.pinY
        onClicked: box.hold(spot.rid)
      }
      CardParts.Arrow {
        objectName: "runOpen"
        visible: !!spot.it.job
        x: pin.x + pin.width + Style.space(spot.mount ? 4 : 8)
        y: pin.y
        opacity: spot.here ? 1 : 0
        tone: spot.tone
        onClicked: box.open(spot.rid)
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
        text: spot.pr ? box.prWords(spot.pr) : ""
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
      CardParts.Arrow {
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

  // The bubble stands across the card from a mountain and over a row of the valley, under it where there is no room over. It
  // never lies over the name, the pin or the arrow of its own: of the only mountain it stands beside the words, of several over
  // the foot of them, and for a pull request under its flag.
  CardParts.Bubble {
    id: tip
    card: box
    readonly property var at: {
      void box.plan; void list.count
      for (var i = 0; it && i < list.count; i++) {
        var l = list.itemAt(i)
        if (l && l.rid === it.id) return { mount: l.mount, top: l.y, bottom: l.y + l.height, x: l.x + l.lx, y: l.ly,
          beside: l.mount && l.alone ? l.x + l.textX + l.textW + Style.space(8) : 0,  // where the words of the only mountain end
          floor: l.alone ? box.plan.bottom - box.pad : l.pinY - Style.space(4), flag: l.summit - Style.space(2) }
      }
      return null
    }
    visible: box.told && !!it && !!at
    width: Math.min(Style.space(270), box.width - box.side - Math.max(box.side, at ? at.beside : 0))
    x: !at ? 0 : at.mount ? (at.beside > 0 || at.x < box.width / 2 ? box.width - box.side - width : box.side)
      : Math.max(box.side, Math.min(box.pointer - width / 2, box.width - box.side - width))
    y: !at ? 0 : at.mount ? Math.max(box.pad, Math.min(at.floor - height, Math.max(ofPr ? at.flag : box.pad, at.y - height / 2)))
      : at.top - height - Style.space(4) >= box.pad ? at.top - height - Style.space(4) : at.bottom
  }
}
