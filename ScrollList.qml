import QtQuick
import qs.Commons
import "theme"

// Rows of a part that scroll in their own place: as tall as its first `rows` rows, the rest under the wheel, the
// bottom fading while there is more. The card does not grow with the list.
Flickable {
  id: list
  property var model: []
  property Component row: null
  property int rows: 5
  property int keep: 0
  property real fixed: 0  // a height of its own, whatever the rows are (the notes: the area is as high as the limits)
  property real gap: 0  // between the rows
  property bool fades: true  // the notes show a whole row at the bottom, the track says there is more
  property bool fadeOnCut: false  // fades only while a row is cut at the bottom: whole cards at the edge need no fade (1.75.0)
  property real minHeight: 0  // the list is at least this high, whatever its rows are
  property real growTo: 0  // with fewer than 3 rows the list may grow to this height, or the open one would not show
  readonly property real out: Style.space(6)  // the rows' hover reaches this far past both sides, so the clip leaves it
  x: -out
  width: parent ? parent.width + 2 * out : 0
  // A row may have a baseHeight (it is closed): the list is as tall as its first rows closed, an open one scrolls. A row
  // that is `counted: false` (a pause in the line of the day) is no row of the `rows`, but has its height when it lies
  // between two that are; "+N" (`leads`) has its height also as the first, or it would push the last row out of the list.
  // `keep` rows of the first one's height are the least it is, so it does not shrink under
  // something typed beside it.
  // The height of the first `count` rows (and the pauses between them), by the rules above.
  function heightOf(count) {
    var h = 0, n = 0, first = 0, any = false, kids = col.children
    for (var i = 0; i < kids.length; i++) {
      if (!kids[i].visible || kids[i].height <= 0) continue
      var b = kids[i].baseHeight !== undefined ? kids[i].baseHeight : kids[i].height
      if (kids[i].counted === false) { if ((n > 0 || kids[i].leads === true) && n < count) { h += b + (any ? gap : 0); any = true } continue }
      if (n < count) { h += b + (any ? gap : 0); any = true }
      if (n === 0) first = b
      n++
    }
    h = Math.max(h, keep > 0 ? keep * first + (keep - 1) * gap : 0)
    return growTo > 0 && n < 3 ? Math.max(h, Math.min(contentHeight, growTo)) : h
  }
  height: fixed > 0 ? fixed : Math.max(minHeight, heightOf(rows))
  contentHeight: col.implicitHeight
  // Clipped only while there is more under the wheel: with all rows in view the tips of their buttons are whole.
  clip: most > 0
  // The wheel is handled below: what this list cannot take goes on to the overview's own scroll.
  interactive: false
  readonly property real most: Math.max(0, contentHeight - height)
  readonly property bool more: contentY < most - 1
  signal wheeled()  // Damir scrolled it
  function rowOf(ident) {
    var kids = col.children
    for (var i = 0; i < kids.length; i++) if (kids[i].visible && kids[i].ident === ident) return kids[i]
    return null
  }
  // How much one more row takes: the first row and the gap before the next.
  function firstHeight() {
    var kids = col.children
    for (var i = 0; i < kids.length; i++) if (kids[i].visible && kids[i].height > 0) return (kids[i].baseHeight !== undefined ? kids[i].baseHeight : kids[i].height) + gap
    return 0
  }
  // A row that is cut by the bottom edge (not one that ends there or lies under it).
  readonly property bool cutBottom: {
    var edge = contentY + height, kids = col.children
    for (var i = 0; i < kids.length; i++) if (kids[i].visible && kids[i].y < edge - 0.5 && kids[i].y + kids[i].height > edge + 0.5) return true
    return false
  }
  function keepIn() { if (contentY > most) contentY = most; if (contentY < 0) contentY = 0 }
  // A list that is scrolled keeps what is in view where it is when rows come or go above it (a model that says
  // when it changes its rows: KeyedModel); at the top a new row comes in at the top.
  property Item pinned: null
  property real pinnedAt: 0
  function pin() {
    pinned = null
    if (contentY <= 0) return
    var kids = col.children
    for (var i = 0; i < kids.length; i++) {
      var k = kids[i]
      if (!k.visible || k.height <= 0 || k.y + k.height <= contentY) continue
      pinned = k; pinnedAt = k.y - contentY
      return
    }
  }
  function unpin() {
    if (!pinned) return
    col.forceLayout()
    var at = pinned.y - pinnedAt
    contentY = Math.max(0, Math.min(most, at))
    pinned = null
  }
  Connections {
    target: list.model && list.model.aboutToSync !== undefined ? list.model : null
    function onAboutToSync() { list.pin() }
    function onSynced() { list.unpin() }
  }
  onHeightChanged: keepIn()
  onContentHeightChanged: keepIn()
  // Over the rows, but it takes no clicks and no hover, so those still reach the rows. A WheelHandler here got
  // no wheel in the real shell (only in tests), so a MouseArea it is (Damir, 15.12.2026.: "scrol ne radi").
  MouseArea {
    objectName: "listWheel"
    parent: list
    anchors.fill: parent
    acceptedButtons: Qt.NoButton
    onWheel: function(e) {
      var dy = e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y / 2
      var next = Math.max(0, Math.min(list.most, list.contentY - dy))
      e.accepted = next !== list.contentY
      if (e.accepted) { list.contentY = next; list.wheeled() }
    }
  }
  Column { id: col; x: list.out; width: list.width - 2 * list.out; spacing: list.gap; Repeater { model: list.model; delegate: list.row } }
  // A thin track on the right says how much more there is and where in it the list stands.
  Rectangle {
    objectName: "listTrack"
    parent: list
    visible: list.most > 0
    x: list.width - width - Style.space(1)
    width: Style.space(2); radius: Theme.radius(width / 2)
    height: list.height
    color: Theme.fg(0.08)
    Rectangle {
      objectName: "listThumb"
      width: parent.width; radius: Theme.radius(width / 2)
      height: Math.max(Style.space(12), parent.height * list.height / Math.max(1, list.contentHeight))
      y: list.most > 0 ? (parent.height - height) * list.contentY / list.most : 0
      color: Theme.fg(0.35)
    }
  }
  layer.enabled: list.more && list.fades && (!list.fadeOnCut || list.cutBottom)  // the bottom fades while there is more
  layer.effect: BottomFade { fade: Style.space(18) }
}
