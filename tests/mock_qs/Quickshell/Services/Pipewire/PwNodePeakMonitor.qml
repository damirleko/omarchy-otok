import QtQuick

// A meter: a test sets `peak`; `enabled` says whether it would measure.
QtObject {
  property var node: null
  property bool enabled: false
  property real peak: 0
}
