import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "Wave.js" as W

// What plays, in the open island (Damir, 7.12.2026.). Under the title: the bar, then the three buttons in the middle with the time passed on the left and the length on the right
// (M1, Damir, 14.12.2026.). A button the player does not offer stays, faint. No length, no bar.
// Its ground has the color of the cover (1.77.0).
Item {
  id: row
  required property var otok
  property real inset: Style.space(16)
  MusicInfo { id: song; otok: row.otok; active: row.visible }
  readonly property var player: song.player
  readonly property real longest: song.longest
  readonly property bool timed: song.timed
  readonly property bool counting: song.counting
  readonly property real length: song.length
  readonly property real position: song.position
  function clock(seconds) { return song.clock(seconds) }
  height: Math.max(Style.space(60), info.implicitHeight + Style.space(20))  // a long title takes a second line
  // The ground has the color of the cover (1.77.0); a grey cover or none leaves it as it was.
  Rectangle {
    id: musicGround
    objectName: "musicGround"
    readonly property var hue: row.otok.sound ? row.otok.sound.hue : null
    // The same as on the card: the color of the cover that goes from the left into the dark, the words at least 4.5 to 1 on it.
    readonly property var wash: hue ? W.wash(hue, Commons.Color.popups.background, Commons.Color.popups.text, 0.72) : null
    visible: !!wash
    anchors { fill: parent; leftMargin: Style.space(6); rightMargin: Style.space(6) }
    radius: Style.space(14)
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: musicGround.wash ? musicGround.wash.from : "transparent" }
      GradientStop { position: W.WASH_MID; color: musicGround.wash ? musicGround.wash.mid : "transparent" }
      GradientStop { position: 1; color: musicGround.wash ? musicGround.wash.to : "transparent" }
    }
  }
  ClippingRectangle {
    id: art
    objectName: "musicArt"
    x: row.inset
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(44); height: width; radius: Style.space(11)
    color: Util.alpha(Commons.Color.popups.text, 0.1)
    Plain { anchors.centerIn: parent; visible: cover.status !== Image.Ready; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F075A}" }
    Image {
      id: cover
      anchors.fill: parent
      source: song.art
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
        MusicKey { objectName: "musicPrev"; text: "\u{F04AE}"; can: !!row.player && row.player.canGoPrevious === true; onClicked: row.player.previous() }
        MusicKey { objectName: "musicPlay"; text: row.player && row.player.isPlaying ? "\u{F03E4}" : "\u{F040A}"; can: !!row.player && row.player.canTogglePlaying === true; onClicked: row.player.togglePlaying() }
        MusicKey { objectName: "musicNext"; text: "\u{F04AD}"; can: !!row.player && row.player.canGoNext === true; onClicked: row.player.next() }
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
}
