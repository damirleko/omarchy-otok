import QtQuick

QtObject {
  property string path: ""
  property bool preload: false
  property bool atomicWrites: false
  property bool printErrors: false
  property bool watchChanges: false
  property string _content: ""
  signal loaded()
  signal loadFailed()
  signal fileChanged()
  function text() { return _content }
  function setText(t) { _content = t }
  property int reloads: 0
  function reload() { reloads++ }
}
