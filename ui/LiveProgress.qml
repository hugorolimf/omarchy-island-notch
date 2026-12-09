import QtQuick

// Thin progress line of a live entry: 0..1 fills it, -1 (indeterminate)
// shows it whole and dim. It only moves when the value changes.
Item {
  id: bar
  property var root
  property var value: 0
  readonly property bool unknown: typeof value === "number" && value < 0
  readonly property real level: typeof value === "number" ? Math.max(0, Math.min(1, value)) : 0
  property color color: root.hi
  implicitHeight: Math.max(2, root.u(2.5))
  Rectangle {
    anchors.fill: parent
    radius: height / 2
    color: Qt.rgba(1, 1, 1, 0.12)
  }
  Rectangle {
    width: bar.unknown ? parent.width : Math.max(parent.height, parent.width * bar.level)
    height: parent.height
    radius: height / 2
    color: bar.color
    opacity: bar.unknown ? 0.3 : bar.level > 0 ? 1 : 0
    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.Bezier; easing.bezierCurve: bar.root.ease } }
  }
}
