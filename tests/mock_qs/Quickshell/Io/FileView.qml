import QtQuick

QtObject {
  property string path: ""
  property bool preload: false
  property bool atomicWrites: false
  property bool printErrors: false
  property string _content: ""
  signal loaded()
  signal loadFailed()
  function text() { return _content }
  function setText(t) { _content = t }
}
