import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Buttons.js" as B

// The settings of the overview (1.103.0, the gear in its foot): a capsule with the sections on top, under it what the
// chosen section offers. One section so far, the look: a tile for each theme, a click changes the island at once. A new
// section is a line in `sections` and its own item beside `look`.
Item {
  id: page
  objectName: "settings"
  required property var otok
  required property real pad

  readonly property var sections: [{ id: "look", glyph: "\u{F03D8}", words: "Izgled" }]
  property string section: "look"

  Rectangle {
    id: capsule
    objectName: "sectionCapsule"
    anchors.horizontalCenter: parent.horizontalCenter
    y: Style.space(14)
    width: sectionRow.width + Style.space(12); height: Style.space(B.SIZE + 10); radius: Theme.radius(height / 2)
    color: Theme.fill(Theme.fg(0.07))  // no line: the chosen section has one, and two would be a box in a box
    border.width: 0
    Row {
      id: sectionRow
      anchors.centerIn: parent
      spacing: Style.space(B.GAP)
      Repeater {
        model: page.sections
        Rectangle {
          id: tab
          required property var modelData
          readonly property bool current: page.section === modelData.id
          objectName: "section" + modelData.words.replace("Izgled", "Look")
          width: Style.space(72); height: Style.space(B.SIZE); radius: Theme.radius(height / 2)
          color: Theme.fill(current ? Util.alpha(Theme.accent, 0.22) : Theme.fg(tabMouse.containsMouse ? 0.12 : 0))
          border.width: Theme.edgeWidth(0, current)
          border.color: Theme.edge("transparent", tabMouse.containsMouse, current)
          Accessible.role: Accessible.PageTab
          Accessible.name: modelData.words
          Glyph { text: tab.modelData.glyph; font.pixelSize: Style.space(16); color: tab.current ? page.otok.ink(Theme.accent) : page.otok.dim(0.65) }
          MouseArea { id: tabMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.section = tab.modelData.id }
          Tip { open: tabMouse.containsMouse; anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: Style.space(4) } text: tab.modelData.words }
        }
      }
    }
  }

  Item {
    id: look
    visible: page.section === "look"
    anchors { left: parent.left; right: parent.right; top: capsule.bottom; bottom: parent.bottom; leftMargin: page.pad; rightMargin: page.pad; topMargin: Style.space(14); bottomMargin: Style.space(10) }
    Grid {
      id: grid
      objectName: "themeGrid"
      anchors.horizontalCenter: parent.horizontalCenter
      columns: 3
      columnSpacing: Style.space(16); rowSpacing: Style.space(14)
      readonly property int lines: Math.ceil(Theme.all.length / columns)
      readonly property real words: Style.space(25)
      readonly property real each: (look.width - 2 * columnSpacing) / columns
      // As high as the sketch has them (0.6 of the width), lower where the overview is low.
      readonly property real high: Math.max(Style.space(40), Math.min(Math.round(each * 0.6), (look.height - (lines - 1) * rowSpacing) / lines - words))
      Repeater {
        model: Theme.all
        Item {
          id: tile
          required property var modelData
          readonly property bool current: page.otok.themeName === modelData.name
          objectName: "theme-" + modelData.name
          width: grid.each; height: grid.high + grid.words
          Accessible.role: Accessible.RadioButton
          Accessible.name: modelData.label
          Accessible.checked: current
          Accessible.onPressAction: page.otok.setTheme(modelData.name)
          ThemeThumb { width: parent.width; height: grid.high; theme: tile.modelData.name }
          Rectangle {
            objectName: "tileEdge-" + tile.modelData.name
            width: parent.width; height: grid.high; radius: Theme.radius(Style.space(14))
            color: Theme.fill(tileMouse.containsMouse && !tile.current ? Theme.fg(0.06) : "transparent")
            border.width: Theme.edgeWidth(tile.current ? Style.space(2.5) : 1, tile.current)
            border.color: Theme.edge(tile.current ? Theme.accent : Theme.stroke(tileMouse.containsMouse ? 0.4 : 0.18), tileMouse.containsMouse, tile.current)
          }
          Plain {
            width: parent.width; anchors.bottom: parent.bottom
            horizontalAlignment: Text.AlignHCenter
            font.bold: tile.current
            color: tile.current ? page.otok.ink(Theme.accent) : Commons.Color.popups.text
            text: tile.modelData.label
          }
          MouseArea { id: tileMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: page.otok.setTheme(tile.modelData.name) }
        }
      }
    }
  }
}
