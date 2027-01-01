import QtQuick

// The words of `of` at the width they have with nothing else shown, not drawn: whether they are cut says whether the bubble has them whole.
Plain {
  required property Text of
  visible: false
  width: of.width
  font: of.font
  wrapMode: of.wrapMode
  maximumLineCount: of.maximumLineCount
  text: of.text
}
