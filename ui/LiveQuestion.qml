import QtQuick
import ".."
import "../Icons.js" as Icons

// One question of a live entry (LIVE.md `question`): its text, the options
// to pick (one, or several when `multi`) and, with `allowOther`, a field for
// another answer. Enter in the field sends.
Column {
  id: q
  property var root
  property var question: ({})
  property var picked: []
  property string other: ""
  signal toggled(string optionId)
  signal otherEdited(string text)
  signal submit()
  readonly property bool multi: question.multi === true
  readonly property var options: root.liveList(question.options)
  spacing: root.u(5)

  Text {
    width: q.width
    visible: text !== ""
    text: String(q.question.text || "")
    wrapMode: Text.Wrap
    maximumLineCount: 4
    elide: Text.ElideRight
    color: q.root.strong
    font.family: q.root.sansFont
    font.pixelSize: q.root.fontPx(13)
    font.weight: Font.DemiBold
    textFormat: Text.PlainText
  }
  Sub { root: q.root; text: q.root.tr(q.multi ? "Escolha uma ou mais" : "Escolha uma") }

  Repeater {
    model: q.options
    delegate: Rectangle {
      id: option
      required property var modelData
      readonly property string optionId: String(modelData.id !== undefined ? modelData.id : modelData.label)
      readonly property bool chosen: q.picked.indexOf(optionId) >= 0
      width: q.width
      height: optionText.implicitHeight + q.root.u(12)
      radius: q.root.u(8)
      color: Qt.rgba(1, 1, 1, chosen ? 0.09 : optionArea.containsMouse ? 0.05 : 0)
      border.width: chosen ? 1 : 0.6
      border.color: Qt.rgba(q.root.hi.r, q.root.hi.g, q.root.hi.b, chosen ? 0.7 : 0.2)
      Behavior on color { ColorAnimation { duration: q.root.fadeMs } }
      // a round mark picks one, a square one picks several
      Rectangle {
        id: mark
        x: q.root.u(10)
        y: q.root.u(6) + (q.root.u(15) - height) / 2
        width: q.root.u(12)
        height: width
        radius: q.multi ? q.root.u(3) : width / 2
        color: "transparent"
        border.width: 1
        border.color: option.chosen ? q.root.strong : q.root.muted
        StrokeIcon {
          anchors.centerIn: parent
          visible: option.chosen
          size: parent.width
          strokeWidth: 1.4
          color: q.root.strong
          path: Icons.check
        }
      }
      Column {
        id: optionText
        x: mark.x + mark.width + q.root.u(9)
        y: q.root.u(6)
        width: option.width - x - q.root.u(10)
        spacing: 1
        Label {
          root: q.root
          width: parent.width
          wrapMode: Text.Wrap
          text: String(option.modelData.label || option.optionId)
        }
        Sub {
          root: q.root
          width: parent.width
          visible: text !== ""
          wrapMode: Text.Wrap
          maximumLineCount: 3
          elide: Text.ElideRight
          text: String(option.modelData.description || "")
        }
      }
      MouseArea {
        id: optionArea
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: q.toggled(option.optionId)
      }
    }
  }

  // another answer, typed
  Rectangle {
    visible: q.question.allowOther === true
    width: q.width
    height: otherInput.implicitHeight + q.root.u(12)
    radius: q.root.u(8)
    color: Qt.rgba(1, 1, 1, otherInput.activeFocus ? 0.07 : 0.03)
    border.width: otherInput.activeFocus ? 1 : 0.6
    border.color: Qt.rgba(q.root.hi.r, q.root.hi.g, q.root.hi.b, otherInput.activeFocus ? 0.6 : 0.2)
    TextInput {
      id: otherInput
      x: q.root.u(10)
      width: parent.width - q.root.u(20)
      anchors.verticalCenter: parent.verticalCenter
      text: q.other
      color: q.root.strong
      selectionColor: Qt.rgba(1, 1, 1, 0.25)
      font.family: q.root.sansFont
      font.pixelSize: q.root.fontPx(12.5)
      clip: true
      onTextEdited: q.otherEdited(text)
      Keys.onReturnPressed: q.submit()
      Keys.onEnterPressed: q.submit()
      Keys.onEscapePressed: q.root.keyCatcher.forceActiveFocus()
    }
    Text {
      x: otherInput.x
      anchors.verticalCenter: parent.verticalCenter
      visible: otherInput.text === "" && !otherInput.activeFocus
      text: q.root.tr("Outra resposta…")
      color: q.root.muted
      font: otherInput.font
      textFormat: Text.PlainText
    }
    MouseArea {
      anchors.fill: parent
      cursorShape: Qt.IBeamCursor
      visible: !otherInput.activeFocus
      onClicked: otherInput.forceActiveFocus()
    }
  }
}
