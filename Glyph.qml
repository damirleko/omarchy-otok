import QtQuick
import QtQuick.Shapes

// A sign of the font whose drawn shape, not its letter cell, has its middle on (midX, midY): an icon is wider than its
// cell and would lean to the right.
Plain {
  id: glyph
  property bool centered: true  // false: at the left, only the height in the middle of the parent
  property real midX: parent.width / 2
  property real midY: parent.height / 2
  x: centered ? midX - (big.tightBoundingRect.x + big.tightBoundingRect.width / 2) / 8 : 0
  y: centered ? midY - baselineOffset - big.tightBoundingRect.y / 8 - outline.boundingRect.height / 2 : (parent.height - height) / 2
  elide: Text.ElideNone
  // Measured eight times as large, as TextMetrics rounds to whole pixels.
  TextMetrics { id: big; font.family: glyph.font.family; font.pixelSize: glyph.font.pixelSize * 8; text: glyph.text }
  // Its height for a sign that floats over the baseline (a check, a chevron): TextMetrics counts down to the baseline.
  Shape {
    id: outline
    visible: false
    ShapePath { strokeWidth: 0; PathText { font: glyph.font; text: glyph.text } }
  }
}
