import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Limits.js" as L

// A limit widget of the overview (1.73.0). The big card is the active Claude account: its name, then a row for the 5h and one
// for the week (1.95.0), each with its word, a percent, the time to its renewal and under them a bar of its own with a tick
// for how much of the period has passed. The 5h is the main one, bigger than the week, and so is the only limit of an account
// that has one (1.101.0). A small card is any other account or group: a ring with the limit nearest to its end,
// the name and when that one renews; the bubble lists all of them.
// The short words (5h, Week, 2d 6h) are only here; the rest of the app keeps Croatian.
// In the views of rows and rings (1.86.0) every account is drawn alike, as a row or as a big ring; `big` then only lights the active one.
Rectangle {
  id: card
  objectName: "limitCard"
  required property var otok
  property var group: ({ name: "", info: "", limits: [] })  // name, bubble text and limits of one account or group
  property bool big: false
  property string form: "card"  // "card", "row" or "ring": the view of the limits
  readonly property bool wide: big && form === "card"  // the big card with its two bars
  property Item within: null  // the bubbles stay inside this item
  property bool onScreen: true  // for the beat of a limit that is nearly gone
  property real tall: Style.space(162)  // the height of the area: the big card fills it, three small ones and their gaps make it
  property real fill: 1  // how much of its width each bar of the big card has so far (the way in of the overview)

  readonly property var limits: group.limits || []
  readonly property double nowSec: otok.now / 1000
  readonly property var fableLimit: limits.find(function(l) { return l.group === "Claude Fable" }) || null
  readonly property var meterLimits: {
    var own = limits.filter(function(l) { return l.group !== "Claude Fable" })
    var out = []
    // The bar "tj" is always the main weekly limit (row label Tj.), whatever the order; another weekly one stays in the bubble.
    var week = own.find(function(o) { return o.short === "tj" && o.rowLabel === "Tj." }) || own.find(function(o) { return o.short === "tj" })
    var five = own.find(function(o) { return o.short === "5h" })
    if (week) out.push(week)
    if (five) out.push(five)
    return out
  }
  readonly property var near: L.nearest(limits, otok.limitLeft)
  readonly property bool paused: limits.some(function(l) { return l.paused === true })
  readonly property bool allStale: limits.length > 0 && limits.every(function(l) { return l.stale === true })
  readonly property bool muted: paused || allStale
  function spent(l) { return !!l && otok.limitLeft(l) === 0 && l.stale !== true }
  readonly property bool alarm: !muted && (big && form !== "ring" ? meterLimits.some(spent) : spent(near))
  readonly property int fableShown: fableLimit ? otok.limitShown(fableLimit) : 0
  // The limits of the big card that have no bar of their own (a second weekly one); they are told in its bubble.
  readonly property var extraLimits: limits.filter(function(l) { return l.group !== "Claude Fable" && !sameLimit(l, meterLimits) })
  // The name of the account as a sign (1.80.1): Claude's, Gemini's or Google's; "Max" and "Pro" stay beside Claude's. The name, now not
  // written, leads the bubble of a small card (the big card's bubble has it in `info`).
  readonly property var mark: L.accountMark(String(group.name || ""))
  // The name written in a row and under a ring: the plan beside Claude's sign, else the name of the account or group.
  readonly property string label: mark && mark.rest !== "" ? mark.rest : String(group.name || "")
  // When the limit nearest to its end renews, in a small card, a row and under a ring.
  readonly property string nearTime: !near || muted || near.stale === true || near.blocked === true || when(near) === "" ? "" : "\u{F0150} " + when(near)
  readonly property string tipHead: big ? String(group.info || "") : mark ? String(group.name) : ""
  readonly property string shownTip: !wide && tipHead !== "" && tipText !== "" ? tipHead + "\n" + tipText : tipText
  readonly property string tipText: {
    if (!wide) return limits.slice().sort(function(a, b) { return order(a) - order(b) }).map(line).join("\n")
    return [String(group.info || "")].concat(extraLimits.map(line)).filter(function(t) { return t !== "" }).join("\n")
  }

  // By what a limit is (not by the object, which can be another copy of it): is it one of the list? With a key it is key and
  // account; without one, the fields and the percent, so two weekly limits of one account stay two.
  function same(a, b) {
    if (a.key !== undefined && b.key !== undefined) return a.key === b.key && a.accountId === b.accountId
    return a.short === b.short && a.group === b.group && a.rowLabel === b.rowLabel && a.name === b.name && a.accountId === b.accountId && a.pct === b.pct
  }
  function sameLimit(l, list) { return list.some(function(o) { return same(o, l) }) }
  // Week is the main weekly limit (Tj., or no label); any other weekly one is always told by its own label.
  function weekName(l) { return !l.rowLabel || l.rowLabel === "Tj." ? "Week" : String(l.rowLabel) }
  function order(l) { return l.group === "Claude Fable" ? 2 : l.short === "5h" ? 0 : 1 }
  // Week, unless the card has another limit of the same kind: then each is told by its own label (Claude/GPT, Gemini Pro).
  function word(l) {
    if (l.group === "Claude Fable") return "Fable"
    if (l.short === "5h") return "5h"
    var weekly = limits.filter(function(o) { return o.group !== "Claude Fable" && o.short !== "5h" })
    var name = weekName(l)
    var at = weekly.indexOf(l)  // the very object, or else the one that is the same by what it is
    if (at < 0) at = weekly.findIndex(function(o) { return same(o, l) })
    var before = at < 0 ? 0 : weekly.slice(0, at).filter(function(o) { return weekName(o) === name }).length
    return before > 0 ? name + " " + (before + 1) : name
  }
  // When a limit renews, in the short words; as the service says it when there is no moment to count from. A moment that has
  // passed says nothing (as Service.renewsIn): the word of the service would be of the last renewal, not the next.
  function when(l) {
    var at = l.resetsAt || 0
    if (at <= 0) return String(l.resets || "")
    return at > nowSec ? L.span(at - nowSec) : ""
  }
  function line(l) {
    var what = l.paused === true || l.stale === true ? "Pauzirano" : l.blocked === true ? "Čeka tjedni limit" : otok.runsOut(l) ? "\u25B2 " + (l.forecast || ({})).text : when(l) !== "" ? "\u{F0150} " + when(l) : ""
    return word(l) + (what !== "" ? "  " + what : "")
  }

  height: wide ? tall : Style.space(50)
  radius: Theme.radius(Style.space(wide ? 16 : 14))
  color: Theme.fill(alarm ? Util.alpha(Theme.urgent, 0.11) : muted ? Theme.fg(0.04) : big ? Util.alpha(Theme.accent, 0.11) : Theme.fg(0.07))
  border.width: 1
  border.color: Theme.edge(alarm ? Util.alpha(Theme.urgent, 0.36) : muted ? Theme.stroke(0.1) : big ? Util.alpha(Theme.accent, 0.36) : Theme.stroke(0.12),
    aim.hovered, false, alarm ? Theme.urgent : big && !muted ? Theme.accent : "")
  z: aim.hovered ? 20 : 0  // its bubble over the cards under it
  HoverHandler { id: aim }
  Tip {
    objectName: "limitCardTip"
    open: aim.hovered && text !== "" && !meterAim()
    lines: Math.max(4, text.split("\n").length)  // a line for each limit (4 at least, for a long one that wraps)
    maxWidth: Style.space(260)
    // Over the card; under it when there is no room over it in the overview. The big card stands right under the gauge of
    // the limits, so its bubble lies beside the gauge (1.107.0), not on it.
    y: {
      var over = -height - Style.space(card.big ? 7 : 3)
      if (!open || !card.within) return over
      return parent.mapToItem(card.within, 0, over).y < 0 ? parent.height + Style.space(3) : over
    }
    x: {
      if (card.big) return Style.space(36)
      var mid = (parent.width - width) / 2
      if (!open || !card.within) return mid
      var left = parent.mapToItem(card.within, mid, 0).x
      return mid + Math.max(-left, Math.min(0, card.within.width - (left + width)))
    }
    text: card.shownTip
  }
  // The bubble of a bar is its own while the mouse is on it, so the two never stand over each other.
  function meterAim() { return wide && meters.hovered }

  // ---- the big card
  Item {
    visible: card.wide
    anchors { fill: parent; leftMargin: Style.space(12); rightMargin: Style.space(12); topMargin: Style.space(10) }
    Rectangle {
      id: dot
      anchors { left: parent.left; verticalCenter: nameText.verticalCenter }
      width: Style.space(7); height: width; radius: Theme.dot(width)
      color: card.muted ? card.otok.dim(0.55) : Theme.accent
    }
    AccountMark {
      id: bigMark
      objectName: "cardMark"
      visible: !!card.mark
      anchors { left: parent.left; leftMargin: Style.space(13); verticalCenter: nameText.verticalCenter }
      kind: card.mark ? card.mark.kind : ""
      tone: card.mark ? card.mark.color : "transparent"
      opacity: card.muted ? 0.55 : 1
    }
    Plain {
      id: nameText
      objectName: "cardName"
      x: Style.space(13) + (bigMark.visible ? bigMark.width + Style.space(6) : 0)
      width: Math.min(implicitWidth, parent.width - x - (fableText.visible ? fableText.implicitWidth + Style.space(8) : 0) - (pauseText.visible ? pauseText.implicitWidth + Style.space(6) : 0))
      font.pixelSize: Style.font.body
      font.bold: true
      color: card.muted ? card.otok.dim(0.65) : Commons.Color.popups.text
      text: card.wide ? (card.mark ? card.mark.rest : String(card.group.name || "")) : ""
    }
    Plain {
      id: pauseText
      objectName: "cardPause"
      visible: card.muted
      anchors { left: nameText.right; leftMargin: Style.space(6); verticalCenter: nameText.verticalCenter }
      elide: Text.ElideNone
      font.pixelSize: Style.font.bodySmall
      color: card.otok.dim(0.65)
      text: "\u{F03E4}"
    }
    // What is spent of the extra limit of this account (not shown while it is 0).
    Plain {
      id: fableText
      objectName: "cardFable"
      visible: card.wide && !!card.fableLimit && card.fableLimit.pct > 0
      anchors { right: parent.right; verticalCenter: nameText.verticalCenter }
      elide: Text.ElideNone
      font.pixelSize: Style.font.bodySmall
      color: card.otok.dim(0.8)
      text: "Fable " + card.otok.percent(card.fableShown)
    }
    Item {
      id: meters
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: Style.space(13) }
      height: Style.space(117)  // from the top of the main row to the bottom of the week's bar
      readonly property bool hovered: {
        for (let i = 0; i < children.length; i++) if (children[i].hovered === true) return true
        return false
      }
      Repeater {
        model: card.wide ? 2 : 0  // always the two rows, 5h and Week, shown by what the account has: a limit that goes or comes does not rebuild the other
        Meter {
          required property int index
          short: ["5h", "tj"][index]
          // The 5h at the top and the week at the bottom; one limit alone stands in the middle of the card.
          y: card.meterLimits.length < 2 ? Style.space(22) : index === 1 ? meters.height - height : 0
        }
      }
    }
  }

  // One limit of the big card: its name, the percent, the time (or the forecast), and the bar under them. In a row it is brief (smaller, with no
  // time, tick or bubble, which are the row's), and its 5h is bare: the percent only.
  component Meter: Item {
    id: meter
    objectName: "limitMeter"
    property string short
    property bool brief: false
    property bool bare: false
    property bool tagged: false  // a bare one that still says its name (1.90.0)
    readonly property bool major: !brief && (short === "5h" || card.meterLimits.length === 1)
    readonly property real fullSize: Style.space(brief ? 13 : major ? 44 : 16)
    readonly property real digitSize: fitted(String(shown))
    // A number too wide for the room before the time or the forecast ("100 %") is drawn smaller.
    function fitted(text) {
      if (brief) return fullSize
      var used = (time.text !== "" ? time.width + Style.space(6) : 0) + (runs ? runsSign.width + Style.space(4) : 0)
      var need = widthAt(text, fullSize) + widthAt("%", Style.space(major ? 24 : 12)) + Style.space(1)
      return Math.min(fullSize, Math.floor(fullSize * (width - shift - used) / need))
    }
    // Measured at one size and scaled: a binding does not see the font change behind a method of FontMetrics.
    function widthAt(text, size) { return sizing.advanceWidth(text) * size / sizing.font.pixelSize }
    FontMetrics { id: sizing; font.family: Style.font.family; font.pixelSize: 100; font.bold: true }
    readonly property var found: card.meterLimits.find(function(l) { return l.short === meter.short }) || null
    readonly property var limit: found || ({ pct: 0, short: meter.short })  // a bar without its limit is hidden
    visible: found !== null
    readonly property bool stale: limit.stale === true
    readonly property bool blocked: limit.blocked === true
    readonly property bool muted: stale || blocked || limit.paused === true
    readonly property int rest: card.otok.limitLeft(limit)
    readonly property int shown: card.otok.limitShown(limit)
    readonly property bool locked: rest === 0 && !stale
    readonly property bool runs: !muted && card.otok.runsOut(limit)
    readonly property bool low: rest <= 20 && !muted
    readonly property color tone: muted ? Theme.fg(0.28) : card.otok.limitTint(rest)
    readonly property string pctText: card.otok.percent(shown)
    // How much of the period has passed (what is left of it while the bars show what is left), or -1: no tick.
    readonly property real mark: {
      if (locked || stale) return -1
      var e = L.elapsed(limit, card.nowSec)
      return e < 0 ? -1 : card.otok.limitsUsed ? e : 1 - e
    }
    readonly property bool hovered: meterAim.hovered
    readonly property string tipText: {
      if (limit.paused === true || stale) return "Pauzirano"
      if (blocked) return limit.blockedUntil ? "Čeka tjedni limit · " + limit.blockedUntil : "Čeka tjedni limit"
      if (runs) return String((limit.forecast || ({})).tip || "")
      var r = card.when(limit)
      return r !== "" ? "\u{F0150} Obnova za " + r : ""
    }
    width: parent ? parent.width : 0
    height: brief ? Math.max(figures.height, lock.height) : Style.space(major ? 70 : 32)
    // The big card has a column of percents after the words; the week of a row stands at the right of its box, by the bar.
    readonly property real shift: !brief ? Style.space(40) : bare && !tagged ? width - Math.max(figures.width, lock.width) : 0
    Beat { id: beat; objectName: "limitBeat"; beating: meter.rest <= 5 && meter.rest > 0 && !meter.muted && card.onScreen }
    // A percent that changes while it is looked at turns over (1.99.0): only the digit that changed, about 0.4 s. What it
    // is of and its number are read in one go, so another account or "used" instead of "left" is never taken for a change.
    // A lock is no number, so it neither turns into one nor from it.
    readonly property var reading: {
      var l = found
      if (!l || (card.otok.limitLeft(l) === 0 && l.stale !== true)) return null
      return { of: [l.accountId, l.group, l.name, l.rowLabel, card.otok.limitsUsed].join("|"), text: String(card.otok.limitShown(l)) }
    }
    property var seen: null   // the reading before this one
    property string was: ""   // the number that is turning away
    property real turn: 1     // how far the turn is
    readonly property bool turning: roll.running
    readonly property real charWidth: digits.width / Math.max(1, digits.text.length)
    // The width of the number as it is drawn: from that of the old one to that of the new, so "%" never jumps.
    property int wasSize: 0   // the size the old number had, and its width at that size
    property real wasWidth: 0
    readonly property real numberWidth: turning ? digits.width + (1 - Math.min(1, turn)) * (wasWidth - digits.width) : digits.width
    function settle() { roll.stop(); turn = 1 }
    onReadingChanged: {
      var a = seen, b = reading
      seen = b
      if (a && b && a.of === b.of && a.text === b.text) return  // the same again: a turn goes on
      settle()
      if (!a || !b || a.of !== b.of || Style.reduceMotion || !card.onScreen || !visible) return
      was = a.text
      wasSize = fitted(was)
      wasWidth = widthAt(was, wasSize)
      turn = 0
      roll.start()
    }
    Component.onCompleted: seen = reading
    onVisibleChanged: if (!visible) settle()
    Connections { target: card; function onOnScreenChanged() { if (!card.onScreen) meter.settle() } }
    NumberAnimation { id: roll; target: meter; property: "turn"; from: 0; to: 1; duration: 400; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
    // The words sit on the line of the big digits; in the big card that line is fixed above the bar, so a lock moves nothing.
    readonly property real base: !brief ? height - Style.space(major ? 28 : 13) : locked ? lock.baselineOffset : digits.baselineOffset
    Item {
      id: figures
      objectName: "meterPct"
      x: meter.shift
      y: meter.brief ? 0 : meter.base - digits.baselineOffset
      visible: !meter.locked
      width: meter.numberWidth + pctSign.width + Style.space(1)
      height: digits.height
      opacity: 1 - 0.4 * beat.value
      Plain {
        id: digits
        objectName: "meterNumber"
        opacity: meter.turning ? 0 : 1  // drawn by the roll meanwhile; it keeps its place and size
        elide: Text.ElideNone
        font.pixelSize: meter.digitSize
        font.bold: true
        color: meter.muted ? card.otok.dim(0.55) : meter.low ? card.otok.ink(meter.tone) : card.otok.dim(0.95)
        text: String(meter.shown)
      }
      // The digits by their place from the units: the one that changed goes up and the new one comes from under it, seen
      // only as high as a digit is, so none of it goes under the bar or into the line above.
      TextMetrics { id: inkOfDigit; font: digits.font; text: "0" }
      Item {
        id: digitRoll
        objectName: "digitRoll"
        readonly property real room: meter.charWidth * 2  // for a place that goes away on the left
        readonly property real grown: Math.max(1, meter.wasSize / meter.digitSize)  // the old number can be the bigger one
        readonly property real inkTop: digits.baselineOffset + Math.floor(inkOfDigit.tightBoundingRect.y * grown) - 1
        visible: meter.turning
        x: -room
        y: inkTop
        width: room + meter.numberWidth
        height: Math.ceil(inkOfDigit.tightBoundingRect.height * grown) + 2
        clip: true
        Repeater {
          model: meter.turning ? Math.max(meter.was.length, digits.text.length) : 0
          Item {
            id: slot
            objectName: "digitSlot"
            required property int index
            readonly property string from: meter.was.charAt(meter.was.length - 1 - index)
            readonly property string to: digits.text.charAt(digits.text.length - 1 - index)
            readonly property bool changed: from !== to
            x: digitRoll.width - (index + 1) * meter.charWidth
            y: -digitRoll.inkTop
            Plain {
              objectName: "digitOld"
              visible: slot.changed
              // At its own size, side by side from the units and on the same line.
              x: (slot.index + 1) * (meter.charWidth - meter.wasWidth / meter.was.length)
              y: digits.baselineOffset - baselineOffset - meter.turn * digitRoll.height
              elide: Text.ElideNone
              font.family: digits.font.family
              font.bold: true
              font.pixelSize: meter.wasSize
              color: digits.color
              text: slot.from
            }
            Plain {
              objectName: "digitNew"
              y: slot.changed ? (1 - meter.turn) * digitRoll.height : 0
              elide: Text.ElideNone
              font: digits.font
              color: digits.color
              text: slot.to
            }
          }
        }
      }
      Plain {
        id: pctSign
        objectName: "meterSign"
        x: meter.numberWidth + Style.space(1)
        y: digits.baselineOffset - baselineOffset
        elide: Text.ElideNone
        font.pixelSize: meter.brief ? Style.font.caption : meter.major ? Math.round(meter.digitSize * 24 / 44) : Style.space(12)
        font.bold: true
        color: digits.color
        text: "%"
      }
    }
    Plain {
      id: lock
      objectName: "meterLock"
      x: meter.shift
      y: meter.brief ? 0 : meter.base - baselineOffset
      visible: meter.locked
      elide: Text.ElideNone
      font.pixelSize: meter.major ? Style.space(32) : meter.fullSize  // the glyph fills its size, a digit does not
      color: card.otok.ink(Theme.urgent)
      text: "\u{F033E}"
    }
    Plain {
      id: label
      objectName: "meterLabel"
      visible: !meter.bare || meter.tagged
      x: meter.brief ? meter.shift + (meter.locked ? lock.width + Style.space(8) : figures.width + Style.space(6)) : 0
      y: meter.base - baselineOffset
      width: meter.brief ? implicitWidth : meter.shift - Style.space(6)  // a long name is cut before the percents
      elide: meter.brief ? Text.ElideNone : Text.ElideRight
      font.pixelSize: Style.font.body
      color: card.otok.dim(0.65)
      text: card.word(meter.limit)
    }
    Plain {
      id: time
      objectName: "meterTime"
      visible: !meter.brief
      anchors.right: parent.right
      y: meter.base - baselineOffset
      elide: Text.ElideNone
      font.pixelSize: Style.font.bodySmall
      font.bold: meter.runs
      color: meter.runs ? card.otok.ink(Theme.urgent) : card.otok.dim(0.65)
      text: meter.runs ? String((meter.limit.forecast || ({})).text || "") : meter.muted || card.when(meter.limit) === "" ? "" : "\u{F0150} " + card.when(meter.limit)
    }
    Plain {
      id: runsSign
      objectName: "meterRuns"
      visible: meter.runs
      anchors { right: meter.brief ? parent.right : time.left; rightMargin: meter.brief ? 0 : Style.space(4) }
      y: meter.base - baselineOffset
      elide: Text.ElideNone
      font.pixelSize: Style.font.caption
      font.bold: true
      color: card.otok.ink(Theme.urgent)
      text: "\u25B2"
    }
    Rectangle {
      id: track
      visible: !meter.bare
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
      height: Style.space(meter.major ? 10 : 5)
      radius: Theme.radius(height / 2)
      color: Theme.fg(0.12)
      // The bar lights up shortly while its number turns: a few faint rings around what is filled, no blur.
      Item {
        objectName: "meterGlow"
        width: bar.width
        height: parent.height
        visible: meter.turning
        opacity: Math.sin(Math.PI * Math.max(0, Math.min(1, meter.turn)))
        Repeater {
          model: [0.4, 0.22, 0.1]
          Rectangle {
            required property int index
            required property real modelData
            anchors.fill: parent
            anchors.margins: -Style.space(index + 1)
            radius: Theme.radius(height / 2)
            color: "transparent"
            border.width: Style.space(1)
            border.color: Util.alpha(bar.color, modelData)
          }
        }
      }
      Rectangle {
        id: bar
        objectName: "meterFill"
        height: parent.height
        radius: parent.radius
        property real level: meter.locked ? parent.width : meter.shown > 0 ? Math.max(height, parent.width * meter.shown / 100) : 0
        width: card.fill * level
        color: meter.locked ? Theme.urgent : meter.short === "5h" && !meter.low && !meter.muted ? Theme.fg(0.92) : meter.tone
        Behavior on level { enabled: !Style.reduceMotion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
      }
      Blocks { objectName: "meterBlocks" }
      Rectangle {
        objectName: "meterMark"
        visible: meter.mark >= 0 && !meter.brief
        x: Math.round(parent.width * Math.max(0, meter.mark) - width / 2)
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(2); height: Style.space(meter.major ? 16 : 11); radius: Theme.radius(width / 2)
        color: Commons.Color.popups.text
      }
    }
    HoverHandler { id: meterAim }
    Tip {
      objectName: "meterTip"
      open: !meter.brief && meterAim.hovered && text !== ""
      anchors { bottom: parent.top; bottomMargin: Style.space(2); horizontalCenter: parent.horizontalCenter }
      text: meter.tipText
    }
  }

  // ---- the small card
  Loader {
    active: card.form === "card" && !card.big
    anchors.fill: parent
    sourceComponent: Item {
      LimitRing {
        id: ring
        visible: !!card.near
        anchors { left: parent.left; leftMargin: Style.space(9); verticalCenter: parent.verticalCenter }
        otok: card.otok
        modelData: card.near || ({ pct: 0 })
        size: Style.space(40)  // the ring drawn is 36 across
        textSize: Style.space(13)
        onScreen: card.onScreen
      }
      AccountMark {
        id: miniMark
        objectName: "miniMark"
        visible: !!card.mark
        anchors { left: ring.right; leftMargin: Style.space(8); verticalCenter: parent.verticalCenter }
        width: Style.space(20); height: width
        kind: card.mark ? card.mark.kind : ""
        tone: card.mark ? card.mark.color : "transparent"
        opacity: card.muted ? 0.55 : 1
      }
      Plain {
        objectName: "miniName"
        anchors { left: miniMark.visible ? miniMark.right : ring.right; leftMargin: Style.space(8); right: miniTime.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
        font.pixelSize: Style.space(14)
        color: card.muted ? card.otok.dim(0.65) : Commons.Color.popups.text
        text: card.mark ? card.mark.rest : String(card.group.name || "")
      }
      Plain {
        id: miniTime
        objectName: "miniTime"
        anchors { right: parent.right; rightMargin: Style.space(11); verticalCenter: parent.verticalCenter }
        elide: Text.ElideNone
        font.pixelSize: Style.space(13)
        color: card.otok.dim(0.65)
        text: card.nearTime
      }
    }
  }

  // ---- a row: the sign and the name, the week with its bar, the 5h, when it renews
  Loader {
    active: card.form === "row"
    anchors.fill: parent
    sourceComponent: Item {
      AccountMark {
        id: rowMark
        visible: !!card.mark
        anchors { left: parent.left; leftMargin: Style.space(10); verticalCenter: parent.verticalCenter }
        kind: card.mark ? card.mark.kind : ""
        tone: card.mark ? card.mark.color : "transparent"
        opacity: card.muted ? 0.55 : 1
      }
      Plain {
        objectName: "rowName"
        x: Style.space(10) + (rowMark.visible ? rowMark.width + Style.space(6) : 0)
        width: Style.space(96) - x
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Style.font.body
        font.bold: true
        color: card.muted ? card.otok.dim(0.65) : Commons.Color.popups.text
        text: card.label
      }
      Meter {
        id: week
        short: "tj"
        brief: true
        bare: true
        x: Style.space(100); width: Style.space(40)
        anchors.verticalCenter: parent.verticalCenter
      }
      // One bar in two halves (1.90.0): the week above, the 5h under; with no 5h the week takes the whole bar.
      Rectangle {
        id: duo
        objectName: "rowDuo"
        visible: week.visible
        x: week.x + week.width + Style.space(6)
        width: Math.max(0, five.x - Style.space(6) - x)
        anchors.verticalCenter: parent.verticalCenter
        height: Style.space(five.found ? 11 : 7)
        radius: Theme.radius(height / 2)
        color: Theme.fg(0.12)
        readonly property real inner: width - Style.space(2)
        Rectangle {
          objectName: "rowWeekFill"
          x: Style.space(1); y: Style.space(1)
          height: five.found ? Style.space(4) : parent.height - Style.space(2)
          radius: Theme.radius(height / 2)
          width: week.locked ? duo.inner : week.shown > 0 ? Math.max(height, duo.inner * week.shown / 100) : 0
          color: week.locked ? Theme.urgent : week.tone
        }
        Rectangle {
          objectName: "rowFiveFill"
          visible: five.found !== null
          x: Style.space(1); y: Style.space(6)
          height: Style.space(4)
          radius: Theme.radius(height / 2)
          width: five.locked ? duo.inner : five.shown > 0 ? Math.max(height, duo.inner * five.shown / 100) : 0
          color: five.locked ? Theme.urgent : !five.low && !five.muted ? Theme.fg(0.92) : five.tone
        }
        Blocks { objectName: "meterBlocks" }
      }
      Meter {
        id: five
        short: "5h"
        brief: true
        bare: true
        tagged: true
        x: time.x - width - Style.space(6); width: Style.space(62)
        anchors.verticalCenter: parent.verticalCenter
      }
      Plain {
        id: time
        objectName: "rowTime"
        x: parent.width - width - Style.space(10); width: Style.space(58)
        anchors.verticalCenter: parent.verticalCenter
        horizontalAlignment: Text.AlignRight
        font.pixelSize: Style.font.bodySmall
        color: card.otok.dim(0.65)
        text: card.nearTime
      }
    }
  }

  // ---- a big ring: the limit of the small card, the name and when it renews under it
  Loader {
    active: card.form === "ring"
    anchors.fill: parent
    sourceComponent: Item {
      Column {
        anchors.centerIn: parent
        spacing: Style.space(6)
        LimitRing {
          visible: !!card.near
          anchors.horizontalCenter: parent.horizontalCenter
          otok: card.otok
          modelData: card.near || ({ pct: 0 })
          size: Math.min(Style.space(84), card.width - Style.space(16))
          line: Style.space(6)
          textSize: size < Style.space(52) ? Style.font.bodySmall : Style.space(18)
          onScreen: card.onScreen
        }
        Row {
          anchors.horizontalCenter: parent.horizontalCenter
          spacing: Style.space(4)
          AccountMark {
            id: ringMark
            visible: !!card.mark
            anchors.verticalCenter: parent.verticalCenter
            kind: card.mark ? card.mark.kind : ""
            tone: card.mark ? card.mark.color : "transparent"
            opacity: card.muted ? 0.55 : 1
          }
          Plain {
            objectName: "ringName"
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, card.width - Style.space(8) - (ringMark.visible ? ringMark.width + Style.space(4) : 0))
            font.pixelSize: Style.font.body
            font.bold: true
            color: card.muted ? card.otok.dim(0.65) : Commons.Color.popups.text
            text: card.label
          }
        }
        Plain {
          anchors.horizontalCenter: parent.horizontalCenter
          width: Math.min(implicitWidth, card.width - Style.space(6))
          font.pixelSize: Style.font.bodySmall
          color: card.otok.dim(0.65)
          text: card.nearTime
        }
      }
    }
  }
}
