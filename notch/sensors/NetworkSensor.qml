import QtQuick
import Quickshell.Io

// The internet dropping and coming back. `nmcli monitor` prints a line on
// every NetworkManager change; after a quiet moment NetworkManager is asked
// for its connectivity (`nmcli networking connectivity check`, which only
// re-runs its own check). Drops shorter than 5 s are ignored. While it is
// down, it is asked again every 10 s, since NetworkManager re-checks slowly.
// Read only: this never touches a connection or switches networks.
// Entry id "network": "Sem internet" (live, while it lasts), then
// "Internet de volta" (info, 4 s).
Item {
  id: root
  property var sensors
  visible: false

  readonly property bool active: sensors !== null && sensors !== undefined && sensors.active

  property bool down: false       // the "Sem internet" entry is up
  property bool confirming: false // the next answer decides a drop

  Process {
    id: monitor
    command: ["setpriv", "--pdeathsig", "TERM", "nmcli", "monitor"]
    running: root.active
    stdout: SplitParser { onRead: function(line) { settle.restart() } }
    onRunningChanged: if (running) settle.restart()
    onExited: if (root.active) monitorRetry.restart()
  }

  Timer {
    id: monitorRetry
    interval: 15000
    onTriggered: monitor.running = root.active
  }

  // a change comes as a burst of lines (device, connection, state)
  Timer {
    id: settle
    interval: 1500
    onTriggered: root.ask()
  }

  property bool askAgain: false
  function ask() {
    if (!active) return
    if (probe.running) { askAgain = true; return }
    probe.running = true
  }

  // full / limited / portal / none / unknown; without permission for a fresh
  // check, the last known state
  Process {
    id: probe
    command: ["sh", "-c", "nmcli -t networking connectivity check 2>/dev/null || nmcli -t networking connectivity"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.answer(String(text).trim())
    }
    onExited: if (root.askAgain) { root.askAgain = false; Qt.callLater(root.ask) }
  }

  function answer(state) {
    if (!active) return
    var online = state === "full"
    var offline = state === "none" || state === "limited" || state === "portal"
    if (online) {
      confirm.stop()
      confirming = false
      if (down) {
        down = false
        sensors.put({ id: "network", source: "network", kind: "activity", priority: "info", icon: "wifi",
          title: sensors.tr("Internet de volta"), detail: "", color: "green", state: "done",
          expiresAt: Date.now() + 4000 })
      }
    } else if (offline && !down) {
      if (confirming) {
        confirming = false
        down = true
        sensors.put({ id: "network", source: "network", kind: "activity", priority: "live", icon: "wifi-off",
          title: sensors.tr("Sem internet"), detail: sensors.tr("Reconectando…"), color: "red", state: "running" }, true)
      } else if (!confirm.running) {
        confirm.restart()
      }
    } else if (!offline) {
      confirming = false  // "unknown": decides nothing
    }
  }

  // still offline 5 s later: it is a real drop
  Timer {
    id: confirm
    interval: 5000
    onTriggered: { root.confirming = true; root.ask() }
  }

  Timer {
    interval: 10000
    repeat: true
    running: root.active && root.down
    onTriggered: root.ask()
  }

  onActiveChanged: {
    monitor.running = active
    if (!active) { down = false; confirming = false; confirm.stop() }
  }
}
