import QtQuick
import qs.Commons
import qs.Commons as Commons

// A right click on the small island or the clock (sketch B, Damir, 7.12.2026.): on the left who needs
// Damir, who works and a message to a bot; on the right what was done today, his pull requests and
// the limits. A part with nothing in it is not there.
Item {
  id: view
  required property var otok
  required property var rows  // who asks, then who works; they stand still while Damir types an answer
  required property var fresh  // id -> a row with what is new in it
  required property int more
  required property bool live
  readonly property var asks: rows.filter(function(r) { return r.kind !== "work" })
  readonly property var works: rows.filter(function(r) { return r.kind === "work" })
  readonly property color soft: otok.dim(0.65)
  readonly property real pad: Style.space(18)
  readonly property int doneMost: 4
  readonly property int prMost: 3
  // With few on the left, what was done goes there too, so neither side is empty.
  readonly property bool roomy: !otok.film.some && !asks.length && works.length < 3 && otok.openPrs.length + otok.limits.length > 0
  implicitHeight: Math.max(people.implicitHeight + (composer.visible ? composer.height + 1 : 0), facts.implicitHeight) + foot.height

  component Small: Plain { font.pixelSize: Style.font.bodySmall }
  function limitLabel(l) { return otok.limitLabel(l) }
  function verdict(l) { return otok.limitVerdict(l) }
  // How long until a limit is whole again.
  property real now: Date.now()
  Timer { interval: 30000; repeat: true; running: view.visible; triggeredOnStart: true; onTriggered: view.now = Date.now() }
  function renewsIn(l) {
    var s = (l.resetsAt || 0) - view.now / 1000
    if (!l.resetsAt) return l.resets || ""
    return s <= 0 ? "" : otok.duration(Math.max(60, s) * 1000)
  }
  readonly property color hair: Util.alpha(Commons.Color.popups.text, 0.1)
  component Rule: Item {  // a thin line, short of both sides
    width: parent ? parent.width : 0
    height: 1
    Rectangle { x: view.pad; width: parent.width - 2 * x; height: 1; color: view.hair }
  }
  component Tile: Rectangle { radius: Style.space(18); color: Util.alpha(Commons.Color.popups.text, 0.06) }
  component Head: Item {
    property string text
    property string end
    property string sign
    width: parent.width
    height: Style.space(26)
    Small { id: signed; width: Style.space(20); text: parent.sign; color: view.soft; elide: Text.ElideNone }
    Small { anchors.left: signed.right; text: parent.text; font.bold: true }
    Small { anchors.right: parent.right; text: parent.end; color: view.soft }
  }
  // A part of the right column, with a line over it unless it is the first.
  component Part: Item {
    property bool first: false
    default property alias inside: body.data
    width: parent.width
    implicitHeight: body.implicitHeight + Style.space(10)
    Rectangle { visible: !parent.first; x: view.pad; y: Style.space(9); width: parent.width - 2 * x; height: 1; color: view.hair }
    Column { id: body; x: view.pad + Style.space(2); y: Style.space(10); width: parent.width - 2 * x; topPadding: Style.space(11); bottomPadding: Style.space(10) }
  }
  // One line there; it can be clicked.
  component Entry: Item {
    id: entry
    property string head: ""
    property real headWidth: 0
    property string text
    property string end
    property color endColor: view.soft
    property int lines: 2  // a list of the same rows keeps them one line high
    property string tip: ""  // the end is then a sign, and these are its words, said while the mouse is on it
    signal clicked()
    signal rightClicked()  // as on a row of the card: what it tells is seen
    width: parent.width
    height: entryText.implicitHeight + Style.space(8)
    Rectangle {
      anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
      radius: Style.space(9)
      color: Util.alpha(Commons.Color.popups.text, 0.07)
      opacity: entryMouse.containsMouse ? 1 : 0
      Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
    }
    Small { id: entryHead; width: entry.headWidth; y: Style.space(4); text: entry.head; color: view.soft }
    Small {
      id: entryText
      anchors { left: entryHead.right; leftMargin: Style.space(8); right: entryEnd.left; rightMargin: Style.space(8) }
      y: Style.space(4)
      wrapMode: Text.Wrap
      maximumLineCount: entry.lines
      text: entry.text
    }
    Small {
      id: entryEnd
      anchors.right: parent.right
      y: Style.space(4)
      elide: Text.ElideNone
      text: entry.end
      color: entry.endColor
      font.pixelSize: entry.tip !== "" ? Style.font.title : Style.font.bodySmall
      Accessible.name: entry.tip !== "" ? entry.tip : entry.end
    }
    Rectangle {
      visible: entry.tip !== "" && entryMouse.containsMouse && entryMouse.mouseX >= entryEnd.x - Style.space(8)
      anchors { right: entryEnd.left; rightMargin: Style.space(6); verticalCenter: entryEnd.verticalCenter }
      width: tipText.implicitWidth + Style.space(14)
      height: tipText.implicitHeight + Style.space(6)
      radius: height / 2
      color: Commons.Color.popups.text
      Small { id: tipText; anchors.centerIn: parent; elide: Text.ElideNone; text: entry.tip; color: view.otok.filledInk }  // on a tip the color of the text
    }
    MouseArea { id: entryMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: function(e) { if (e.button === Qt.RightButton) entry.rightClicked(); else entry.clicked() } }
  }

  Column {
    id: people
    width: parent.width - facts.width
    move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: (keyedAsks.moving || keyedWorks.moving) ? Style.duration(220) : 0; easing.type: Easing.OutCubic }
      // A row still fading in when the card widens is moved, and that stops its fade: this ends it whole.
      // Always on for that, also at the first opening; only rows that change places slide.
      NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    Column {
      visible: view.otok.film.some
      width: parent.width
      topPadding: Style.space(5)
      LiveRows { x: Style.space(9); width: parent.width - 2 * x; otok: view.otok }
      Item { width: 1; height: Style.space(5) }
      Rule {}
    }
    Column {
      visible: !!view.otok.music
      width: parent.width
      Music { otok: view.otok; width: parent.width; inset: view.pad }
      Rule {}
    }
    KeyedModel { id: keyedAsks; source: view.asks }
    Repeater {
      id: askRows
      model: keyedAsks
      Column {
        id: ask
        required property string rid
        required property int index
        readonly property var modelData: keyedAsks.row(rid) || ({ id: rid, kind: "need", jobs: [{}] })
        readonly property real wanted: asking.wanted + 2 * asking.x
        width: people.width
        topPadding: Style.space(index ? 0 : 8)
        Item {
        width: parent.width
        height: asking.height
        Tile { x: Style.space(10); width: parent.width - 2 * x; height: parent.height; color: Util.alpha(view.otok.waitColor, 0.12) }
        IslandRow { id: asking; x: Style.space(9); width: parent.width - 2 * x; otok: view.otok; live: view.live; kind: ask.modelData.kind; jobs: (view.fresh[ask.modelData.id] || ask.modelData).jobs; big: true; overview: true }
        }
        Item { width: 1; height: Style.space(8) }
        Rule {}
      }
    }
    Column {
      width: parent.width
      topPadding: Style.space(view.asks.length ? 6 : 21)  // its head on one line with the first on the right
      bottomPadding: Style.space(6)
      visible: view.works.length > 0 || !view.asks.length || view.more > 0  // a third question is only in "još"
      Item { visible: view.works.length > 0 || !view.asks.length; x: view.pad + Style.space(2); width: parent.width - 2 * x; height: Style.space(26); Head { sign: "\u{F0493}"; text: "Radi sada" } }  // with nobody at work, no empty head
      Small { visible: !view.works.length && !view.asks.length; x: view.pad + Style.space(6); height: Style.space(28); verticalAlignment: Text.AlignVCenter; text: "Nitko ne radi"; color: view.soft }
      move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: keyedWorks.moving ? Style.duration(220) : 0; easing.type: Easing.OutCubic }
        // A row still fading in when the card widens is moved, and that stops its fade: this ends it whole.
        // Always on for that, also at the first opening; only rows that change places slide.
        NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
      KeyedModel { id: keyedWorks; source: view.works }
      Repeater {
        id: workRows
        model: keyedWorks
        Item {
          id: work
          required property string rid
          readonly property var modelData: keyedWorks.row(rid) || ({ id: rid, jobs: [{ since: 0 }] })
          readonly property var job: (view.fresh[modelData.id] || modelData).jobs[0]
          readonly property real ran: Math.max(0, view.otok.now - job.since)
          readonly property real wanted: workFace.x + workFace.width + Style.space(11) + Math.max(who.implicitWidth + Style.space(8) + time.implicitWidth, about.implicitWidth) + view.pad
          width: people.width
          height: words.implicitHeight + Style.space(12)
          Rectangle {
            anchors { fill: parent; leftMargin: Style.space(10); rightMargin: Style.space(10); topMargin: Style.space(2); bottomMargin: Style.space(2) }
            radius: Style.space(18)
            color: Util.alpha(Commons.Color.popups.text, workMouse.containsMouse ? 0.08 : 0)
            Behavior on color { ColorAnimation { duration: Style.duration(160) } }
          }
          Face { id: workFace; x: view.pad; y: Style.space(6); avatar: work.job.avatar || ""; worker: work.job.worker === true; appIcon: view.otok.appIcon(work.job) }
          Column {
            id: words
            anchors { left: workFace.right; leftMargin: Style.space(11); right: parent.right; rightMargin: view.pad }
            y: Style.space(6)
            spacing: Style.space(1)
            Item {
              width: parent.width
              height: who.implicitHeight
              Plain { id: who; anchors { left: parent.left; right: time.left; rightMargin: Style.space(8) } font.pixelSize: Style.font.body; font.bold: true; text: work.job.name + " radi" }
              Small { id: time; anchors { right: parent.right; verticalCenter: parent.verticalCenter } elide: Text.ElideNone; text: view.otok.duration(work.ran); color: work.ran > view.otok.longMs ? view.otok.ink(Commons.Color.warning) : view.soft }
            }
            Small { id: about; width: parent.width; text: work.job.text; visible: text !== ""; wrapMode: Text.Wrap; maximumLineCount: 2 }
            Small { width: parent.width; text: work.job.said || ""; visible: text !== ""; color: view.soft; wrapMode: Text.Wrap; maximumLineCount: view.rows.length > 2 ? 2 : 3 }
          }
          MouseArea { id: workMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: view.otok.openJob(work.job) }
        }
      }
      Small { visible: view.more > 0; x: view.pad + Style.space(41); height: Style.space(20); text: "još " + view.more; color: view.soft }
    }
    Loader { width: parent.width; active: view.roomy; visible: active; sourceComponent: doneToday }
  }
  // Between the two sides.
  Rectangle { x: people.width; y: Style.space(18); width: 1; height: view.height - foot.height - Style.space(24); color: view.hair }
  // Always at the bottom.
  Rule { visible: composer.visible; width: people.width; anchors.bottom: composer.top }
  Compose {
    id: composer
    visible: view.otok.bots.length > 0
    otok: view.otok
    x: view.pad
    width: people.width - 2 * x
    anchors.bottom: foot.top
  }


  // Both sides grow with their words, so titles and limits are whole, but within bounds
  // (Damir 9.12.2026.: "prilagodljivi otok", ne pretjerivati; then: more room where it reads clearer).
  // What is longer still takes two lines or ends in "…".
  property real leftWidth: leftMin
  readonly property real leftMin: Style.space(420)
  readonly property real leftMost: Style.space(520)
  readonly property real factsMin: Style.space(300)
  readonly property real factsMost: Style.space(460)
  // Taken right after the rows are there, once, like the right side.
  function measureLeft() {
    var most = 0
    ;[askRows, workRows].forEach(function(r) { for (var i = 0; i < r.count; i++) if (r.itemAt(i)) most = Math.max(most, r.itemAt(i).wanted) })
    leftWidth = Math.max(leftMin, Math.min(leftMost, Math.ceil(most)))
  }
  FontMetrics { id: plainFont; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall }
  FontMetrics { id: boldFont; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true }
  FontMetrics { id: signFont; font.family: Style.font.family; font.pixelSize: Style.font.title }
  // A limit's row as wide as it is drawn: the name bold, its renewal plain, then what was used.
  function limitWidth(l, whole) {
    var end = (verdict(l) ? boldFont.advanceWidth(verdict(l)) + Style.space(8) : 0) + boldFont.advanceWidth(otok.percent(l.pct))
    var renew = renewsIn(l)
    // Room for the longest a renewal grows to while it is open ("23 h 59 min").
    var grow = renew ? Math.max(0, plainFont.advanceWidth(otok.duration(23 * 3600000 + 59 * 60000)) - plainFont.advanceWidth(renew)) : 0
    return boldFont.advanceWidth(limitLabel(l)) + (renew ? plainFont.advanceWidth((whole ? " · obnova za " : " · ") + renew) + grow : 0) + Style.space(8) + end
  }
  // What was done may take two lines, so it does not widen the island.
  readonly property real factsNeed: {
    var row = Style.space(36 + 8 + 8), most = 0
    var sign = Math.max.apply(null, ["\u{F015A}", "\u{F0150}", "\u{F05E1}", "\u{F4DD}", "\u{F09DE}"].map(function(s) { return signFont.advanceWidth(s) }))
    otok.openPrs.slice(0, prMost).forEach(function(p) {
      most = Math.max(most, row + plainFont.advanceWidth(p.text || "") + sign)
    })
    otok.limits.forEach(function(l) { most = Math.max(most, limitWidth(l, true)) })
    return Math.ceil(most + 2 * (pad + Style.space(2)) + Style.space(4))
  }
  // Taken once, when it opens: it does not twitch when a longer title comes meanwhile (Dizajner 9.12.2026.);
  // that one is cut with "…" until the next opening.
  property real factsWidth: factsMin
  property var seenHere: ({})  // PRs right-clicked as seen while it is open
  property bool limitsWhole: false  // "obnova za" in every limit's row, also taken once
  Component.onCompleted: {
    factsWidth = Math.max(factsMin, Math.min(factsMost, factsNeed))
    var room = factsWidth - 2 * (pad + Style.space(2))
    limitsWhole = otok.limits.length > 0 && otok.limits.every(function(l) { return limitWidth(l, true) <= room })
    Qt.callLater(measureLeft)
  }
  readonly property real wanted: leftWidth + factsWidth

  Column {
    id: facts
    x: people.width
    width: view.factsWidth
    Loader { width: parent.width; active: !view.roomy; visible: active; sourceComponent: doneToday }
    Part {
      first: view.roomy
      visible: view.otok.openPrs.length > 0
      Head { sign: "\u{F04C2}"; text: "Otvoreni PR-ovi"; end: view.otok.openPrs.length }
      Repeater {
        model: view.otok.openPrs.slice(0, view.prMost)
        Entry {
          required property var modelData
          head: "#" + modelData.url.split("/").pop()
          headWidth: Style.space(36)
          lines: 1
          text: modelData.text
          // GitHub's state of the checks as a sign (Damir, 7.12.2026.). A draft has a sign of its own, but checks
          // that fail or still run come first; with no checks listed, a dot.
          readonly property bool draft: modelData.draft === true && modelData.kind !== "prfail" && modelData.kind !== "prwait"
          readonly property string checks: ({ prfail: "Provjere su pale", prwait: "Provjere traju", prdone: "Provjere su prošle" })[modelData.kind] || "bez provjera"
          end: draft ? "\u{F4DD}" : ({ prfail: "\u{F015A}", prwait: "\u{F0150}", prdone: "\u{F05E1}" })[modelData.kind] || "\u{F09DE}"
          tip: modelData.draft === true ? "Nacrt · " + checks.toLowerCase() : checks.charAt(0).toUpperCase() + checks.slice(1)
          endColor: modelData.kind === "prfail" && !view.seenHere[modelData.url] ? view.otok.ink(Commons.Color.urgent) : !draft && modelData.kind === "prdone" ? view.otok.ink(Commons.Color.accent) : view.soft
          onClicked: view.otok.openPr(modelData)
          // Seen: the list of open PRs keeps its red until news.py asks again, so it calms here at once.
          onRightClicked: { view.otok.seenPr(modelData); var s = Object.assign({}, view.seenHere); s[modelData.url] = true; view.seenHere = s }
        }
      }
    }
    Part {
      visible: view.otok.limits.length > 0
      Head { sign: "\u{F04C5}"; text: "Limiti"; end: "iskorišteno" }
      // A bar for each limit, like Usage in Claude Desktop (Damir, 8.12.2026.): whose and when it is
      // whole again on the left, how much is used on the right, the bar under them. The bar is the
      // theme's accent, warning from 80 %, urgent from 95 %; an old number is grey.
      Column {
        id: limitRows
        width: parent.width
        spacing: Style.space(10)
        // One form for every row: "obnova za" in all of them only when it fits in all (Dizajner 9.12.2026.).
        readonly property bool whole: view.limitsWhole
        Repeater {
          model: view.otok.limits
          Column {
            id: limit
            required property var modelData
            readonly property bool stale: modelData.stale === true
            readonly property color tone: stale ? view.soft : view.otok.limitTint(modelData.pct)
            readonly property string word: view.verdict(modelData)
            width: parent.width
            spacing: Style.space(5)
            Item {
              width: parent.width
              height: named.implicitHeight
              Row {
                anchors { left: parent.left; right: shown.left; rightMargin: Style.space(8) }
                spacing: 0
                Small { id: named; font.bold: true; elide: Text.ElideNone; text: view.limitLabel(limit.modelData) }
                // Whole when it fits in every row, else only the time: never a cut word (Dizajner 9.12.2026.).
                Small {
                  readonly property string renew: view.renewsIn(limit.modelData)
                  width: Math.max(0, parent.width - named.width); color: view.soft
                  text: !renew ? "" : (limitRows.whole ? " · obnova za " : " · ") + renew
                }
              }
              Row {
                id: shown
                anchors.right: parent.right
                spacing: Style.space(8)
                Small { visible: limit.word !== ""; font.bold: true; elide: Text.ElideNone; text: limit.word; color: limit.stale ? view.soft : view.otok.ink(limit.tone) }
                Small { font.bold: true; elide: Text.ElideNone; text: view.otok.percent(limit.modelData.pct); color: limit.modelData.pct >= 80 && !limit.stale ? view.otok.ink(limit.tone) : view.otok.dim(0.95) }
              }
            }
            Rectangle {
              id: track
              width: parent.width
              height: Style.space(6)
              radius: height / 2
              color: Util.alpha(Commons.Color.popups.text, 0.12)
              Rectangle {
                height: parent.height
                radius: parent.radius
                width: limit.modelData.pct > 0 ? Math.max(height, parent.width * Math.min(100, limit.modelData.pct) / 100) : 0
                color: limit.tone
              }
            }
          }
        }
      }
    }
  }

  Component {
    id: doneToday
    Part {
      first: !view.roomy
      Head { sign: "\u{F05E1}"; text: "Danas gotovo"; end: view.otok.doneToday.length || "" }
      Small { visible: !view.otok.doneToday.length; text: "Još ništa"; color: view.soft }
      Repeater {
        model: view.otok.doneToday.slice(0, view.doneMost)
        Entry {
          required property var modelData
          head: Qt.formatTime(new Date(modelData.at), "HH:mm")
          headWidth: Style.space(36)
          text: modelData.text || modelData.name
          end: view.otok.duration(modelData.ms || 0)
          onClicked: view.otok.openJob(modelData)
        }
      }
    }
  }

  Item {
    id: foot
    anchors.bottom: parent.bottom
    width: parent.width
    height: Style.space(48)
    Rule {}
    Chip {
      id: hush
      x: view.pad
      anchors.verticalCenter: parent.verticalCenter
      text: view.otok.timed ? "Ne ometaj još " + Math.max(1, Math.ceil((view.otok.quietUntil - view.otok.now) / 60000)) + " min" : "Ne ometaj 60 min"
      tint: Commons.Color.accent
      glow: view.otok.timed ? 0.3 : 0
      onClicked: view.otok.toggleQuiet()
    }
    Chip {
      visible: !!view.otok.clock
      anchors { left: hush.right; leftMargin: Style.space(6); verticalCenter: parent.verticalCenter }
      text: "Promijeni sat"
      onClicked: view.otok.clock.cycleFormat()
    }
    Chip {
      visible: view.otok.wait.length > 0
      anchors { right: parent.right; rightMargin: view.pad; verticalCenter: parent.verticalCenter }
      text: "Sve pročitano"
      onClicked: view.otok.settleAll()
    }
  }
}
