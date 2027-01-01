import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "theme"
import qs.Ui

// The small island: one capsule around Omarchy's clock and, beside it, who works on what.
// The clock stays the bar's own widget, with its calendar, hotkey and settings. This one, right
// after it, draws the capsule behind it and never hides it.
// Anywhere else on the bar it is a pill alone.
BarWidget {
  id: root
  moduleName: "damir.otok"
  readonly property var otok: bar && bar.shell ? bar.shell.serviceFor("damir.otok") : null
  readonly property string screenName: QsWindow.window && QsWindow.window.screen ? QsWindow.window.screen.name : ""
  readonly property bool covered: !!otok && otok.coveredOn(screenName)  // this pill is not seen

  // ---- the clock's place on the bar, if it is just before this one

  property Item slot: null
  property Item clockSlot: null
  readonly property bool withClock: !vertical && !!otok && !!slot && !!clockSlot && clockSlot.x < slot.x && clockSlot.width > 0
      && slot.x - clockSlot.x - clockSlot.width < 2
  readonly property var clock: withClock ? clockSlot.activeItem : null
  readonly property bool calendarOpen: !!clock && clock.opened === true
  function findClock() {
    var s = root.parent
    while (s && !("widgetKey" in s && "moduleName" in s)) s = s.parent
    slot = s
    var c = null, all = s && s.parent ? s.parent.children : []
    for (var i = 0; i < all.length; i++) if ("widgetKey" in all[i] && all[i].moduleName === "omarchy.clock") c = all[i]
    clockSlot = c
  }
  // The bar builds and moves its widgets one by one.
  Timer { id: look; interval: 50; onTriggered: root.findClock() }
  Connections { target: root.slot ? root.slot.parent : null; function onChildrenChanged() { look.restart() } }
  Connections { target: root.clockSlot; function onModuleNameChanged() { look.restart() } }
  onSlotChanged: if (!slot) look.restart()
  onClockSlotChanged: if (!clockSlot) look.restart()
  onBarChanged: { look.restart(); registerHit() }

  // Half of the free space after the capsule goes before it, so the capsule is in the very middle.
  readonly property real gap: withClock ? Style.space(6) : 0
  readonly property real shake: call.jx  // the whole capsule, the clock with it (PillCall.qml)
  Translate { id: shift; x: root.gap + root.side + root.shake }
  property Item moved: null
  readonly property Item toMove: withClock ? clockSlot : null
  // Only this one's, whatever else moves the clock.
  function moveBack() { if (moved) moved.transform = Array.from(moved.transform).filter(function(t) { return t !== shift }) }
  onToMoveChanged: {
    moveBack()
    moved = toMove
    if (moved) moved.transform = Array.from(moved.transform).concat([shift])
  }

  // ---- sizes

  PillSize { id: size; bar: root.barSize }
  readonly property int trailSize: size.sign  // how large the picture of the trail is (TrailFlight.qml lands on it)

  // Under the mouse it stands still.
  property var face: null
  Binding { target: root; property: "face"; when: !!root.otok && !root.otok.opening && !root.otok.looking && !hit.hovered && !trailHit.hovered && !root.otok.startComing; value: root.otok ? root.otok.face : null; restoreMode: Binding.RestoreNone }
  // The rhythm of the music (1.77.0): while it plays and nobody works, asks or just ended, the cover of the song is left of the clock and
  // five dashes right of it. Whatever else there is to tell has the place, as before.
  readonly property var sound: otok ? otok.sound || null : null
  readonly property bool musicOn: !!sound && otok.musicPill === true && !!face && face.idle
  readonly property real clockWidth: withClock ? slot.x - clockSlot.x : 0
  // It stretches and shrinks like the island of a phone (Damir, 6.12.2026.). The bar keeps its
  // middle section centered, so the clock and the weather make way to both sides.
  property real stretch: tail.implicitWidth
  property real leadStretch: lead.implicitWidth  // who it is, left of the clock
  component Spring: SpringAnimation { spring: 2.4; damping: 0.42; epsilon: 0.25 }  // it leaves calmly
  // The same both ways: a spring that asks which way it goes is set only after it has started (measured).
  Behavior on stretch { enabled: !Style.reduceMotion; Spring { spring: 3; damping: 0.3 } }  // the calm one of Island.qml
  Behavior on leadStretch { enabled: !Style.reduceMotion; Spring { spring: 3; damping: 0.3 } }
  readonly property real room: Math.max(0, 2 * Math.round(stretch / 2))  // even, so the middle stays on whole pixels
  // What is before the clock: the recording and reminders. It does not move under the open calendar.
  property real wanted: 0
  Binding { target: root; property: "wanted"; when: !root.calendarOpen; value: before.implicitWidth; restoreMode: Binding.RestoreNone }
  property real grown: wanted
  Behavior on grown { enabled: !Style.reduceMotion; Spring {} }
  readonly property real beforeSide: vertical ? 0 : 2 * Math.round(grown / 2)
  readonly property real leadRoom: vertical ? 0 : Math.max(0, 2 * Math.round(leadStretch / 2))
  readonly property real side: beforeSide + leadRoom  // all of the capsule before the clock
  readonly property bool filled: !vertical && !!otok && (withClock || room + side > 0)

  implicitWidth: !filled ? 0 : side + room + Style.space(12)
  implicitHeight: barSize
  visible: filled

  // Where the capsule is on its screen: the bar spans it, so the bar's coordinates are the screen's.
  function box() { var p = pill.mapToItem(null, 0, 0); return Qt.rect(p.x, p.y, pill.width, pill.height) }

  readonly property color edge: otok ? otok.edge : Theme.rim  // only the lines between its parts; the capsule has none
  // Where the open island drips from: the middle of the capsule's lower line, but under the clock,
  // not under what is beside it.
  function spout() { var b = box(); return Qt.point(b.x + Math.max(side + Style.space(30), Math.min(b.width / 2, side + clockWidth - Style.space(30))), b.y + b.height - 0.5) }

  // A new error shakes the agent's sign and the red line once (1.102.0), as the pill turns red: 3 to each side and back, dying out in
  // 400 ms. What cannot be seen then (a question shows, fullscreen, the lock, the calendar, a face the mouse holds) is not made up later.
  property real shook: 1  // 0 to 1 through the shake
  readonly property real jolt: shook < 1 && !!face && face.rhythm === "error" ? Style.space(3) * Math.sin(12.57 * shook) * (1 - shook) : 0
  NumberAnimation { id: quake; target: root; property: "shook"; from: 0; to: 1; duration: Style.duration(400) }
  function quakeCheck() {
    if (!otok || !screenName) return
    var seen = otok.shookShown, n = otok.errorsCame
    if (seen[screenName] === n || otok.opening || otok.startComing) return  // the face still waits
    var news = seen[screenName] !== undefined
    var unseen = Style.reduceMotion || covered || otok.calendar || otok.looking || hit.hovered || trailHit.hovered
    // Linear's card has the pill for a moment, with its own sign: the pill turns red after it.
    if (news && !unseen && !!face && !!face.linear) return
    seen[screenName] = n
    if (news && !unseen && !!face && face.rhythm === "error" && !quake.running) quake.start()
  }
  onFaceChanged: Qt.callLater(quakeCheck)
  Connections {
    target: root.otok
    function onErrorsCameChanged() { Qt.callLater(root.quakeCheck) }
    function onOpeningChanged() { Qt.callLater(root.quakeCheck) }
    function onStartComingChanged() { Qt.callLater(root.quakeCheck) }
  }

  // A click presses the capsule in for a moment. The bar passes on only the click, not the button held down.
  property real squeeze: 1
  function bump() { if (!Style.reduceMotion) push.restart() }
  SequentialAnimation {
    id: push
    NumberAnimation { target: root; property: "squeeze"; to: 0.94; duration: Style.duration(90); easing.type: Easing.OutCubic }
    // A SpringAnimation does not move in a sequence, it jumps (measured), so this swings back past 1 instead.
    NumberAnimation { target: root; property: "squeeze"; to: 1; duration: Style.duration(320); easing.type: Easing.OutBack; easing.overshoot: 1.2 }
  }
  component Press: Scale { origin.y: size.pill / 2; xScale: root.squeeze; yScale: root.squeeze }

  property var joined: null
  function join() {
    if (joined) joined.removeMini(root)
    joined = otok
    if (joined) joined.addMini(root)
  }
  onOtokChanged: { join(); quakeCheck() }
  onScreenNameChanged: quakeCheck()  // the window comes a moment after this
  Component.onCompleted: { if (joined !== otok) join(); look.restart(); registerHit(); quakeCheck() }
  Component.onDestruction: {
    if (joined && (hit.hovered || trailHit.hovered || leadHit.hovered || beforeHit.hovered || useHit.hovered)) joined.unlook()
    if (joined) joined.removeMini(root)
    moveBack()
    unregisterHit()
  }

  Rectangle {
    id: pill
    objectName: "barPill"
    parent: root.withClock ? root.clockSlot : root
    z: -1  // behind the clock's text
    x: root.withClock ? -root.side : Style.space(6) + root.shake
    y: Math.round((root.barSize - height) / 2)
    width: root.side + root.clockWidth + root.room
    height: size.pill
    radius: Theme.radius(height / 2)
    color: root.otok ? root.otok.capsule : Commons.Color.background  // full black, no line (A, Damir, 14.12.2026.)
    border { width: Theme.edged ? 1 : 0; color: Theme.rim }  // "Omarchy", "Staklo" and "Terminal" have a line
    transform: Press { origin.x: pill.width / 2 }
  }
  // Orange while an agent asks, green once when a job is done. Under the face and the rhythm, and it takes no click.
  PillGlow {
    objectName: "pillGlow"
    parent: pill
    anchors.fill: parent
    kind: root.face ? root.face.rhythm : ""
    asks: !!root.otok && root.otok.questionWaits
    hushed: !!root.otok && root.otok.holding && !root.otok.loudAsk
    askTone: root.otok ? root.otok.attention : "transparent"
    questions: root.otok ? root.otok.questions : 0
    doneAt: root.otok ? root.otok.doneAt : 0
    live: root.filled && !root.covered && !root.otok.shown
    hold: !!root.otok && root.otok.opening
    reach: Math.min(Style.space(4), (root.barSize - pill.height) / 2)
    memory: root.otok ? root.otok.glowShown : ({})
    place: root.screenName
  }
  // No card for an agent whose window is in front: the pill calls instead (1.123.0).
  PillCall {
    id: call
    objectName: "pillCall"
    parent: pill
    anchors.fill: parent
    holding: !!root.otok && root.otok.holding
    tone: root.otok ? root.otok.heldTone : "transparent"
    calls: root.otok ? root.otok.calls : 0
    pings: root.otok ? root.otok.pings : 0
    pingAt: root.otok ? root.otok.pingAt : 0
    live: root.filled && !root.covered && !root.otok.shown
    cut: Qt.tint(Commons.Color.background, pill.color)
    memory: root.otok ? root.otok.glowShown : ({})
    place: root.screenName
  }
  // Who works: the face and name left of the clock, the rhythm of the job right of it (R3).
  PillFace {
    id: lead
    parent: pill
    fit: size
    live: !!root.otok && !root.covered
    x: root.beforeSide
    width: root.leadRoom
    face: root.face
    music: root.musicOn
    jolt: root.jolt
    heat: root.face && (root.face.rhythm === "ask" || root.face.rhythm === "error") ? call.heat : "transparent"
    art: root.sound ? root.sound.art : ""
    cut: Qt.tint(Commons.Color.background, pill.color)  // full, though the capsule is glass
    opacity: root.leadRoom === 0 ? 0 : 1  // an empty clip does not cut everything off
  }
  PillEnd {
    id: tail
    fit: size
    live: !!root.otok && !root.covered
    width: root.room
    x: (root.withClock ? root.gap + root.shake : pill.x) + root.side
    y: pill.y
    face: root.face
    music: root.musicOn
    jolt: root.jolt
    sound: root.sound
    blind: root.blindOn
    trailCount: root.flying ? root.flying.count : root.trailOn ? root.otok.trailRows.length : 0
    trailEmpty: !!root.flying && root.flying.count === 0
    trailAvatar: root.kept ? root.kept.avatar : root.trailAvatar
    trailLinear: root.kept ? root.kept.linear : root.trailLinear
    trailTone: root.kept ? root.kept.tone : root.trailOn ? root.otok.kindTone(root.otok.trailRows[0].kind) : "transparent"
    trailInk: root.otok ? root.otok.filledInk : "#0F1215"
    cut: Qt.tint(Commons.Color.background, pill.color)  // full, though the capsule is glass
    opacity: root.room === 0 ? 0 : 1
    // Around the middle of the capsule, which is before this when it holds the clock.
    transform: Press { origin.x: (root.withClock ? root.gap - root.clockWidth : pill.x) + pill.width / 2 - tail.x }
  }
  LiveFace {
    id: before
    parent: pill
    fit: size
    width: root.beforeSide
    live: root.otok ? root.otok.film : null
    hidden: !!root.otok && root.otok.filmHidden && root.otok.filmAt === root.screenName  // the other screens have no drop
    edge: root.edge
    divider: root.withClock
    micColor: root.otok ? root.otok.micColor : "transparent"
    camColor: root.otok ? root.otok.camColor : "transparent"
    hush: !!root.otok && root.otok.hushed
    missed: root.otok ? root.otok.notesMissed.length : 0
    soft: root.otok ? root.otok.dim(0.6) : Commons.Color.popups.text
  }
  // The headset's microphone is muted (1.110.0): a red circle with a black ring on the upper left corner of the capsule,
  // over the clock's widget. It takes no click and no mouse, and the capsule is no wider for it.
  Rectangle {
    id: micBadge
    objectName: "micBadge"
    readonly property real ring: Style.spaceReal(1.5)
    parent: pill.parent
    z: 10
    visible: root.filled && !!root.otok && root.otok.micBadge === true
    x: pill.x - Style.space(13)
    y: Math.max(0, pill.y - Style.space(3))  // a tall pill is near the top of the screen
    width: Style.space(18) + 2 * ring
    height: width
    radius: Theme.dot(width)
    color: "#000000"
    transform: Press { origin.x: pill.x + pill.width / 2 - micBadge.x; origin.y: pill.y + pill.height / 2 - micBadge.y }
    Rectangle {
      anchors { fill: parent; margins: micBadge.ring }
      radius: Theme.dot(width)
      color: Theme.headsetLow
      // The sign as curves: at this size the font's own pixels leave coloured edges. Its drawn shape is in the middle of
      // the circle. The badge starts on a whole pixel and is 21 wide, so that middle is half way through a pixel, where
      // the thin stem of the microphone is sharp on a screen of scale 1.
      Glyph { objectName: "micBadgeSign"; renderType: Text.CurveRendering; font.pixelSize: Style.space(16); color: root.otok ? root.otok.filledInk : "#0F1215"; text: "\u{F036D}" }
    }
  }
  // The mouse on the sign of the microphone or camera says who uses it, under it.
  readonly property bool onUse: useHit.hovered
  onOnUseChanged: if (otok) otok.useTip(screenName, onUse, box())
  // A place to click, as high as the bar.
  // The bar lays its own mouse area over every widget and shows the hand only over click
  // targets registered with it, so these are registered (as WidgetButton is); the bar then
  // calls triggerPress for the left button, and the right one still comes here.
  component Spot: MouseArea {
    id: spot
    property bool pressable: width > 0
    property double lastPress: 0
    readonly property alias hovered: over.hovered
    signal press(int button)
    signal hover()
    function triggerPress(button) { lastPress = Date.now(); press(button) }
    enabled: pressable
    height: root.barSize
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton
    // One press is one click, whichever of the two areas got it.
    onClicked: function(e) { if (Date.now() - lastPress > 400) press(e.button) }
    // As large as what can be clicked, so that whoever clicked also leaves.
    HoverHandler { id: over; enabled: spot.pressable; onHoveredChanged: spot.hover() }
  }
  // A click there opens its card, never more than that.
  Spot {
    id: beforeHit
    parent: pill
    z: 10
    x: before.useWidth
    y: -pill.y
    width: root.beforeSide - before.useWidth
    onPress: function(button) {
      if (!root.otok) return
      root.bump()
      // With only the moon there, what is quiet is in the overview.
      if (button === Qt.RightButton || !root.otok.film.some) root.otok.toggleAll(root.screenName, hovered)
      else root.otok.toggleLive(root.screenName, hovered)
    }
    onHover: {
      if (!root.otok) return
      root.otok.quietTip(root.screenName, hovered, root.box())
      if (!hovered) root.otok.unlook()
    }
  }
  // The sign does nothing on a click, so it has no hand and is not among the bar's targets; the right
  // click opens the overview, as on the rest of the capsule.
  Spot {
    id: useHit
    parent: pill
    z: 10
    y: -pill.y
    width: before.useWidth
    cursorShape: Qt.ArrowCursor
    acceptedButtons: Qt.RightButton
    onPress: function(button) {
      if (!root.otok) return
      root.bump()
      root.otok.toggleAll(root.screenName, hovered)
    }
    onHover: if (!hovered && root.otok) root.otok.unlook()
  }
  // A source of the island's data does not answer (otok 1.67.0): the red dot at the end of the capsule, and under it, with the mouse on it, what and since when.
  readonly property bool blindOn: !!otok && otok.blind.length > 0
  readonly property real dotFrom: Math.max(0, tail.dotX - Style.space(4))  // the dot's place in the tail starts here, and goes to its end
  // The trail: events that nobody looked at (not those on a card now); its picture is Karlo's when all are his.
  readonly property bool trailOn: !!otok && otok.trailRows.length > 0
  readonly property real trailFrom: Math.max(0, tail.trailFrom)  // its place in the tail starts here
  readonly property real hitEnd: trailOn ? trailFrom : blindOn ? dotFrom : room  // what the rest of the capsule takes ends here
  readonly property var trailFace: trailOn ? otok.trailFace(otok.trailRows) : ({ avatar: "", linear: false })
  readonly property bool trailLinear: trailFace.linear
  readonly property string trailAvatar: trailFace.avatar
  // While a card flies to the picture (1.102.0), this screen's pill keeps what was there before; `kept` while there was something.
  readonly property var flying: !!otok && !!otok.flight && otok.flight.at === screenName ? otok.flight : null
  readonly property var kept: flying && flying.count > 0 ? flying : null
  // Where the card flies to: the middle of the picture, on the screen.
  function trailSpot() { return tail.picSpot() }
  Connections { target: root.otok; function onLandedChanged() { if (root.otok.landedAt === root.screenName) tail.pop() } }
  readonly property bool onBlind: blindHit.hovered
  onOnBlindChanged: if (otok) otok.blindTip(screenName, onBlind, box())
  // Not for a mouse that only passes by.
  Timer { id: rest; interval: 200; onTriggered: if (root.otok && root.face) root.otok.look(root.face.line, root.screenName) }
  // Beside the clock: the face before it and the rhythm after it do the same.
  function clicked(button, hovered) {
    rest.stop()
    if (!root.otok) return
    root.bump()
    root.otok.miniClicked(button, root.screenName, hovered)
    root.face = root.otok.face  // what was clicked may be settled, and the mouse is still here
  }
  function hoverFace(hovered) { if (hovered) { rest.restart(); quakeCheck() } else { rest.stop(); if (root.otok) root.otok.unlook() } }
  Spot {
    id: leadHit
    parent: pill
    z: 10
    x: root.beforeSide
    y: -pill.y
    width: root.leadRoom
    onPress: function(button) { root.clicked(button, hovered) }
    onHover: root.hoverFace(hovered)
  }
  Spot {
    id: hit
    pressable: root.room > 0
    x: root.gap + (root.withClock ? root.side : pill.x + root.side)
    width: (root.withClock ? root.room : root.width - x) - Math.max(0, root.room - root.hitEnd)
    onPress: function(button) { root.clicked(button, hovered) }
    onHover: root.hoverFace(hovered)
  }
  // The picture of the trail (1.79.0): a left click opens its card, and another closes it; the right click and the mouse passing are as on the
  // rest of the capsule.
  Spot {
    id: trailHit
    objectName: "trailHit"
    pressable: root.trailOn && root.room > root.trailFrom
    x: hit.x + root.trailFrom
    width: root.trailOn ? Math.max(0, (root.blindOn ? root.dotFrom : root.room) - root.trailFrom) : 0
    onPress: function(button) {
      if (button === Qt.LeftButton && root.otok) { rest.stop(); root.bump(); root.otok.toggleTrail(root.screenName, hovered); root.face = root.otok.face }
      else root.clicked(button, hovered)
    }
    onHover: root.hoverFace(hovered)
  }
  // The dot does nothing on a click, like the sign of the microphone: no hand, and the right click opens the overview.
  Spot {
    id: blindHit
    pressable: root.blindOn && root.room > root.dotFrom
    x: hit.x + root.dotFrom
    width: root.blindOn ? Math.max(0, root.room - root.dotFrom) : 0
    cursorShape: Qt.ArrowCursor
    acceptedButtons: Qt.RightButton
    onPress: function(button) { root.bump(); root.otok.toggleAll(root.screenName, hovered) }
    onHover: if (!hovered && root.otok) root.otok.unlook()
  }
  // On the clock a right click opens the overview too, also when there is nothing beside it. What it
  // does in Omarchy, another way to write the date, is a button there: the bar has no keyboard, so
  // it does not see Shift.
  MouseArea {
    parent: root.withClock ? root.clockSlot : root
    visible: root.withClock
    z: 10
    width: root.clockWidth
    height: root.barSize
    acceptedButtons: Qt.RightButton
    hoverEnabled: true  // keeps away the clock's hint, which tells what a right click did before
    onClicked: { root.bump(); root.otok.miniClicked(Qt.RightButton, root.screenName, false) }
  }
  property var clickBar: null
  readonly property var spots: [hit, leadHit, beforeHit, trailHit]
  function unregisterHit() { if (clickBar && clickBar.unregisterClickTarget) spots.forEach(function(s) { clickBar.unregisterClickTarget(s) }) }
  function registerHit() {
    unregisterHit()
    clickBar = root.bar
    if (clickBar && clickBar.registerClickTarget) spots.forEach(function(s) { clickBar.registerClickTarget(s) })
  }
}
