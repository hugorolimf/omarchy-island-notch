import QtQuick
import ".."
import "../ui"
import "../Icons.js" as Icons

// Compact views beside a hardware notch (MacBook, notch rows shown): the
// camera cutout sits in the middle of the island, so each compact view puts
// one mark on its left and one on its right, and the island stays as tall as
// the cutout. Hovering or a new notification grows it below the cutout with
// the regular pages.
Item {
  id: wings
  property var root
  anchors.fill: parent

  readonly property real side: root.wingW
  readonly property real pad: root.u(10)

  component Wing: Item {
    id: wing
    property string key: ""
    readonly property bool active: root.wings && root.view === key
    default property alias wingContent: holder.data
    property alias leftMark: leftSlot.data
    property alias rightMark: rightSlot.data
    anchors.fill: parent
    opacity: active ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity {
      SequentialAnimation {
        PauseAnimation { duration: wing.active ? 120 : 0 }
        NumberAnimation { duration: wing.active ? 240 : 120; easing.type: Easing.OutCubic }
      }
    }
    Item {
      id: leftSlot
      x: wings.pad
      width: wings.side - wings.pad
      height: parent.height
    }
    Item {
      id: rightSlot
      x: parent.width - wings.side
      width: wings.side - wings.pad
      height: parent.height
    }
    Item { id: holder; anchors.fill: parent }
  }

  // Music: the cover on the left, the equalizer on the right.
  Wing {
    key: "media"
    leftMark: Cover {
      root: wings.root
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      size: root.u(22)
      rounding: root.u(6)
      opacity: root.playing ? 1 : 0.7
    }
    rightMark: EqBars {
      root: wings.root
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      span: root.u(14)
    }
  }

  // Screen recording: a pulsing red dot, and the elapsed time.
  Wing {
    key: "screen"
    leftMark: PulseDot {
      anchors.left: parent.left
      anchors.leftMargin: root.u(4)
      anchors.verticalCenter: parent.verticalCenter
      size: root.u(7)
      color: root.red
      running: root.view === "screen"
    }
    rightMark: Sub {
      root: wings.root
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: root.screenElapsed
      font.features: ({ "tnum": 1 })
    }
  }

  // Claude Code: its mark, and how many other sessions are going.
  Wing {
    key: "claude"
    leftMark: ClaudeMark {
      root: wings.root
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
    }
    rightMark: Rectangle {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: root.u(7)
      height: width
      radius: width / 2
      color: root.claudeState === "waiting" ? root.amber : root.claudeState === "done" ? root.green || root.blue : root.blue
    }
  }

  // Reminder: the alarm, and the time left.
  Wing {
    key: "reminder"
    leftMark: StrokeIcon {
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      size: root.u(15)
      color: root.amber
      path: Icons.alarm
    }
    rightMark: Sub {
      root: wings.root
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: root.reminderLeft
      font.features: ({ "tnum": 1 })
    }
  }

  // Dictation: a blue dot, and the microphone level.
  Wing {
    key: "dictation"
    leftMark: Rectangle {
      anchors.left: parent.left
      anchors.leftMargin: root.u(4)
      anchors.verticalCenter: parent.verticalCenter
      width: root.u(7)
      height: width
      radius: width / 2
      color: root.blue
    }
    rightMark: LiveBars {
      root: wings.root
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      count: 7
      span: root.u(16)
    }
  }

  // Transcribing: a travelling wave on both sides.
  Wing {
    key: "transcribing"
    leftMark: Waves {
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      mode: "travel"
      count: 7
      barWidth: 1.5
      spacing: 1.5
      maxHeight: root.u(14)
      color: root.blue
      running: root.view === "transcribing"
    }
    rightMark: Waves {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      mode: "travel"
      count: 7
      barWidth: 1.5
      spacing: 1.5
      maxHeight: root.u(14)
      color: root.blue
      running: root.view === "transcribing"
    }
  }

  // Volume, brightness: the indicator's icon, and the level.
  Wing {
    key: "hud"
    leftMark: StrokeIcon {
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      size: root.u(16)
      strokeWidth: 1.4
      color: root.hudMuted ? root.muted : root.strong
      path: root.hudPaths.join(" ")
    }
    rightMark: Text {
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      text: Math.round(Math.max(0, root.hudValue) * 100)
      color: root.hudMuted ? root.muted : root.hi
      font.family: root.monoFont
      font.pointSize: root.fontPt(10.5)
      font.features: ({ "tnum": 1 })
      textFormat: Text.PlainText
    }
  }

  // A notification after its card: the app's icon, and a dot (or +N when
  // more are waiting) until it goes. Hover or click opens it again.
  Wing {
    key: "iphoneMini"
    leftMark: Item {
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
      width: root.u(18)
      height: width
      Image {
        id: wingNotifIcon
        anchors.fill: parent
        source: root.cardIcon
        visible: status === Image.Ready
        cache: false
        asynchronous: true
        smooth: true
        mipmap: true
        sourceSize.width: 64
        sourceSize.height: 64
      }
      ClaudeLogo {
        anchors.centerIn: parent
        visible: root.cardClaude
        size: parent.width
      }
      StrokeIcon {
        anchors.fill: parent
        visible: !root.cardClaude && wingNotifIcon.status !== Image.Ready
        size: parent.width
        color: root.hi
        path: root.cardGlyph
      }
    }
    rightMark: Item {
      anchors.fill: parent
      Rectangle {
        anchors.right: parent.right
        anchors.rightMargin: root.u(4)
        anchors.verticalCenter: parent.verticalCenter
        visible: root.notifExtra <= 0
        width: root.u(7)
        height: width
        radius: width / 2
        color: root.shownNotif && root.shownNotif.urgent ? root.red : root.blue
      }
      Sub {
        root: wings.root
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        visible: root.notifExtra > 0
        text: "+" + root.notifExtra
      }
    }
  }

  // Clicks and the wheel do what the regular compact pages do.
  MouseArea {
    anchors.fill: parent
    enabled: root.wings
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    onClicked: function(mouse) {
      var v = root.view
      if (v === "media") {
        if (mouse.button === Qt.MiddleButton) root.mediaNext()
        else root.mediaPinned = true
      } else if (v === "iphoneMini" || v === "notif") root.pinNotification()
      else if (v === "claude") root.focusClaude()
      else if (v === "reminder") root.run("omarchy-reminder show")
    }
    onWheel: function(wheel) {
      if (root.view === "media") root.mediaWheel(wheel.angleDelta.y)
      else wheel.accepted = false
    }
  }
}
