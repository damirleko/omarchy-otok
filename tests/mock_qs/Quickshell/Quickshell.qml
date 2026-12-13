pragma Singleton
import QtQuick

QtObject {
  property var screens: []
  property var execLog: []
  function env(name) { return name === "HOME" ? "/tmp" : name === "XDG_RUNTIME_DIR" ? "/tmp" : "" }
  function iconPath(name, fallback) { return "" }
  function execDetached(argv) { execLog = execLog.concat([argv]) }
}
