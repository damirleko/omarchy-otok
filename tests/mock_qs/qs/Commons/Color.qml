pragma Singleton
import QtQuick

QtObject {
  property color foreground: "#F1F1EC"
  property color background: "#08090A"
  property color accent: "#61D6FF"
  property color urgent: "#E46E6E"
  property color warning: "#E2C275"
  property color muted: "#606468"

  readonly property QtObject popups: QtObject {
    property color background: "#0F1215"
    property color text: "#F1F1EC"
    property color border: "#272B2F"
  }
}
