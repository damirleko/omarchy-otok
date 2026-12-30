import QtQuick
import Qt.labs.folderlistmodel
import Quickshell.Io
import "Notes.js" as N

// Whether the headset's microphone is muted (1.110.0): LHub keeps it in <run>/lhub/mikrofon.json, '{"muted":bool}'.
// The file and not its notification: for a headset that is switched off LHub only writes false. No file, or anything
// else in it, is a microphone that is on.
Item {
  id: watch
  property string run: ""  // $XDG_RUNTIME_DIR
  property bool muted: false

  FileView {
    id: file
    objectName: "micFile"
    path: watch.run + "/lhub/mikrofon.json"
    preload: true
    watchChanges: true  // also a file that is renamed over it, as LHub writes it
    printErrors: false
    onFileChanged: reload()
    onLoaded: { var mic = N.mic(text()); watch.muted = !!mic && mic.muted }
    onLoadFailed: watch.muted = false
  }
  // Without its folder the file cannot be watched; this sees the folder come, and reading again starts the watch.
  FolderListModel {
    folder: "file://" + watch.run
    showFiles: false
    onCountChanged: file.reload()
  }
}
