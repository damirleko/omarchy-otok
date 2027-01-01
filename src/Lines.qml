pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Lines.js" as L
import "Running.js" as R

// The look "Linije" of the card the mouse on the small island opens (1.124.0): every job is a line of its own color, the steps of
// its plan are stations, tests are a tunnel, helper agents are sidings and a pull request is the last station. It draws `model`
// (Running.js); what it shares with the other looks is in CardLook.qml.
// What stands still is drawn once; only the train, the spark on the line and the wave of the song move, while `live`.
CardLook {
  id: box

  readonly property real pad: Style.space(12)
  readonly property real songRoom: song ? Style.space(46) : 0
  readonly property real linesRoom: lines.implicitHeight + (more.visible ? more.height : 0)
  // As high as its lines and the song. The bubble stands under its line, so the card grows at the bottom while it needs the
  // room; nothing above moves.
  height: Math.max(pad + linesRoom + songRoom + pad, tip.visible ? tip.y + tip.height + pad : 0)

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
    CardParts.Song {
      card: box
      x: box.side
      anchors.verticalCenter: parent.verticalCenter
      words: box.width - 2 * box.side - width - gap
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
        readonly property var it: keyed.row(rid) || R.blank(rid)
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
          if (it.testing) return [box.testWords(percent), count].filter(Boolean).join(" · ")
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
          onPointChanged: box.mouseOn(lineHover, 0)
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
            d: box.face(line.it.job)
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
              text: box.lasted(line.it.since)
            }
            CardParts.Load { card: box; job: line.it.job; anchors.verticalCenter: parent.verticalCenter }
            CardParts.Pin {
              card: box
              job: line.it.job
              here: line.here
              anchors.verticalCenter: parent.verticalCenter
              onClicked: box.hold(line.rid)
            }
            // The arrow stands where a click opens: in the row of the name, not in the bubble.
            CardParts.Arrow {
              objectName: "runOpen"
              visible: !!line.it.job
              anchors.verticalCenter: parent.verticalCenter
              opacity: line.here ? 1 : 0
              tone: line.tone
              onClicked: box.open(line.rid)
            }
          }
          CardParts.Arrow {
            id: prArrow
            objectName: "runPrOpen"
            visible: !!line.pr
            anchors.verticalCenter: parent.verticalCenter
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
          readonly property string sign: box.markOf(line.it)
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

  // The bubble of the line under the mouse stands under its line.
  CardParts.Bubble {
    id: tip
    card: box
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
    width: Style.space(300)
    x: Math.max(box.side, Math.min(box.pointer - width / 2, box.width - box.side - width))
    y: at || 0
  }
}
