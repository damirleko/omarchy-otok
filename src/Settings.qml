import QtQuick
import Quickshell
import qs.Commons
import qs.Commons as Commons
import "theme"
import "Buttons.js" as B

// The settings of the overview (1.103.0, the gear in its foot): a capsule with the sections on top, under it what the
// chosen section offers. One section so far, the look: a tile for each theme and, under them, one for each look of the
// card the mouse opens (1.125.0); a click changes the island at once. A new section is a line in `sections` and its own
// item beside `look`.
Item {
  id: page
  objectName: "settings"
  required property var otok
  required property real pad

  readonly property var sections: [{ id: "look", glyph: "\u{F03D8}", words: "Izgled" }]
  property string section: "look"

  readonly property var looks: [{ name: "lines", label: "Linije" }, { name: "orbits", label: "Orbite" }, { name: "climb", label: "Uspon" }]
  // As high as the pictures have their full size; the overview grows to it where there is room.
  readonly property real wanted: look.y + look.natural + look.anchors.bottomMargin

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

  // A picture with its name under it; the chosen one has a coloured edge and name.
  component Choice: Item {
    id: choice
    required property string label
    property bool current: false
    property real high: 0
    readonly property bool hovered: choiceMouse.containsMouse
    signal chosen()
    default property alias picture: holder.data
    property string edgeName: ""
    width: grid.each; height: high + grid.words
    Accessible.role: Accessible.RadioButton
    Accessible.name: label
    Accessible.checked: current
    Accessible.onPressAction: chosen()
    Item { id: holder; width: parent.width; height: choice.high }
    Rectangle {
      objectName: choice.edgeName
      width: parent.width; height: choice.high; radius: Theme.radius(Style.space(14))
      color: Theme.fill(choice.hovered && !choice.current ? Theme.fg(0.06) : "transparent")
      border.width: Theme.edgeWidth(choice.current ? Style.space(2.5) : 1, choice.current)
      border.color: Theme.edge(choice.current ? Theme.accent : Theme.stroke(choice.hovered ? 0.4 : 0.18), choice.hovered, choice.current)
    }
    Plain {
      width: parent.width; anchors.bottom: parent.bottom
      horizontalAlignment: Text.AlignHCenter
      font.bold: choice.current
      color: choice.current ? page.otok.ink(Theme.accent) : Commons.Color.popups.text
      text: choice.label
    }
    MouseArea { id: choiceMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: choice.chosen() }
  }

  Item {
    id: look
    visible: page.section === "look"
    anchors { left: parent.left; right: parent.right; top: capsule.bottom; bottom: parent.bottom; leftMargin: page.pad; rightMargin: page.pad; topMargin: Style.space(14); bottomMargin: Style.space(10) }
    // The rows of pictures as the sketches have them (0.6 of the width for a theme, 0.55 for a look), and lower together,
    // in the same proportion, where the overview is low.
    readonly property real themeHigh: Math.round(grid.each * 0.6)
    readonly property real lookHigh: Math.round(grid.each * 0.55)
    readonly property real between: Style.space(12) + Style.space(20) + Style.space(8)  // the line, its words and the gaps
    readonly property real fixed: grid.lines * grid.words + (grid.lines - 1) * grid.rowSpacing + between + grid.words
    readonly property real pictures: grid.lines * themeHigh + lookHigh
    readonly property real natural: fixed + pictures
    readonly property real part: Math.min(1, Math.max(0, height - fixed) / pictures)
    Grid {
      id: grid
      objectName: "themeGrid"
      anchors.horizontalCenter: parent.horizontalCenter
      columns: 3
      columnSpacing: Style.space(16); rowSpacing: Style.space(14)
      readonly property int lines: Math.ceil(Theme.all.length / columns)
      readonly property real words: Style.space(25)
      readonly property real each: (look.width - 2 * columnSpacing) / columns
      readonly property real high: Math.max(Style.space(20), Math.floor(look.themeHigh * look.part))
      Repeater {
        model: Theme.all
        Choice {
          id: tile
          required property var modelData
          objectName: "theme-" + modelData.name
          edgeName: "tileEdge-" + modelData.name
          label: modelData.label
          current: page.otok.themeName === modelData.name
          high: grid.high
          onChosen: page.otok.setTheme(modelData.name)
          ThemeThumb { anchors.fill: parent; theme: tile.modelData.name }
        }
      }
    }
    Hair { id: divider; anchors { left: parent.left; right: parent.right; top: grid.bottom; topMargin: Style.space(12) } }
    Plain {
      id: heading
      objectName: "lookHeading"
      anchors { horizontalCenter: parent.horizontalCenter; top: divider.bottom }
      height: Style.space(20)
      verticalAlignment: Text.AlignVCenter
      font.pixelSize: Style.font.caption
      color: page.otok.dim(0.6)
      text: "Kartica na miš"
    }
    Row {
      anchors { horizontalCenter: parent.horizontalCenter; top: heading.bottom; topMargin: Style.space(8) }
      spacing: grid.columnSpacing
      Repeater {
        model: page.looks
        Choice {
          id: way
          required property var modelData
          objectName: "look-" + modelData.name
          label: modelData.label
          current: page.otok.cardLook === modelData.name
          high: Math.max(Style.space(20), Math.floor(look.lookHigh * look.part))
          onChosen: page.otok.setCardLook(modelData.name)
          LookThumb { anchors.fill: parent; look: way.modelData.name }
          Rectangle {
            objectName: "lookCheck"
            visible: way.current
            anchors { right: parent.right; top: parent.top; margins: Style.space(6) }
            width: Style.space(18); height: width; radius: Theme.radius(width / 2)
            color: Theme.accent
            Glyph { text: "\u{F012C}"; font.pixelSize: Style.space(12); color: page.otok.filledInk }
          }
        }
      }
    }
  }
}
