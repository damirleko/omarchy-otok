.pragma library
// The icon Amp draws for a thread (ampcode.com, taken over 13.12.2026.): a ball of rings for a thread
// in an Orb, a cube for one on a Runner. Shape, tilt and colour come out of the thread's id alone.
// Ported from Amp's own code (compact icon, viewBox 24); tests/tst_ampicon.qml holds what Amp gives.

// The colour Damir sees, one of Amp's names by the last 8 digits of the id (blue is there twice).
var names = ["blue", "purple", "pink", "red", "orange", "yellow", "green", "cyan", "blue"]
var hues = { blue: 250, purple: 300, pink: 345, red: 25, orange: 60, yellow: 90, green: 150, cyan: 205 }

// oklch to "#rrggbb"; what a screen cannot show is cut off, as the browser does.
function hex(L, C, h) {
  var a = C * Math.cos(h * Math.PI / 180), b = C * Math.sin(h * Math.PI / 180)
  var l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3)
  var m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3)
  var s = Math.pow(L - 0.0894841775 * a - 1.2914855480 * b, 3)
  return "#" + [4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s].map(function(x) {
    x = x <= 0.0031308 ? 12.92 * x : 1.055 * Math.pow(x, 1 / 2.4) - 0.055
    return (256 + Math.round(255 * Math.max(0, Math.min(1, x)))).toString(16).slice(1)
  }).join("")
}
function colour(id, light) {
  var hue = hues[names[parseInt(String(id).slice(-8), 16) % names.length] || "blue"]
  // Amp's bright variant, the one its list of threads draws.
  return light ? hex(0.46, 0.18, hue) : hex(0.84, 0.12, hue)
}

// ---- the shape
// Amp's random numbers: an FNV hash of the id, then xorshift.
function random(id, count) {
  var n = 2166136261
  for (var i = 0; i < id.length; i++) n = Math.imul(n ^ id.charCodeAt(i), 16777619)
  n = (n >>> 0) || 2654435769
  var out = []
  for (var k = 0; k < count; k++) {
    n ^= n << 13
    n ^= n >>> 17
    n ^= n << 5
    n >>>= 0
    out.push(n)
  }
  return out
}
function cross(a, b) { return { x: a.y * b.z - a.z * b.y, y: a.z * b.x - a.x * b.z, z: a.x * b.y - a.y * b.x } }
function dot(a, b) { return a.x * b.x + a.y * b.y + a.z * b.z }
function unit(a) { var n = Math.hypot(a.x, a.y, a.z); return { x: a.x / n, y: a.y / n, z: a.z / n } }
// Turns, as quaternions.
function turn(axis, angle) { var s = Math.sin(angle / 2); return { w: Math.cos(angle / 2), x: axis.x * s, y: axis.y * s, z: axis.z * s } }
function then(a, b) {
  var q = { w: a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z, x: a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
    y: a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x, z: a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w }
  var n = Math.hypot(q.w, q.x, q.y, q.z)
  return { w: q.w / n, x: q.x / n, y: q.y / n, z: q.z / n }
}
function rotate(v, q) {
  var x = 2 * (q.y * v.z - q.z * v.y), y = 2 * (q.z * v.x - q.x * v.z), z = 2 * (q.x * v.y - q.y * v.x)
  return { x: v.x + q.w * x + (q.y * z - q.z * y), y: v.y + q.w * y + (q.z * x - q.x * z), z: v.z + q.w * z + (q.x * y - q.y * x) }
}
var Y = { x: 0, y: 1, z: 0 }
var FAR = 2.6  // how far the eye is, in radii
var made = {}  // by shape and id

