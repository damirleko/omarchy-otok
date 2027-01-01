import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Buttons.js" as B
import "Doing.js" as D
import "Wave.js" as W

// A left click on the pill (1.115.0): separate drops of glass instead of one card. One for each question, error, agent that
// works, the recording, the timer and what plays; from the fifth on, a small "+N" (a question is never behind it).
// The drops are children of this item, which lies over the whole window: the blur and the clicks follow their own boxes
// (Island.qml), so they are placed by x and y, never moved by a parent or a transform.
Item {
  id: drops
  required property var otok
  required property bool open  // the island is open (and not on its way out)
  property bool wanted: true  // false while it closes
  property real midX: width / 2
  property real firstY: 0  // where the first row begins
  property point spout: Qt.point(midX, firstY)  // where the drops come off the pill
  property real mostHeight: height - firstY
  signal hoverChanged(bool hovered)
  signal openAll()

  readonly property int most: 4
  readonly property real rowWidth: Style.space(400)
  readonly property real gapX: Style.space(8)
  readonly property real gapY: Style.space(10)
  readonly property bool still: Style.reduceMotion

  // ---- which drops there are

  // A question has the same id in the group of the older ones and outside it, so that its drop (and what is written there) stays.
  function jobEntry(prefix, kind, rank) { return function(j) { return { id: prefix + j.key, kind: kind, key: j.key, rank: rank } } }
  // Questions that stood on their own opened, or with words written: they get no older under the mouse, until the drops close.
  property var held: []
  function hold(keys) {
    var more = keys.filter(function(k) { return k !== "" && held.indexOf(k) < 0 })
    if (more.length) held = held.concat(more)
  }
  // The older questions that are in one drop (Service.grouped, less those held).
  readonly property var older: {
    var l = otok.grouped().filter(function(j) { return drops.held.indexOf(j.key) < 0 })
    return l.length < 2 ? [] : l
  }
  readonly property var found: {
    var o = drops.otok
    var asks = o.wait.slice().reverse()
    // The older questions in one small drop, as in their row of the card (Service.grouped); "older" gives each its own.
    var old = drops.older
    var q = asks.filter(function(j) { return j.kind !== "error" && old.indexOf(j) < 0 }).map(jobEntry("q:", "ask", 0))
    if (old.length) {
      q.push({ id: "older", kind: "older", count: old.length, rank: 1 })
      if (o.olderOpen) q = q.concat(old.map(jobEntry("q:", "ask", 2)))
    }
    var others = asks.filter(function(j) { return j.kind === "error" }).map(jobEntry("e:", "error", 3))
    others = others.concat(o.busy.map(jobEntry("w:", "work", 4)))
    if (o.filming) others.push({ id: "rec", kind: "rec", rank: 5 })
    if (o.timerOn && o.timerHeld) others.push({ id: "timer", kind: "timer", rank: 6 })
    if (o.music && o.musicHeld) others.push({ id: "music", kind: "music", rank: 7 })
    return { asks: q, others: others }
  }
  property var list: []
  property var openKeys: []  // the questions that are opened
  // What stays keeps its place: a new one comes after those of its kind, so nothing moves in above an open question.
  // The opened questions, each as it reads now: another one in its place, or other answers, is not the same to click on.
  property var openSeen: []
  function openedNow(keys) {
    return otok.wait.filter(function(j) { return j.kind !== "error" && (!!j.perm || keys.indexOf(j.key) >= 0) })
      .map(function(j) { return [j.key, j.ask || "", (j.options || []).join("|")].join("\n") })
  }
  function rebuild() {
    // On the way out they stay as they were.
    if (!wanted && list.length) return
    var f = found, all = f.asks.concat(f.others)
    var was = list.map(function(e) { return e.id })
    var at = function(e) { var i = was.indexOf(e.id); return i < 0 ? was.length : i }
    all = all.map(function(e, i) { return [e, i] })
      .sort(function(a, b) { return a[0].rank - b[0].rank || at(a[0]) - at(b[0]) || a[1] - b[1] })
      .map(function(x) { return x[0] })
    var isAsk = function(e) { return e.kind === "ask" || e.kind === "older" }
    var asks = all.filter(isAsk), rest = all.filter(function(e) { return !isAsk(e) })
    var room = Math.max(0, most - asks.length)
    var shown = asks.concat(rest.slice(0, room))
    if (rest.length > room) shown.push({ id: "more", kind: "more", count: rest.length - room })
    var questions = asks.filter(function(e) { return e.kind === "ask" })
    var keys = openKeys.filter(function(k) { return questions.some(function(e) { return e.key === k }) })
    if (!keys.length && questions.length) keys = [questions[0].key]
    if (keys.join("\n") !== openKeys.join("\n")) openKeys = keys
    // A question that moved, got another one above it, or opened here by itself takes no click at once.
    var opened = openedNow(keys)
    if (list.length && (asks.some(function(e) { var i = was.indexOf(e.id); return i >= 0 && shown.indexOf(e) !== i })
        || opened.some(function(q) { return openSeen.indexOf(q) < 0 }))) otok.moved()
    openSeen = opened
    list = shown
    hold(shown.filter(function(e) { return e.kind === "ask" && e.rank === 0 && (keys.indexOf(e.key) >= 0 || e.key === otok.typingKey) })
      .map(function(e) { return e.key }))
  }
  onFoundChanged: Qt.callLater(rebuild)
  onOpenChanged: if (open) { rebuild(); if (!still) Qt.callLater(unfold) }
  // Opened again while they were on the way out: `open` may turn before `wanted` does.
  onWantedChanged: if (wanted) { held = []; Qt.callLater(rebuild) }
  Component.onCompleted: rebuild()

  function jobOf(entry) {
    var from = entry.kind === "work" ? otok.busy : otok.wait
    return from.find(function(j) { return j.key === entry.key }) || null
  }
  function openQuestion(job, wide) {
    // The one before closes, unless something is written in it.
    var written = otok.typed.trim() !== ""
    var keep = openKeys.filter(function(k) { return k === otok.typingKey && written })
    if (!keep.length && otok.typingKey !== "") otok.stopTyping()
    openKeys = keep.concat([job.key])
    if (list.some(function(e) { return e.key === job.key && e.rank === 0 })) hold([job.key])
    openSeen = openedNow(openKeys)
    // The drops shift under the mouse: the second click of a double click must not answer or open anything.
    otok.moved()
    if (wide) otok.startReply(job)
    // With nothing offered there is only the field; not over words written for another question.
    else if (!(job.options || []).length && !keep.some(function(k) { return k !== job.key })) otok.startTyping(job)
  }

  // ---- where they stand

  property real total: 0  // how high they all are
  property real scroll: 0  // only when there are more than the screen takes
  onTotalChanged: scroll = Math.max(0, Math.min(scroll, total - mostHeight))
  function roll(delta) { scroll = Math.max(0, Math.min(scroll - delta, total - mostHeight)) }
  function place() {
    var rows = [], row = null
    for (var i = 0; i < items.count; i++) {
      var it = items.itemAt(i)
      if (!it || !it.wantW) continue
      if (!row || row.width + gapX + it.wantW > rowWidth) { row = { items: [it], width: it.wantW, height: it.wantH }; rows.push(row) }
      else { row.items.push(it); row.width += gapX + it.wantW; row.height = Math.max(row.height, it.wantH) }
    }
    var y = 0
    rows.forEach(function(r) {
      var x = Math.round(midX - r.width / 2)
      r.items.forEach(function(it) {
        it.tx = x; it.ty = y + Math.round((r.height - it.wantH) / 2); it.tw = it.wantW; it.th = it.wantH
        it.placed = true
        x += it.wantW + gapX
      })
      y += r.height + gapY
    })
    total = Math.max(0, y - gapY)
  }
  function replace() { Qt.callLater(place) }
  onMidXChanged: replace()
  function unfold() { for (var i = 0; i < items.count; i++) if (items.itemAt(i)) items.itemAt(i).unfold(i) }

  // ---- the blur and the clicks

  property var boxes: []
  function regather() {
    var l = []
    for (var i = 0; i < items.count; i++) if (items.itemAt(i)) l.push(items.itemAt(i))
    boxes = l
  }
  property Component part: Component { Region {} }
  property var made: []
  property var blurRegions: []
  property var clickRegions: []
  function remake() {
    var old = made, blur = [], click = []
    boxes.forEach(function(b) {
      [blur, click].forEach(function(into) {
        var r = part.createObject(drops, { item: b })
        r.radius = Qt.binding(function() { return Math.round(b.radius) })
        into.push(r)
      })
    })
    made = blur.concat(click)
    blurRegions = blur
    clickRegions = click
    old.forEach(function(r) { r.destroy() })
  }
  onBoxesChanged: remake()

  property int over: 0  // how many of them are under the mouse (one, or none between two)
  onOverChanged: hoverChanged(over > 0)

  KeyedModel { id: keyed; source: drops.list }
  Repeater {
    id: items
    model: keyed
    onItemAdded: { drops.regather(); drops.replace() }
    onItemRemoved: { drops.regather(); drops.replace() }

    delegate: ClippingRectangle {
      id: cap
      required property string rid
      required property int index
      readonly property var entry: keyed.row(rid) || ({ id: rid, kind: "", key: "" })
      objectName: "drop-" + entry.kind
      readonly property bool isJob: entry.kind === "ask" || entry.kind === "error" || entry.kind === "work"
      // The last the job was, for a drop on its way out.
      readonly property var live: isJob ? drops.jobOf(entry) : null
      property var job: null
      onLiveChanged: if (live) job = live

      readonly property real wantW: body.item ? body.item.wantW : 0
      readonly property real wantH: body.item ? body.item.wantH : 0
      onWantWChanged: drops.replace()
      onWantHChanged: drops.replace()
      onIndexChanged: drops.replace()
      property real tx: 0
      property real ty: 0
      property real tw: 0
      property real th: 0
      property bool placed: false
      // 0 at the pill, 1 in its place.
      property real t: drops.still ? 1 : 0
      property bool settled: false  // from now on it slides to a new place
      function unfold(n) { if (t > 0) return; come.delay = n * 60; come.restart() }
      onPlacedChanged: if (placed && drops.open) { settled = true; if (t === 0 && !come.running) { come.delay = 0; come.restart() } }
      SequentialAnimation {
        id: come
        property int delay: 0
        PauseAnimation { duration: Style.duration(come.delay) }
        NumberAnimation { target: cap; property: "t"; to: 1; duration: Style.duration(320); easing.type: Easing.OutCubic }
        ScriptAction { script: cap.settled = true }
      }
      component Slide: Behavior { enabled: cap.settled && !drops.still; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
      Slide on tx {}
      Slide on ty {}
      Slide on tw {}
      Slide on th {}
      function mix(a, b) { return a + (b - a) * t }
      readonly property real seed: Style.space(20)
      // Rolled partly out, a drop is cut at the edge; its box is what is left, for the blur and the clicks too. It is
      // never hidden for that: a hidden field forgets what is written in it.
      readonly property real fullY: Math.round(mix(drops.spout.y - seed / 2, drops.firstY + ty - drops.scroll))
      readonly property real fullH: Math.round(mix(seed, th))
      readonly property bool cuts: t === 1 && drops.total > drops.mostHeight
      readonly property real cut: cuts ? Math.max(0, Math.min(fullH, drops.firstY - fullY)) : 0
      readonly property real cutEnd: cuts ? Math.max(0, Math.min(fullH - cut, fullY + fullH - drops.firstY - drops.mostHeight)) : 0
      x: Math.round(mix(drops.spout.x - seed / 2, tx))
      y: fullY + cut
      width: Math.round(mix(seed, tw))
      height: fullH - cut - cutEnd
      visible: placed
      opacity: drops.open ? 1 : 0
      Behavior on opacity { enabled: !drops.still; NumberAnimation { duration: Style.duration(120) } }

      // The tint of its state over the glass; "" is none.
      readonly property color tint: entry.kind === "ask" ? drops.otok.attention : entry.kind === "error" || entry.kind === "rec" ? Theme.urgent : "transparent"
      readonly property bool tinted: tint.a > 0
      readonly property real round: body.item && body.item.round !== undefined ? body.item.round : height / 2
      radius: Theme.radius(Math.min(fullH / 2, height / 2, round))
      color: drops.otok.cardGround

      // The words under the drop: a sign or a button of it (`pointed`), else what the drop itself has to say.
      property string pointed: ""
      // The one it leaves may say so after the one it comes to.
      function point(on, text) { if (on) pointed = text; else if (pointed === text) pointed = "" }
      readonly property string said: !aim.hovered ? "" : pointed || (body.item && body.item.about) || ""
      onSaidChanged: drops.hint(cap, said)

      HoverHandler {
        id: aim
        onHoveredChanged: drops.over = Math.max(0, drops.over + (hovered ? 1 : -1))
      }
      Component.onDestruction: if (aim.hovered) drops.over = Math.max(0, drops.over - 1)
      WheelHandler { enabled: drops.total > drops.mostHeight; onWheel: function(e) { drops.roll(e.angleDelta.y / 2) } }
      // A click on an empty place of a drop is the drop's, not one beside it.
      MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

      Rectangle {
        visible: cap.tinted && !Theme.wire
        anchors.fill: parent
        gradient: Gradient {
          orientation: cap.round < cap.height / 2 ? Gradient.Vertical : Gradient.Horizontal
          GradientStop { position: 0; color: Util.alpha(cap.tint, 0.24) }
          GradientStop { position: 1; color: Util.alpha(cap.tint, 0.07) }
        }
      }

      Loader {
        id: body
        y: -cap.cut
        width: cap.tw
        height: cap.th
        // The words come when the drop is nearly whole.
        opacity: Math.max(0, Math.min(1, (cap.t - 0.6) / 0.4))
        sourceComponent: !cap.isJob ? (cap.entry.kind === "rec" ? recBody : cap.entry.kind === "timer" ? timerBody : cap.entry.kind === "music" ? musicBody : cap.entry.kind === "more" ? moreBody : cap.entry.kind === "older" ? olderBody : null)
          : !cap.job ? null : cap.entry.kind === "work" ? workBody : cap.entry.kind === "error" ? errorBody : askBody
      }

      Rectangle {
        objectName: "dropRim"
        anchors.fill: parent
        radius: cap.radius
        color: "transparent"
        border { width: 1; color: Theme.edge(cap.tinted ? Util.alpha(cap.tint, 0.55) : Theme.rim, false, false, cap.tinted ? cap.tint : "") }
      }

      // ---- who it is: the face in the ring of the steps of its plan

      component Who: Item {
        id: who
        property real size: Style.space(36)
        property color tone: Theme.accent
        readonly property var steps: D.stepsOf(cap.job)
        readonly property int parts: steps && steps.of <= 12 ? steps.of : 1
        readonly property real line: size > Style.space(40) ? Style.space(3) : Style.space(2.5)
        width: size; height: size
        Repeater {
          model: who.parts
          Shape {
            required property int index
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
              strokeColor: !who.steps || (who.parts > 1 ? index < who.steps.n : true) ? who.tone : Theme.stroke(0.2)
              strokeWidth: who.line; fillColor: "transparent"; capStyle: ShapePath.RoundCap
              PathAngleArc {
                readonly property real gap: who.parts > 1 ? 14 : 0
                centerX: who.size / 2; centerY: who.size / 2
                radiusX: (who.size - who.line) / 2; radiusY: radiusX
                startAngle: -90 + index * 360 / who.parts + gap / 2
                sweepAngle: 360 / who.parts - gap
              }
            }
          }
        }
        MiniFace {
          anchors.centerIn: parent
          width: who.size - 2 * (who.line + Style.space(3)); height: width
          d: cap.job ? { avatar: cap.job.avatar, worker: cap.job.worker === true, appIcon: drops.otok.appIcon(cap.job), mark: "" } : null
          cut: Theme.solid
        }
        Image {
          readonly property string icon: cap.job ? drops.otok.appBadge(cap.job) || "" : ""
          visible: icon !== ""
          x: who.width - width; y: who.height - height
          width: who.size * 0.36; height: width
          source: icon
          sourceSize: Qt.size(width * 2, height * 2)
          mipmap: true
        }
      }
      component Words: Column {
        id: words
        property string title
        property string sub
        property real size: Style.font.bodySmall
        property int lines: 1
        readonly property string whole: head.truncated ? title : ""  // the title, when it is cut
        readonly property real natural: Math.ceil(Math.max(head.implicitWidth, under.visible ? under.implicitWidth : 0))
        Plain { id: head; objectName: "dropTitle"; width: parent.width; font.pixelSize: words.size; font.bold: true; text: words.title; wrapMode: words.lines > 1 ? Text.Wrap : Text.NoWrap; maximumLineCount: words.lines }
        Plain { id: under; objectName: "dropSub"; visible: text !== ""; width: parent.width; font.pixelSize: Style.font.bodySmall; color: drops.otok.dim(0.8); text: words.sub }
      }
      component Body: Item {
        property real wantW: 0
        property real wantH: Style.space(46)
        property string about: ""  // said on the mouse
      }

      // ---- a question

      Component {
        id: askBody
        Body {
          id: quest  // not "ask": IslandRow has a property of that name
          objectName: "dropAsk"
          readonly property var otok: drops.otok
          readonly property var job: cap.job
          // Darker than other signs on a light theme without a palette: the ring needs 3 : 1 on the glass.
          readonly property color ring: Theme.light && !Theme.paletted(Theme.name) ? Qt.darker(otok.attention, 1.9) : otok.ink(otok.attention)
          readonly property bool opened: !!job.perm || drops.openKeys.indexOf(job.key) >= 0
          readonly property var v: otok.view(job)
          readonly property bool wide: !!job.perm || !!v  // today's content (IslandRow)
          readonly property bool answerable: !!job.to
          readonly property string topic: String(job.where || job.text || "")
          readonly property string words: String(job.ask || "")
          readonly property bool wordy: wide && [words, job.said || ""].concat(job.options || [], job.notes || []).join("").length > 450
          wantW: !opened ? Math.min(drops.rowWidth, Math.max(Style.space(340), Style.space(6 + 48 + 11 + 15) + brief.natural + (go.visible ? go.width + Style.space(12) : 0)))
            : wide ? Style.space(wordy ? 600 : 400) : Style.space(380)
          wantH: !opened ? Style.space(60) : wide ? (row.item ? row.item.height + Style.space(8) : Style.space(60)) : single.y + single.height + Style.space(12)
          readonly property real round: opened ? Style.space(wide ? 24 : 30) : wantH / 2
          // How full the conversation is (from 80 %) and what the agent said last.
          about: [D.loadTip(D.loadOf(job), otok.percent), job.said].filter(Boolean).join(" · ")

          // Closed, a click opens its chat and a right click puts it aside, as on its row. Opened, only its face and title do
          // (and the sign "Otvori"): a click beside an answer or the field does nothing.
          component Open: MouseArea {
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(e) { if (e.button === Qt.LeftButton) quest.otok.openJob(quest.job); else quest.otok.settle(quest.job, false) }
          }
          Open { anchors.fill: parent; visible: !quest.opened }

          // Closed: its topic and "Odgovori".
          Who { visible: !quest.opened; x: Style.space(6); anchors.verticalCenter: parent.verticalCenter; size: Style.space(48); tone: quest.ring }
          Words {
            id: brief
            visible: !quest.opened
            x: Style.space(65); anchors.verticalCenter: parent.verticalCenter
            width: quest.width - x - (go.visible ? go.width + Style.space(27) : Style.space(15))
            size: Style.font.subtitle; lines: 2
            title: quest.topic
          }
          Chip {
            id: go
            objectName: "dropReply"
            visible: !quest.opened
            anchors { right: parent.right; rightMargin: Style.space(15); verticalCenter: parent.verticalCenter }
            tint: quest.otok.attention; glow: 0.28
            text: quest.answerable ? "Odgovori" : quest.otok.openLabel(quest.job, false)
            onClicked: if (quest.answerable) drops.openQuestion(quest.job, quest.wide); else quest.otok.openJob(quest.job)
          }

          // Several questions, several answers, or a permission: today's row, in a wider drop.
          Loader {
            id: row
            y: Style.space(4)
            width: parent.width
            active: quest.opened && quest.wide
            sourceComponent: IslandRow {
              otok: quest.otok; kind: "need"; jobs: [quest.job]; live: drops.open; big: true; alone: true; inset: Style.space(16)
              onAskHintChanged: cap.pointed = askHint
            }
          }

          // One question, one answer: the question, and its answers as buttons.
          Column {
            id: single
            visible: quest.opened && !quest.wide
            x: Style.space(14); y: Style.space(6)
            width: parent.width - 2 * x
            spacing: Style.space(6)
            readonly property string reply: quest.otok.replies[quest.job.key] || ""
            readonly property bool sending: reply === "sending"
            readonly property bool busy: sending || reply === "sent"
            readonly property bool typing: quest.answerable && quest.otok.typingKey === quest.job.key
            readonly property string picked: quest.otok.picks[quest.job.key] || ""
            readonly property var options: quest.job.options || []
            readonly property bool own: reply === "sent" && options.indexOf(picked) < 0  // his own words
            Item {
              x: -Style.space(8)
              width: parent.width + Style.space(8)
              height: Math.max(Style.space(50), said.implicitHeight)
              Open { width: parent.width - marks.width - Style.space(8); height: parent.height }
              Who { anchors.verticalCenter: parent.verticalCenter; size: Style.space(50); tone: quest.ring }
              Words {
                id: said
                x: Style.space(61); anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - marks.width - Style.space(8)
                size: Style.font.title; lines: 12
                title: quest.words || quest.topic
                sub: quest.words && quest.topic !== quest.words ? quest.topic : quest.otok.alertTitle(quest.job)
              }
              Row {
                id: marks
                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                spacing: Style.space(B.GAP)
                Chip { objectName: "dropOwn"; visible: quest.answerable && !single.busy; height: Style.space(B.INLINE); glyph: "\u{F03EB}"; hue: Theme.own; ink: Theme.light && !Theme.paletted(Theme.name) ? Qt.darker(Theme.own, 2.2) : Theme.ink(Theme.own); tip: "Drugo\u2026"; bubble: false; onHoveredChanged: cap.point(hovered, tip); onClicked: if (Date.now() - quest.otok.movedAt > 400) quest.otok.startTyping(quest.job) }
                Chip { objectName: "dropOpen"; height: Style.space(B.INLINE); glyph: "\u{F03CC}"; hue: Theme.open; tip: quest.otok.openLabel(quest.job, false); bubble: false; onHoveredChanged: cap.point(hovered, tip); onClicked: if (Date.now() - quest.otok.movedAt > 400) quest.otok.openJob(quest.job) }
              }
            }
            Repeater {
              model: !quest.answerable || single.typing ? [] : single.own ? [single.picked] : single.options
              Answer {
                objectName: "answer"
                required property var modelData
                required index
                width: single.width
                text: modelData
                note: single.own ? "" : (quest.job.notes || [])[index] || ""
                best: !single.own && quest.job.best === index
                tint: quest.otok.attention
                filledInk: quest.otok.filledInk
                enabled: !single.busy
                picked: single.busy && modelData === single.picked
                onClicked: quest.otok.click(quest.job, modelData)
              }
            }
            AnswerField {
              visible: single.typing
              tint: quest.otok.attention
              otok: quest.otok; job: quest.job
              sending: single.sending; typing: single.typing
            }
            Plain {
              visible: single.reply !== "" && !single.busy
              width: parent.width
              font.pixelSize: Style.font.bodySmall
              color: quest.otok.ink(Theme.urgent)
              text: "Nije poslano: " + single.reply
            }
          }
        }
      }

      // ---- an error: a red ring, the title and why

      Component {
        id: errorBody
        Body {
          wantW: Math.min(drops.rowWidth, Math.max(Style.space(340), Style.space(6 + 48 + 11 + 15 + 28 + 12) + words.natural))
          wantH: Style.space(60)
          about: [words.whole, cap.job.said].filter(Boolean).join(" · ")
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: function(e) { if (e.button === Qt.LeftButton) drops.otok.openJob(cap.job); else drops.otok.settle(cap.job, false) }
          }
          Who { x: Style.space(6); anchors.verticalCenter: parent.verticalCenter; size: Style.space(48); tone: Theme.urgent }
          Words {
            id: words
            x: Style.space(65); anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - Style.space(55)
            size: Style.font.subtitle
            title: String(cap.job.where || cap.job.name || "")
            sub: String(cap.job.text || "")
          }
          Chip {
            objectName: "dropLook"
            anchors { right: parent.right; rightMargin: Style.space(15); verticalCenter: parent.verticalCenter }
            glyph: "\u{F0208}"; tip: "Pogledaj"; bubble: false
            onHoveredChanged: cap.point(hovered, tip)
            onClicked: drops.otok.openJob(cap.job)
          }
        }
      }

      // ---- an agent that works

      Component {
        id: workBody
        Body {
          id: work
          readonly property var otok: drops.otok
          readonly property bool big: cap.index === 0
          readonly property var testing: D.testingOf(cap.job)
          readonly property var agents: D.agentsOf(cap.job)
          readonly property real face: Style.space(big ? 48 : 36)
          readonly property real endW: doing.visible ? doing.width + Style.space(12) : 0
          wantW: Math.min(drops.rowWidth, Math.max(big ? Style.space(340) : 0, Style.space(5 + 11 + 16) + face + words.natural + endW))
          wantH: Style.space(big ? 60 : 46)
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: work.otok.openJob(cap.job) }
          Who {
            x: Style.space(work.big ? 6 : 5); anchors.verticalCenter: parent.verticalCenter
            size: work.face
            tone: work.otok.now - cap.job.since > work.otok.longMs ? work.otok.ink(Theme.warning) : Theme.accent
          }
          Words {
            id: words
            x: Style.space(work.big ? 17 : 16) + work.face; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - work.endW - Style.space(15)
            size: work.big ? Style.font.subtitle : Style.font.bodySmall
            title: String(cap.job.text || cap.job.name || "")
          }
          Doing {
            id: doing
            anchors { right: parent.right; rightMargin: Style.space(15); verticalCenter: parent.verticalCenter }
            otok: work.otok
            prefix: "drop"
            agents: work.agents
            sign: work.testing ? "test" : ""
            live: drops.open
          }
          Rectangle {
            objectName: "dropTest"
            visible: !!work.testing && work.testing.expect > 0
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Style.space(28); rightMargin: Style.space(28) }
            height: Style.space(3)
            color: Theme.stroke(0.14)
            Rectangle {
              objectName: "dropTestFill"
              width: work.testing ? parent.width * D.testFill((work.otok.now - work.testing.since) / 1000, work.testing.expect) : 0
              height: parent.height; color: work.otok.ink(Theme.green)
            }
          }
          // The cut title, how full the conversation is and what it said last.
          about: [words.whole, D.loadTip(D.loadOf(cap.job), otok.percent), D.stepTip(D.stepsOf(cap.job)), otok.duration(Math.max(0, otok.now - cap.job.since)), cap.job.said].filter(Boolean).join(" · ")
        }
      }

      // ---- the recording

      Component {
        id: recBody
        Body {
          wantW: Style.space(6 + 48 + 11 + 12 + 28 + 15) + Math.ceil(time.implicitWidth)
          wantH: Style.space(60)
          Rectangle {
            x: Style.space(6); anchors.verticalCenter: parent.verticalCenter
            width: Style.space(48); height: width; radius: Theme.dot(width)
            color: Util.alpha(Theme.urgent, 0.18)
            Beat { id: pulse; beating: drops.open }
            Rectangle { anchors.centerIn: parent; width: Style.space(16); height: width; radius: Theme.dot(width); color: Theme.urgent; opacity: 1 - 0.6 * pulse.value }
          }
          Plain { id: time; x: Style.space(65); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.heading * 1.25; font.bold: true; text: drops.otok.film.recTime }
          Chip {
            objectName: "dropStop"
            anchors { right: parent.right; rightMargin: Style.space(15); verticalCenter: parent.verticalCenter }
            glyph: "\u{F04DB}"; tip: "Zaustavi"; bubble: false; tint: Theme.urgent; glow: 1; ink: drops.otok.filledInk
            onHoveredChanged: cap.point(hovered, tip)
            onClicked: drops.otok.stopFilm()
          }
        }
      }

      // ---- the timer

      Component {
        id: timerBody
        Body {
          id: count
          readonly property var otok: drops.otok
          property double now: Date.now()
          Timer { interval: 1000; repeat: true; triggeredOnStart: true; running: drops.open && otok.timerEnd > 0; onTriggered: count.now = Date.now() }
          readonly property double remaining: !otok.timerOn ? 0 : otok.timerPaused ? otok.timerLeft : Math.max(0, otok.timerEnd - now)
          wantW: Style.space(6 + 48 + 11 + 12 + 28 + 6 + 28 + 15) + Math.ceil(clock.implicitWidth)
          wantH: Style.space(60)
          MusicInfo { id: format; otok: drops.otok; active: false }
          Gauge {
            // The ring is drawn inside (Gauge): this size gives it the 48 of the ring of an agent.
            x: Style.space(2.5); anchors.verticalCenter: parent.verticalCenter
            width: Style.space(55); height: width; line: Style.space(3.5)
            tint: Theme.accent
            pct: otok.timerTotal > 0 ? 100 * count.remaining / otok.timerTotal : 0
            Glyph { font.pixelSize: Style.font.heading; text: "\u{F051B}" }
          }
          Plain { id: clock; objectName: "dropTimerLeft"; x: Style.space(65); anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; font.pixelSize: Style.font.heading; font.bold: true; text: format.clock(Math.ceil(count.remaining / 1000)) }
          Row {
            anchors { right: parent.right; rightMargin: Style.space(15); verticalCenter: parent.verticalCenter }
            spacing: Style.space(B.GAP)
            Chip { objectName: "dropTimerPause"; glyph: otok.timerPaused ? "\u{F040A}" : "\u{F03E4}"; tip: otok.timerPaused ? "Nastavi" : "Pauza"; bubble: false; onHoveredChanged: cap.point(hovered, tip); onTipChanged: if (hovered) cap.pointed = tip; onClicked: otok.pauseTimer() }
            Chip { objectName: "dropTimerClose"; glyph: "\u{F0156}"; tip: "Zatvori"; bubble: false; onHoveredChanged: cap.point(hovered, tip); onClicked: otok.closeTimer() }
          }
        }
      }

      // ---- what plays

      Component {
        id: musicBody
        Body {
          id: tune
          readonly property var otok: drops.otok
          readonly property bool big: cap.index === 0
          readonly property var player: song.player
          readonly property real art: Style.space(big ? 48 : 34)
          readonly property var hue: otok.sound ? otok.sound.hue : null
          readonly property var wash: hue ? W.wash(hue, Theme.ground, Commons.Color.popups.text, 0.72) : null
          about: name.whole
          wantW: Style.space(big ? 360 : 300)
          wantH: Style.space(big ? 60 : 46)
          MusicInfo { id: song; otok: tune.otok; active: drops.open }
          Rectangle {
            objectName: "dropWash"
            visible: !!tune.wash && !Theme.wire
            anchors.fill: parent
            gradient: Gradient {
              orientation: Gradient.Horizontal
              GradientStop { position: 0; color: tune.wash ? tune.wash.from : "transparent" }
              GradientStop { position: W.WASH_MID; color: tune.wash ? tune.wash.mid : "transparent" }
              GradientStop { position: 1; color: tune.wash ? tune.wash.to : "transparent" }
            }
          }
          ClippingRectangle {
            id: cover
            objectName: "dropArt"
            x: Style.space(6); anchors.verticalCenter: parent.verticalCenter
            width: tune.art; height: width; radius: Theme.radius(width / 2)
            color: Theme.fg(0.1)
            Plain { anchors.centerIn: parent; visible: picture.status !== Image.Ready; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F075A}" }
            Image { id: picture; objectName: "dropCover"; anchors.fill: parent; source: song.art; sourceSize { width: 128; height: 128 } fillMode: Image.PreserveAspectCrop; asynchronous: true }
          }
          Words {
            id: name
            anchors { left: cover.right; leftMargin: Style.space(11); right: keys.left; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
            size: tune.big ? Style.font.subtitle : Style.font.bodySmall
            title: tune.player ? String(tune.player.trackTitle || "") : ""
            sub: tune.big && tune.player ? String(tune.player.trackArtist || tune.player.identity || "") : ""
          }
          Row {
            id: keys
            anchors { right: parent.right; rightMargin: Style.space(18); verticalCenter: parent.verticalCenter }
            spacing: Style.space(14)
            MusicKey { objectName: "dropPrev"; text: "\u{F04AE}"; anchors.verticalCenter: parent.verticalCenter; can: !!tune.player && tune.player.canGoPrevious === true; onClicked: tune.player.previous() }
            MusicKey { objectName: "dropPlay"; text: tune.player && tune.player.isPlaying ? "\u{F03E4}" : "\u{F040A}"; font.pixelSize: Style.font.title * 1.4; anchors.verticalCenter: parent.verticalCenter; can: !!tune.player && tune.player.canTogglePlaying === true; onClicked: tune.player.togglePlaying() }
            MusicKey { objectName: "dropNext"; text: "\u{F04AD}"; anchors.verticalCenter: parent.verticalCenter; can: !!tune.player && tune.player.canGoNext === true; onClicked: tune.player.next() }
          }
          Rectangle {
            visible: song.timed
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: Style.space(28); rightMargin: Style.space(28) }
            height: Style.space(3)
            color: Theme.fg(0.15)
            Rectangle { objectName: "dropTrack"; width: song.length > 0 ? parent.width * song.position / song.length : 0; height: parent.height; color: Theme.fg(0.9) }
          }
        }
      }

      // ---- the older questions: a click gives each its own drop, another puts them together, as their row in the card

      Component {
        id: olderBody
        Body {
          wantW: Math.ceil(line.implicitWidth) + Style.space(32)
          about: drops.older.length ? drops.otok.olderLine(drops.older) : ""
          Plain { id: line; objectName: "dropOlder"; anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.bodySmall; font.bold: true; color: drops.otok.ink(drops.otok.attention); text: drops.otok.olderTitle({ length: cap.entry.count || 0 }) }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: drops.otok.olderOpen = !drops.otok.olderOpen }
        }
      }

      // ---- the rest

      Component {
        id: moreBody
        Body {
          wantW: Style.space(56)
          Plain { objectName: "dropMore"; anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; font.bold: true; text: "+" + (cap.entry.count || 0) }
          MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: drops.openAll() }
        }
      }
    }
  }

  // The words under the drop the mouse is on; not a part of any drop, so it takes no click and no blur.
  property Item hintBox: null
  property string hintText: ""
  function hint(box, text) {
    if (text !== "") { hintBox = box; hintText = text }
    else if (hintBox === box) { hintBox = null; hintText = "" }
  }
  Tip {
    objectName: "dropHint"
    open: drops.open && drops.hintText !== "" && drops.hintBox !== null
    who: drops.hintBox
    text: drops.hintText
    lines: 6
    maxWidth: drops.rowWidth
    x: drops.hintBox ? Math.round(drops.hintBox.x + (drops.hintBox.width - width) / 2) : 0
    y: drops.hintBox ? drops.hintBox.y + drops.hintBox.height + Style.space(4) : 0
  }
}
