import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// Checks that run: a ring that turns a quarter every 4 s.
Gauge {
  id: checks
  property bool live: true  // on screen, so it may move
  pct: 28; tint: Theme.warning; line: Style.spaceReal(1.8)
  Behavior on rotation { NumberAnimation { duration: Style.duration(350); easing.type: Easing.OutCubic } }
  Timer { interval: 4000; repeat: true; running: checks.visible && checks.live && !Style.reduceMotion; onTriggered: checks.rotation += 90 }
}
