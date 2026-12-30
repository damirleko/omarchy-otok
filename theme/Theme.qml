pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import "../Buttons.js" as B
import "../LinearInk.js" as LI

// Everything of the look that depends on the chosen theme (1.103.0): the grounds of the capsule and of the card, edges,
// fills, the colors of the states and the corners. One copy for the whole island; Service.qml sets `name` from prefs.json.
// A new theme is a line in `all` and its own branch in the functions below.
QtObject {
  id: theme

  readonly property var all: [{ name: "otok", label: "Otok" }, { name: "omarchy-colors", label: "Omarchy boje" },
    { name: "omarchy", label: "Omarchy" }, { name: "glass", label: "Staklo" }, { name: "terminal", label: "Terminal" }]
  function known(n) { return all.some(function(t) { return t.name === n }) ? n : "otok" }
  property string name: "otok"
  // "Omarchy" is drawn as the system's own panels: opaque, the system's corners, a line round the card and the capsule.
  // "Terminal" (1.104.0) is as opaque and as edged, but always square.
  function flattened(n) { return n === "omarchy" || n === "terminal" }
  readonly property bool flat: flattened(name)
  // Whether the colors of the states come from the palette of the Omarchy theme.
  function paletted(n) { return n === "omarchy-colors" || n === "omarchy" || n === "glass" || n === "terminal" }
  // "Staklo" (1.105.0): thin see-through grounds, a light line round the card and the capsule, stronger pale words.
  function glassy(n) { return n === "glass" }
  readonly property bool clear: glassy(name)
  // Whether the capsule, the drops and the card have a line of their own.
  readonly property bool edged: flat || clear
  // "Terminal" has no fills: a card, a row, a button or a field is a thin line.
  function wired(n) { return n === "terminal" }
  readonly property bool wire: wired(name)

  // ---- the palette of the Omarchy theme

  readonly property string currentPath: Quickshell.env("HOME") + "/.local/state/omarchy/current"
  property var palette: ({})
  function loadPalette(raw) {
    var named = {}
    String(raw || "").split("\n").forEach(function(line) {
      var m = line.match(/^\s*([A-Za-z0-9_-]+)\s*=\s*["']?(#[0-9A-Fa-f]{6})["']?\s*(?:#.*)?$/)
      if (m) named[m[1]] = m[2]
    })
    // Older themes have only color0 to color15.
    var old = { red: "color1", green: "color2", yellow: "color3", blue: "color4", magenta: "color5" }
    for (var k in old) if (!named[k] && named[old[k]]) named[k] = named[old[k]]
    palette = named
  }
  // A new Omarchy theme replaces the whole folder, so the file is read again when Commons.Color (told over IPC) or the
  // number of the switch changes; watching colors.toml itself would not live through that.
  property FileView colorsFile: FileView {
    path: theme.currentPath + "/theme/colors.toml"
    printErrors: false
    onLoaded: theme.loadPalette(text())
    onLoadFailed: theme.loadPalette("")
  }
  property FileView generationFile: FileView {
    path: theme.currentPath + "/theme.generation"
    watchChanges: true
    printErrors: false
    onFileChanged: { reload(); Qt.callLater(theme.reread) }
  }
  function reread() { colorsFile.reload() }
  property Connections follow: Connections {
    target: Commons.Color
    function onForegroundChanged() { Qt.callLater(theme.reread) }
    function onBackgroundChanged() { Qt.callLater(theme.reread) }
    function onAccentChanged() { Qt.callLater(theme.reread) }
    function onUrgentChanged() { Qt.callLater(theme.reread) }
    function onWarningChanged() { Qt.callLater(theme.reread) }
    function onMutedChanged() { Qt.callLater(theme.reread) }
  }

  // ---- reading on a light theme

  readonly property bool light: Commons.Color.background.hslLightness > 0.5
  function luminance(c) {
    function lin(v) { return v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
    return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
  }
  // Darker until it reads on the light ground: 5.3 leaves 4.5 on the tinted ground of a card too.
  function readable(c) {
    var ground = luminance(Commons.Color.background) + 0.05
    for (var i = 0; i < 30 && ground / (luminance(c) + 0.05) < 5.3; i++) c = Qt.darker(c, 1.08)
    return c
  }
  // Text in a color.
  function ink(color) { return !light ? color : paletted(name) ? readable(color) : Qt.darker(color, 1.7) }

  // ---- the colors of the states

  // A color that in "Otok" is `dark` (or `onLight` on a light theme, where there is one), and elsewhere the palette's `key`.
  // An orange, red or green that is all but grey (the theme "vantablack") would not tell the states apart: today's then.
  function tone(n, key, dark, onLight) {
    var today = light && onLight ? onLight : dark
    if (!paletted(n)) return Qt.color(today)
    var c = Qt.color(palette[key] || today)
    if (["orange", "red", "green"].indexOf(key) >= 0 && c.hsvSaturation < 0.15) c = Qt.color(today)
    // Not every theme's "orange" is one (blue in "lumon", green in "hackerman"), but an agent asks in orange.
    if (key === "orange" && (c.hslHue < 0.015 || c.hslHue > 0.14)) c = Qt.color(today)
    return light ? readable(c) : c
  }
  // A color that Commons.Color already takes from the Omarchy theme.
  function role(n, color) { return paletted(n) && light ? readable(color) : color }

  readonly property color accent: role(name, Commons.Color.accent)
  readonly property color warning: role(name, Commons.Color.warning)
  readonly property color urgent: role(name, Commons.Color.urgent)
  readonly property color attention: tone(name, "orange", "#FF5A1F")  // an agent asks
  readonly property color green: tone(name, "green", "#3FB950")
  readonly property color done: tone(name, "green", "#7FD18B", "#2F8A3C")  // also the camera
  readonly property color mic: tone(name, "orange", "#F0A35E", "#C25A00")  // also the sign of the notes
  readonly property color adds: tone(name, "green", "#86D993", "#2F8A3C")
  readonly property color dels: tone(name, "red", "#F08A92", "#B3363F")
  readonly property color headsetLow: tone(name, "red", "#FF8A80", "#B3363F")
  readonly property color refuse: tone(name, "red", "#F85149")
  readonly property color diffOld: tone(name, "red", "#f85149")
  readonly property color diffOldInk: tone(name, "red", "#ff7b72")
  readonly property color diffNew: tone(name, "green", "#3fb950")
  readonly property color diffNewInk: tone(name, "green", "#56d364")
  readonly property color pr: tone(name, "magenta", "#A78BFA", "#6D4AC8")
  readonly property color violet: tone(name, "magenta", "#BC8CFF")
  readonly property color run: tone(name, "blue", "#58A6FF")
  readonly property color karloOpen: tone(name, "blue", "#58B8F5")
  readonly property color open: tone(name, "blue", B.OPEN)  // opening the chat
  readonly property color write: tone(name, "yellow", "#E3B341")
  readonly property color own: tone(name, "yellow", B.OWN)  // his own words
  readonly property color grey: "#9AA0A6"
  readonly property color onFill: paletted(name) && light ? "#FFFFFF" : "#0D1117"  // words on a permission's button
  // Linear keeps the colors of its logo; those of a task's state and importance follow the theme.
  readonly property var linear: !paletted(name) ? LI.ink : Object.assign({}, LI.ink, {
    urgent: String(tone(name, "orange", LI.ink.urgent)), started: String(tone(name, "green", LI.ink.started)),
    high: String(tone(name, "orange", LI.ink.high)), medium: String(tone(name, "yellow", LI.ink.medium)),
    urgentMark: light ? "#FFFFFF" : LI.ink.urgentMark })

  // ---- grounds, edges, fills and corners

  // The full black capsule (A, Damir, 14.12.2026.); on a light theme the words are dark, so there it is the theme's ground.
  function capsuleOf(n) {
    if (flattened(n)) return groundOf(n)
    // On a light theme the words are dark, so the glass of the capsule is light there.
    if (glassy(n)) return light ? Util.alpha(Commons.Color.background, 0.72) : Qt.rgba(0, 0, 0, 0.34)
    if (paletted(n)) return Qt.tint(Commons.Color.background, Util.alpha(role(n, Commons.Color.accent), 0.13))
    return light ? Commons.Color.background : Qt.color("#000000")
  }
  function groundOf(n) {
    var base = Commons.Color.popups.background
    if (flattened(n)) return Util.alpha(base, 1)
    return paletted(n) && !glassy(n) ? Util.alpha(Qt.tint(base, Util.alpha(role(n, Commons.Color.accent), 0.08)), base.a) : base
  }
  // The card and the overview are glass (opaque in "Omarchy"), as the rest of the system (Damir, 16.12.2026.), blurred by Hyprland. A theme's
  // lower alpha is kept; under 0.55 the words would not be readable over a bright window.
  // "Staklo" is the thinnest: 0.55, just over ignore_alpha = 0.5 of damir-otok, so it is blurred; on a light theme dark words need more.
  function cardGroundOf(n) { return glassy(n) ? Util.alpha(groundOf(n), light ? 0.72 : 0.55) : flattened(n) ? groundOf(n) : Util.alpha(groundOf(n), Math.max(0.55, Math.min(Commons.Color.popups.background.a, 0.78))) }
  readonly property color capsule: capsuleOf(name)
  readonly property color ground: groundOf(name)
  readonly property color solid: Util.alpha(ground, 1)  // bubbles, and what cuts one thing out of another
  readonly property color cardGround: cardGroundOf(name)
  function rimOf(n) {
    if (wired(n)) return role(n, Commons.Color.accent)
    if (glassy(n)) return light ? Util.alpha(Commons.Color.popups.text, 0.3) : Qt.rgba(1, 1, 1, 0.36)
    return Commons.Color.popups.border
  }
  readonly property color rim: rimOf(name)  // the outer edge of the card and of a bubble
  readonly property color seam: Qt.tint(Commons.Color.background, Util.alpha(Commons.Color.popups.text, 0.2))  // lines between the parts of the capsule

  // On the thin dark glass the things inside have a light edge of their own (the sketch of 1.105.0).
  readonly property bool sheer: clear && !light
  // A line in the colour of the words, or one already white (the hem), is white and at least 0.2, any other keeps its
  // colour (a muted one of a palette too) and is at least 0.55; none stays none.
  function sheen(line) {
    var c = Qt.color(line)
    if (c.a === 0) return c
    var words = Qt.colorEqual(Util.alpha(c, 1), Util.alpha(Commons.Color.popups.text, 1)) || Qt.colorEqual(Util.alpha(c, 1), "#ffffff")
    return words ? Qt.rgba(1, 1, 1, Math.max(c.a, 0.2)) : Util.alpha(c, Math.max(c.a, 0.55))
  }
  // The least a pale word may be on the thin glass of a dark theme.
  function words(part) { return sheer ? Math.max(0.88, part) : part }
  function fg(alpha) { return Util.alpha(Commons.Color.popups.text, alpha) }  // fills, thin lines, pale signs
  function stroke(alpha) { return Util.alpha(Commons.Color.popups.text, alpha) }  // edges of things
  // A corner of `px` in base units already scaled. In "Omarchy" it follows the system's rounding: the outer corner of the card
  // (24 today) is Style.cornerRadius, the others are in proportion, none rounder than today, and all square at 0. Faces, the
  // rings of the limits and the dots of a state stay round: they do not ask here.
  function radiusOf(n, px) { return wired(n) ? 0 : flattened(n) ? px * Math.min(1, (Number(Style.cornerRadius) || 0) / Style.space(24)) : px }
  function radius(px) { return radiusOf(name, px) }
  // In "Omarchy" and on the dark glass of "Staklo" a soft line round the things inside the card that have none of their own.
  readonly property int hem: flat || sheer ? 1 : 0
  readonly property color hemColor: wire ? stroke(0.28) : sheer ? sheen(stroke(0.12)) : stroke(0.12)

  // ---- the lines of "Terminal"; in the other themes these give back what they were given (the edge of "Staklo" aside)

  // The fill of a thing: none.
  function fill(color) { return wire ? Qt.rgba(0, 0, 0, 0) : color }
  // Its line: grey, or `hue` of its state; lighter under the mouse (`hot`); the accent when it is chosen (`on`).
  function edge(today, hot, on, hue) {
    if (sheer) return sheen(today)
    if (!wire) return today
    if (on) return accent
    if (!hue) return stroke(hot ? 0.65 : 0.28)
    var c = Qt.color(hue)
    return hot ? Qt.tint(c, stroke(0.45)) : Util.alpha(c, 0.85)
  }
  // Chosen is 2 px, drawn inside: nothing moves.
  function edgeWidth(today, on) { return wire ? (on ? 2 : 1) : today }
  // The radius of the dot of a state `d` across: a square in "Terminal". Faces, logos and the rings of the limits do not ask.
  function dot(d) { return wire ? 0 : d / 2 }
}
