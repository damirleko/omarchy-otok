// One shape for the buttons of the island (1.88.0): they are all as high as each other, round ones as wide, with the
// same edge and the same room between them. In base units: the caller scales with Style.space.
.pragma library

var SIZE = 28  // the height of a button, and the width of a round one
var INLINE = 20  // one that sits inside a line of text or a field
var GAP = 6  // between buttons side by side
var LINE = 0.16  // how much of the text color the edge has
// The grey circle of the list that is not shown, stronger than a grey Chip so it is seen on both themes.
var GREY = 0.07
var GREY_LINE = 0.28

// A round button with a meaning of its own has its sign, ground and edge in one color (Chip `hue`).
var OWN = "#f0a33a"  // his own words
var OPEN = "#60a5fa"  // opening the chat, Claude or the thread
var WASH = 0.16  // how much of that color the ground has
var WASH_HOVER = 0.28
var EDGE = 0.45
