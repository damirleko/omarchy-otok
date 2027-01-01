pragma ComponentBehavior: Bound
import QtQuick
import qs.Commons
import "theme"
import "Doing.js" as D
import "CardLook.js" as C

// What every look of the card the mouse on the small island opens has (1.127.0; Lines.qml, Orbits.qml, Climb.qml): it draws
// `model` (Running.js), says which of it the mouse is on (`picked`, an id or the key of a pull request) and which was clicked
// (`open`). Nothing of how it looks is here, its parts are in CardParts.qml.
Item {
  id: card
  objectName: "runLines"
  required property var otok
  required property var model
  property bool live: false  // on screen
  property string picked: ""
  signal open(string key)
  signal hold(string key)  // hold it by the clock, or let it go
  signal shifted()  // something is not where it was: a click meant for what was there is not for it

  readonly property bool moving: live && !Style.reduceMotion && model.items.length > 0
  property int tick: 33  // 30 steps a second, not one a frame: a whole card drawn 60 times a second costs half as much again (measured, 1.124.0)
  property real phase: 0
  Timer { interval: card.tick; repeat: true; running: card.moving; onTriggered: card.phase = (card.phase + interval / 3600) % 1 }

  width: parent ? parent.width : 0
  readonly property real side: Style.space(16)
  readonly property var song: model.music
  // A look that paints a background may go past itself: `bleed` more to the edge of the card it touches (`atTop`, `atBottom`).
  property bool atTop: false
  property bool atBottom: false
  property real bleed: 0

  FontMetrics { id: caption; font.family: Style.font.family; font.pixelSize: Style.font.caption }
  // The first of `texts` that fits in `room` as a caption, else the last: they say ever less.
  function fitting(texts, room) {
    return texts.find(function(t) { return Math.ceil(caption.advanceWidth(t)) <= room }) ?? texts[texts.length - 1]
  }

  // A job keeps its color while it lives.
  property var slots: ({})
  function repaint() { slots = C.paint(slots, model.items) }
  onModelChanged: repaint()
  Component.onCompleted: repaint()
  readonly property var colors: [Theme.accent, Theme.done, Theme.violet, Theme.write].map(function(c) { return otok.ink(c) })
  function checkColor(check) { return otok.ink(check === "fail" ? Theme.urgent : check === "ok" ? Theme.green : Theme.write) }
  function colorOf(it) { return it.job ? colors[slots[it.id] || 0] : checkColor(it.pr.check) }
  function alpha(color, part) { return Util.alpha(color, part) }
  function checks(pr) { return pr.check === "fail" ? "palo" : pr.total > 0 ? pr.done + "/" + pr.total : "" }
  function prWords(pr) { return ["PR #" + pr.number, checks(pr)].filter(Boolean).join(" · ") }
  function checkWords(pr) { return pr.check === "fail" ? "provjere pale" : pr.total > 0 ? "provjere " + pr.done + "/" + pr.total : "provjere traju" }

  function find(key) {
    return model.items.find(function(i) { return i.id === key || !!i.pr && i.pr.key === key }) || null
  }
  function spent(since) { return otok.duration(Math.max(60000, otok.now - since)) }
  function lasted(since) { return since > 0 ? spent(since) : "" }
  // "testovi" and how far they are, where that is known; `percent` is Running.testPercent's.
  function testWords(percent) { return "testovi" + (percent === null ? "" : " " + percent + " %") }
  function verb(doing) { return ({ write: "piše", read: "čita", run: "pokreće naredbu", test: "testira" })[doing] || "" }
  function markOf(it) { return it.testing ? D.MARKS.test.glyph : it.doing !== "" ? D.MARKS[it.doing].glyph : "" }
  // What MiniFace.qml draws of a job: its face and the sign of its tool.
  function face(job) {
    if (!job) return null
    var tool = otok.tool(job)
    return { avatar: job.avatar, worker: job.worker === true, sign: tool === "amp" ? "amp" : tool === "claude" ? "claude" : "", appIcon: otok.appIcon(job) }
  }

  // The thing under the mouse is picked at once; its details open when the mouse rests there, and once open follow it to the
  // next one. Leaving counts a moment later, so the gap between two does not close them.
  property var pickedSpot: null  // the item that set `picked`; one that leaves later takes nothing from the next
  property real pointer: 0  // where the mouse is, across what it is on or across the card: a bubble stands there
  property point last: Qt.point(0, 0)  // where the mouse was: Qt tells of it again while the drawing moves under a still one
  property bool told: false  // the mouse has rested: the details are open
  onPickedChanged: if (picked === "") { rest.stop(); told = false } else stirred()
  function stirred() { if (!told && picked !== "") rest.restart() }
  Timer { id: rest; interval: 300; onTriggered: card.told = true }
  function holds(spot, key) {
    if (key !== "") { letGo.stop(); pickedSpot = spot; picked = key }
    else if (pickedSpot === spot) letGo.restart()
  }
  function drop(spot) { if (pickedSpot === spot) { pickedSpot = null; picked = "" } }
  Timer { id: letGo; interval: 150; onTriggered: { card.pickedSpot = null; card.picked = "" } }
  // The mouse moved over a thing; `from` is where that thing begins, for `pointer`.
  function mouseOn(hover, from) {
    var p = hover.point.scenePosition
    if (!hover.hovered || (p.x === last.x && p.y === last.y)) return
    last = p
    pointer = from + hover.point.position.x
    stirred()
  }
}
