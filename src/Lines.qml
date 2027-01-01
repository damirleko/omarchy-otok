pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Doing.js" as D
import "Lines.js" as L
import "Running.js" as R

// The look "Linije" of the card the mouse on the small island opens (1.124.0): every job is a line of its own color, the steps of
// its plan are stations, tests are a tunnel, helper agents are sidings and a pull request is the last station. It draws `model`
// (Running.js) and says which line the mouse is on (`picked`, its id or the key of its pull request) and which was clicked (`open`).
// What stands still is drawn once; only the train, the spark on the line and the wave of the song move, while `live`.
Item {
  id: box
  objectName: "runLines"
  required property var otok
  required property var model
  property bool live: false  // on screen
  property string picked: ""
  signal open(string key)
  signal hold(string key)  // hold it by the clock, or let it go
  signal shifted()  // a line is not where it was, or not as high: a click meant for what was there is not for it

  readonly property bool moving: live && !Style.reduceMotion && model.items.length > 0
  property real phase: 0
  // 30 steps a second, not one a frame: a whole card drawn 60 times a second costs half as much again (measured, 1.124.0).
  Timer { interval: 33; repeat: true; running: box.moving; onTriggered: box.phase = (box.phase + interval / 3600) % 1 }

  readonly property real side: Style.space(16)
  readonly property real pad: Style.space(12)
  readonly property var song: model.music
  readonly property real songRoom: song ? Style.space(46) : 0
  readonly property real linesRoom: lines.implicitHeight + (more.visible ? more.height : 0)
  width: parent ? parent.width : 0
  // As high as its lines and the song. The bubble stands under its line, so the card grows at the bottom while it needs the
  // room; nothing above moves.
  height: Math.max(pad + linesRoom + songRoom + pad, tip.visible ? tip.y + tip.height + pad : 0)

  property var slots: ({})
  function repaint() { slots = L.paint(slots, model.items) }
  onModelChanged: repaint()
  Component.onCompleted: repaint()
  readonly property var colors: [Theme.accent, Theme.done, Theme.violet, Theme.write].map(function(c) { return otok.ink(c) })
  function checkColor(check) { return otok.ink(check === "fail" ? Theme.urgent : check === "ok" ? Theme.green : Theme.write) }
  function colorOf(it) { return it.job ? colors[slots[it.id] || 0] : checkColor(it.pr.check) }
  function alpha(color, part) { return Util.alpha(color, part) }
  function checks(pr) { return pr.check === "fail" ? "palo" : pr.total > 0 ? pr.done + "/" + pr.total : "" }

  function find(key) {
    return model.items.find(function(i) { return i.id === key || !!i.pr && i.pr.key === key }) || null
  }
  // The line under the mouse is picked at once; its bubble opens when the mouse rests there, and once open follows it to the
  // next line. Leaving a line counts a moment later, so the gap between two lines does not close the bubble.
  property var pickedLine: null  // the item that set `picked`; one that leaves later takes nothing from the next
  property real pointer: 0  // where along its line the mouse is: the bubble stands there
  property point last: Qt.point(0, 0)  // where the mouse was: Qt tells of it again while the drawing moves under a still one
  property bool told: false  // the mouse has rested: the bubble is open
  onPickedChanged: if (picked === "") { rest.stop(); told = false } else stirred()
  function stirred() { if (!told && picked !== "") rest.restart() }
  Timer { id: rest; interval: 300; onTriggered: box.told = true }
  function holds(line, key) {
    if (key !== "") { letGo.stop(); pickedLine = line; picked = key }
    else if (pickedLine === line) letGo.restart()
  }
  function drop(line) { if (pickedLine === line) { pickedLine = null; picked = "" } }
  Timer { id: letGo; interval: 150; onTriggered: { box.pickedLine = null; box.picked = "" } }

  // Under everything, the song: a wave behind its cover and words. A line, not a fill: it stays clear of the round corners of
  // the card without cutting them, which made the drawing cost a third more while it moves (measured, 1.124.0).
  Item {
    visible: !!box.song
    width: box.width
    height: box.songRoom
    anchors.bottom: parent.bottom
    clip: true
    Canvas {
      id: wavy
      readonly property real span: Style.space(120)  // of one wave, so that it can slide and begin again
      readonly property color ink: Theme.fg(0.14)
      x: -span * box.phase
      width: box.width + span
      height: parent.height
      onInkChanged: requestPaint()
      onWidthChanged: requestPaint()
      onPaint: {
        var c = getContext("2d")
        c.reset()
        c.strokeStyle = ink
        c.lineWidth = Style.space(2)
        c.beginPath()
        for (var x = 0; x <= width; x += 4) c.lineTo(x, height * 0.3 + Math.sin(x / span * 2 * Math.PI) * height * 0.16)
        c.stroke()
      }
    }
    ClippingRectangle {
      id: cover
      x: box.side
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(28); height: width
      radius: Theme.radius(Style.space(7))
      color: Theme.fg(0.12)
      Image { anchors.fill: parent; source: box.song ? box.song.art : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; mipmap: true }
      Plain { anchors.centerIn: parent; visible: !box.song || !box.song.art; text: "\u{F075A}"; color: Theme.fg(0.7) }
    }
    Column {
      anchors { left: cover.right; leftMargin: Style.space(10); verticalCenter: cover.verticalCenter }
      width: box.width - x - box.side
      Plain { objectName: "runSong"; width: parent.width; font.pixelSize: Style.font.bodySmall; font.bold: true; text: box.song ? box.song.title : "" }
      Plain { width: parent.width; visible: text !== ""; font.pixelSize: Style.font.caption; color: box.otok.dim(0.6); text: box.song ? box.song.artist : "" }
    }
  }

  KeyedModel { id: keyed; source: box.model.items }

  Column {
    id: lines
    y: box.pad
    onYChanged: box.shifted()
    width: box.width
    spacing: Style.space(6)
    move: Transition { enabled: box.moving; NumberAnimation { properties: "y"; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    Repeater {
      id: list
      model: keyed
      Item {
        id: line
        objectName: "runLine"
        required property string rid
        readonly property string itemId: rid
        readonly property var it: keyed.row(rid) || ({ id: rid, job: null, pr: { key: rid, job: { since: 0 }, check: "wait", number: "", title: "", done: 0, total: 0 }, title: "", since: 0, steps: null, agents: null, testing: null, doing: "" })
        readonly property color tone: box.colorOf(it)
        readonly property var pr: it.pr
        readonly property color prTone: pr ? box.checkColor(pr.check) : tone
        readonly property real stop: width - box.side - Style.space(12)  // where the line ends: the station of a pull request
        readonly property var percent: R.testPercent(it.testing, box.otok.now)
        readonly property var way: L.layout(it, box.side, stop, percent === null ? null : percent / 100)
        readonly property bool sided: !!it.agents && !it.testing
        readonly property real railRoom: Style.space(sided ? 44 : 30)
        readonly property real mid: head.height + railRoom / 2
        readonly property bool dots: !!pr && pr.total > 0 && pr.total <= 8
        readonly property string words: {
          var s = it.steps, count = s ? s.n + "/" + s.of : ""
          if (it.testing) return ["testovi" + (percent === null ? "" : " " + percent + " %"), count].filter(Boolean).join(" · ")
          return s ? [String(s.text || ""), count].filter(Boolean).join(" · ") : ""
        }
        width: box.width
        height: head.height + railRoom + (words !== "" || dots ? Style.space(18) : 0)
        readonly property bool here: box.picked === rid || (!!pr && box.picked === pr.key)
        opacity: box.picked === "" || here ? 1 : 0.25
        Behavior on opacity { NumberAnimation { duration: Style.duration(160) } }
        // What of it the mouse is on: the line, or the station of its pull request.
        readonly property string over: !lineHover.hovered ? "" : pr && (station.containsMouse || prArrow.hovered) ? pr.key : rid
        onOverChanged: box.holds(line, over)
        Component.onDestruction: { box.drop(line); box.shifted() }
        // A pull request changes where a click on the line goes, as a move does.
        readonly property string spot: [y, height, !!pr].join()
        onSpotChanged: box.shifted()

        HoverHandler {
          id: lineHover
          onPointChanged: {
            var p = point.scenePosition
            if (!hovered || (p.x === box.last.x && p.y === box.last.y)) return
            box.last = p
            box.pointer = point.position.x
            box.stirred()
          }
        }
        MouseArea {
          anchors.fill: parent
          cursorShape: Qt.PointingHandCursor
          onClicked: box.open(line.rid)
        }

        Item {
          id: head
          width: parent.width
          height: Style.space(22)
          MiniFace {
            id: face
            visible: !!line.it.job
            x: box.side
            anchors.verticalCenter: parent.verticalCenter
            compact: true
            cut: Theme.ground
            d: line.it.job ? { avatar: line.it.job.avatar, worker: line.it.job.worker === true, sign: box.otok.tool(line.it.job) === "amp" ? "amp" : box.otok.tool(line.it.job) === "claude" ? "claude" : "", appIcon: box.otok.appIcon(line.it.job) } : null
          }
          Glyph { id: prIcon; visible: !line.it.job; x: box.side; anchors.verticalCenter: parent.verticalCenter; text: "\u{F04C2}"; color: line.tone; font.pixelSize: Style.space(14) }
          Plain {
            id: name
            objectName: "runName"
            x: (line.it.job ? face.x + face.width : prIcon.x + prIcon.width) + Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, Math.max(0, (prArrow.visible ? prArrow.x - Style.space(8) : line.width - box.side) - x - extras.width - Style.space(8)))
            font.pixelSize: Style.font.bodySmall
            font.bold: true
            color: line.tone
            text: line.it.title
          }
          Row {
            id: extras
            x: name.x + name.width + Style.space(8)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)
            Plain {
              objectName: "runTime"
              anchors.verticalCenter: parent.verticalCenter
              elide: Text.ElideNone
              font.pixelSize: Style.font.caption
              color: box.otok.dim(0.6)
              text: line.it.since > 0 ? box.otok.duration(Math.max(60000, box.otok.now - line.it.since)) : ""
            }
            // How full its conversation is, yellow from 80 % (1.72.0).
            Plain {
              objectName: "runLoad"
              readonly property int load: D.isClaude(line.it.job) ? D.loadOf(line.it.job) : 0
              anchors.verticalCenter: parent.verticalCenter
              visible: load > 0
              elide: Text.ElideNone
              font.pixelSize: Style.font.caption
              font.bold: true
              color: box.otok.ink(Theme.warning)
              text: load + " %"
            }
            // Under the mouse the job can be held by the clock; a held one keeps its pin.
            Item {
              id: pin
              objectName: "runPin"
              readonly property bool on: !!line.it.job && box.otok.pinKey === line.it.job.key
              visible: !!line.it.job
              anchors.verticalCenter: parent.verticalCenter
              width: Style.space(22); height: width
              opacity: on || line.here ? 1 : 0
              Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; color: pin.on ? Theme.accent : Commons.Color.popups.text; text: pin.on ? "\u{F0403}" : "\u{F0931}" }
              MouseArea {
                id: pinArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: box.hold(line.rid)
              }
              Tip {
                open: pinArea.containsMouse
                anchors { left: parent.right; leftMargin: Style.space(4); verticalCenter: parent.verticalCenter }
                text: pin.on ? "Otkvači" : "Prikvači uz sat"
              }
            }
            // The arrow stands where a click opens: in the row of the name, not in the bubble.
            Arrow {
              objectName: "runOpen"
              visible: !!line.it.job
              opacity: line.here ? 1 : 0
              tone: line.tone
              onClicked: box.open(line.rid)
            }
          }
          Arrow {
            id: prArrow
            objectName: "runPrOpen"
            visible: !!line.pr
            x: prText.x - width - Style.space(2)
            opacity: line.here ? 1 : 0
            tone: line.prTone
            onClicked: box.open(line.pr.key)
          }
          Plain {
            id: prText
            objectName: "runPrText"
            visible: !!line.pr
            x: line.width - box.side - width
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideNone
            font.pixelSize: Style.font.caption
            font.bold: true
            color: line.prTone
            text: line.pr ? ["PR #" + line.pr.number, box.checks(line.pr)].filter(Boolean).join(" · ") : ""
          }
        }

        // The rail: the whole of it faint, and what is behind the train full. Without steps nothing says how far it goes.
        Rectangle {
          visible: line.way.mode !== "flow"
          x: line.way.start; y: line.mid - height / 2
          width: line.way.end - line.way.start; height: Style.space(6)
          radius: Theme.radius(height / 2)
          color: box.alpha(line.tone, 0.24)
        }
        Rectangle {
          visible: line.way.mode !== "pr"
          x: line.way.start; y: line.mid - height / 2
          width: Math.max(0, line.way.train - line.way.start); height: Style.space(6)
          radius: Theme.radius(height / 2)
          color: line.tone
        }
        // Helper agents: a siding above and one below, with a light on each that still works.
        Canvas {
          id: sidings
          objectName: "runSiding"
          visible: line.sided
          readonly property real from: Math.max(line.way.start + Style.space(4), line.way.train - Style.space(54))
          readonly property real to: Math.min(line.way.end - Style.space(14), line.way.train + Style.space(50))
          readonly property color ink: box.alpha(line.tone, 0.6)
          x: from; y: line.mid - Style.space(20)
          width: Math.max(1, to - from); height: Style.space(40)
          onInkChanged: requestPaint()
          onWidthChanged: requestPaint()
          onVisibleChanged: requestPaint()
          onPaint: {
            var c = getContext("2d"), mid = height / 2, out = Style.space(16), slope = Style.space(14)
            c.reset()
            c.strokeStyle = ink
            c.lineWidth = Style.space(2)
            ;[-1, 1].forEach(function(way) {
              c.beginPath()
              c.moveTo(0, mid)
              c.lineTo(slope, mid + way * out)
              c.lineTo(width - slope, mid + way * out)
              c.lineTo(width, mid)
              c.stroke()
            })
          }
          Repeater {
            model: line.sided ? Math.min(2, line.it.agents.n - line.it.agents.done) : 0
            Rectangle {
              required property int index
              objectName: "runSidingLight"
              x: Style.space(20)
              y: sidings.height / 2 + (index ? 1 : -1) * Style.space(16) - height / 2
              width: Style.space(7); height: width; radius: width / 2
              color: Commons.Color.popups.text
            }
          }
        }
        Item {
          id: tunnel
          objectName: "runTunnel"
          visible: !!line.way.tunnel
          x: line.way.tunnel ? line.way.tunnel[0] : 0
          y: line.mid - height / 2
          width: line.way.tunnel ? line.way.tunnel[1] - x : 0
          height: Style.space(26)
          Rectangle { anchors.fill: parent; radius: Theme.radius(height / 2); color: box.alpha(line.tone, 0.08); border { width: 1; color: box.alpha(line.tone, 0.55) } }
          Repeater {
            model: parent.visible ? Math.max(0, Math.floor(parent.width / Style.space(20)) - 1) : 0
            Rectangle {
              required property int index
              x: Style.space(20) * (index + 1)
              y: Style.space(1)
              width: Style.space(9); height: tunnel.height - 2 * y
              radius: width / 2
              color: "transparent"
              border { width: 1; color: box.alpha(line.tone, 0.3) }
            }
          }
        }
        Repeater {
          model: line.way.stations
          Rectangle {
            required property var modelData
            objectName: "runStation"
            readonly property bool passed: modelData < line.way.train
            x: modelData - width / 2; y: line.mid - height / 2
            width: Style.space(13); height: width; radius: Theme.dot(width)
            color: passed ? line.tone : Theme.solid
            border { width: Style.space(2); color: passed ? Commons.Color.popups.text : box.alpha(line.tone, 0.7) }
          }
        }
        // Where the line ends, without a pull request; without steps it only fades out.
        Rectangle {
          visible: !line.pr && (line.way.mode === "steps" || line.way.mode === "bar")
          x: line.stop - width / 2; y: line.mid - height / 2
          width: Style.space(15); height: width; radius: Theme.dot(width)
          color: Theme.solid
          border { width: Style.space(2); color: box.alpha(line.tone, 0.7) }
        }
        Repeater {
          model: line.way.mode === "flow" && !line.pr ? 4 : 0
          Rectangle {
            required property int index
            x: line.way.train + Style.space(18) + index * Style.space(14); y: line.mid - height / 2
            width: Style.space(5); height: width; radius: width / 2
            color: box.alpha(line.tone, 0.55 - index * 0.11)
          }
        }
        // A spark that runs along what is done.
        Rectangle {
          readonly property real run: line.way.train - line.way.start - width
          visible: box.moving && line.way.mode !== "pr" && run > Style.space(20)
          x: line.way.start + run * box.phase; y: line.mid - height / 2
          width: Style.space(10); height: Style.space(6); radius: height / 2
          color: Commons.Color.popups.text
          opacity: 0.55 * Math.sin(Math.PI * box.phase)
        }
        // The train: a glow that breathes and on it the sign of what the job does now.
        Item {
          visible: line.way.mode !== "pr"
          x: line.way.train; y: line.mid
          readonly property string sign: line.it.testing ? D.MARKS.test.glyph : line.it.doing !== "" ? D.MARKS[line.it.doing].glyph : ""
          Rectangle {
            anchors.centerIn: parent
            width: Style.space(34); height: width; radius: width / 2
            color: line.tone
            opacity: 0.2 + 0.1 * Math.sin(2 * Math.PI * box.phase)
          }
          Rectangle {
            objectName: "runTrain"
            anchors.centerIn: parent
            width: parent.sign !== "" ? Style.space(28) : Style.space(11)
            height: parent.sign !== "" ? Style.space(18) : Style.space(11)
            radius: height / 2
            color: Commons.Color.popups.text
            Plain { objectName: "runSign"; visible: text !== ""; anchors.centerIn: parent; elide: Text.ElideNone; text: parent.parent.sign; color: Theme.solid; font.pixelSize: Style.space(12) }
          }
        }
        // The last station: the pull request, with a light for each of its checks under it.
        Rectangle {
          visible: !!line.pr
          x: line.stop - width / 2; y: line.mid - height / 2
          width: Style.space(20); height: width; radius: Theme.radius(Style.space(6))
          color: line.pr && line.pr.check === "fail" ? line.prTone : Theme.solid
          border { width: Style.space(2); color: line.prTone }
        }
        Row {
          visible: line.dots
          x: line.width - box.side - width
          y: line.mid + Style.space(14)
          spacing: Style.space(4)
          Repeater {
            model: line.dots ? line.pr.total : 0
            Rectangle {
              required property int index
              objectName: "runDot"
              width: Style.space(7); height: width; radius: width / 2
              color: box.alpha(line.prTone, index < line.pr.done ? 1 : 0.25)
            }
          }
        }
        MouseArea {
          id: station
          objectName: "runPr"
          visible: !!line.pr
          x: line.stop - width / 2; y: line.mid - height / 2
          width: Style.space(32); height: Style.space(28)
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: box.open(line.pr.key)
        }

        // What it does now, under the train, kept inside the card and clear of the lights of the pull request.
        Plain {
          objectName: "runLabel"
          visible: line.words !== ""
          readonly property real last: line.dots ? line.stop - Style.space(52) : line.width - box.side
          width: Math.min(implicitWidth, last - box.side)
          x: Math.max(box.side, Math.min(line.way.train - width / 2, last - width))
          y: head.height + line.railRoom
          font.pixelSize: Style.font.bodySmall
          font.bold: true
          color: line.it.testing ? line.tone : Commons.Color.popups.text
          text: line.words
        }
      }
    }
  }
  Plain {
    id: more
    objectName: "runMore"
    visible: box.model.hidden > 0
    y: lines.y + lines.implicitHeight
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
    anchors.verticalCenter: parent.verticalCenter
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

  // The bubble of the line under the mouse: all of its name, what goes on and what the job said last. It only shows: it stands
  // under its line and takes no mouse, so what it covers is picked and clicked as if it were not there.
  Rectangle {
    id: tip
    objectName: "runTip"
    readonly property var it: box.picked === "" ? null : box.find(box.picked)
    readonly property bool ofPr: !!it && !!it.pr && it.pr.key === box.picked
    // Where its line is; asked anew when the lines move or change.
    readonly property var at: {
      void lines.implicitHeight; void list.count
      for (var i = 0; it && i < list.count; i++) {
        var l = list.itemAt(i)
        if (l && l.rid === it.id) return lines.y + l.y + l.height
      }
      return null
    }
    visible: box.told && !!it && !!at
    z: 2
    width: Style.space(300)
    height: bubble.implicitHeight + Style.space(20)
    x: Math.max(box.side, Math.min(box.pointer - width / 2, box.width - box.side - width))
    y: at || 0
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
