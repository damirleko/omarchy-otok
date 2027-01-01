import QtQuick
import QtQuick.Shapes
import qs.Commons
import "theme"

// The island on its way out of the clock's capsule and back, as a drop (Damir, 7.12.2026.; drawn by
// Dizajner in ~/Work/otok-dizajn/kapljica/skica.html). One fill and one line that go on from the
// capsule's own: its lower edge bulges, the drop hangs on a neck, the neck breaks at 300, the drop
// becomes a ball that Damir sees as one (400 to 500), and the ball widens into the card, which is
// whole at 800. The way home is the same, backwards. x = 0 is the middle of the drop.
Shape {
  id: drop
  property real at: 0  // 0 the capsule alone, 800 the card
  property real rootY: 0  // the middle of the capsule's lower line
  property real cardY: 0  // the card's upper line
  property real half: 0  // half of the card's width, to its line
  property real tall: 0  // the card's height, line to line
  property color edge
  property color fill
  // How far up the fill goes over the capsule's line. Glass stops at its edge: two thin layers would make a darker strip.
  readonly property real seat: Theme.clear ? rootY + 0.5 : rootY - 1
  preferredRendererType: Shape.CurveRenderer
  visible: at > 0 && at < 800
  property bool split: false  // the ball is two for a moment, drawn by who split it (AgentDrop.qml)

  // [at, value], in px at the usual size
  readonly property var keys: ({
    foot: [[0, 24], [130, 30], [230, 24], [300, 15], [370, 12]],  // half of where it leaves the capsule
    neck: [[0, 20], [130, 15.5], [230, 4.5], [300, 0.5]],  // half of the neck
    neckY: [[0, 0], [130, 2.8], [230, 7], [300, 9.5]],
    wide: [[0, 11], [130, 10.5], [230, 10], [300, 10.5], [420, 14]],  // half of the drop, then of the ball
    // It goes on falling when the neck breaks, as fast as before: no stop in the middle.
    wideY: [[0, 0], [130, 5.5], [230, 14.5], [300, 23.5], [380, 31.5], [440, 34]],
    low: [[0, 0], [130, 11], [230, 24.5], [300, 34], [380, 44]],
    hung: [[70, 0], [140, 0.35], [205, 1]],  // from a soft hill to a real neck
    free: [[300, 0], [400, 1]]  // its tip rounds, the rest of the neck goes back
  })
  // Smoothly through the points, never past them (Fritsch-Carlson).
  function value(key, s) {
    var P = keys[key], L = P.length
    if (s <= P[0][0]) return P[0][1]
    if (s >= P[L - 1][0]) return P[L - 1][1]
    var i = 0
    while (s > P[i + 1][0]) i++
    function slope(j) { return (P[j + 1][1] - P[j][1]) / (P[j + 1][0] - P[j][0]) }
    function m(j) {
      if (j <= 0 || j >= L - 1) return 0
      var a = slope(j - 1), b = slope(j)
      return a * b <= 0 ? 0 : 2 * a * b / (a + b)
    }
    var h = P[i + 1][0] - P[i][0], t = (s - P[i][0]) / h, q = t * t, c = q * t
    return (2 * c - 3 * q + 1) * P[i][1] + (c - 2 * q + t) * h * m(i) + (3 * q - 2 * c) * P[i + 1][1] + (c - q) * h * m(i + 1)
  }
  // How much of a card it is: one long move from the ball on, slow at both ends.
  function card(s) { var t = 1 - Math.pow(1 - Math.max(0, Math.min(1, (s - 500) / 300)), 1.5); return t * t * (3 - 2 * t) }
  function mix(a, b, t) { return a + (b - a) * t }

  // The right half of each piece as curves [x1, y1, x2, y2, x, y]; the left one mirrors it.
  function pieces(s) {
    var u = Style.spaceReal(1), Y = rootY, q = 0.5523, a = u * value("foot", s)
    if (s < 300) {
      var n = u * value("neck", s), w = u * value("wide", s), yn = Y + u * value("neckY", s), ys = Y + u * value("wideY", s), b = Y + u * value("low", s)
      // The hill is one S curve cut into three, so it has as many points as the neck and they mix.
      var mid = function(A, B) { return [(A[0] + B[0]) / 2, (A[1] + B[1]) / 2] }
      var cut = function(P) {
        var A = mid(P[0], P[1]), B = mid(P[1], P[2]), C = mid(P[2], P[3]), E = mid(A, B), G = mid(B, C), M = mid(E, G)
        return [[P[0], A, E, M], [M, G, C, P[3]]]
      }
      var one = cut([[a, Y], [a * 0.5, Y], [a * 0.42, b], [0, b]]), two = cut(one[1])
      var hill = [one[0], two[0], two[1]].map(function(c) { return [].concat(c[1], c[2], c[3]) })
      var neck = [[mix(a, n, 0.6), Y, n, mix(Y, yn, 0.35), n, yn], [n, mix(yn, ys, 0.45), w, mix(yn, ys, 0.45), w, ys], [w, mix(ys, b, q), w * q, b, 0, b]]
      var v = value("hung", s)
      var c = hill.map(function(h, i) { return h.map(function(x, k) { return mix(x, neck[i][k], v) }) })
      // The same direction on both sides of a joint, so it does not kink.
      for (var i = 0; i < 2; i++) {
        var A = c[i], N = c[i + 1], x = A[4], y = A[5], dx = N[0] - A[2], dy = N[1] - A[3], L = Math.hypot(dx, dy) || 1
        var m = Math.hypot(x - A[2], y - A[3]) / L, o = Math.hypot(N[0] - x, N[1] - y) / L
        A[2] = x - dx * m; A[3] = y - dy * m; N[0] = x + dx * o; N[1] = y + dy * o
      }
      return [{ open: true, from: [a, Y], c: c }]
    }
    var p = value("free", s), g = card(s), belly = Y + u * value("wideY", s), ball = u * value("wide", s), W = mix(ball, half, g)
    var T = mix(belly - ball, cardY, g), B = mix(belly + ball, cardY + tall, g)
    var R = Math.max(0, Math.min(mix(Style.space(24), Theme.radius(Style.space(24)), g) - 0.5, W, (B - T) / 2)), t = mix(Y + 9.5 * u, T, p), r = R * (1 - q), side = mix(t, T + R, 0.45)
    var out = [{ open: false, from: [0, t], c: [[0, t, (W - R) * p, t, (W - R) * p, t], [mix(0, W - r, p), mix(side, T, p), W, mix(side, T + r, p), W, T + R],
      [W, T + R, W, B - R, W, B - R], [W, B - r, W - r, B, W - R, B], [W - R, B, 0, B, 0, B]] }]
    if (p < 1) {
      var tip = Y + 9.5 * u * (1 - p)
      out.unshift({ open: true, from: [a, Y], c: [[a * 0.4, Y, 0, mix(Y, tip, 0.35), 0, tip]] })
    }
    return out
  }
  // From the right end along the bottom to the left one.
  function svg(o) {
    function f(v) { return v.map(function(x) { return x.toFixed(2) }).join(" ") }
    var ends = [o.from].concat(o.c.map(function(c) { return c.slice(4) })), z = "M" + f(o.from)
    o.c.forEach(function(c) { z += "C" + f(c) })
    for (var i = o.c.length - 1; i >= 0; i--) { var c = o.c[i]; z += "C" + f([-c[2], c[3], -c[0], c[1], -ends[i][0], ends[i][1]]) }
    return z
  }
  readonly property var now: visible && !split ? pieces(at) : []
  ShapePath {
    strokeColor: "transparent"; strokeWidth: -1
    fillColor: drop.fill
    // Over the capsule's own line (`seat`), no further: the clock is right above.
    PathSvg { path: drop.now.map(function(o) { return drop.svg(o) + (o.open ? "V" + drop.seat + "H" + o.from[0].toFixed(2) : "") + "Z" }).join("") }
  }
  ShapePath {
    strokeColor: drop.edge; strokeWidth: 1
    fillColor: "transparent"; joinStyle: ShapePath.RoundJoin
    PathSvg { path: drop.now.map(function(o) { return drop.svg(o) + (o.open ? "" : "Z") }).join("") }
  }
}
