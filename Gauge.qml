import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons

// How much of a limit is used, as a ring; empty for checks that still run.
Shape {
  id: gauge
  property real pct: 0
  property color tint: "white"
  property real line: Style.space(2)
  width: Style.space(18); height: width
  preferredRendererType: Shape.CurveRenderer
  ShapePath {
    strokeColor: Util.alpha(Commons.Color.popups.text, 0.16); strokeWidth: gauge.line; fillColor: "transparent"
    PathAngleArc { centerX: gauge.width / 2; centerY: gauge.height / 2; radiusX: gauge.width * 0.4; radiusY: radiusX; startAngle: -90; sweepAngle: 360 }
  }
  ShapePath {
    strokeColor: gauge.pct > 0 ? gauge.tint : "transparent"; strokeWidth: gauge.line; fillColor: "transparent"
    PathAngleArc { centerX: gauge.width / 2; centerY: gauge.height / 2; radiusX: gauge.width * 0.4; radiusY: radiusX; startAngle: -90; sweepAngle: 3.6 * gauge.pct }
  }
}
