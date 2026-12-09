import QtQuick
import Quickshell
import ".."
import "../Icons.js" as Icons

// One file on the shelf: its picture (or a page with the extension), the
// name and the folder, and three buttons (open, show in the folder, take
// off). Dragged anywhere, it leaves as a real file drag (text/uri-list) for
// another window: a copy, the file itself never moves.
Item {
  id: row
  property var root
  property var shelf
  property var file
  width: parent ? parent.width : 0
  height: root.u(46)

  readonly property string openPath: "M13.5 5h5.5v5.5M19 5l-8 8M17 13.5V18a1 1 0 0 1-1 1H6a1 1 0 0 1-1-1V8a1 1 0 0 1 1-1h4.5"
  readonly property string folderPath: "M3.5 7.5A1.5 1.5 0 0 1 5 6h4l2 2h8a1.5 1.5 0 0 1 1.5 1.5v8A1.5 1.5 0 0 1 19 19H5a1.5 1.5 0 0 1-1.5-1.5z"
  readonly property string pagePath: "M7 3.5h7l4.5 4.5v11.5a1 1 0 0 1-1 1H7a1 1 0 0 1-1-1V4.5a1 1 0 0 1 1-1zM14 3.5V8h4.5"
  readonly property string home: String(Quickshell.env("HOME") || "")
  readonly property string where: file && home !== "" && file.dir.indexOf(home) === 0 ? "~" + file.dir.slice(home.length) : (file ? file.dir : "")

  Rectangle {
    anchors.fill: parent
    radius: row.root.u(10)
    color: Qt.rgba(1, 1, 1, hover.hovered || dragger.active ? 0.05 : 0)
    Behavior on color { ColorAnimation { duration: row.root.fadeMs } }
  }
  HoverHandler { id: hover; cursorShape: Qt.OpenHandCursor }

  Item {
    id: thumb
    x: row.root.u(6)
    anchors.verticalCenter: parent.verticalCenter
    width: row.root.u(34)
    height: row.root.u(34)
    Rectangle {
      anchors.fill: parent
      radius: row.root.u(7)
      color: Qt.rgba(1, 1, 1, 0.03)
      border.width: 0.6
      border.color: Qt.rgba(1, 1, 1, 0.14)
    }
    Image {
      id: pic
      anchors.fill: parent
      anchors.margins: 1
      visible: status === Image.Ready
      source: row.file && row.file.image ? row.file.url : ""
      sourceSize: Qt.size(row.root.u(68), row.root.u(68))
      fillMode: Image.PreserveAspectCrop
      asynchronous: true
      cache: false
      clip: true
    }
    StrokeIcon {
      visible: !pic.visible
      anchors.horizontalCenter: parent.horizontalCenter
      y: row.root.u(4)
      size: row.root.u(17)
      strokeWidth: 1.25
      color: row.root.hi
      path: row.pagePath
    }
    Text {
      visible: !pic.visible
      anchors.horizontalCenter: parent.horizontalCenter
      y: row.root.u(22)
      width: parent.width - 2
      horizontalAlignment: Text.AlignHCenter
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: row.file ? row.file.ext.toUpperCase().slice(0, 5) : ""
      color: row.root.muted
      font.family: row.root.monoFont
      font.pointSize: row.root.fontPt(7.5)
      font.weight: Font.Medium
    }
  }

  Column {
    anchors.left: thumb.right
    anchors.leftMargin: row.root.u(10)
    anchors.right: buttons.left
    anchors.rightMargin: row.root.u(8)
    anchors.verticalCenter: parent.verticalCenter
    spacing: row.root.u(2)
    Label { root: row.root
      width: parent.width
      elide: Text.ElideMiddle
      text: row.file ? row.file.name : ""
    }
    Sub { root: row.root
      width: parent.width
      elide: Text.ElideLeft
      text: row.where + (row.file ? "  ·  " + row.shelf.ago(row.file.at) : "")
    }
  }

  Row {
    id: buttons
    anchors.right: parent.right
    anchors.rightMargin: row.root.u(2)
    anchors.verticalCenter: parent.verticalCenter
    spacing: 0
    IconButton { root: row.root; path: row.openPath; onActivated: row.shelf.openFile(row.file) }
    IconButton { root: row.root; path: row.folderPath; onActivated: row.shelf.reveal(row.file) }
    IconButton { root: row.root; path: Icons.close; iconSize: row.root.u(12); onActivated: row.shelf.remove(row.file.id) }
  }

  // ---- out to another window. The card stays (passive, no grab); the
  // drop areas of the notch ignore this drag while it lasts.
  Drag.dragType: Drag.Automatic
  Drag.supportedActions: Qt.CopyAction
  Drag.mimeData: row.file ? ({ "text/uri-list": row.file.url + "\r\n", "text/plain": row.file.path }) : ({})
  Drag.onDragFinished: function(dropAction) {
    row.shelf.dragOutEnd()
    Qt.callLater(function() {
      if (row.Drag.active) row.Drag.active = false
      // the release went to the other window: let the handler start over
      dragger.enabled = false
      dragger.enabled = true
    })
  }
  // between the press and the picture being ready
  property bool waiting: false
  DragHandler {
    id: dragger
    target: null
    onActiveChanged: {
      if (active && row.file && !row.Drag.active && !row.waiting) row.startDrag()
      else if (!active && row.waiting) { row.waiting = false; row.shelf.dragOutEnd() }
    }
  }
  function startDrag() {
    row.shelf.dragOutBegin()
    row.waiting = true
    // the picture follows the pointer
    var started = thumb.grabToImage(function(result) {
      if (!row.waiting) return
      row.waiting = false
      row.Drag.imageSource = result.url
      row.Drag.active = true
    })
    if (!started) { row.waiting = false; row.Drag.active = true }
  }
}
