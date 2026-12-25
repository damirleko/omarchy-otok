.pragma library

// Linear's own colors (1.80.0), in one place: the overview, the cards of its tasks and comments, the trail and the capsule take them from here.
// lilac: the logo and the signs of the overview; card: the lighter lilac of a card (the badge, the line along the edge, the sign by the clock);
// urgent: the orange of an urgent task (urgentMark: its exclamation mark); started: the green of a state under way; onLilac: the dark mark on a lilac ground (the round button that opens a task in Linear); done: the blue of a finished state (1.82.0); high, medium: the edge of a small card of a task (1.92.0).
var ink = { lilac: "#8C95F0", card: "#A3AAFF", urgent: "#FF7A45", started: "#4CB782", urgentMark: "#14171D", onLilac: "#101214", done: "#5E6AD2", high: "#FF9A4D", medium: "#E8C468" }
// The importance of a task in words (0 none, 1 urgent to 4 low): LinearCard.qml, Overview.qml and TrailTip.qml.
function prioWord(p) { return ["Bez važnosti", "Hitno", "Visoka važnost", "Srednja važnost", "Niska važnost"][Math.max(0, Math.min(4, p || 0))] }
