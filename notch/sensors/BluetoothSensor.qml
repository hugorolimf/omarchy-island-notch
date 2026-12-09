import QtQuick
import Quickshell.Bluetooth

// A Bluetooth device connecting (Quickshell.Bluetooth, BlueZ over D-Bus, no
// polling): its name and, when it reports one, its battery, for ~5 s. Entry id
// "bluetooth-<address>". The devices already connected when the shell starts
// are not announced, and a device is not announced again within 2 minutes of
// its last announcement or of dropping off (a flaky link just wobbles).
Item {
  id: root
  property var sensors
  visible: false

  readonly property bool active: sensors !== null && sensors !== undefined && sensors.active
  readonly property int cooldownMs: 120000

  // re-evaluated whenever a device comes, goes or (dis)connects
  readonly property var connectedNow: {
    var out = []
    if (!active) return out
    var ds = Bluetooth.devices ? Bluetooth.devices.values : []
    for (var i = 0; i < ds.length; i++) if (ds[i] && ds[i].connected) out.push(ds[i])
    return out
  }

  property var known: ({})        // address → true, connected at the last look
  property var lastAnnounce: ({})  // address → ms
  property var lastDrop: ({})      // address → ms
  property var pending: []         // devices waiting for their battery to show up
  property bool warm: false        // BlueZ fills the list in pieces at start

  function addr(d) { return String(d.address || "").toLowerCase() }
  function entryId(a) { return "bluetooth-" + a.replace(/[^a-z0-9]/g, "-") }

  function look() {
    if (!active) return
    var now = Date.now()
    var seen = ({})
    for (var i = 0; i < connectedNow.length; i++) {
      var d = connectedNow[i]
      var a = addr(d)
      if (a === "") continue
      seen[a] = true
      if (known[a] || !warm) continue
      var quiet = now - (lastAnnounce[a] || 0) >= cooldownMs && now - (lastDrop[a] || 0) >= cooldownMs
      if (quiet && pending.indexOf(d) < 0) pending = pending.concat([d])
    }
    var drops = Object.assign({}, lastDrop)
    for (var k in known) if (!seen[k]) { drops[k] = now; sensors.drop(entryId(k)) }
    lastDrop = drops
    known = seen
    if (pending.length > 0) announceSoon.restart()
  }

  // headsets register their battery a moment after connecting
  Timer {
    id: announceSoon
    interval: 2000
    onTriggered: {
      var list = root.pending
      root.pending = []
      for (var i = 0; i < list.length; i++) root.announce(list[i])
    }
  }

  function kindIcon(d) {
    var icon = String(d.icon || "").toLowerCase()
    return icon.indexOf("audio-head") === 0 || icon.indexOf("headphone") >= 0 || icon.indexOf("headset") >= 0
      ? "headphones" : "bluetooth"
  }

  function announce(d) {
    if (!active || !d || !d.connected) return
    var a = addr(d)
    var stamps = Object.assign({}, lastAnnounce)
    stamps[a] = Date.now()
    lastAnnounce = stamps
    var bat = d.batteryAvailable ? Math.round(Number(d.battery || 0) * 100) + "%" : ""
    var e = { id: entryId(a), source: "bluetooth", kind: "activity", priority: "info", icon: kindIcon(d),
      title: String(d.name || d.deviceName || sensors.tr("Aparelho Bluetooth")),
      detail: bat !== "" ? sensors.tr("Conectado") + " · " + sensors.tr("bateria") + " " + bat : sensors.tr("Conectado"),
      state: "done", expiresAt: Date.now() + 5000 }
    if (bat !== "") e.mini = bat
    sensors.put(e)
  }

  onConnectedNowChanged: look()

  // the first seconds only learn what is already connected
  Timer {
    id: warmUp
    interval: 6000
    onTriggered: { root.warm = true; root.look() }
  }

  onActiveChanged: {
    warm = false
    known = ({})
    pending = []
    if (active) { look(); warmUp.restart() } else warmUp.stop()
  }
  Component.onCompleted: if (active) { look(); warmUp.restart() }
}
