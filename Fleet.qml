import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons

// Places for Amp threads in the overview (sketch B, Damir, 12.12.2026.): a circle with the thread's own Amp icon
// (13.12.2026.) for each thread that works, with a ring that turns and a pulse, and a dashed circle with a faded
// icon for a place that is free. The words of a thread (its title) come on the mouse; a click opens it.
// Used for the orbs (two places, a bar for how many are taken) and the runner.
Item {
  id: fleet
  required property var otok
  required property var jobs
  property int slots: 0  // places that are always there, free or not
  property string shape: "orb"  // of the threads here, as AmpIcon.qml
  property real size: Style.space(40)
  property bool meter: false  // a thin bar under the circles: how many places are taken
  property bool live: false
  property string freeTip: ""  // what a free place says on the mouse
  property Item bound: null  // what a sign keeps within: the whole column, not only this fleet's share of it
  readonly property bool hot: over.hovered  // the mouse is on one of the places
  readonly property int most: 10
  readonly property int count: Math.max(slots, Math.min(jobs.length, most))
  readonly property color tone: Commons.Color.accent
  width: parent ? parent.width : 0
  implicitHeight: flow.height + (meter ? Style.space(11) : 0)

  HoverHandler { id: over }

  Flow {
    id: flow
    width: parent.width
    spacing: Style.space(10)
    Repeater {
      model: fleet.count
      Item {
        id: place
        required property int index
        readonly property var job: fleet.jobs[index] || null
        width: fleet.size; height: width
        z: mouse.containsMouse ? 10 : 0
        Accessible.name: job ? String(job.topic || job.text || "") : fleet.freeTip
        Beat { id: pulse; beating: !!place.job && fleet.live }
        // The pulse: a soft halo that breathes out while the thread works.
        Rectangle {
          visible: !!place.job
          anchors.centerIn: parent
          width: parent.width + Style.space(8) * pulse.value; height: width; radius: width / 2
          color: Util.alpha(fleet.tone, 0.2 * (1 - pulse.value))
        }
        // The circle the ring turns on.
        Rectangle {
          visible: !!place.job
          anchors.centerIn: parent
          width: parent.width - Style.space(2); height: width; radius: width / 2
          color: "transparent"
          border { width: Style.space(2); color: Util.alpha(fleet.tone, 0.22) }
        }
        Ring { visible: !!place.job; anchors.centerIn: parent; width: (fleet.size - Style.space(2)) / 0.8; kind: "start"; tint: fleet.tone; live: fleet.live && !!place.job }
        Rectangle {
          id: disc
          visible: !!place.job
          anchors.centerIn: parent
          width: parent.width - Style.space(10); height: width; radius: width / 2
          color: Util.alpha(Commons.Color.popups.text, 0.1)
        }
        AmpIcon {
          objectName: "placeIcon"
          anchors.centerIn: parent
          width: disc.width * 0.8
          shape: fleet.shape
          thread: place.job ? place.job.chat || "" : ""
          opacity: place.job ? 1 : 0.3
        }
        // A free place: a circle of dashes.
        Shape {
          visible: !place.job
          anchors.fill: parent
          preferredRendererType: Shape.CurveRenderer
          ShapePath {
            strokeColor: Util.alpha(Commons.Color.popups.text, 0.3); strokeWidth: 1.5; fillColor: "transparent"
            strokeStyle: ShapePath.DashLine; dashPattern: [2.5, 2.5]
            PathAngleArc { centerX: place.width / 2; centerY: place.height / 2; radiusX: place.width / 2 - 2; radiusY: radiusX; startAngle: 0; sweepAngle: 360 }
          }
        }
        Tip {
          id: tip
          open: text !== "" && mouse.containsMouse
          text: place.job ? fleet.otok.brief(place.job.topic || place.job.text, 40) : fleet.freeTip
          y: -height - Style.space(4)
          // Centred on the circle, but within the bound; set when it opens, so it does not move while it fades.
          function fit() {
            var area = fleet.bound || fleet, m = Style.space(6), c = (place.width - width) / 2
            var at = place.mapToItem(area, c, 0).x
            return c + Math.max(m, Math.min(area.width - m - width, at)) - at
          }
          onOpenChanged: if (open) x = fit()
          onWidthChanged: if (open) x = fit()
        }
        MouseArea {
          id: mouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: place.job ? Qt.PointingHandCursor : Qt.ArrowCursor
          onClicked: if (place.job) fleet.otok.openJob(place.job)
        }
      }
    }
  }
  // How many places are taken.
  Rectangle {
    visible: fleet.meter
    y: flow.height + Style.space(8)
    width: parent.width; height: Style.space(3); radius: height / 2
    color: Util.alpha(Commons.Color.popups.text, 0.12)
    Rectangle {
      height: parent.height; radius: parent.radius
      width: fleet.slots > 0 ? parent.width * Math.min(1, fleet.jobs.length / fleet.slots) : 0
      color: fleet.jobs.length >= fleet.slots ? fleet.otok.ink(Commons.Color.warning) : fleet.tone
      Behavior on width { enabled: !Style.reduceMotion; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }
  }
}
