import QtQuick
import qs.Commons
import qs.Commons as Commons
import "theme"

// A limit that will not last until it is renewed (1.66.0): a line from now to the renewal, a mark where it runs
// out, and under it now, when it runs out and the renewal. What it says comes from news.py (Forecast.job).
Item {
  id: run
  objectName: "forecastBar"
  required property var otok
  required property var forecast  // nowText, outText, resetText, frac (how far to the renewal it runs out)
  readonly property real frac: Math.max(0, Math.min(1, Number(forecast.frac) || 0))
  readonly property real gap: Style.space(6)
  readonly property real marker: Style.space(13)
  width: parent ? parent.width : 0
  implicitHeight: marker + Style.space(4) + Math.max(start.implicitHeight, end.implicitHeight)

  // Two small lines: what it is, then its time.
  component Pair: Column {
    id: pair
    property string key
    property string label
    property string value
    property color ink: run.otok.dim(0.95)
    property int align: Text.AlignLeft
    spacing: 0
    width: Math.max(lead.implicitWidth, time.implicitWidth)
    Plain {
      id: lead
      objectName: pair.key + "Label"
      width: pair.width
      horizontalAlignment: pair.align
      elide: Text.ElideNone
      font.pixelSize: Style.font.caption
      color: run.otok.dim(0.65)
      text: pair.label
    }
    Plain {
      id: time
      objectName: pair.key
      width: pair.width
      horizontalAlignment: pair.align
      elide: Text.ElideNone
      font.pixelSize: Style.font.bodySmall
      color: pair.ink
      text: pair.value
    }
  }

  Rectangle {
    id: track
    objectName: "forecastTrack"
    y: (run.marker - height) / 2
    width: parent.width
    height: Style.space(5)
    radius: Theme.radius(height / 2)
    color: Theme.fg(0.12)
    Rectangle {
      objectName: "forecastFill"
      height: parent.height
      radius: parent.radius
      width: parent.width * run.frac
      color: Theme.warning
    }
    Blocks { objectName: "meterBlocks" }
  }
  Rectangle {
    objectName: "forecastMark"
    x: track.width * run.frac - width / 2
    width: Style.space(3)
    height: run.marker
    radius: Theme.radius(width / 2)
    color: Theme.urgent
  }
  Pair { id: start; key: "forecastNow"; label: "sada"; value: String(run.forecast.nowText || ""); y: run.marker + Style.space(4) }
  Pair {
    id: out
    key: "forecastOut"; label: "nestaje oko"; value: String(run.forecast.outText || ""); align: Text.AlignHCenter
    ink: run.otok.ink(Theme.urgent)
    y: start.y
    // Under the mark, but never over the other two.
    x: Math.max(start.width + run.gap, Math.min(track.width * run.frac - width / 2, run.width - end.width - run.gap - width))
  }
  Pair { id: end; key: "forecastReset"; label: "obnova"; value: String(run.forecast.resetText || ""); align: Text.AlignRight; y: start.y; x: run.width - width }
}
