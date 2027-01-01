import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import "theme"
import "LinearInk.js" as LI

// Linear's own signs (Otok 1.80.0), drawn by their shape so the list of tasks needs no words: the logo ("logo"), the importance of a task
// ("prio": 1 urgent, 2 high, 3 medium, 4 low, 0 none) and its state ("state": "started" is a half-filled green circle, "completed" a filled one with a tick (1.82.0),
// "backlog" a dashed one, any other a plain one).
// The shapes are those of the sketch (a 16 x 16 field, the logo 100 x 100), scaled to `size`.
Item {
  id: sign
  property string kind: "state"
  property int level: 0  // prio: 0 to 4
  property string stateType: ""  // state: Linear's type of the state
  property string stateColor: ""  // state: Linear's own color of the state, for the head of a column of the board (1.84.0); "" keeps the island's
  property color tone: Commons.Color.popups.text  // logo: its color
  property real size: Style.space(16)
  property real reveal: 1  // prio: 0 to 1, the bars grow one after the other as it goes (the card of a new task)
  property real glow: 0  // prio, urgent: 0 to 1, a ring that spreads and fades once
  readonly property bool urgent: kind === "prio" && level === 1
  readonly property int bars: ({ 2: 3, 3: 2, 4: 1 })[level] || 0
  readonly property color urgentColor: Theme.linear.urgent
  readonly property color startedColor: stateColor !== "" ? stateColor : Theme.linear.started
  width: size
  height: size
  Accessible.ignored: true

  Rectangle {  // the ring of an urgent task: lit once as the card comes
    objectName: "urgentGlow"
    visible: sign.urgent && sign.glow > 0 && sign.glow < 1
    anchors.centerIn: parent
    width: sign.size * (1 + sign.glow * 0.9); height: width; radius: Theme.radius(width * 0.3)
    color: sign.urgentColor
    opacity: 0.55 * (1 - sign.glow)
  }
  Shape {  // the logo, an urgent task, the state: all of one 16 x 16 (the logo 100 x 100) field
    visible: sign.kind !== "prio" || sign.urgent
    width: sign.kind === "logo" ? 100 : 16
    height: width
    scale: sign.size / width
    transformOrigin: Item.TopLeft
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
      objectName: "logoPath"
      fillColor: sign.kind === "logo" ? sign.tone : "transparent"
      strokeColor: "transparent"
      fillRule: ShapePath.WindingFill
      PathSvg { path: sign.kind === "logo" ? "M1.2 61.5c-.2-1 .9-1.6 1.6-.9l36.6 36.6c.7.7.1 1.8-.9 1.6C20 94.500 5.500 80 1.200 61.500zM0 46.900c0 .3.1.5.3.7l52.100 52.100c.2.2.4.3.7.3 2.400-.1 4.700-.500 7-.900.8-.2 1-1.100.5-1.600L2.600 39.400c-.6-.6-1.500-.3-1.600.5-.5 2.200-.8 4.600-1 7zM4.200 29.700c-.2.4-.1.8.2 1.100l64.800 64.800c.3.3.7.4 1.100.2 1.800-.8 3.500-1.700 5.200-2.700.5-.3.6-1.100.2-1.500L8.400 24.300c-.5-.5-1.200-.4-1.500.2-1 1.700-1.900 3.400-2.700 5.200zM12.700 18.100c-.4-.4-.4-1 0-1.400C21.800 6.500 35.200 0 50.100 0 77.600 0 100 22.400 100 49.900c0 14.900-6.500 28.300-16.700 37.500-.4.400-1 .3-1.400 0z" : "" }
    }
    ShapePath {
      objectName: "urgentPath"
      fillColor: sign.urgent ? sign.urgentColor : "transparent"
      strokeColor: "transparent"
      PathSvg { path: sign.urgent ? "M3 1h10a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H3a2 2 0 0 1-2-2V3a2 2 0 0 1 2-2z" : "" }
    }
    ShapePath {
      fillColor: sign.urgent ? Theme.linear.urgentMark : "transparent"
      strokeColor: "transparent"
      PathSvg { path: sign.urgent ? "M7 4h2l-.25 5h-1.5zM7 10.5h2v2H7z" : "" }
    }
    ShapePath {  // the state: a ring, and a wedge in it while the work is under way
      objectName: "statePath"
      fillColor: "transparent"
      strokeColor: sign.kind !== "state" ? "transparent" : sign.stateType === "started" ? sign.startedColor : sign.stateColor !== "" ? sign.stateColor : Theme.stroke(0.9)
      strokeWidth: 1.7
      strokeStyle: sign.stateType === "backlog" ? ShapePath.DashLine : ShapePath.SolidLine
      dashPattern: [1.1, 1.5]
      PathSvg { path: sign.kind === "state" ? "M8 2a6 6 0 1 1 0 12a6 6 0 1 1 0-12z" : "" }
    }
    ShapePath {  // done: a filled circle with a tick
      fillColor: sign.kind === "state" && sign.stateType === "completed" ? LI.ink.done : "transparent"
      strokeColor: "transparent"
      PathSvg { path: sign.kind === "state" && sign.stateType === "completed" ? "M8 1.5a6.5 6.5 0 1 1 0 13a6.5 6.5 0 1 1 0-13z" : "" }
    }
    ShapePath {
      fillColor: "transparent"
      strokeColor: sign.kind === "state" && sign.stateType === "completed" ? "#FFFFFF" : "transparent"
      strokeWidth: 1.5
      capStyle: ShapePath.RoundCap
      joinStyle: ShapePath.RoundJoin
      PathSvg { path: sign.kind === "state" && sign.stateType === "completed" ? "M5.2 8.2l2 2l3.6-4" : "" }
    }
    ShapePath {
      fillColor: sign.kind === "state" && sign.stateType === "started" ? sign.startedColor : "transparent"
      strokeColor: "transparent"
      PathSvg { path: sign.kind === "state" && sign.stateType === "started" ? "M8 8V4.5A3.5 3.5 0 1 1 4.5 8z" : "" }
    }
  }
  Repeater {  // the bars of the other importances (none: three dim ones)
    model: sign.kind === "prio" && !sign.urgent ? 3 : 0
    Rectangle {
      required property int index
      readonly property real k: sign.size / 16
      x: (1.5 + index * 5) * k
      width: 3 * k
      height: (6 + index * 3) * k * Math.max(0, Math.min(1, sign.reveal * 3 - index))
      y: (8 - index * 3) * k + (6 + index * 3) * k * (1 - Math.max(0, Math.min(1, sign.reveal * 3 - index)))
      radius: k
      color: Commons.Color.popups.text
      opacity: index < sign.bars ? 1 : 0.3
    }
  }
}
