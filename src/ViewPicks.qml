import QtQuick
import qs.Commons

// The views of a capsule in their places beside its icon, whose circle starts at `from`; `prefix` begins their object names.
Repeater {
  id: picks
  property string prefix
  property real from: 0
  property real reveal: 0
  property string current
  property bool open: false
  signal chosen(string name)
  ViewPick {
    required property var modelData
    required property int index
    objectName: picks.prefix + name.charAt(0).toUpperCase() + name.slice(1)
    name: modelData.name
    words: modelData.words
    glyph: modelData.glyph || ""
    current: picks.current === name
    open: picks.open
    x: picks.from + Style.space(26) + Style.space(8 + 28 * index) * picks.reveal
    visible: picks.reveal > 0
    opacity: picks.reveal
    onChosen: picks.chosen(name)
  }
}
