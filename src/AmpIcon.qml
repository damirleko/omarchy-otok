import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import "AmpIcon.js" as Amp

// The icon Amp shows beside a thread (AmpIcon.js): a ball for a thread in an Orb, a cube for one on
// a Runner, in the thread's own tilt and colour. Without a thread it takes the theme's text colour.
Item {
  id: icon
  property string thread: ""
  property string shape: "orb"  // or "cube"
  property real yaw: 0  // radians from rest
  readonly property bool lightTheme: { var c = Commons.Color.background; return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.5 }
  readonly property color color: thread ? Amp.colour(thread, lightTheme) : Commons.Color.popups.text
  readonly property var lines: visible ? Amp.lines(thread, shape, yaw) : []
  width: Style.space(20); height: width

  Item {
    width: 24; height: 24  // Amp's own box
    transformOrigin: Item.TopLeft
    scale: icon.width / 24
    Repeater {
      model: icon.lines.length
      Shape {
        required property int index
        readonly property var line: icon.lines[index] || null
        opacity: line ? line.opacity : 0
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
          strokeColor: icon.color; strokeWidth: 1.2; fillColor: "transparent"
          capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
          PathSvg { path: line ? line.path : "" }
        }
      }
    }
  }
}
