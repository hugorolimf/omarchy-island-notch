import QtQuick

// Button of a live entry (LIVE.md `actions`): "primary" stands out,
// "danger" is red, "plain" is quiet. Same pill as the notification buttons.
Rectangle {
  id: button
  property var root
  property string label: ""
  property string style: "plain"
  property bool active: true
  signal activated()
  readonly property color tone: style === "danger" ? root.red : style === "primary" ? root.strong : root.hi
  width: buttonText.implicitWidth + root.u(20)
  height: root.u(24)
  radius: height / 2
  opacity: active ? 1 : 0.35
  color: area.containsMouse && active ? Qt.rgba(1, 1, 1, area.pressed ? 0.14 : 0.09)
    : style === "primary" ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
  border.width: style === "plain" ? 0.6 : 1
  border.color: Qt.rgba(tone.r, tone.g, tone.b, style === "plain" ? 0.25 : 0.55)
  Behavior on color { ColorAnimation { duration: button.root.fadeMs } }
  Text {
    id: buttonText
    anchors.centerIn: parent
    text: button.label
    color: button.tone
    font.family: button.root.monoFont
    font.pointSize: button.root.fontPt(9.5)
    font.weight: Font.Medium
    font.letterSpacing: 0.5
    textFormat: Text.PlainText
  }
  MouseArea {
    id: area
    anchors.fill: parent
    anchors.margins: -button.root.u(3)
    hoverEnabled: true
    cursorShape: button.active ? Qt.PointingHandCursor : Qt.ArrowCursor
    onClicked: if (button.active) button.activated()
  }
}
