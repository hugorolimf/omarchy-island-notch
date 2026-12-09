import QtQuick
import ".."
import "../ui"
import "../Icons.js" as Icons

// The shelf card (notch/IslandShelf): two tabs, the files dragged onto the
// notch and the last texts copied; or, while files are dragged over the
// notch, the place to drop them. Passive: no keyboard, no click-away grab;
// it folds a moment after the pointer leaves.
Item {
  id: card
  property var root
  readonly property var shelf: root.shelf
  readonly property real pad: root.u(18)
  readonly property bool target: shelf.dropMode
  readonly property var list: shelf.tab === "files" ? shelf.files : shelf.clips
  readonly property real listMax: root.u(46) * 5 + root.u(8)

  implicitWidth: root.u(420)
  implicitHeight: Math.ceil(target ? dropBox.y + dropBox.height + pad : view.y + view.height + root.u(12))

  // ---- the tabs and "clear"
  Row {
    id: tabs
    x: card.pad
    y: card.pad - card.root.u(2)
    spacing: card.root.u(16)
    visible: !card.target
    Repeater {
      model: [{ key: "files", label: "ARQUIVOS", n: card.shelf.files.length },
              { key: "clips", label: "COPIADOS", n: card.shelf.clips.length }]
      delegate: Item {
        id: tab
        required property var modelData
        readonly property bool current: card.shelf.tab === modelData.key
        width: tabText.implicitWidth
        height: card.root.u(22)
        Text {
          id: tabText
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: card.root.tr(tab.modelData.label) + "  " + tab.modelData.n
          color: tab.current ? card.root.strong : tabArea.containsMouse ? card.root.hi : card.root.muted
          font.family: card.root.monoFont
          font.pointSize: card.root.fontPt(9.5)
          font.weight: Font.Medium
          font.letterSpacing: 0.6
        }
        Rectangle {
          anchors.bottom: parent.bottom
          width: parent.width
          height: card.root.px(1.5)
          color: card.root.hi
          visible: tab.current
        }
        MouseArea {
          id: tabArea
          anchors.fill: parent
          anchors.margins: -card.root.u(4)
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: card.shelf.tab = tab.modelData.key
        }
      }
    }
  }
  ActionPill {
    root: card.root
    anchors.right: parent.right
    anchors.rightMargin: card.pad
    anchors.verticalCenter: tabs.verticalCenter
    visible: !card.target && card.list.length > 0
    label: card.root.tr("LIMPAR")
    onActivated: card.shelf.clearTab()
  }

  // ---- the list (no flicking: a drag on a file takes it out of the card)
  Flickable {
    id: view
    x: card.root.u(10)
    y: tabs.y + tabs.height + card.root.u(10)
    width: card.width - card.root.u(20)
    height: card.list.length === 0 ? card.root.u(44) : Math.min(content.implicitHeight, card.listMax)
    visible: !card.target
    clip: true
    interactive: false
    contentWidth: width
    contentHeight: content.implicitHeight
    WheelHandler {
      target: null
      onWheel: function(event) {
        var max = Math.max(0, view.contentHeight - view.height)
        view.contentY = Math.max(0, Math.min(max, view.contentY - event.angleDelta.y / 120 * card.root.u(46)))
      }
    }
    Column {
      id: content
      width: view.width
      Repeater {
        model: card.shelf.tab === "files" ? card.shelf.files : []
        delegate: ShelfFile {
          required property var modelData
          root: card.root
          shelf: card.shelf
          file: modelData
        }
      }
      Repeater {
        model: card.shelf.tab === "clips" ? card.shelf.clips : []
        delegate: ShelfClip {
          required property var modelData
          root: card.root
          shelf: card.shelf
          entry: modelData
        }
      }
    }
  }
  Sub { root: card.root
    visible: !card.target && card.list.length === 0
    x: view.x + card.root.u(8)
    y: view.y + Math.round((view.height - height) / 2)
    text: card.shelf.tab === "files" ? card.root.tr("Arraste arquivos até o notch; ficam aqui por 1 hora")
      : card.root.tr("Nada copiado ainda")
  }
  // tabs switch back to the top of their list
  Connections {
    target: card.shelf
    function onTabChanged() { view.contentY = 0 }
  }

  // ---- the place to drop files (while a drag is over the notch)
  Rectangle {
    id: dropBox
    visible: card.target
    x: card.pad
    y: card.pad
    width: card.width - 2 * card.pad
    height: card.root.u(112)
    radius: card.root.u(14)
    color: Qt.rgba(1, 1, 1, 0.04)
    border.width: 1
    border.color: Qt.rgba(card.root.hi.r, card.root.hi.g, card.root.hi.b, 0.45)
    Column {
      anchors.centerIn: parent
      spacing: card.root.u(6)
      StrokeIcon {
        anchors.horizontalCenter: parent.horizontalCenter
        size: card.root.u(24)
        strokeWidth: 1.3
        color: card.root.strong
        path: Icons.named("tray")
      }
      Label { root: card.root
        anchors.horizontalCenter: parent.horizontalCenter
        text: card.root.tr("Solte aqui")
        font.pointSize: card.root.fontPt(12)
      }
      Sub { root: card.root
        anchors.horizontalCenter: parent.horizontalCenter
        text: card.root.tr("Fica na prateleira por 1 hora · nada é copiado")
      }
    }
  }
}
