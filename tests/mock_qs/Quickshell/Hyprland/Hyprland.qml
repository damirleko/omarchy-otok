pragma Singleton
import QtQuick

QtObject {
  property var focusedMonitor: ({ name: "DP-1", activeWorkspace: null })
  property var activeToplevel: null
  property var toplevels: ({ values: [] })
  signal rawEvent(var event)
  function refreshToplevels() {}
  function monitorFor(screen) { return focusedMonitor }
}
