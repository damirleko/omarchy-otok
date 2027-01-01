import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// Limit bar: short label on left, percent (or red locked capsule) on right, thin 5 px bar below.
// Renew / blocked / paused details show only in hover Tip. Color always follows actual remaining (limitLeft).
Column {
  id: limit
  required property var otok
  required property color soft
  objectName: "limitBar"
  required property var modelData
  readonly property bool stale: modelData.stale === true
  readonly property bool blocked: modelData.blocked === true
  readonly property bool muted: stale || blocked
  readonly property int rest: limit.otok.limitLeft(modelData)
  readonly property int shown: limit.otok.limitShown(modelData)
  readonly property bool locked: rest === 0 && !stale
  readonly property color tone: muted ? limit.soft : limit.otok.limitTint(rest)
  readonly property bool low: rest <= 20 && !muted
  readonly property bool runs: !muted && limit.otok.runsOut(modelData)  // it will not last until it is renewed (1.66.0)
  readonly property string hoverTip: {
    if (modelData.paused === true || stale) return "Pauzirano"
    if (blocked) return modelData.blockedUntil ? ("Čeka tjedni limit · " + modelData.blockedUntil) : "Čeka tjedni limit"
    if (runs) return String(modelData.forecast.tip || "")
    var r = limit.otok.renewsIn(modelData)
    return r ? ("\u{F0150} Obnova za " + r) : ""
  }
  width: parent.width
  spacing: Style.space(4)
  Beat { id: beat; objectName: "limitBeat"; beating: limit.rest <= 5 && limit.rest > 0 && !limit.muted && limit.visible }
  Item {
    id: head
    width: parent.width
    height: Math.max(named.implicitHeight, lockedPill.visible ? lockedPill.height : Style.space(16))
    z: aim.hovered ? 20 : 0
    Small {
      id: named
      objectName: "limitName"
      anchors.verticalCenter: parent.verticalCenter
      font.bold: true
      elide: Text.ElideRight
      width: Math.max(0, parent.width - (lockedPill.visible ? lockedPill.width : pctText.implicitWidth) - (runsText.visible ? runsText.implicitWidth + Style.space(8) : 0) - Style.space(6))
      color: limit.muted ? limit.soft : Commons.Color.popups.text
      text: limit.otok.limitLabel(limit.modelData)
    }
    Rectangle {
      id: lockedPill
      objectName: "limitLockedPill"
      visible: limit.locked
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      height: Style.space(18)
      width: lockedRow.implicitWidth + Style.space(10)
      radius: Theme.radius(height / 2)
      color: Theme.fill(Util.alpha(Theme.urgent, 0.18))
      border.width: 1
      border.color: Theme.edge(Util.alpha(Theme.urgent, 0.45), false, false, Theme.urgent)
      Row {
        id: lockedRow
        anchors.centerIn: parent
        spacing: Style.space(4)
        Small { anchors.verticalCenter: parent.verticalCenter; elide: Text.ElideNone; text: "\u{F033E}"; color: limit.otok.ink(Theme.urgent) }
        Small { objectName: "limitLockedPct"; anchors.verticalCenter: parent.verticalCenter; font.bold: true; elide: Text.ElideNone; text: limit.otok.percent(limit.shown); color: limit.otok.ink(Theme.urgent) }
      }
    }
    // When it runs out, before the percent: the triangle says it, the time or the day when (F, 1.66.0).
    Small {
      id: runsText
      objectName: "limitForecast"
      visible: limit.runs && !limit.locked
      anchors { right: pctText.left; rightMargin: Style.space(8); verticalCenter: parent.verticalCenter }
      font.bold: true
      elide: Text.ElideNone
      text: limit.runs ? "\u25B2 " + modelData.forecast.text : ""
      color: limit.otok.ink(Theme.urgent)
    }
    Small {
      id: pctText
      objectName: "limitPct"
      visible: !limit.locked
      anchors { right: parent.right; verticalCenter: parent.verticalCenter }
      opacity: 1 - 0.4 * beat.value
      font.bold: true
      elide: Text.ElideNone
      text: limit.otok.percent(limit.shown)
      color: limit.muted ? limit.soft : limit.low ? limit.otok.ink(limit.tone) : limit.otok.dim(0.95)
    }
    HoverHandler { id: aim }
    Tip {
      objectName: "limitTip"
      open: aim.hovered && text !== ""
      anchors { bottom: parent.top; bottomMargin: Style.space(4); horizontalCenter: parent.horizontalCenter }
      text: limit.hoverTip
    }
  }
  Rectangle {
    width: parent.width
    height: Style.space(5)
    radius: Theme.radius(height / 2)
    color: Theme.fg(0.12)
    Rectangle {
      objectName: "limitFill"
      height: parent.height
      radius: parent.radius
      width: limit.shown > 0 ? Math.max(height, parent.width * limit.shown / 100) : 0
      color: limit.muted ? Theme.fg(0.28) : limit.tone
      Behavior on width { enabled: !Style.reduceMotion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }
    Blocks { objectName: "meterBlocks" }
    // A soft glow under the bar while it beats.
    Rectangle {
      visible: beat.value > 0
      x: -Style.space(2); y: -Style.space(2)
      width: Math.max(parent.height, parent.width * limit.shown / 100) + Style.space(4); height: parent.height + Style.space(4); radius: Theme.radius(height / 2)
      color: "transparent"
      border { width: Style.space(2); color: Util.alpha(limit.tone, 0.45 * beat.value) }
    }
  }
}