// The cube stands the same for every thread: on a corner.
function cube() {
  var J = 1 / Math.sqrt(3), points = [], edges = {}, lines = [], sides = []
  for (var z of [-1, 1]) for (var x of [-1, 1]) for (var y of [-1, 1]) points.push({ x: x * J, y: y * J, z: z * J })
  var faces = [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]
  var normals = faces.map(function(f) {
    var n = { x: 0, y: 0, z: 0 }
    for (var i of f) { n.x += points[i].x / 4; n.y += points[i].y / 4; n.z += points[i].z / 4 }
    return unit(n)
  })
  faces.forEach(function(f, k) {
    f.forEach(function(a, i) {
      var b = f[(i + 1) % f.length], pair = a < b ? [a, b] : [b, a], key = pair.join("-")
      if (edges[key] === undefined) { edges[key] = lines.length; lines.push(pair); sides.push([k]) } else sides[edges[key]].push(k)
    })
  })
  // One corner straight up, another towards the eye.
  var top = unit({ x: 1, y: 1, z: 1 }), other = unit({ x: 1, y: -1, z: -1 }), d = dot(other, top)
  var front = unit({ x: other.x - top.x * d, y: other.y - top.y * d, z: other.z - top.z * d })
  var up = { x: 0, y: -1, z: 0 }, axis = cross(top, up)
  var stand = turn(unit(axis), Math.atan2(Math.hypot(axis.x, axis.y, axis.z), dot(top, up)))
  var face = rotate(front, stand)
  stand = then(turn(Y, -Math.atan2(face.x, face.z)), stand)
  var m = { points: points, lines: lines, sides: sides, normals: normals, tumbles: [], ring: 0, stand: stand,
    radius: 10.6 * 1.15, cy: 12, distance: dot(normals[0], points[0]) }
  var min = Infinity, max = -Infinity
  for (var p of points) {
    var v = rotate(p, stand), h = v.y * m.radius * FAR / (FAR - v.z)
    min = Math.min(min, h)
    max = Math.max(max, h)
  }
  m.cy = 12 - (min + max) / 2
  return m
}

// A ball: the ring that faces the eye and three more, set and turning by the id.
function orb(id) {
  var r = random(id, 13)
  function u(i) { return r[i] % 1000 / 999 }
  var start = u(0) * Math.PI * 2, SPREAD = Math.PI / 180
  var rings = [{ normal: { x: 0, y: 0, z: 1 }, axis: Y, rate: 0, radius: 1 }]
  for (var e = 0; e < 3; e++) {
    var t = function(k) { return u(1 + e * 4 + k) }
    var tilt = 55 * SPREAD + t(0) * (80 * SPREAD - 55 * SPREAD), at = start + e / 3 * Math.PI * 2 + (t(1) * 2 - 1) * 15 * SPREAD
    var n = { x: Math.sin(tilt) * Math.cos(at), y: Math.sin(tilt) * Math.sin(at), z: Math.cos(tilt) }
    var a = unit(cross(n, Y)), b = cross(n, a), s = (t(2) * 2 - 1) * 45 * SPREAD, way = t(3) < 0.5 ? 1 : -1
    rings.push({ normal: n, radius: 0.92, rate: way * [1, 2, 1][e],
      axis: { x: Math.cos(s) * a.x + Math.sin(s) * b.x, y: Math.cos(s) * a.y + Math.sin(s) * b.y, z: Math.cos(s) * a.z + Math.sin(s) * b.z } })
  }
  var m = { points: [], lines: [], sides: [], normals: [], tumbles: rings, ring: 20, stand: { w: 1, x: 0, y: 0, z: 0 }, radius: 9.5 * 1.15, cy: 12, distance: 0 }
  rings.forEach(function(ring, k) {
    var across = cross(ring.normal, ring.axis), first = m.points.length
    m.normals.push(ring.normal)
    for (var i = 0; i < 20; i++) {
      var c = Math.cos(i / 20 * Math.PI * 2) * ring.radius, s = Math.sin(i / 20 * Math.PI * 2) * ring.radius
      m.points.push({ x: c * ring.axis.x + s * across.x, y: c * ring.axis.y + s * across.y, z: c * ring.axis.z + s * across.z })
    }
    // Four pieces to a ring, so each has its own depth.
    for (var from = 0; from < 20; from += 5) {
      var piece = []
      for (var j = 0; j < 6; j++) piece.push(first + (from + j) % 20)
      m.lines.push(piece)
      m.sides.push([k, k])
    }
  })
  return m
}

