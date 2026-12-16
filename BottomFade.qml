import QtQuick
import QtQuick.Effects

// For layer.effect: the item fades out at its bottom. The card is glass, so nothing may be painted over its words
// to hide them; they are faded themselves.
MultiEffect {
  id: fx
  property real fade: 0  // how high the part that fades
  property real gone: 0  // below it nothing is drawn
  autoPaddingEnabled: false
  maskEnabled: true
  maskThresholdMin: 0.5
  maskSpreadAtMin: 1
  maskSource: shape
  Item {
    id: shape
    width: fx.width; height: fx.height
    visible: false
    layer.enabled: true
    Rectangle { width: parent.width; height: Math.max(0, parent.height - fx.fade - fx.gone); color: "black" }
    Rectangle {
      y: parent.height - fx.fade - fx.gone
      width: parent.width; height: fx.fade
      gradient: Gradient { GradientStop { position: 0; color: "black" } GradientStop { position: 1; color: "transparent" } }
    }
  }
}
