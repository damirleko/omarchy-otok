import QtQuick
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// What plays, in the open island, with the three buttons of a player (Damir, 7.12.2026.).
Item {
  id: row
  required property var otok
  property real inset: Style.space(16)
  readonly property var player: otok.music
  height: Math.max(Style.space(52), info.implicitHeight + Style.space(18))  // a long title takes a second line
  ClippingRectangle {
    id: art
    objectName: "musicArt"
    x: row.inset
    anchors.verticalCenter: parent.verticalCenter
    width: Style.space(34); height: width; radius: Style.space(9)
    color: Util.alpha(Commons.Color.popups.text, 0.1)
    Plain { anchors.centerIn: parent; visible: cover.status !== Image.Ready; elide: Text.ElideNone; font.pixelSize: Style.font.title; text: "\u{F075A}" }
    // A picture on this machine only: a page may not make the bar fetch something.
    Image {
      id: cover
      anchors.fill: parent
      source: row.player && String(row.player.trackArtUrl || "").indexOf("file://") === 0 ? row.player.trackArtUrl : ""
      sourceSize { width: 96; height: 96 }
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
    }
  }
  Column {
    id: info
    anchors { left: art.right; leftMargin: Style.space(11); right: buttons.left; rightMargin: Style.space(10); verticalCenter: parent.verticalCenter }
    spacing: Style.space(1)
    Plain { width: parent.width; font.pixelSize: Style.font.body; font.bold: true; wrapMode: Text.Wrap; maximumLineCount: 2; text: row.player ? row.player.trackTitle || "" : "" }
    Plain { width: parent.width; font.pixelSize: Style.font.bodySmall; color: row.otok.dim(0.72); text: row.player ? [row.player.trackArtist, row.player.identity].filter(Boolean).join(" · ") : "" }
  }
  component Key: Plain {
    id: key
    property bool can: true
    signal clicked()
    elide: Text.ElideNone
    font.pixelSize: Style.font.title
    visible: can
    opacity: keyMouse.containsMouse ? 1 : 0.8
    MouseArea { id: keyMouse; anchors { fill: parent; margins: -Style.space(6) } hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: key.clicked() }
  }
  Row {
    id: buttons
    anchors { right: parent.right; rightMargin: row.inset; verticalCenter: parent.verticalCenter }
    spacing: Style.space(14)
    Key { text: "\u{F04AE}"; can: !!row.player && row.player.canGoPrevious === true; onClicked: row.player.previous() }
    Key { text: row.player && row.player.isPlaying ? "\u{F03E4}" : "\u{F040A}"; can: !!row.player && row.player.canTogglePlaying === true; onClicked: row.player.togglePlaying() }
    Key { text: "\u{F04AD}"; can: !!row.player && row.player.canGoNext === true; onClicked: row.player.next() }
  }
}
