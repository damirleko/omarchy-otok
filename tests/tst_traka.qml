import QtQuick
import QtTest
import Quickshell
import "../src"
import "../src/Bar.js" as Bar
import "izvor.js" as Izvor

// Otok 1.61.0: nakon ponovnog uključivanja dodatka pilula se vraća uz sat (Bar.clockMove odlučuje, Service.besideClock izvodi).
Item {
  id: root
  width: 200
  height: 200

  function bar(layout, more) { return JSON.stringify({ version: 1, bar: Object.assign({ layout: layout }, more || {}) }) }
  readonly property var normal: ({ left: ["omarchy.workspaces"], centerBegin: [], center: ["omarchy.clock", { id: "damir.otok" }], centerEnd: ["omarchy.weather"], right: ["omarchy.tray"] })

  function loadRealService() {
    var xhr = new XMLHttpRequest()
    xhr.open("GET", Qt.resolvedUrl("../src/Service.qml"), false)
    xhr.send()
    var src = Izvor.strict(xhr.responseText, "Service.qml").replace("Island { otok: root }", "Item {}").text
    var svc = Qt.createQmlObject(src, root, Qt.resolvedUrl("../src/Service.qml"))
    if (!svc) throw new Error("Service.qml se ne može učitati (QML_XHR_ALLOW_FILE_READ=1)")
    return svc
  }

  TestCase {
    name: "Traka"
    when: windowShown

    function test_01_already_beside_the_clock_nothing_to_do() {
      compare(Bar.clockMove(bar(normal)), "")
      compare(Bar.clockMove(bar({ center: ["omarchy.clock", "damir.otok"] })), "")
    }

    function test_02_behind_the_weather_goes_back_to_the_clock_section() {
      compare(Bar.clockMove(bar({ center: ["omarchy.clock"], centerEnd: ["omarchy.weather", "damir.otok"] })), "center")
      compare(Bar.clockMove(bar({ center: [{ id: "omarchy.clock" }, "omarchy.x", { id: "damir.otok" }] })), "center", "iza nekog drugog u istom dijelu")
      compare(Bar.clockMove(bar({ center: ["damir.otok", "omarchy.clock"] })), "center", "ispred sata")
      compare(Bar.clockMove(bar({ left: ["damir.otok"], centerBegin: ["omarchy.clock"] })), "centerBegin")
      compare(Bar.clockMove(bar({ center: ["omarchy.clock"], right: ["damir.otok"] }, { position: "bottom" })), "center")
    }

    function test_03_what_is_not_on_the_bar_or_not_readable_is_left_alone() {
      compare(Bar.clockMove(bar({ center: ["omarchy.clock"], centerEnd: ["omarchy.weather"] })), "", "otoka nema na traci")
      compare(Bar.clockMove(bar({ center: ["damir.otok"] })), "", "sata nema na traci")
      compare(Bar.clockMove(bar({ center: ["omarchy.clock"], tray: ["damir.otok"] })), "", "ladica trayja nije traka")
      compare(Bar.clockMove(bar({ tray: ["omarchy.clock"], center: ["damir.otok"] })), "")
      compare(Bar.clockMove(bar({ center: ["omarchy.clock", "omarchy.clock", "damir.otok", "x"] })), "", "dva sata: nejasno")
      compare(Bar.clockMove(bar({ center: ["omarchy.clock"], right: ["damir.otok", "damir.otok"] })), "", "dva otoka: nejasno")
      compare(Bar.clockMove(bar("nije raspored")), "")
      compare(Bar.clockMove(JSON.stringify({ version: 1 })), "", "bez trake")
      compare(Bar.clockMove(JSON.stringify({ bar: { layout: null } })), "")
      compare(Bar.clockMove(JSON.stringify({ bar: [] })), "")
      compare(Bar.clockMove("{"), "")
      compare(Bar.clockMove(""), "")
      compare(Bar.clockMove(undefined), "")
      compare(Bar.clockMove("null"), "")
    }

    function test_04_only_a_horizontal_omarchy_bar() {
      var l = { center: ["omarchy.clock"], centerEnd: ["omarchy.weather", "damir.otok"] }
      compare(Bar.clockMove(bar(l, { position: "left" })), "")
      compare(Bar.clockMove(bar(l, { position: "right" })), "")
      compare(Bar.clockMove(bar(l, { position: "top" })), "center")
      compare(Bar.clockMove(bar(l, { position: "bogus" })), "")
      compare(Bar.clockMove(bar(l, { id: "local.neon-bar" })), "")
      compare(Bar.clockMove(bar(l, { id: "omarchy.bar" })), "center")
    }

    function test_05_service_moves_once_per_start_and_only_what_it_should() {
      var svc = loadRealService()
      var away = bar({ center: ["omarchy.clock"], centerEnd: ["omarchy.weather", "damir.otok"] })
      Quickshell.execLog = []
      svc.besideClock(bar(normal))
      compare(Quickshell.execLog.length, 0, "već uz sat: ništa")
      svc.besideClock(away)
      compare(Quickshell.execLog.length, 0, "jednom po pokretanju, i kad je prvo čitanje bilo uredu")
      svc.destroy()

      svc = loadRealService()
      Quickshell.execLog = []
      svc.besideClock("")
      svc.besideClock(away)
      compare(Quickshell.execLog.length, 0, "raspored se nije dao pročitati: ne radi ništa, ni poslije")
      svc.destroy()

      svc = loadRealService()
      Quickshell.execLog = []
      svc.besideClock(away)
      svc.besideClock(away)
      compare(Quickshell.execLog.length, 1, "najviše jednom")
      compare(Quickshell.execLog[0].join(" "), "omarchy-bar move damir.otok --section center --after omarchy.clock")
      svc.destroy()

      svc = loadRealService()
      svc.demo = true
      Quickshell.execLog = []
      svc.besideClock(away)
      compare(Quickshell.execLog.length, 0, "ne u demo načinu")
      svc.destroy()
    }
  }
}