// With no thread: the ball as in Dizajner's picture, which does not turn.
var still = [
  ["M6.69506 16.70418L7.77625 14.8495L9.06244 12.96839L10.49233 11.11948L12.02438 9.34655L13.6237 7.6956", 0.1956],
  ["M11.16723 3.72679L12.50463 5.38269L13.64773 7.35359L14.58032 9.51982L15.291 11.79944L15.76305 14.12739", 0.2168],
  ["M19.92024 16.75535L17.85222 17.17917L15.58712 17.13485L13.26436 16.70145L10.97677 15.93858L8.79544 14.88745", 0.2427],
  ["M8.79544 14.88745L6.79066 13.57681L5.05074 12.03227L3.70011 10.2904L2.91501 8.4201L2.92734 6.55273", 0.3125],
  ["M15.76305 14.12739L15.96808 16.43537L15.86222 18.63021L15.38602 20.56828L14.47302 22.02772L13.07623 22.69191", 0.3476],
  ["M13.6237 7.6956L15.24816 6.23082L16.83131 5.05181L18.25978 4.31169L19.34724 4.22844L19.82042 5.06521", 0.3929],
  ["M12 22.925L8.62399 22.39029L5.57845 20.83851L3.16149 18.42155L1.60971 15.37601L1.075 12", 1],
  ["M1.075 12L1.60971 8.62399L3.16149 5.57845L5.57845 3.16149L8.62399 1.60971L12 1.075", 1],
  ["M12 1.075L15.37601 1.60971L18.42155 3.16149L20.83851 5.57845L22.39029 8.62399L22.925 12", 1],
  ["M22.925 12L22.39029 15.37601L20.83851 18.42155L18.42155 20.83851L15.37601 22.39029L12 22.925", 1],
  ["M9.07522 19.75355L6.99547 20.88874L5.86641 20.82108L5.57421 19.8922L5.91384 18.43765L6.69506 16.70418", 0.5261],
  ["M5.10305 8.10091L5.52317 4.76046L6.63484 2.78973L8.1072 2.14932L9.67312 2.56482L11.16723 3.72679", 0.5819],
  ["M17.87663 6.70489L20.84876 9.32159L22.38456 11.95178L22.52254 14.16742L21.5782 15.77425L19.92024 16.75535", 0.6304],
  ["M2.92734 6.55273L3.99385 4.91462L6.29626 3.83528L9.76241 3.67967L13.90362 4.67265L17.87663 6.70489", 0.7463],
  ["M13.07623 22.69191L11.22361 22.18086L9.09612 20.18859L7.07062 16.73807L5.62569 12.38846L5.10305 8.10091", 0.7998],
  ["M19.82042 5.06521L19.35869 7.03554L17.74295 10.10679L15.08936 13.80426L11.95146 17.28235L9.07522 19.75355", 0.8516]
]

// The lines of a thread's icon, `yaw` radians from rest, the farthest first: {path, opacity}.
function lines(id, shape, yaw) {
  if (!id && shape === "orb") return still.map(function(l) { return { path: l[0], opacity: l[1] } })
  var key = shape === "cube" ? "cube" : id
  var m = made[key] || (made[key] = shape === "cube" ? cube() : orb(id))
  var q = then(turn(Y, yaw), m.stand)
  var turns = m.tumbles.map(function(t) { return t.rate === 0 ? q : then(q, turn(t.axis, t.rate * yaw)) })
  var at = m.points.map(function(p, i) {
    var v = rotate(p, m.ring ? turns[Math.floor(i / m.ring)] : q), k = m.radius * FAR / (FAR - v.z)
    return { x: 12 + v.x * k, y: m.cy + v.y * k, z: v.z }
  })
  var depths = m.normals.map(function(n, i) { return rotate(n, turns[i] || q).z })
  function round(v) { return Math.round(v * 1e5) / 1e5 }
  return m.lines.map(function(line, i) {
    var z = 0
    for (var p of line) z += at[p].z / line.length
    // How much of an edge it is: a cube's outline, a ring that faces the eye.
    var sides = m.sides[i], edge
    if (shape === "cube") edge = (depths[sides[0]] * FAR > m.distance) === (depths[sides[1]] * FAR > m.distance) ? 0 : 1
    else {
      var flat = Math.cos(Math.PI / 6)
      edge = Math.max(0, Math.min(1, (Math.abs(depths[sides[0]]) - flat) / (1 - flat)))
    }
    var near = 0.16 + Math.pow((z + 1) / 2, 1.5) * 0.84
    return { z: z, i: i, opacity: Math.round((near + edge * (1 - near)) * 1e4) / 1e4,
      path: "M" + line.map(function(p) { return round(at[p].x) + " " + round(at[p].y) }).join("L") }
  }).sort(function(a, b) { return a.z - b.z || a.i - b.i })  // Qt's sort does not keep ties in order
}
