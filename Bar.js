// Where the island stands on the bar. Nothing here reads a file or runs anything: Service.qml does that.
.pragma library

var CLOCK = "omarchy.clock", ISLAND = "damir.otok"
var SECTIONS = ["left", "centerBegin", "center", "centerEnd", "right"]  // not "tray": that is the tray's drawer

function id(entry) {
  return String(entry !== null && typeof entry === "object" ? entry.id : entry)
}

// The section the island has to be moved to, right behind the clock, or "" when nothing is to be done: it is there
// already, one of them is not on the bar, the bar is not horizontal or not Omarchy's own, or the layout cannot be read.
function clockMove(text) {
  var config
  try { config = JSON.parse(String(text)) } catch (e) { return "" }
  var bar = config && typeof config === "object" ? config.bar : null
  if (!bar || typeof bar !== "object" || (bar.id !== undefined && bar.id !== "omarchy.bar")) return ""
  if (bar.position !== undefined && bar.position !== "top" && bar.position !== "bottom") return ""
  var layout = bar.layout
  if (!layout || typeof layout !== "object") return ""
  var clock = [], island = []
  SECTIONS.forEach(function(section) {
    if (!Array.isArray(layout[section])) return
    layout[section].forEach(function(entry, index) {
      if (id(entry) === CLOCK) clock.push({ section: section, index: index })
      if (id(entry) === ISLAND) island.push({ section: section, index: index })
    })
  })
  if (clock.length !== 1 || island.length !== 1) return ""
  if (clock[0].section === island[0].section && island[0].index === clock[0].index + 1) return ""
  return clock[0].section
}
