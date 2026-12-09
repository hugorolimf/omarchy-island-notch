import QtQuick

// A live entry that is taller than the room it gets scrolls with the wheel
// (or a drag). Up to `maxHeight` it is just its content; past it, a quiet
// fade at the edge that still has more says there is more to read.
Flickable {
  id: scroll
  property var root
  property real maxHeight: 400
  // the content's own height (the item inside sets it)
  property real fullHeight: 0
  readonly property bool overflows: fullHeight > maxHeight + 1

  height: Math.min(fullHeight, maxHeight)
  contentWidth: width
  contentHeight: fullHeight
  clip: overflows
  interactive: overflows
  boundsBehavior: Flickable.StopAtBounds
  flickableDirection: Flickable.VerticalFlick
  // a new entry starts at its top
  onFullHeightChanged: if (!overflows) contentY = 0

  // fades over the edge with more beyond it; static, they only follow the scroll
  Rectangle {
    parent: scroll
    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
    height: scroll.root.u(22)
    visible: scroll.overflows && scroll.contentY + scroll.height < scroll.contentHeight - 1
    gradient: Gradient {
      GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0) }
      GradientStop { position: 1; color: scroll.root.plate }
    }
  }
  Rectangle {
    parent: scroll
    anchors { left: parent.left; right: parent.right; top: parent.top }
    height: scroll.root.u(16)
    visible: scroll.overflows && scroll.contentY > 1
    gradient: Gradient {
      GradientStop { position: 0; color: scroll.root.plate }
      GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0) }
    }
  }
}
