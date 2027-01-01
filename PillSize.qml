import QtQuick
import qs.Commons

// The one place of the sizes in the small island (1.114.0): they come from the height of the bar, so that the lower bar of
// another theme cuts nothing. Even numbers keep the middle on a whole pixel.
QtObject {
  property real bar: Style.bar.sizeHorizontal
  readonly property int pill: even(Math.min(Style.space(30), bar - Style.space(4)))
  readonly property int sign: even(Math.min(Style.space(22), pill - Style.space(6)))  // an agent's sign or picture
  readonly property real k: pill / Style.space(20)  // how much the other signs grew with the pill
  readonly property int word: Math.max(Style.font.bodySmall, Math.round(sign * 14 / 22))  // "amp", "+2"
  readonly property real stroke: Style.spaceReal(1.8) * k  // the line of the rings: checks that run, the reminder
  function icon(px) { return Math.min(sign, Math.round(Style.space(px) * k)) }
  function even(v) { return 2 * Math.floor(v / 2) }
}
