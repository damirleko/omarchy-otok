import QtQuick
import qs.Commons

// The ring of checks that run (1.76.0): full as far as the checks that are done; one check, or a number GitHub did not say, is a
// short arc that turns (still with Style.reduceMotion).
Gauge {
  id: ring
  required property bool live
  property real done: 0
  property real total: 0
  readonly property bool spin: total <= 1
  onSpinChanged: if (!spin) rotation = 0  // the arc stopped where it was turned: a ring that fills starts from the top
  pct: spin ? 28 : 100 * Math.min(1, done / total)
  Behavior on pct { enabled: !ring.spin && !Style.reduceMotion; NumberAnimation { duration: 350; easing.type: Easing.OutCubic } }
  NumberAnimation on rotation { running: ring.spin && !Style.reduceMotion && ring.live; from: 0; to: 360; duration: 1100; loops: Animation.Infinite }
}
