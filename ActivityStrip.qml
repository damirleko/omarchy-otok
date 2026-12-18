import QtQuick
import qs.Commons
import qs.Commons as Commons
import "Activities.js" as AC

// The row of what goes on now, over both columns of the big overview (1.70.0): one card is the whole width, two are halves
// (the gap between them is on the line between the columns), three are thirds, more are three and the narrow "+N". The
// cards are kept by the key of their activity (KeyedModel): new data does not make a card anew, and its bubble stays.
Item {
  id: strip
  required property var view
  required property var otok
  readonly property var acts: view.acts
  readonly property real gap: Style.space(10)
  readonly property real cardH: Style.space(64)
  readonly property var plan: AC.layout(width, acts.length, gap, Style.space(52))
  readonly property bool any: acts.length > 0
  // The name of an activity that waits behind "+N".
  function nameOf(a) {
    var r = a.kind === "agent" ? view.agentRow(a.rid) : null, j = r ? (view.fresh[r.id] || r).jobs[0] : null
    var m = a.kind === "reminder" ? otok.film.reminders.find(function(x) { return x.timer === a.timer }) : null
    if (a.kind === "agent") return j ? j.name + ": " + j.text : ""
    if (a.kind === "reminder") return m ? m.label + ", " + Qt.formatTime(new Date(m.at), "HH:mm") : ""
    if (a.kind === "music") return otok.music ? otok.music.trackTitle || "" : ""
    return "Snimanje " + otok.film.recTime
  }
  readonly property string restText: AC.restText(acts.slice(AC.MOST).map(nameOf))
  // One clock for the light of all the cards, only while the overview is open and seen (and not with reduced motion).
  readonly property bool busy: acts.some(function(a) { return a.kind === "agent" || a.kind === "rec" })
  property real sweep: 0
  NumberAnimation on sweep { running: strip.busy && strip.view.live && strip.view.visible && !Style.reduceMotion; from: 0; to: 1; duration: 2400; loops: Animation.Infinite }
  visible: any
  height: any ? gap + cardH : 0
  KeyedModel { id: keyed; source: strip.acts.slice(0, AC.MOST) }
  Repeater {
    id: cardsRow
    model: keyed
    ActivityCard {
      id: card
      required property string rid
      required property int index
      objectName: "actCard"
      view: strip.view
      otok: strip.otok
      act: keyed.row(rid)
      go: Style.reduceMotion ? 0.5 : strip.sweep
      x: strip.plan.cards[index] ? strip.plan.cards[index].x : 0
      y: strip.gap
      width: strip.plan.cards[index] ? strip.plan.cards[index].width : 0
      height: strip.cardH
      property real appear
      opacity: appear
      // A card that comes while the others are on their way to their new places shows itself when they are there (they would
      // lie over it for the first 120 ms); at the opening, when all come at once, nobody waits.
      property bool late: false
      SequentialAnimation {
        id: arrive
        PauseAnimation { duration: late ? Style.duration(220) : 0 }
        NumberAnimation { target: card; property: "appear"; from: 0; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic }
      }
      Component.onCompleted: {
        for (var i = 0; i < cardsRow.count; i++) if (cardsRow.itemAt(i) && cardsRow.itemAt(i) !== card && cardsRow.itemAt(i).appear > 0) late = true
        arrive.start()
      }
      // When the number of cards changes the others slide to their new place; the height of the row does not move.
      Behavior on x { enabled: appear >= 1 && !Style.reduceMotion; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
      Behavior on width { enabled: appear >= 1 && !Style.reduceMotion; NumberAnimation { duration: Style.duration(220); easing.type: Easing.OutCubic } }
    }
  }
  Rectangle {
    id: more
    objectName: "actMore"
    readonly property bool hovered: moreAim.hovered
    visible: strip.plan.rest > 0
    x: strip.plan.more ? strip.plan.more.x : 0; y: strip.gap
    width: strip.plan.more ? strip.plan.more.width : 0; height: strip.cardH; radius: Style.space(16)
    color: Util.alpha(Commons.Color.popups.text, 0.07)
    HoverHandler { id: moreAim }
    onHoveredChanged: strip.view.tipHover(more, strip.restText)
    Component.onDestruction: strip.view.tipOff(more)
    Plain { anchors.centerIn: parent; elide: Text.ElideNone; font.pixelSize: Style.font.body; font.bold: true; color: strip.view.soft; text: "+" + strip.plan.rest }
  }
}
