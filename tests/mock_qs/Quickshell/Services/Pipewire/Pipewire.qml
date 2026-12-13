pragma Singleton
import QtQuick

QtObject {
  readonly property QtObject nodes: QtObject { property var values: [] }
  readonly property QtObject linkGroups: QtObject { property var values: [] }
}
