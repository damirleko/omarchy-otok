import QtQuick
import QtTest
import "izvor.js" as Izvor

// tests/izvor.js itself: what it returns for a component, and that a change which finds nothing is not silent.
TestCase {
  name: "Izvor"

  readonly property var files: ({
    "Overview.qml": "Item {\n"
      + "  component Tile: Rectangle { radius: 4; border { width: 1 } }  // one line {\n"
      + "  component Head: Item {\n    Text { text: \"}\" }\n  }\n"
      + "  component Word: Text { text: \"{\" }\n"
      + "  component Last: Plain { font.bold: true }\n"
      + "}\n",
    "Moved.qml": "import QtQuick\n\nItem { id: moved }\n"
  })
  function read(f) { return files[f] || "" }
  function thrown(call) { try { call() } catch (e) { return e.message } return "" }

  function test_a_component_of_one_line_is_that_line_only() {
    compare(Izvor.component(read, "Tile"), "  component Tile: Rectangle { radius: 4; border { width: 1 } }  // one line {\n")
    compare(Izvor.component(read, "Word"), "  component Word: Text { text: \"{\" }\n")
    compare(Izvor.component(read, "Last"), "  component Last: Plain { font.bold: true }\n")
  }
  function test_a_component_of_more_lines_ends_at_its_own_brace() {
    compare(Izvor.component(read, "Head"), "  component Head: Item {\n    Text { text: \"}\" }\n  }\n")
  }
  function test_a_component_moved_to_a_file_of_its_own_is_the_whole_file() {
    compare(Izvor.component(read, "Moved"), files["Moved.qml"])
  }
  function test_a_component_that_is_nowhere_throws() {
    compare(thrown(function() { Izvor.component(read, "Gone") }), "Nema komponente Gone")
  }
  function test_a_change_that_finds_something_is_made() {
    compare(Izvor.strict("a b c", "X.qml").replace("b", "B").replace(/c$/, "C").text, "a B C")
  }
  function test_a_change_that_finds_nothing_throws() {
    compare(thrown(function() { Izvor.strict("a b", "X.qml").replace("a", "A").replace("z", "Z") }),
            "Zamjena nije našla ništa u X.qml: z")
    verify(thrown(function() { Izvor.strict("a", "X.qml").replace(/z/g, "") }).indexOf("X.qml") >= 0)
  }
}
