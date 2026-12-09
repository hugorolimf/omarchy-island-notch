import QtQuick
import ".."
import "../ui"
import "../Icons.js" as Icons

// Live entries (LIVE.md) in the notch: compact (icon, title and detail, a
// thin progress line) and, on hover or a click, expanded with the body, the
// questions and the buttons. A critical sticky one opens expanded by itself.
Item {
  id: livePages
  property var root
  anchors.fill: parent
  readonly property var refs: ({ livePage: livePage, liveCol: liveView })
  readonly property var entry: root.liveShown
  readonly property bool progressed: root.liveHasProgress(entry)

  Page { root: livePages.root
    id: livePage
    key: "live"
    width: Math.min(root.u(320), liveRow.implicitWidth)
    height: root.compactH
    Row {
      id: liveRow
      anchors.verticalCenter: parent.verticalCenter
      anchors.verticalCenterOffset: livePages.progressed ? -root.u(2) : 0
      spacing: root.u(8)
      LiveIcon {
        root: livePages.root
        anchors.verticalCenter: parent.verticalCenter
        entry: livePages.entry
        size: root.u(14)
      }
      Label { root: livePages.root
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, root.u(190))
        elide: Text.ElideRight
        text: livePages.entry ? String(livePages.entry.title || "") : ""
      }
      Sub { root: livePages.root
        anchors.verticalCenter: parent.verticalCenter
        visible: text !== ""
        width: Math.min(implicitWidth, root.u(110))
        elide: Text.ElideRight
        color: livePages.entry && livePages.entry.state === "waiting" ? root.amber : root.muted
        text: livePages.entry ? String(livePages.entry.detail || "") : ""
      }
    }
    LiveProgress {
      root: livePages.root
      visible: livePages.progressed
      x: liveRow.x
      width: liveRow.width
      y: liveRow.y + liveRow.height + root.u(3)
      value: livePages.entry ? livePages.entry.progress : 0
      color: root.liveColor(livePages.entry)
    }
    MouseArea {
      anchors.fill: parent
      anchors.leftMargin: -root.u(16)
      anchors.rightMargin: -root.u(16)
      cursorShape: Qt.PointingHandCursor
      onClicked: root.liveClick(livePages.entry)
    }
  }

  Page { root: livePages.root
    key: "liveX"
    width: root.u(380) - root.u(40)
    height: liveScroll.height + root.u(26)
    // a long one (a big command, several questions) scrolls with the wheel
    LiveScroll {
      id: liveScroll
      root: livePages.root
      y: root.u(13)
      width: parent.width
      maxHeight: root.liveMaxH
      fullHeight: liveView.implicitHeight
      LiveEntryView {
        id: liveView
        root: livePages.root
        width: liveScroll.width
        entry: livePages.entry
      }
    }
    // a click on the empty part pins it open, as on the other pages
    MouseArea {
      anchors.fill: parent
      z: -1
      onClicked: root.livePinned = true
    }
  }
}
