import QtQuick
import ".."
import "../Icons.js" as Icons

// What sits beside the main page of a compact view: the first small slot at
// the notch's left edge, the second at its right edge, and the badges (kind
// "badge") at the far right. With only badges they sit in the middle.
Item {
  id: side
  property var root
  anchors.fill: parent
  readonly property var refs: ({ liveSlotL: slotL, liveSlotR: slotR, liveBadgeRow: badgeRow })
  readonly property bool slotsOn: root.liveSideOn
  readonly property bool badgesOn: root.liveSideOn || root.view === "badges"

  Item {
    anchors.fill: parent
    opacity: side.slotsOn ? 1 : 0
    enabled: side.slotsOn
    Behavior on opacity {
      SequentialAnimation {
        PauseAnimation { duration: side.slotsOn ? 150 : 0 }
        NumberAnimation { duration: side.slotsOn ? 300 : 150 }
      }
    }
    LiveSlot {
      id: slotL
      root: side.root
      item: side.root.liveSlots.length > 0 ? side.root.liveSlots[0] : null
      x: side.root.u(14)
      anchors.verticalCenter: parent.verticalCenter
    }
    LiveSlot {
      id: slotR
      root: side.root
      item: side.root.liveSlots.length > 1 ? side.root.liveSlots[1] : null
      x: (side.root.liveBadges.length > 0 ? badgeRow.x - side.root.u(10) : parent.width - side.root.u(14)) - width
      anchors.verticalCenter: parent.verticalCenter
    }
  }

  Row {
    id: badgeRow
    x: side.root.view === "badges" ? (parent.width - implicitWidth) / 2 : parent.width - side.root.u(14) - implicitWidth
    anchors.verticalCenter: parent.verticalCenter
    spacing: side.root.u(7)
    opacity: side.badgesOn ? 1 : 0
    enabled: side.badgesOn
    Behavior on opacity { NumberAnimation { duration: side.badgesOn ? 300 : 150 } }
    Repeater {
      model: side.root.liveBadges
      // A badge is its icon, and its short figure when it has one (the shelf's count).
      delegate: Row {
        id: badge
        required property var modelData
        readonly property color tint: modelData.color ? side.root.liveColor(modelData) : side.root.hi
        spacing: side.root.u(3)
        LiveIcon {
          anchors.verticalCenter: parent.verticalCenter
          root: side.root
          entry: badge.modelData
          size: side.root.u(12)
          color: badge.tint
        }
        Text {
          visible: text !== ""
          anchors.verticalCenter: parent.verticalCenter
          text: String(badge.modelData.mini || "")
          color: badge.tint
          font.family: side.root.monoFont
          font.pixelSize: side.root.fontPx(10)
        }
        HoverHandler { onHoveredChanged: side.root.liveSlotHover = hovered }
        MouseArea {
          anchors.fill: parent
          anchors.margins: -side.root.u(4)
          enabled: side.root.liveList(badge.modelData.open).length > 0
          cursorShape: Qt.PointingHandCursor
          onClicked: side.root.liveClick(badge.modelData)
        }
      }
    }
  }
}
