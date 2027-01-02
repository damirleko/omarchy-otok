import QtQuick
import qs.Commons
import "theme"

// A small still drawing of one look of the card the mouse opens (the pictures of Settings.qml, 1.127.0), in the colours of
// the chosen theme. Drawn once, and again only when a colour or the size changes.
Rectangle {
  id: thumb
  objectName: "lookThumb"
  required property string look
  radius: Theme.radius(Style.space(14))
  color: Theme.solid

  readonly property var inks: [Theme.accent, Theme.done, Theme.violet, Theme.write, Theme.urgent].map(function(c) { return Theme.ink(c) })
  readonly property color pale: Theme.fg(0.22)
  readonly property color faint: Theme.fg(0.09)
  readonly property color mark: Theme.fg(0.95)
  onInksChanged: canvas.requestPaint()
  onColorChanged: canvas.requestPaint()
  onPaleChanged: canvas.requestPaint()
  onLookChanged: canvas.requestPaint()

  Canvas {
    id: canvas
    // Clear of the round corners.
    anchors { fill: parent; margins: Style.space(6) }
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
      var c = getContext("2d")
      c.reset()
      if (width <= 0 || height <= 0) return
      // A drawing 160 wide and 86 high, as large as fits, in the middle.
      var k = Math.min(width / 160, height / 86)
      c.translate((width - 160 * k) / 2, (height - 86 * k) / 2)
      c.scale(k, k)
      c.lineCap = "round"
      c.lineJoin = "round"
      if (thumb.look === "orbits") orbits(c)
      else if (thumb.look === "climb") climb(c)
      else lines(c)
    }

    function stroke(c, points, wide, ink) {
      c.strokeStyle = ink
      c.lineWidth = wide
      c.beginPath()
      c.moveTo(points[0], points[1])
      for (var i = 2; i < points.length; i += 2) c.lineTo(points[i], points[i + 1])
      c.stroke()
    }
    function dot(c, x, y, r, ink) { c.fillStyle = ink; c.beginPath(); c.arc(x, y, r, 0, 2 * Math.PI); c.fill() }
    function ring(c, x, y, r, wide, ink, from, to) {
      c.strokeStyle = ink
      c.lineWidth = wide
      c.beginPath()
      c.arc(x, y, r, from || 0, to === undefined ? 2 * Math.PI : to)
      c.stroke()
    }
    function area(c, points, ink) {
      c.fillStyle = ink
      c.beginPath()
      c.moveTo(points[0], points[1])
      for (var i = 2; i < points.length; i += 2) c.lineTo(points[i], points[i + 1])
      c.closePath()
      c.fill()
    }

    // Lines: a job is a line, its steps are stations, tests are a tunnel, a pull request is the last station.
    function lines(c) {
      var ink = thumb.inks
      stroke(c, [40, 18, 52, 7, 74, 7], 1.5, ink[0])  // a siding
      stroke(c, [6, 18, 134, 18], 3, ink[0])
      for (var x = 20; x <= 112; x += 23) { dot(c, x, 18, 3.5, thumb.color); ring(c, x, 18, 3.5, 1.5, ink[0]) }
      stroke(c, [48, 18, 60, 18], 7, thumb.mark)  // the train
      c.strokeStyle = ink[3]
      c.lineWidth = 2
      c.strokeRect(134, 13, 11, 11)
      stroke(c, [6, 45, 150, 45], 3, ink[1])
      stroke(c, [50, 45, 128, 45], 13, Qt.rgba(ink[1].r, ink[1].g, ink[1].b, 0.3))  // the tunnel
      stroke(c, [100, 45, 108, 45], 7, thumb.mark)
      stroke(c, [6, 71, 102, 71], 3, ink[2])
      dot(c, 104, 71, 3.5, thumb.mark)
      for (var d = 113; d <= 131; d += 9) dot(c, d, 71, 1.2, ink[2])
    }

    // Orbits: the first job in the middle, the others around it.
    function orbits(c) {
      var ink = thumb.inks
      for (var a = 0; a < 2 * Math.PI; a += Math.PI / 24)
        stroke(c, [80 + 74 * Math.cos(a), 43 + 39 * Math.sin(a), 80 + 78 * Math.cos(a), 43 + 42 * Math.sin(a)], 1.2, Qt.rgba(ink[4].r, ink[4].g, ink[4].b, 0.6))
      c.save()
      c.translate(80, 43)
      c.scale(1, 0.52)
      ring(c, 0, 0, 62, 1.4, thumb.pale)
      ring(c, 0, 0, 44, 1.4, thumb.faint)
      c.restore()
      dot(c, 80, 43, 17, Qt.rgba(ink[0].r, ink[0].g, ink[0].b, 0.25))
      ring(c, 80, 43, 17, 3, thumb.faint)
      ring(c, 80, 43, 17, 3, ink[0], -Math.PI / 2, Math.PI / 3)
      dot(c, 80, 43, 4, ink[0])
      var around = [[28, 30, ink[1]], [133, 28, ink[2]], [128, 61, ink[3]]]
      for (var i = 0; i < around.length; i++) {
        dot(c, around[i][0], around[i][1], 7, thumb.color)
        ring(c, around[i][0], around[i][1], 7, 2, around[i][2])
        dot(c, around[i][0], around[i][1], 2.5, around[i][2])
      }
    }

    // Climb: every job goes up its own slope, the pull request is the flag on the top.
    function climb(c) {
      var ink = thumb.inks
      area(c, [0, 70, 32, 40, 52, 52, 90, 14, 124, 50, 140, 40, 160, 56, 160, 86, 0, 86], thumb.faint)
      area(c, [0, 76, 24, 68, 60, 76, 100, 70, 130, 76, 160, 68, 160, 86, 0, 86], thumb.faint)
      stroke(c, [6, 72, 28, 60, 44, 48], 3, ink[0])
      for (var i = 1; i <= 7; i++) dot(c, 44 + i * 5.75, 48 - i * 4.25, 1.3, ink[0])  // the way still to go
      dot(c, 44, 48, 6, thumb.color)
      ring(c, 44, 48, 6, 2, ink[0])
      stroke(c, [90, 14, 90, 2], 1.5, thumb.mark)
      area(c, [91, 2, 106, 6, 91, 10], ink[3])
      stroke(c, [100, 82, 114, 64, 122, 46], 2.5, ink[1])
      dot(c, 122, 46, 5, thumb.color)
      ring(c, 122, 46, 5, 2, ink[1])
      for (var d = 14; d <= 44; d += 10) dot(c, d, 81, 1.3, ink[2])
      dot(c, 56, 80, 4, ink[2])
    }
  }
}
