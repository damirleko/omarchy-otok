import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// What plays, in the open island (Damir, 7.12.2026.). Under the title: the bar, then the three buttons in the middle with the time passed on the left and the length on the right
// (M1, Damir, 14.12.2026.). A button the player does not offer stays, faint. No length, no bar.
Item {
  id: row
  required property var otok
  property real inset: Style.space(16)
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
    running: row.visible && (row.timed || row.counting) && !!row.player && row.player.isPlaying === true
    onTriggered: if (row.player.positionChanged) row.player.positionChanged()
  }
  height: Math.max(Style.space(60), info.implicitHeight + Style.space(20))  // a long title takes a second line
  ClippingRectangle {
    id: art
    objectName: "musicArt"
    x: row.inset
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(44); height: width; radius: Style.space(11)
    color: Util.alpha(Commons.Color.popups.text, 0.1)
    Plain { anchors.centerIn: parent; visible: cover.status !== Image.Ready; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F075A}" }
    // A picture on this machine only: a page may not make the bar fetch something.
    Image {
      id: cover
      anchors.fill: parent
      source: row.player && String(row.player.trackArtUrl || "").indexOf("file://") === 0 ? row.player.trackArtUrl : ""
      sourceSize { width: 128; height: 128 }
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
    }
  }
  Column {
    id: info
    anchors { left: art.right; leftMargin: Style.space(12); right: parent.right; rightMargin: row.inset; verticalCenter: parent.verticalCenter }
    spacing: Style.space(1)
    Plain { width: parent.width; font.pixelSize: Style.font.body; font.bold: true; wrapMode: Text.Wrap; maximumLineCount: 2; text: row.player ? row.player.trackTitle || "" : "" }
    Plain { width: parent.width; font.pixelSize: Style.font.bodySmall; color: row.otok.dim(0.72); text: row.player ? [row.player.trackArtist, row.player.identity].filter(Boolean).join(" · ") : "" }
    Item {
      objectName: "musicBar"
      visible: row.timed
      width: parent.width
      height: visible ? Style.space(10) : 0
      Rectangle {
        id: track
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: Style.space(4); radius: height / 2
        color: Util.alpha(Commons.Color.popups.text, 0.18)
        Rectangle {
          width: row.length > 0 ? parent.width * row.position / row.length : 0
          height: parent.height; radius: parent.radius
          color: Util.alpha(Commons.Color.popups.text, 0.85)
        }
      }
    }
    // M1: the time passed on the left, the whole length on the right, the three buttons between them.
    Item {
      width: parent.width
      height: buttons.implicitHeight + Style.space(8)
      // Both sides as wide as the longest time, so the buttons stay in the middle and the digits do not twitch.
      TextMetrics { id: widest; font.pixelSize: Style.font.caption; font.family: Style.font.family; text: row.clock(row.timed ? row.length : Math.max(row.position, 3599)) }
      Plain {
        objectName: "musicElapsed"
        visible: row.timed || row.counting
        anchors { left: parent.left; verticalCenter: buttons.verticalCenter }
        width: widest.advanceWidth
        elide: Text.ElideNone
        font.pixelSize: Style.font.caption
        color: row.otok.dim(0.72)
        text: row.clock(row.position)
      }
      Row {
        id: buttons
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        spacing: Style.space(26)
        Key { objectName: "musicPrev"; text: "\u{F04AE}"; can: !!row.player && row.player.canGoPrevious === true; onClicked: row.player.previous() }
        Key { objectName: "musicPlay"; text: row.player && row.player.isPlaying ? "\u{F03E4}" : "\u{F040A}"; can: !!row.player && row.player.canTogglePlaying === true; onClicked: row.player.togglePlaying() }
        Key { objectName: "musicNext"; text: "\u{F04AD}"; can: !!row.player && row.player.canGoNext === true; onClicked: row.player.next() }
      }
      Plain {
        objectName: "musicTotal"
        visible: row.timed
        anchors { right: parent.right; verticalCenter: buttons.verticalCenter }
        width: widest.advanceWidth
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideNone
        font.pixelSize: Style.font.caption
        color: row.otok.dim(0.72)
        text: row.clock(row.length)
      }
    }
  }
  component Key: Plain {
    id: key
    property bool can: true
    signal clicked()
    elide: Text.ElideNone
    font.pixelSize: Style.font.title
    opacity: !can ? 0.35 : keyMouse.containsMouse ? 1 : 0.8
    MouseArea { id: keyMouse; enabled: key.can; anchors { fill: parent; margins: -Style.space(6) } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: key.clicked() }
  }
}
