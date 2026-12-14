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
  readonly property bool hasAmp: view.otok.ampOrbs.length > 0 || view.otok.ampRunner.length > 0
  readonly property bool hasRight: hasAmp || view.otok.openPrs.length > 0 || view.otok.limits.length > 0
  // With few on the left, what was done goes there too, so the right side, which has the orbs and the runner, is not the tall one.
  readonly property bool roomy: hasRight && !otok.film.some && !asks.length && works.length < 3
  readonly property var mainLimits: view.otok.limits.filter(function(l) { return view.otok.isMainLimit(l) })
  readonly property var otherLimits: view.otok.limits.filter(function(l) { return !view.otok.isMainLimit(l) })
  property bool moreLimits: false
  readonly property string otherLimitNames: {
    var names = []
    otherLimits.forEach(function(l) {
      var g = String(l.group || "").replace("Claude Google", "Google")
      if (g && names.indexOf(g) < 0) names.push(g)
    })
    return names.join(" · ")
  }
  readonly property int otherMinRest: {
    var min = -1
    otherLimits.forEach(function(l) {
      if (l.stale === true) return
      var r = view.otok.limitLeft(l)
      if (min < 0 || r < min) min = r
    })
    return min
  }
  implicitHeight: Math.max(people.implicitHeight + (composer.visible ? composer.height + 1 : 0), facts.implicitHeight) + foot.height

  component Small: Plain { font.pixelSize: Style.font.bodySmall }
  function limitLabel(l) { return otok.limitLabel(l) }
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
    property string shape: ""  // Amp's icon in place of the sign: "orb" or "cube"
    property var jobs: []  // the icon is the first one's
    property string iconName: ""
    width: parent.width
    height: Style.space(26)
    Small { id: signed; width: Style.space(20); text: parent.sign; color: view.soft; elide: Text.ElideNone }
    AmpIcon {
      objectName: parent.iconName
      visible: parent.shape !== ""
      anchors.verticalCenter: signed.verticalCenter
      width: Style.space(13)
      shape: parent.shape || "orb"
      thread: parent.jobs.length ? parent.jobs[0].chat || "" : ""
    }
    Small { anchors.left: signed.right; text: parent.text; font.bold: true }
    Small { anchors.right: parent.right; text: parent.end; color: view.soft }
  }
  // A part of the right column, with a line over it unless it is the first.
  component Part: Item {
    property bool first: false
    default property alias inside: body.data
    width: parent.width
    implicitHeight: body.implicitHeight + Style.space(10)
    Rectangle { objectName: "partRule"; visible: !parent.first; x: view.pad; y: Style.space(9); width: parent.width - 2 * x; height: 1; color: view.hair }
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
    Tip {
      open: entry.tip !== "" && entryMouse.containsMouse && entryMouse.mouseX >= entryEnd.x - Style.space(8)
      anchors { right: entryEnd.left; rightMargin: Style.space(6); verticalCenter: entryEnd.verticalCenter }
      text: entry.tip
      ink: view.otok.filledInk  // on a tip the color of the text
    }
    MouseArea { id: entryMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; acceptedButtons: Qt.LeftButton | Qt.RightButton; onClicked: function(e) { if (e.button === Qt.RightButton) entry.rightClicked(); else entry.clicked() } }
  }
  // A bar for one limit: name, remaining-time ring with renew tooltip on hover, remaining percent, lock at 0 %, pulse <= 5 %, bar.
  component LimitBar: Column {
    id: limit
    objectName: "limitBar"
    required property var modelData
    readonly property bool stale: modelData.stale === true
    readonly property int rest: view.otok.limitLeft(modelData)
    readonly property color tone: stale ? view.soft : view.otok.limitTint(rest)
    readonly property bool low: rest <= 20 && !stale
    width: parent.width
    spacing: Style.space(5)
    Beat { id: beat; objectName: "limitBeat"; beating: limit.rest <= 5 && limit.rest > 0 && !limit.stale && limit.visible }
    Item {
      id: head
      width: parent.width
      height: Math.max(named.implicitHeight, Style.space(16))
      Small { id: named; anchors.verticalCenter: parent.verticalCenter; font.bold: true; elide: Text.ElideNone; text: view.limitLabel(limit.modelData) }
      Gauge { id: window; x: named.width + Style.space(8); anchors.verticalCenter: parent.verticalCenter; width: Style.space(16); line: Style.space(2); pct: view.otok.windowLeft(limit.modelData); tint: limit.stale ? view.soft : view.otok.dim(0.75) }
      Row {
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        spacing: Style.space(6)
        opacity: 1 - 0.4 * beat.value
        Small { visible: limit.rest === 0 && !limit.stale; anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; text: "\u{F033E}"; color: view.otok.ink(Commons.Color.urgent) }
        Small { font.bold: true; elide: Text.ElideNone; text: view.otok.percent(limit.rest); color: limit.low ? view.otok.ink(limit.tone) : view.otok.dim(0.95) }
      }
      HoverHandler { id: aim }
      Tip {
        open: aim.hovered && text !== ""
        x: window.x + window.width + Style.space(8)
        anchors.verticalCenter: parent.verticalCenter
        text: view.otok.renewsIn(limit.modelData) ? "\u{F0150} " + view.otok.renewsIn(limit.modelData) : ""
        ink: view.otok.filledInk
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
        width: limit.rest > 0 ? Math.max(height, parent.width * limit.rest / 100) : 0
        color: limit.tone
        Behavior on width { enabled: !Style.reduceMotion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
      }
      // A soft glow under the bar while it beats.
      Rectangle {
        visible: beat.value > 0
        x: -Style.space(2); y: -Style.space(2)
        width: Math.max(parent.height, parent.width * limit.rest / 100) + Style.space(4); height: parent.height + Style.space(4); radius: height / 2
        color: "transparent"
        border { width: Style.space(2); color: Util.alpha(limit.tone, 0.45 * beat.value) }
      }
    }
  }

  Column {
    id: people
    width: parent.width - facts.width
    move: Transition { enabled: !Style.reduceMotion; NumberAnimation { properties: "y"; duration: (keyedAsks.moving || keyedWorks.moving) ? Style.duration(220) : 0; easing.type: Easing.OutCubic }
      // A row still fading in when the card widens is moved, and that stops its fade: this ends it whole.
      // Always on for that, also at the first opening; only rows that change places slide.
      NumberAnimation { property: "opacity"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    add: Transition { enabled: !Style.reduceMotion; NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic } }
    // Quick actions (sketch B, Damir, 12.12.2026.): round, the words only on the mouse. z lifts the tips over what is below.
    Item {
      z: 5
      width: parent.width
      height: Style.space(42)
      Row {
        objectName: "quickRow"
        x: view.pad; anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(8)
        Chip {
          objectName: "quickClaudeNew"
          height: Style.space(28); image: view.otok.claudeIcon; glyph: "✻"; tip: "Nova Claude sesija"; tipLeft: true; tipBelow: true
          onClicked: view.otok.quick("claude-new")
          Rectangle {  // a plus on the logo: a new session
            visible: parent.pictured
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: -Style.space(1) }
            width: Style.space(12); height: width; radius: width / 2
            color: Commons.Color.accent
            Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.caption; font.bold: true; color: view.otok.filledInk; text: "+" }
          }
        }
        Chip { objectName: "quickClaude"; height: Style.space(28); image: view.otok.claudeIcon; glyph: "✻"; tip: "Claude Desktop"; tipBelow: true; onClicked: view.otok.quick("claude") }
        Chip { objectName: "quickGithub"; height: Style.space(28); image: view.otok.githubIcon; glyph: "\u{F02A4}"; tip: "GitHub Desktop"; tipBelow: true; onClicked: view.otok.quick("github") }
        Chip { objectName: "quickOrca"; height: Style.space(28); image: view.otok.orcaIcon; glyph: "O"; tip: "Orca"; tipBelow: true; onClicked: view.otok.quick("orca") }
        Chip { objectName: "quickAmp"; height: Style.space(28); image: view.otok.ampIcon; glyph: "\u{F0415}"; tip: "Amp"; tipBelow: true; onClicked: view.otok.quick("amp") }
      }
    }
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
      Small { visible: !view.works.length && !view.asks.length; x: view.pad + Style.space(6); height: Style.space(28); verticalAlignment: Text.AlignVCenter; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F0594}"; color: view.soft }  // a moon: nobody works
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
          readonly property real wanted: workFace.x + workFace.width + Style.space(11) + Math.max(who.implicitWidth + Style.space(8 + 14 + 6) + time.implicitWidth, about.implicitWidth) + view.pad
          width: people.width
          height: words.implicitHeight + Style.space(12)
          Rectangle {
            anchors { fill: parent; leftMargin: Style.space(10); rightMargin: Style.space(10); topMargin: Style.space(2); bottomMargin: Style.space(2) }
            radius: Style.space(18)
            color: Util.alpha(Commons.Color.popups.text, workMouse.containsMouse ? 0.08 : 0)
            Behavior on color { ColorAnimation { duration: Style.duration(160) } }
          }
          Face { id: workFace; cut: view.otok.capsule; x: view.pad; y: Style.space(6); avatar: work.job.avatar || ""; worker: work.job.worker === true; appIcon: view.otok.appIcon(work.job) }
          Column {
            id: words
            anchors { left: workFace.right; leftMargin: Style.space(11); right: parent.right; rightMargin: view.pad }
            y: Style.space(6)
            spacing: Style.space(1)
            Item {
              width: parent.width
              height: who.implicitHeight
              Plain { id: who; anchors { left: parent.left; right: turning.left; rightMargin: Style.space(8) } font.pixelSize: Style.font.body; font.bold: true; text: work.job.name }  // that it works says the ring and the time
              Ring { id: turning; kind: "start"; tint: Commons.Color.accent; live: view.live; width: Style.space(14); anchors { right: time.left; rightMargin: Style.space(6); verticalCenter: parent.verticalCenter } }
              Small { id: time; anchors { right: parent.right; verticalCenter: parent.verticalCenter } elide: Text.ElideNone; text: view.otok.duration(work.ran); color: work.ran > view.otok.longMs ? view.otok.ink(Commons.Color.warning) : view.soft }
            }
            Small { id: about; width: parent.width; text: work.job.text; visible: text !== ""; wrapMode: Text.Wrap; maximumLineCount: 2 }
            Small { width: parent.width; text: work.job.said || ""; visible: text !== ""; color: view.soft; wrapMode: Text.Wrap; maximumLineCount: view.rows.length > 2 ? 2 : 3 }
          }
          MouseArea { id: workMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: view.otok.openJob(work.job) }
        }
      }
      Small { visible: view.more > 0; x: view.pad + Style.space(41); height: Style.space(20); text: "+" + view.more; color: view.soft }
    }
    Loader {
      id: peopleDone
      objectName: "peopleDone"
      property bool firstPart: false
      width: parent.width; active: view.roomy; visible: active; sourceComponent: doneToday
      Binding { target: peopleDone.item; property: "first"; value: peopleDone.firstPart; when: peopleDone.item !== null }
    }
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
  // A limit's row as wide as it is drawn: the name bold, the ring of its time, then what is left.
  function limitWidth(l) {
    return boldFont.advanceWidth(limitLabel(l)) + Style.space(8 + 14 + 8 + 16) + boldFont.advanceWidth(otok.percent(otok.limitLeft(l)))
  }
  // What was done may take two lines, so it does not widen the island.
  readonly property real factsNeed: {
    var row = Style.space(36 + 8 + 8), most = 0
    var sign = Math.max.apply(null, ["\u{F015A}", "\u{F0150}", "\u{F05E1}", "\u{F4DD}", "\u{F09DE}"].map(function(s) { return signFont.advanceWidth(s) }))
    otok.openPrs.slice(0, prMost).forEach(function(p) {
      most = Math.max(most, row + plainFont.advanceWidth(p.text || "") + sign)
    })
    otok.limits.forEach(function(l) { most = Math.max(most, limitWidth(l)) })
    if (mainLimits.length > 0 && otherLimits.length > 0) {
      var rightText = otherMinRest >= 0 ? otok.percent(otherMinRest) : String(otherLimits.length)
      most = Math.max(most, Style.space(16 + 4 + 12) + plainFont.advanceWidth(otherLimitNames) + plainFont.advanceWidth(rightText))
    }
    return Math.ceil(most + 2 * (pad + Style.space(2)) + Style.space(4))
  }
  // Taken once, when it opens: it does not twitch when a longer title comes meanwhile (Dizajner 9.12.2026.);
  // that one is cut with "…" until the next opening.
  property real factsWidth: factsMin
  property var seenHere: ({})  // PRs right-clicked as seen while it is open
  Component.onCompleted: {
    factsWidth = Math.max(factsMin, Math.min(factsMost, factsNeed))
    Qt.callLater(measureLeft)
  }
  readonly property real wanted: leftWidth + factsWidth

  Column {
    id: facts
    x: people.width
    width: view.factsWidth
    // Where the Amp threads work, side by side (Damir, 12.12.2026.): the orbs (always two places, so their side never
    // grows) and the runner kolepc, whose circles take what is left of the row and wrap when there are many.
    // A click opens the thread.
    Part {
      objectName: "ampPart"
      visible: view.hasAmp
      first: true
      Row {
        width: parent.width
        spacing: Style.space(24)
        Column {
          id: orbsSide
          width: Style.space(108)
          z: orbsFleet.hot ? 1 : 0  // a sign of the orbs may lie over the runner's head, not under it
          Head { shape: "orb"; iconName: "orbsIcon"; jobs: view.otok.ampOrbs; text: "Orbovi"; end: view.otok.ampOrbs.length + "/" + view.otok.orbsMost }
          Fleet { id: orbsFleet; bound: facts; otok: view.otok; jobs: view.otok.ampOrbs; slots: view.otok.orbsMost; shape: "orb"; meter: true; live: view.live; freeTip: "Slobodan orb" }
        }
        Column {
          width: parent.width - orbsSide.width - parent.spacing
          z: runnerFleet.hot ? 1 : 0
          Head { shape: "cube"; iconName: "runnerIcon"; jobs: view.otok.ampRunner; text: "Runner"; end: view.otok.ampRunner.length }
          Fleet { id: runnerFleet; bound: facts; otok: view.otok; jobs: view.otok.ampRunner; slots: 1; shape: "cube"; size: Style.space(30); live: view.live }
        }
      }
    }
    Loader {
      id: factsDone
      objectName: "factsDone"
      property bool firstPart: !view.hasAmp
      width: parent.width; active: !view.roomy; visible: active; sourceComponent: doneToday
      Binding { target: factsDone.item; property: "first"; value: factsDone.firstPart; when: factsDone.item !== null }
    }
    Part {
      objectName: "prsPart"
      visible: view.otok.openPrs.length > 0
      first: !view.hasAmp && view.roomy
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
      objectName: "limitsPart"
      visible: view.otok.limits.length > 0
      first: !view.hasAmp && view.roomy && view.otok.openPrs.length === 0
      Head { sign: "\u{F04C5}"; text: "Limiti" }
      // A bar for each limit, like Usage in Claude Desktop (Damir, 8.12.2026.), but what is left, not what is used
      // (Damir, 9.12.2026.): the bar empties and is yellow from 20 % left, red from 5 %, where it also beats. The
      // ring by the name is the time of the limit that is left; its words come on the mouse (Damir, 12.12.2026.:
      // less text). An old number is grey. Non-Claude limits collapse under a single row (Damir, 9.12.2026.).
      Column {
        id: limitRows
        width: parent.width
        spacing: Style.space(10)
        Repeater {
          model: view.mainLimits.length > 0 ? view.mainLimits : view.otherLimits
          LimitBar {}
        }
        Item {
          id: moreLimitsRow
          objectName: "moreLimitsRow"
          visible: view.mainLimits.length > 0 && view.otherLimits.length > 0
          width: parent.width
          height: moreLabel.implicitHeight + Style.space(8)
          Rectangle {
            anchors { fill: parent; leftMargin: -Style.space(6); rightMargin: -Style.space(6) }
            radius: Style.space(9)
            color: Util.alpha(Commons.Color.popups.text, 0.07)
            opacity: moreMouse.containsMouse ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }
          }
          Small {
            id: moreArrow
            width: Style.space(16)
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideNone
            text: view.moreLimits ? "\u{F0140}" : "\u{F0142}"
            color: view.soft
          }
          Small {
            id: moreLabel
            anchors { left: moreArrow.right; leftMargin: Style.space(4); right: moreRest.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
            text: view.otherLimitNames
            color: view.soft
          }
          Small {
            id: moreRest
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            elide: Text.ElideNone
            text: view.otherMinRest >= 0 ? view.otok.percent(view.otherMinRest) : String(view.otherLimits.length)
            color: view.otherMinRest >= 0 && view.otherMinRest <= 20 ? view.otok.ink(view.otok.limitTint(view.otherMinRest)) : view.soft
          }
          MouseArea {
            id: moreMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: view.moreLimits = !view.moreLimits
          }
        }
        Column {
          id: otherLimitsCol
          objectName: "otherLimitsCol"
          visible: view.mainLimits.length > 0 && view.otherLimits.length > 0 && view.moreLimits
          width: parent.width
          spacing: Style.space(10)
          Repeater {
            objectName: "otherLimitsRepeater"
            model: otherLimitsCol.visible ? view.otherLimits : []
            LimitBar {}
          }
        }
      }
    }
  }

  Component {
    id: doneToday
    Part {
      Head { sign: "\u{F05E1}"; text: "Danas gotovo"; end: view.otok.doneToday.length || "" }
      Small { visible: !view.otok.doneToday.length; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F05E1}"; color: Util.alpha(Commons.Color.popups.text, 0.3) }  // nothing yet: an empty check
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
      glyph: "\u{F0594}"  // a moon; while it is on, a ring runs down the hour
      tipLeft: true
      tip: view.otok.timed ? "Ne ometaj još " + Math.max(1, Math.ceil((view.otok.quietUntil - view.otok.now) / 60000)) + " min" : "Ne ometaj 60 min"
      tint: Commons.Color.accent
      glow: view.otok.timed ? 0.3 : 0
      onClicked: view.otok.toggleQuiet()
      Gauge {
        visible: view.otok.timed
        anchors.centerIn: parent; width: parent.width; line: Style.space(2)
        pct: Math.max(0, Math.min(100, 100 * (view.otok.quietUntil - view.otok.now) / 3600000))
        tint: Commons.Color.accent
      }
    }
    Chip {
      visible: !!view.otok.clock
      anchors { left: hush.right; leftMargin: Style.space(6); verticalCenter: parent.verticalCenter }
      glyph: "\u{F0954}"
      tip: "Promijeni sat"
      onClicked: view.otok.clock.cycleFormat()
    }
    Chip {
      visible: view.otok.wait.length > 0
      anchors { right: parent.right; rightMargin: view.pad; verticalCenter: parent.verticalCenter }
      glyph: "\u{F012D}"
      tip: "Sve pročitano"
      tipRight: true
      onClicked: view.otok.settleAll()
    }
  }
}
