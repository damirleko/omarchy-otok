// The text of a source file for a test that changes it before it is created. A change that finds nothing to change throws:
// a silent one would leave the test running the real thing.
function strict(text, name) {
  return {
    text: String(text),
    replace: function(from, to) {
      var next = this.text.replace(from, to)
      if (next === this.text) throw new Error("Zamjena nije našla ništa u " + name + ": " + from)
      return strict(next, name)
    }
  }
}
// The text of an inline component of Overview.qml, or of the file of its own it was moved to.
function component(read, name) {
  var src = read("Overview.qml"), from = src.search(new RegExp("^  component " + name + ":", "m"))
  if (from >= 0) return src.slice(from, src.indexOf("\n  }\n", from) + 5)
  var own = read(name + ".qml")
  if (!own) throw new Error("Nema komponente " + name)
  return own
}
