import QtQuick
import ".."
import "../Icons.js" as Icons

// One of the two small slots beside the notch's main page: one figure for
// what waits in the queue (the cover for music, the step for Claude, the
// time for a recording or a reminder, `mini` for an entry). Still: it only
// changes when its value does. A click brings it to the front.
Item {
  id: slot
  property var root
  property var item: null
  readonly property string key: item ? String(item.key) : ""
  readonly property var entry: item && item.entry ? item.entry : null
  readonly property string figure: key === "claude" ? root.claudeFigure
    : key === "screen" ? root.screenElapsed
    : key === "reminder" ? root.reminderLeft
    : entry ? root.liveFigure(entry) : ""
  implicitWidth: item ? row.implicitWidth : 0
  implicitHeight: root.u(22)
  width: implicitWidth
  height: implicitHeight
  opacity: item ? 1 : 0
  Behavior on opacity { NumberAnimation { duration: slot.root.fadeMs } }

  Row {
    id: row
    anchors.verticalCenter: parent.verticalCenter
    spacing: slot.root.u(5)
    Cover {
      root: slot.root
      visible: slot.key === "media"
      anchors.verticalCenter: parent.verticalCenter
      size: slot.root.u(18)
      rounding: slot.root.u(5)
      opacity: slot.root.playing ? 1 : 0.7
    }
    ClaudeLogo {
      visible: slot.key === "claude" && slot.root.claudeState !== "done"
      anchors.verticalCenter: parent.verticalCenter
      size: slot.root.u(13)
    }
    StrokeIcon {
      visible: slot.key === "claude" && slot.root.claudeState === "done"
      anchors.verticalCenter: parent.verticalCenter
      size: slot.root.u(13)
      strokeWidth: 1.5
      color: slot.root.green
      path: Icons.check
    }
    Rectangle {
      visible: slot.key === "screen"
      anchors.verticalCenter: parent.verticalCenter
      width: slot.root.u(6)
      height: width
      radius: width / 2
      color: slot.root.red
    }
    StrokeIcon {
      visible: slot.key === "reminder"
      anchors.verticalCenter: parent.verticalCenter
      size: slot.root.u(13)
      color: slot.root.amber
      path: Icons.alarm
    }
    LiveIcon {
      visible: slot.entry !== null
      anchors.verticalCenter: parent.verticalCenter
      root: slot.root
      entry: slot.entry
      size: slot.root.u(13)
    }
    Sub {
      root: slot.root
      visible: text !== ""
      anchors.verticalCenter: parent.verticalCenter
      text: slot.figure
      color: slot.key === "claude" && slot.root.claudeState === "waiting" ? slot.root.amber : slot.root.hi
      font.features: ({ "tnum": 1 })
    }
  }

  HoverHandler { onHoveredChanged: slot.root.liveSlotHover = hovered }
  MouseArea {
    anchors.fill: parent
    anchors.margins: -slot.root.u(5)
    enabled: slot.item !== null
    cursorShape: Qt.PointingHandCursor
    onClicked: slot.root.livePromote(slot.key)
  }
}
