// The rhythm of the music (1.77.0): which sound is the player's, how loud it was, and the colors of its cover. Only the arithmetic is
// here; the measuring is Sound.qml and the dashes are Wave.qml.
.pragma library

var BARS = 5
var STEP = 3  // samples of delay for each dash away from the middle one: the middle is the newest, the outer ones are late
var KEEP = 64  // samples kept (about 3 s): the loudest of them is what the dashes are measured by
var FLOOR = 0.004  // under this nothing plays (a linear peak)
var MIN_CONTRAST = 4.5  // a dash, and the words on a ground
var DARK_L = 0.6  // on a dark ground a dash is at least this light (sketch 1.77.0: a light, clear tone, not the bare limit of the contrast)
var LIGHT_L = 0.34  // and on a light ground at most this light

// A picture on this machine only: a page may not make the bar fetch something.
function artOf(player) {
  return player && String(player.trackArtUrl || "").indexOf("file://") === 0 ? player.trackArtUrl : ""
}

// ---- the sound of the program that plays

function norm(s) { return String(s || "").toLowerCase().replace(/[^a-z0-9]/g, "") }

// Names that tell no program: many players call themselves so.
var GENERIC = ["music", "audio", "player", "mediaplayer", "media", "video", "browser", "sound", "radio", "podcast", "musicplayer", "audioplayer"]
// Where the program calls itself one thing on D-Bus and another in PipeWire (checked on a real machine): Chrome says "Chrome" there
// and "Google Chrome" here.
var ALIASES = { chrome: "googlechrome", googlechrome: "chrome" }

// What the player calls itself: its name and its desktop entry, and nothing else. The name on D-Bus is not one: Chrome, T3 Code and every
// Electron program call themselves "chromium" there. A name that tells no program ("Music") is none either.
function namesOf(player) {
  if (!player) return []
  var own = []
  ;[norm(player.identity), norm(player.desktopEntry)].forEach(function(n) {
    if (n.length < 4 || GENERIC.indexOf(n) >= 0) return
    own.push(n)
    if (ALIASES[n]) own.push(ALIASES[n])
  })
  return own
}

// The same name, after norm(): a part of a name is another program ("Google Chrome Beta").
function alike(a, b) { return !!a && !!b && a === b }

// The streams of the one program that plays. `list`: [{ node, props }] of the streams that play sound; `names` from namesOf. The
// stream of Chrome does not have the pid of the name on D-Bus, so it is found by the name of the program. Where it is not clear (no
// name, no stream, streams of two different programs) it is nothing: the dashes then stand still, they never move to the sound of
// another program. The stream of our own meter is no program.
function streamsOf(list, names) {
  if (!names.length) return []
  var found = list.filter(function(s) {
    var p = s.props || {}
    if (/peak detect/i.test(String(p["application.name"] || p["node.name"] || ""))) return false
    var mine = [norm(p["application.name"]), norm(p["application.process.binary"])]
    return names.some(function(n) { return mine.some(function(m) { return alike(n, m) }) })
  })
  var pids = {}
  found.forEach(function(s) { pids[String(s.props["application.process.id"] || "")] = true })
  return Object.keys(pids).length > 1 ? [] : found
}

// ---- how loud it was

// The dashes, from the last peaks (newest last): the middle one is the newest, the next ones are STEP samples older each. They are
// measured by the loudest of the last 3 s, so a quiet song moves as much as a loud one; under the floor all stand still.
function levels(history, n, step) {
  var top = 0, out = [], mid = (n - 1) / 2
  history.forEach(function(v) { if (v > top) top = v })
  for (var k = 0; k < n; k++) {
    var at = history.length - 1 - Math.round(Math.abs(k - mid) * step)
    out.push(top < FLOOR || at < 0 ? 0 : Math.min(1, history[at] / top))
  }
  return out
}

// How high a dash is: `rest` at the lowest and `most` for the loudest; the outer ones are a little lower (sketch 1.77.0).
function height(level, k, n, rest, most) {
  var mid = (n - 1) / 2
  return Math.max(rest, most * level * (1 - 0.09 * Math.abs(k - mid)))
}

// The long wave (1.91.0): the last `n` peaks, the newest last, measured by the loudest as the five dashes are; what is not yet there is 0.
function trail(history, n) {
  var h = history || [], top = 0, out = []
  h.forEach(function(v) { if (v > top) top = v })
  for (var k = 0; k < n; k++) {
    var at = h.length - n + k
    out.push(top < FLOOR || at < 0 ? 0 : Math.min(1, h[at] / top))
  }
  return out
}
// The ends of the long wave are lower than its middle.
function trailHeight(level, k, n, rest, most) { return Math.max(rest, most * level * (0.55 + 0.45 * Math.sin(Math.PI * (k + 0.5) / n))) }

