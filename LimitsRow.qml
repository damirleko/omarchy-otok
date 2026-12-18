import QtQuick
import qs.Commons
import qs.Commons as Commons

// Active/primary main limits as one row of rings: shown percent (Ostalo or Potrošeno) in the ring
// and in its number, color always from actual remaining (warning from 20 % left, urgent from 5 %).
// Secondary accounts and non-Claude limits collapse into a quiet "+N" pill on the right.
Item {
  id: row
  required property var otok
  readonly property var allMainLimits: otok.limits.filter(function(l) { return otok.isMainLimit(l) })
  readonly property string primaryAccountId: {
    var act = allMainLimits.find(function(l) { return l.active === true })
    if (act && act.accountId) return act.accountId
    var pri = allMainLimits.find(function(l) { return l.primary === true })
    if (pri && pri.accountId) return pri.accountId
    var first = allMainLimits.find(function(l) { return !!l.accountId })
    return first ? first.accountId : ""
  }
  readonly property var mainLimits: primaryAccountId === ""
    ? allMainLimits
    : allMainLimits.filter(function(l) { return !l.accountId || l.accountId === primaryAccountId })
  readonly property var otherLimits: otok.limits.filter(function(l) { return mainLimits.indexOf(l) < 0 })
  readonly property var shownLimits: mainLimits.length > 0 ? mainLimits : otherLimits
  readonly property bool hasMore: mainLimits.length > 0 && otherLimits.length > 0
  readonly property int otherMinRest: {
    var min = -1
    otherLimits.forEach(function(l) {
      if (l.stale === true) return
      var r = otok.limitLeft(l)
      if (min < 0 || r < min) min = r
    })
    return min
  }
  readonly property bool otherLow: otherMinRest >= 0 && otherMinRest <= 20
  readonly property string otherTip: {
    var prev = ""
    return otherLimits.map(function(l) {
      var grp = l.account ? (String(l.group || "").replace("Claude Fable", "Fable") + " " + l.account)
        : String(l.group || "").replace("Claude Google", "Google").replace("Claude Fable", "Fable")
      var unit = l.rowLabel ? (l.rowLabel === "Tj." ? "tj." : l.rowLabel) : (l.short === "5h" ? "5 h" : "tj.")
      var name = grp === prev ? unit : (grp === unit ? grp : grp + " " + unit)
      prev = grp
      return name + " " + otok.percent(otok.limitShown(l))
    }).join(" · ")
  }
  height: rings.implicitHeight + Style.space(22)
  // Every ring as wide as the widest words under one of them, so none is cut; the card grows to it.
  FontMetrics { id: caption; font.family: Style.font.family; font.pixelSize: Style.font.caption }
  FontMetrics { id: captionBold; font.family: Style.font.family; font.pixelSize: Style.font.caption; font.bold: true }
  function label(l) { return otok.limitLabel(l).replace(/ (5 h|tj\.)$/, "\n$1") }  // whose over how long, so two side by side do not read as one
  readonly property real moreWidth: hasMore ? Math.max(Style.space(28), captionBold.advanceWidth("+" + otherLimits.length) + Style.space(14)) : 0
  readonly property real moreSlot: hasMore ? moreWidth + Style.space(6) : 0
  readonly property real wanted: {
    var one = 0
    shownLimits.forEach(function(l) {
      label(l).split("\n").forEach(function(t) { one = Math.max(one, caption.advanceWidth(t)) })
    })
    one = Math.max(one, Style.space(38))
    return 2 * Style.space(10) + shownLimits.length * (one + Style.space(10)) + moreSlot
  }

  Hair { x: Style.space(16); width: parent.width - 2 * x }

  Row {
    id: rings
    anchors { left: parent.left; right: parent.right; leftMargin: Style.space(10); rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
    Repeater {
      objectName: "shownLimitsRepeater"
      model: row.shownLimits
      LimitRing {
        otok: row.otok
        within: row
        caption: row.label(modelData)
        onScreen: row.visible
        width: (rings.width - row.moreSlot) / Math.max(1, row.shownLimits.length)
      }
    }
    Item {
      id: moreWrap
      objectName: "moreLimitsWrap"
      visible: row.hasMore
      width: row.moreSlot
      height: Style.space(38)
      z: moreMouse.containsMouse ? 10 : 0
      Rectangle {
        id: moreBadge
        objectName: "moreLimitsBadge"
        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
        width: row.moreWidth
        height: Style.space(26)
        radius: height / 2
        color: row.otherLow
          ? Util.alpha(row.otok.limitTint(row.otherMinRest), moreMouse.containsMouse ? 0.2 : 0.12)
          : Util.alpha(Commons.Color.popups.text, moreMouse.containsMouse ? 0.14 : 0.06)
        border.width: 1
        border.color: row.otherLow
          ? Util.alpha(row.otok.limitTint(row.otherMinRest), 0.4)
          : Util.alpha(Commons.Color.popups.text, 0.16)
        Behavior on color { ColorAnimation { duration: Style.duration(140) } }
        Accessible.name: row.otherTip
        Plain {
          id: moreText
          objectName: "moreLimitsText"
          anchors.centerIn: parent
          elide: Text.ElideNone
          font.pixelSize: Style.font.caption
          font.bold: true
          color: row.otherLow ? row.otok.ink(row.otok.limitTint(row.otherMinRest)) : row.otok.dim(0.75)
          text: "+" + row.otherLimits.length
        }
        Tip {
          id: moreTip
          objectName: "moreLimitsTip"
          open: moreMouse.containsMouse && text !== ""
          maxWidth: Math.max(0, rings.width)
          anchors { top: parent.bottom; topMargin: Style.space(4); right: parent.right }
          text: row.otherTip
          ink: row.otok.filledInk
        }
        MouseArea {
          id: moreMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: row.otok.toggleAll("", false)
        }
      }
    }
  }
}
