import QtQuick
import ".."
import "../Icons.js" as Icons

// A live entry's icon (LIVE.md `icon`): a name from Icons.js, drawn as a
// stroke; "claude" is Claude's own filled mark. Coloured only for state.
Item {
  id: liveIcon
  property var root
  property var entry: null
  property string name: entry ? String(entry.icon || "") : ""
  property real size: root.u(14)
  property color color: root.liveColor(entry)
  implicitWidth: size
  implicitHeight: size
  ClaudeLogo {
    anchors.centerIn: parent
    visible: liveIcon.name === "claude"
    size: liveIcon.size
  }
  StrokeIcon {
    anchors.centerIn: parent
    visible: liveIcon.name !== "claude"
    size: liveIcon.size
    strokeWidth: 1.4
    color: liveIcon.color
    path: Icons.named(liveIcon.name)
  }
}
