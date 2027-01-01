import QtQuick
import qs.Commons
import qs.Commons as Commons

Text {
  textFormat: Text.PlainText
  font.family: Style.font.family
  color: Commons.Color.popups.text
  elide: Text.ElideRight
  maximumLineCount: 1
}
