import QtQuick
import Quickshell.Io

// Apps holding a camera open straight through V4L2 (Chrome, Zoom, Electron
// apps), which PipeWire never sees. inotify on /dev/video* says when a device
// is opened or closed; only then are the open handles in /proc looked up.
// PipeWire's own processes are left out: their use comes from the link groups.
Item {
  id: root
  property bool active: false
  visible: false

  // app names, sorted, empty when no camera is open
  property var names: []

  readonly property var ignored: ["pipewire", "pipewire-pulse", "wireplumber", "v4l_id", "udevadm"]
  readonly property var pretty: ({ "chrome": "Chrome", "chromium": "Chromium", "firefox": "Firefox",
    "zoom": "Zoom", "obs": "OBS", "teams": "Teams", "slack": "Slack", "discord": "Discord" })

  function label(comm) {
    var c = String(comm).trim()
    if (c === "") return ""
    var p = pretty[c.toLowerCase()]
    return p !== undefined ? p : c.charAt(0).toUpperCase() + c.slice(1)
  }

  // a camera plugged or removed: watch the new list of devices
  Process {
    id: devWatch
    command: ["setpriv", "--pdeathsig", "TERM", "inotifywait", "-m", "-q",
      "-e", "create,delete", "--format", "%f", "--include", "video[0-9]+$", "/dev"]
    running: root.active
    stdout: SplitParser { onRead: function(line) { camWatch.running = false; camKick.restart() } }
    onExited: if (root.active) devRetry.restart()
  }

  Timer {
    id: devRetry
    interval: 15000
    onTriggered: devWatch.running = root.active
  }

  Process {
    id: camWatch
    command: ["setpriv", "--pdeathsig", "TERM", "sh", "-c",
      "set -- /dev/video*; [ -e \"$1\" ] || exec sleep infinity; "
      + "exec inotifywait -m -q -e open,close --format %w \"$@\""]
    running: root.active
    stdout: SplitParser { onRead: function(line) { scanSoon.restart() } }
    onRunningChanged: if (running) scanSoon.restart()
    onExited: if (root.active) camRetry.restart()
  }

  Timer {
    id: camKick
    interval: 800
    onTriggered: camWatch.running = root.active
  }

  Timer {
    id: camRetry
    interval: 15000
    onTriggered: camWatch.running = root.active
  }

  // apps probe the camera with quick open/close pairs: look once it is quiet
  Timer {
    id: scanSoon
    interval: 600
    onTriggered: { if (scan.running) scanAgain = true; else scan.running = true }
  }
  property bool scanAgain: false

  Process {
    id: scan
    command: ["sh", "-c", "for p in $(find /proc/[0-9]*/fd -maxdepth 1 -lname '/dev/video*' 2>/dev/null"
      + " | cut -d/ -f3 | sort -u); do cat /proc/$p/comm 2>/dev/null; done"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        var out = []
        var lines = String(text).split("\n")
        for (var i = 0; i < lines.length; i++) {
          var comm = lines[i].trim()
          if (comm === "" || root.ignored.indexOf(comm.toLowerCase()) >= 0) continue
          var name = root.label(comm)
          if (out.indexOf(name) < 0) out.push(name)
        }
        out.sort()
        if (JSON.stringify(out) !== JSON.stringify(root.names)) root.names = out
      }
    }
    onExited: if (root.scanAgain) { root.scanAgain = false; scanSoon.restart() }
  }

  // the retries assign `running`, which drops its binding: follow `active` here
  onActiveChanged: {
    devWatch.running = active
    camWatch.running = active
    if (!active) names = []
  }
}
