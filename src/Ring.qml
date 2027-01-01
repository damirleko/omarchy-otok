import QtQuick
import QtQuick.Shapes
import qs.Commons

// The mark at the end of a row: a turning ring, a check that draws itself, or a glyph.
Item {
  id: ring
  property string kind: "start"
  property color tint: "white"
  property bool live: false
  property int wait: 120  // before the check draws itself
  property bool cross: false  // an "error" is a cross, not an exclamation mark (the result of tests on the activity card)
  width: Style.space(18); height: width

  Shape {
    id: arc
    anchors.fill: parent
    visible: ring.kind === "start"
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: ring.tint; strokeWidth: Style.space(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
      PathAngleArc { centerX: ring.width / 2; centerY: ring.height / 2; radiusX: ring.width * 0.4; radiusY: radiusX; startAngle: -90; sweepAngle: 270 }
    }
    RotationAnimation on rotation {
      running: ring.live && arc.visible && !Style.reduceMotion
      from: 0; to: 360; duration: 1000; loops: Animation.Infinite
    }
  }

  Shape {
    id: check
    anchors.fill: parent
    visible: ring.kind === "done"
    preferredRendererType: Shape.CurveRenderer
    property real drawn: 1
    // The short stroke is the first third of the way, the long one the rest.
    readonly property real a: Math.min(1, drawn * 3)
    readonly property real b: Math.max(0, (drawn - 1 / 3) * 1.5)
    ShapePath {
      strokeColor: ring.tint; strokeWidth: Style.space(2); fillColor: "transparent"
      capStyle: ShapePath.RoundCap; joinStyle: ShapePath.RoundJoin
      startX: check.width * 0.2; startY: check.height * 0.52
      PathLine { x: check.width * (0.2 + 0.2 * check.a); y: check.height * (0.52 + 0.19 * check.a) }
      PathLine { x: check.width * (0.2 + 0.2 * check.a + 0.4 * check.b); y: check.height * (0.52 + 0.19 * check.a - 0.4 * check.b) }
    }
    SequentialAnimation {
      running: ring.live && check.visible && !Style.reduceMotion
      PropertyAction { target: check; property: "drawn"; value: 0 }
      PauseAnimation { duration: ring.wait }
      NumberAnimation { target: check; property: "drawn"; to: 1; duration: Style.duration(220); easing.type: Easing.OutCubic }
    }
  }

  Shape {
    objectName: "ringCross"
    anchors.fill: parent
    visible: ring.kind === "error" && ring.cross
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      strokeColor: ring.tint; strokeWidth: Style.space(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
      startX: ring.width * 0.3; startY: ring.height * 0.3
      PathLine { x: ring.width * 0.7; y: ring.height * 0.7 }
    }
    ShapePath {
      strokeColor: ring.tint; strokeWidth: Style.space(2); fillColor: "transparent"; capStyle: ShapePath.RoundCap
      startX: ring.width * 0.7; startY: ring.height * 0.3
      PathLine { x: ring.width * 0.3; y: ring.height * 0.7 }
    }
  }

  Plain {
    anchors.centerIn: parent
    visible: ring.kind === "need" || (ring.kind === "error" && !ring.cross)
    elide: Text.ElideNone
    font.pixelSize: Style.font.title
    color: ring.tint
    text: ring.kind === "error" ? "\u{F05D6}" : "\u{F0365}"
  }
}
