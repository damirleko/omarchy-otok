import QtQuick
import qs.Commons
import qs.Commons as Commons

// A command or a path to allow, as it is: Plain text, wrapped anywhere, never shortened. Service.qml measures it
// with one of these as wide as the card's narrowest, so what it says fits is the same as what is drawn.
Text {
  textFormat: Text.PlainText
  font.family: Style.font.family
  font.pixelSize: Style.font.bodySmall
  color: Commons.Color.popups.text
  wrapMode: Text.WrapAnywhere
}
