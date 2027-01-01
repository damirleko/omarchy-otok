import QtQuick

// The rows of a list kept by their id, so a Repeater moves a row that changes its place instead of
// making all of them anew (Damir, 9.12.2026.): those that stay slide to where they go, only a new one comes in.
// It keeps only the id; the row itself is read from the list by it (row()), so its jobs stay a plain list.
ListModel {
  id: model
  property var source: []
  // The last a row was, while its delegate still lives after it left the list (Pregled 9.12.2026.).
  property var known: ({})
  // True a moment after rows came, went or changed places: only then the column slides them, not when
  // one row grows and pushes the rest (Pregled 9.12.2026.).
  property bool moving: false
  // A ListModel holds no child objects, so its timer is made in code.
  property Timer still: null
  // Said before and after the rows are made to fit the new list, so a view that scrolls can keep what is seen in its place.
  signal aboutToSync()
  signal synced()
  onSourceChanged: sync()
  Component.onCompleted: {
    still = Qt.createQmlObject("import QtQuick; Timer { interval: 250 }", model, "KeyedModel")
    still.triggered.connect(function() { model.moving = false })
    sync()
    if (moving) still.restart()  // a sync before the timer was there
  }
  function row(id) { return (source || []).find(function(r) { return r.id === id }) || known[id] || null }
  function sync() {
    aboutToSync()
    var had = count > 0, list = source || [], ids = list.map(function(r) { return r.id }), changed = false
    for (var i = count - 1; i >= 0; i--) if (ids.indexOf(get(i).rid) < 0) { remove(i); changed = moving = true }
    var next = {}
    list.forEach(function(r) { next[r.id] = r })
    known = next
    for (var j = 0; j < ids.length; j++) {
      var at = -1
      for (var k = j; k < count; k++) if (get(k).rid === ids[j]) { at = k; break }
      if (at < 0) { if (had) moving = true; insert(j, { rid: ids[j] }); changed = true }
      else if (at !== j) { moving = true; move(at, j, 1); changed = true }
    }
    if (moving && still) still.restart()
    synced()
  }
}
