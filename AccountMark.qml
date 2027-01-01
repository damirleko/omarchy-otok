import QtQuick
import QtQuick.Shapes
import qs.Commons

// The sign of an account on a limit card (1.80.1), drawn here, with no picture and no network: Claude's asterisk, Gemini's four-pointed
// star and Google's "G" in its four colors. `kind` is "claude", "gemini" or "google" (Limits.js accountMark).
Item {
  id: mark
  property var of: null  // the accountMark of a card; with none the sign is not shown
  property bool muted: false
  property string kind: of ? of.kind : ""
  property color tone: of ? of.color : "#D97757"
  visible: !!of
  opacity: muted ? 0.55 : 1
  readonly property real unit: width / 16
  implicitWidth: Style.space(16); implicitHeight: Style.space(16)
  width: implicitWidth; height: implicitHeight

  Plain {
    anchors.centerIn: parent
    visible: mark.kind === "claude"
    elide: Text.ElideNone
    font.pixelSize: mark.width
    font.bold: true
    color: mark.tone
    text: "\u273B"
  }
  Shape {
    anchors.fill: parent
    visible: mark.kind === "gemini"
    layer.enabled: visible; layer.samples: 4
    ShapePath {
      fillColor: mark.tone; strokeColor: "transparent"
      startX: 8 * mark.unit; startY: 0
      PathQuad { x: 16 * mark.unit; y: 8 * mark.unit; controlX: 8 * mark.unit; controlY: 8 * mark.unit }
      PathQuad { x: 8 * mark.unit; y: 16 * mark.unit; controlX: 8 * mark.unit; controlY: 8 * mark.unit }
      PathQuad { x: 0; y: 8 * mark.unit; controlX: 8 * mark.unit; controlY: 8 * mark.unit }
      PathQuad { x: 8 * mark.unit; y: 0; controlX: 8 * mark.unit; controlY: 8 * mark.unit }
    }
  }
  Shape {
    id: g
    anchors.fill: parent
    visible: mark.kind === "google"
    layer.enabled: visible; layer.samples: 4
    // Angles run clockwise from the right; the opening between 315 and 360 degrees is where the bar of the "G" comes in.
    component Arc: ShapePath {
      property color ink
      property real from
      property real sweep
      fillColor: "transparent"; strokeColor: ink; strokeWidth: 2.6 * mark.unit; capStyle: ShapePath.FlatCap
      PathAngleArc { centerX: 8 * mark.unit; centerY: 8 * mark.unit; radiusX: 6.4 * mark.unit; radiusY: 6.4 * mark.unit; startAngle: from; sweepAngle: sweep }
    }
    Arc { ink: "#EA4335"; from: 205; sweep: 110 }
    Arc { ink: "#FBBC05"; from: 130; sweep: 75 }
    Arc { ink: "#34A853"; from: 45; sweep: 85 }
    Arc { ink: "#4285F4"; from: 0; sweep: 45 }
    ShapePath {
      fillColor: "#4285F4"; strokeColor: "transparent"
      startX: 8 * mark.unit; startY: 6.7 * mark.unit
      PathLine { x: 14.4 * mark.unit; y: 6.7 * mark.unit }
      PathLine { x: 14.4 * mark.unit; y: 9.3 * mark.unit }
      PathLine { x: 8 * mark.unit; y: 9.3 * mark.unit }
    }
  }
}