// ---- the colors of the cover

function lum(c) {
  function f(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
  return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
}
function contrast(a, b) {
  var x = lum(a), y = lum(b)
  return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
}
function hsl(c) {
  var mx = Math.max(c.r, c.g, c.b), mn = Math.min(c.r, c.g, c.b), l = (mx + mn) / 2, d = mx - mn, h = 0, s = 0
  if (d > 0) {
    s = d / (1 - Math.abs(2 * l - 1))
    h = mx === c.r ? ((c.g - c.b) / d + 6) % 6 : mx === c.g ? (c.b - c.r) / d + 2 : (c.r - c.g) / d + 4
  }
  return { h: h / 6, s: s, l: l }
}
function fromHsl(h, s, l) {
  var q = l < 0.5 ? l * (1 + s) : l + s - l * s, p = 2 * l - q
  function t(x) { x = (x + 1) % 1; return x < 1 / 6 ? p + (q - p) * 6 * x : x < 1 / 2 ? q : x < 2 / 3 ? p + (q - p) * (2 / 3 - x) * 6 : p }
  return s === 0 ? Qt.rgba(l, l, l, 1) : Qt.rgba(t(h + 1 / 3), t(h), t(h - 1 / 3), 1)
}

// Of the colors of the cover (Quickshell's ColorQuantizer) the one that has most color and is neither near black nor near white;
// null when the cover is grey, then the theme's color is used.
function pick(colors) {
  var best = null, bestScore = 0.16
  ;(colors || []).forEach(function(c) {
    var chroma = Math.max(c.r, c.g, c.b) - Math.min(c.r, c.g, c.b), score = chroma * (1 - Math.abs(hsl(c).l - 0.5))
    if (chroma >= 0.18 && score > bestScore) { best = c; bestScore = score }
  })
  return best
}

function opaque(c) { return Qt.rgba(c.r, c.g, c.b, 1) }
function blend(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }

// The color made lighter, on a dark ground, or darker, on a light one, until it is clear on it: at least MIN_CONTRAST, and as light
// (or as dark) as DARK_L (LIGHT_L). The same hue and color. `grounds`: one color or a list of them (a ground that is not one color, then
// it is clear on each of them).
function ink(color, grounds) {
  var c = opaque(color), gs = (Array.isArray(grounds) ? grounds : [grounds]).map(opaque), f = hsl(c)
  var up = gs.reduce(function(s, g) { return s + lum(g) }, 0) / gs.length < 0.3
  function clear(t) { return gs.every(function(g) { return contrast(t, g) >= MIN_CONTRAST }) }
  if (clear(c) && (up ? f.l >= DARK_L : f.l <= LIGHT_L)) return c
  for (var l = up ? Math.max(f.l, DARK_L) : Math.min(f.l, LIGHT_L); up ? l <= 1.0001 : l >= -0.0001; l += up ? 0.02 : -0.02) {
    var t = fromHsl(f.h, f.s, Math.max(0, Math.min(1, l)))
    if (clear(t)) return t
  }
  return up ? Qt.rgba(1, 1, 1, 1) : Qt.rgba(0, 0, 0, 1)
}

// ---- the ground of the card of the music (sketch 1.77.0): one color of the cover that goes from the left, smoothly, into the dark of
// the card; instead of the cover drawn in 3 by 2 points, which was many colors and showed stripes.

var WASH_MID = 0.45  // where the middle stop is, 0 to 1 along the card

// `hue` the color of the cover, `ground` the card's own ground (the popup's), `text` the color of the words, `dim` how strong the
// fainter words are (the artist). The left end is the cover's color taken toward the ground as far as the fainter words need to be at
// least MIN_CONTRAST on it, so also the title; the right end is darker still. Returns { from, mid, to }, all opaque.
function wash(hue, ground, text, dim) {
  var h = opaque(hue), g = opaque(ground), x = opaque(text), from = g
  for (var t = 0.35; t <= 1.0001; t += 0.05) {
    from = blend(h, g, Math.min(1, t))
    if (contrast(blend(from, x, dim), from) >= MIN_CONTRAST) break
  }
  var to = blend(from, g, 0.75)
  return { from: from, mid: blend(from, to, 0.55), to: to }
}

// The color of that ground at `at` (0 to 1 along the card), as a gradient with the stops 0, WASH_MID and 1 draws it.
function washAt(w, at) {
  var p = Math.max(0, Math.min(1, at))
  return p < WASH_MID ? blend(w.from, w.mid, p / WASH_MID) : blend(w.mid, w.to, (p - WASH_MID) / (1 - WASH_MID))
}
