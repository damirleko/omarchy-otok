import QtQuick
import qs.Commons
import "theme"

// One open PR as a row (1.81.0; the view "Redci"): the sign of what it is (open, draft, merged), the number, the title; at the right Karlo's picture (his name
// while there is none), then the signs of what is the matter: a conflict, the comments not settled and how many, the checks (failed, run, passed). What the
// small card said in words is in the bubble, with the repository.
PrBase {
  id: pr
  cut: titleMeasure.truncated
  rowTip: true
  objectName: "prRow"
  round: Theme.radius(Style.space(6))
  readonly property bool merged: mark === "merged"
  readonly property real numberX: Style.space(30)
  readonly property real titleX: numberX + pr.overview.numberRoom + Style.space(8)
  readonly property real titleW: Math.max(0, width - Style.space(9) - tail.width - (tail.width > 0 ? Style.space(8) : 0) - titleX)
  readonly property color stateInk: draft ? pr.overview.soft : pr.overview.signInk.prs
  readonly property bool plainChecks: !ring && (kind === "prfail" || kind === "prwait" || kind === "prdone")
  CutMeasure { id: titleMeasure; of: titleText }
  Plain {  // what the PR is
    objectName: "prSign"
    x: Style.space(8); width: Style.space(18)
    y: (pr.height - height) / 2
    horizontalAlignment: Text.AlignHCenter
    elide: Text.ElideNone
    font.pixelSize: Style.space(14)
    color: pr.merged ? pr.overview.signInk.prs : pr.stateInk
    text: pr.merged ? "\u{F062D}" : pr.draft ? "\u{F4DD}" : "\u{F04C2}"
  }
  Plain {
    objectName: "prNumber"
    x: pr.numberX; y: (pr.height - height) / 2
    font.pixelSize: Style.font.bodySmall
    color: pr.overview.soft
    text: pr.number
  }
  Plain {
    id: titleText
    objectName: "prTitle"
    x: pr.titleX; y: (pr.height - height) / 2
    width: pr.titleW
    font.pixelSize: Style.font.body
    wrapMode: Text.NoWrap
    maximumLineCount: 1
    text: pr.modelData.text || ""
  }
  Row {
    id: tail
    objectName: "prTail"
    anchors { right: parent.right; rightMargin: Style.space(9); verticalCenter: parent.verticalCenter }
    spacing: Style.space(8)
    Tag { soft: pr.overview.soft;  // Karlo's name while his picture is not there (it is the author, not the repository)
      visible: pr.author !== "" && pr.face === ""
      height: Style.space(14)
      anchors.verticalCenter: parent.verticalCenter
      text: pr.author
    }
    KarloFace {
      objectName: "prTagFace"
      visible: pr.face !== ""
      anchors.verticalCenter: parent.verticalCenter
      size: Style.space(15)
      badge: false
      job: ({ avatar: pr.face })
    }
    Plain {  // a conflict: gray for Karlo's
      objectName: "prConflict"
      visible: pr.conflict
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideNone
      font.pixelSize: Style.space(13)
      color: pr.author ? pr.overview.soft : pr.overview.otok.ink(Theme.urgent)
      text: "\u{F0026}"
    }
    Row {  // comments not settled, with their number (Damir's own)
      objectName: "prComments"
      visible: pr.comments > 0 && !pr.author
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(3)
      Plain { objectName: "prCommentSign"; elide: Text.ElideNone; font.pixelSize: Style.space(13); color: pr.overview.otok.ink(Theme.warning); text: "\u{F0188}"; anchors.verticalCenter: parent.verticalCenter }
      Plain { objectName: "prCommentCount"; font.pixelSize: Style.font.caption; font.bold: true; color: pr.overview.otok.ink(Theme.warning); text: String(pr.comments); anchors.verticalCenter: parent.verticalCenter }
    }
    PrRing { live: pr.overview.live;  // Damir's own PR whose checks run
      objectName: "prRing"
      visible: pr.ring
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(13)
      line: Style.space(2)
      tint: pr.overview.otok.ink(Theme.accent)
      done: pr.done
      total: pr.total
    }
    Plain {  // how far they are ("5 / 7"), beside the ring
      objectName: "prProgress"
      visible: pr.ring && pr.total > 1
      anchors.verticalCenter: parent.verticalCenter
      font.pixelSize: Style.font.caption
      font.bold: true
      color: pr.overview.otok.ink(Theme.accent)
      text: pr.done + " / " + pr.total
    }
    Plain {  // the checks: failed (red while it was not looked at), run (Karlo's), passed
      objectName: "prChecks"
      visible: pr.plainChecks
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideNone
      font.pixelSize: Style.space(13)
      color: pr.kind === "prfail" ? (pr.red ? pr.overview.otok.ink(Theme.urgent) : pr.overview.soft) : pr.kind === "prdone" ? pr.overview.otok.ink(Theme.accent) : pr.overview.soft
      text: pr.kind === "prfail" ? "\u{F015A}" : pr.kind === "prwait" ? "\u{F0150}" : "\u{F05E1}"
    }
    Plain {  // merged
      objectName: "prMerged"
      visible: pr.merged
      anchors.verticalCenter: parent.verticalCenter
      font.pixelSize: Style.font.caption
      font.bold: true
      color: pr.overview.signInk.prs
      text: pr.word
    }
  }
}
