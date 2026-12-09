import QtQuick
import ".."
import "../Icons.js" as Icons

// One text copied earlier, on the shelf card: its start (two lines at most,
// the first 300 characters), when it was copied and its size; a click puts
// it back on the clipboard.
Item {
  id: row
  property var root
  property var shelf
  property var entry
  width: parent ? parent.width : 0
  height: col.implicitHeight + root.u(14)

  readonly property string text: entry ? String(entry.text) : ""
  readonly property bool isLong: text.length > 300
  readonly property bool copied: entry !== null && entry !== undefined && shelf.copiedId === entry.id

  Rectangle {
    anchors.fill: parent
    radius: row.root.u(10)
    color: Qt.rgba(1, 1, 1, area.pressed ? 0.09 : area.containsMouse ? 0.05 : 0)
    Behavior on color { ColorAnimation { duration: row.root.fadeMs } }
  }

  Column {
    id: col
    x: row.root.u(10)
    y: row.root.u(7)
    width: parent.width - row.root.u(20)
    spacing: row.root.u(3)
    Text {
      width: parent.width
      wrapMode: Text.Wrap
      maximumLineCount: 2
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: (row.isLong ? row.text.slice(0, 300) + "…" : row.text).replace(/\s+/g, " ").trim()
      color: row.root.strong
      font.family: row.root.monoFont
      font.pointSize: row.root.fontPt(10)
    }
    Item {
      width: parent.width
      height: stamp.implicitHeight
      Sub { root: row.root
        id: stamp
        text: row.entry ? row.shelf.ago(row.entry.at) + (row.isLong ? "  ·  " + row.root.tr("%1 caracteres").arg(row.text.length) : "") : ""
      }
      Row {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: row.root.u(5)
        visible: row.copied || area.containsMouse
        StrokeIcon {
          anchors.verticalCenter: parent.verticalCenter
          size: row.root.u(11)
          strokeWidth: 1.3
          color: row.copied ? row.root.green : row.root.muted
          path: row.copied ? Icons.check : Icons.copy
        }
        Sub { root: row.root
          anchors.verticalCenter: parent.verticalCenter
          color: row.copied ? row.root.green : row.root.muted
          text: row.copied ? row.root.tr("COPIADO") : row.root.tr("COPIAR")
        }
      }
    }
  }

  MouseArea {
    id: area
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: row.shelf.copyClip(row.entry)
  }
}
