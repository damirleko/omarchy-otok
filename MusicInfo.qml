import QtQuick
import qs.Commons

// What the song says, for the small card (Music.qml) and the card of the big overview (ActivityCard.qml): the one place of
// its length, its place in it, the cover on this machine and the clock. It draws nothing.
Item {
  id: info
  required property var otok
  property bool active: true  // it asks the player where it is only while someone looks
  readonly property var player: otok.music
  // The bar needs a length and a place in the track; Chrome sends none for a live stream, or the greatest
  // number it has (2 562 047 788 hours), so a "length" over a week is no length.
  readonly property real longest: 7 * 24 * 3600
  readonly property bool timed: !!player && player.lengthSupported === true && player.positionSupported !== false
    && player.length > 0 && player.length < longest
  // With no length but a place: only the time passed, left of the buttons (Damir, 15.12.2026.).
  readonly property bool counting: !timed && !!player && player.positionSupported === true && player.length >= longest
  readonly property real length: timed ? player.length : 0
  readonly property real position: timed ? Math.max(0, Math.min(player.position, player.length)) : counting ? Math.max(0, player.position) : 0
  // A picture on this machine only: a page may not make the bar fetch something.
  readonly property string art: player && String(player.trackArtUrl || "").indexOf("file://") === 0 ? player.trackArtUrl : ""
  // 192 -> "3:12", 3725 -> "1:02:05".
  function clock(seconds) {
    var t = Math.floor(Math.max(0, Number(seconds) || 0))
    var h = Math.floor(t / 3600), m = Math.floor(t % 3600 / 60), s = t % 60
    var ss = (s < 10 ? "0" : "") + s
    return h > 0 ? h + ":" + (m < 10 ? "0" : "") + m + ":" + ss : m + ":" + ss
  }
  // The player does not say where it is by itself: ask once a second, while it plays.
  Timer {
    interval: 1000; repeat: true; triggeredOnStart: true
    running: info.active && (info.timed || info.counting) && !!info.player && info.player.isPlaying === true
    onTriggered: if (info.player.positionChanged) info.player.positionChanged()
  }
}
