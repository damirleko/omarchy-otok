import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Doing.js" as D

// What a Claude that works is doing, on the right of its card or row: how full its conversation is (yellow, from 80 %), where it is
// in its plan ("3 / 6") and a sign of what it does now. Each has its own place, so a new sign or number moves nothing but itself.
// While helper agents work (1.78.0) their count ("2/4") stands in the place of the steps, or a ring when it is one, and the sign is not shown;
// it is not shown either while tests run (`quiet`). `prefix` names the parts for the card ("card") and the row ("row"); the words of the bubble are `tipText`, set by the one that holds it.
Row {
  id: doing
  required property var otok
  property string prefix: "card"
  property bool shown: true
  property var steps: null
  property var agents: null  // {n, done} of the helpers that work (Doing.js agentsOf)
  property bool quiet: false  // tests run: no sign
  property bool live: false  // on screen, so the ring may turn
  property string sign: ""
  property int load: 0
  property string tipText: ""
  objectName: prefix + "Doing"
  readonly property bool signShown: sign !== "" && !quiet && !agents
  readonly property bool any: shown && (load > 0 || !!steps || !!agents || signShown)
  visible: any
  property real gap: Style.space(14)
  spacing: gap

  // The narrow space of "82 %" is in no font of the bar but a fallback one, taller, which lifts the number above the steps: it is left out.
  function percent(n) { return otok.percent(n).replace("\u202F", "") }

  // Each as wide as the widest it can be ("12 / 12" for 12 steps, "100 %" for a number), so "9 / 12", "10 / 12" and "104 %" do not push the sign.
  FontMetrics { id: metrics; font.family: Style.font.family; font.pixelSize: Style.font.bodySmall; font.bold: true }
  Plain {
    objectName: doing.prefix + "Load"
    visible: doing.shown && doing.load > 0
    anchors.verticalCenter: parent.verticalCenter
    width: Math.max(implicitWidth, metrics.advanceWidth(doing.percent(100)))
    horizontalAlignment: Text.AlignRight
    elide: Text.ElideNone
    font.pixelSize: Style.font.bodySmall
    font.bold: true
    color: doing.otok.ink(Theme.warning)
    text: doing.load > 0 ? doing.percent(doing.load) : ""
  }
  Plain {
    objectName: doing.prefix + "StepsText"
    visible: doing.shown && !!doing.steps && !doing.agents
    anchors.verticalCenter: parent.verticalCenter
    width: doing.steps ? Math.max(implicitWidth, metrics.advanceWidth(doing.steps.of + " / " + doing.steps.of)) : implicitWidth
    horizontalAlignment: Text.AlignRight
    elide: Text.ElideNone
    font.pixelSize: Style.font.bodySmall
    font.bold: true
    color: doing.otok.dim(0.85)
    text: doing.steps ? doing.steps.n + " / " + doing.steps.of : ""
  }
  // How many helpers have ended, of how many ("2/4", no spaces), as wide as the widest it can be.
  Plain {
    objectName: doing.prefix + "AgentsText"
    visible: doing.shown && !!doing.agents && doing.agents.n > 1
    anchors.verticalCenter: parent.verticalCenter
    width: doing.agents ? Math.max(implicitWidth, metrics.advanceWidth(doing.agents.n + "/" + doing.agents.n)) : implicitWidth
    horizontalAlignment: Text.AlignRight
    elide: Text.ElideNone
    font.pixelSize: Style.font.bodySmall
    font.bold: true
    color: doing.otok.dim(0.85)
    text: doing.agents ? doing.agents.done + "/" + doing.agents.n : ""
  }
  // One helper: a ring that turns (only while it is seen) on a faint one.
  Item {
    id: helper
    objectName: doing.prefix + "AgentRing"
    property bool live: doing.live
    visible: doing.shown && !!doing.agents && doing.agents.n === 1
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(20); height: width
    Rectangle { anchors.centerIn: parent; width: Style.space(16); height: width; radius: width / 2; color: "transparent"; border { width: Style.space(2); color: Theme.stroke(0.16) } }
    Ring { anchors.centerIn: parent; width: Style.space(18); kind: "start"; tint: doing.otok.ink(Theme.accent); live: helper.live }
  }
  // A box of its own size, so a new sign moves nothing.
  Item {
    visible: doing.shown && doing.signShown
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(20); height: width
    Plain {
      objectName: doing.prefix + "Sign"
      anchors.centerIn: parent
      elide: Text.ElideNone
      font.pixelSize: Style.font.title
      color: doing.sign !== "" ? doing.otok.ink(doing.sign === "read" ? Theme.violet : doing.sign === "test" ? Theme.green : doing.sign === "run" ? Theme.run : Theme.write) : "transparent"
      text: doing.sign !== "" ? D.MARKS[doing.sign].glyph : ""
    }
  }
}
