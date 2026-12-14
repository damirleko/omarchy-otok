import QtQuick

// A server that never takes org.freedesktop.Notifications: the tests hand Notes.qml their notifications by hand.
QtObject {
  property bool keepOnReload: true
  property bool imageSupported: false
  property bool actionsSupported: false
  property bool bodyMarkupSupported: false
  property bool bodyHyperlinksSupported: false
  property bool persistenceSupported: false
  signal notification(var notification)
}
