import QtQuick
import Quickshell
import Quickshell.Services.Pipewire
import qs.Commons
import "Wave.js" as W

// How loud the song is, for the dashes of the small island and of the card (1.77.0): ONE for the whole island, not one for each screen.
// It finds the sound of the program that plays (its stream in PipeWire, by the name of the program) and measures its peak, and only while
// it plays, a dash is on a screen that is open, nothing is locked or full screen, and the motion is not reduced. At other times no stream is
// followed, no meter exists and no clock runs; and with no stream found the clock does not run either. The dashes are the history of the peaks, the middle one the newest (Wave.js).
Item {
  id: sound
  property var player: null  // Service.music
  property bool plays: false
  property bool allowed: true  // not locked, no full screen, motion not reduced
  property int viewers: 0  // how many Wave items are on a screen (Wave.qml)
  readonly property bool measure: plays && allowed && viewers > 0

  // ---- the stream of the program that plays

  // Every stream that plays sound is bound while it would be measured (a stream says what it is only when it is bound).
  readonly property var candidates: measure ? Pipewire.nodes.values.filter(function(n) { return n.isStream && n.isSink }) : []
  PwObjectTracker { objects: sound.candidates }
  readonly property var streams: {
    var list = []
    for (var i = 0; i < candidates.length; i++) if (candidates[i].audio && candidates[i].properties) list.push({ node: candidates[i], props: candidates[i].properties })
    return W.streamsOf(list, W.namesOf(player))
  }
  readonly property bool found: streams.length > 0
  readonly property bool active: measure && found  // the dashes follow a sound

  Instantiator {
    id: meters
    model: sound.measure ? sound.streams.map(function(s) { return s.node }) : []
    delegate: PwNodePeakMonitor { required property var modelData; node: modelData; enabled: true }
  }
  readonly property alias meters: meters  // for the tests: how many meters run

  // ---- the dashes

  property var levels: [0, 0, 0, 0, 0]
  property var history: []
  property bool fading: false
  function loudest() {
    var p = 0
    for (var i = 0; i < meters.count; i++) { var m = meters.objectAt(i); if (m && m.peak > p) p = m.peak }
    return p
  }
  // One sample: the loudest peak now; after the end the dashes sink by halves until they are flat, and then nothing runs.
  function step() {
    var h = history.slice(-(W.KEEP - 1)), last = h.length ? h[h.length - 1] : 0
    h.push(active ? loudest() : last / 2)
    var l = W.levels(h, W.BARS, W.STEP)
    fading = !active && l.some(function(v) { return v > 0.02 })
    history = active || fading ? h : []
    levels = fading || active ? l : [0, 0, 0, 0, 0]
  }
  onActiveChanged: if (!active && levels.some(function(v) { return v > 0.02 })) fading = true
  Timer { id: sampler; interval: 45; repeat: true; running: sound.active || sound.fading; onTriggered: sound.step() }

  readonly property alias sampler: sampler  // for the tests: does the clock run

  // ---- the colors of the cover

  readonly property string art: W.artOf(player)
  ColorQuantizer { id: quant; source: sound.art; depth: 2; rescaleSize: 64 }
  readonly property alias quantizer: quant  // for the tests
  // The color of the cover, or null where there is none or it is grey (the theme's own is then used).
  readonly property var hue: art ? W.pick(quant.colors) : null
  // For a dash or a ground drawn on `ground`: the color of the cover made light or dark enough to be seen on it.
  function toneOn(ground, fallback) { return W.ink(hue || fallback, ground) }
}
