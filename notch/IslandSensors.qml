import QtQuick
import "sensors"

// Island Notch: system sensors that hand live entries to the notch (LIVE.md):
// microphone, camera and screen in use, the laptop battery, a Bluetooth
// device connecting and the internet dropping. Everything runs on the leader
// only and publishes only when something changes; the producers never draw.
Item {
  id: root
  property var island
  visible: false

  readonly property bool active: island !== null && island !== undefined && island.isLeader === true

  // last entry sent per id (without `created`), so an unchanged one is not sent again
  property var sent: ({})

  function tr(text) { return island && island.tr ? island.tr(text) : text }

  // Entries with an expiry are always sent: the notch drops them on its own,
  // so an identical one later is a new event, not a repeat. `fresh` (implied
  // by an expiry) marks a new event under an old id: what the user dismissed
  // before must not hide it now.
  function put(entry, fresh) {
    if (!active || !island || typeof island.liveSet !== "function") return
    var e = Object.assign({}, entry)
    var prev = sent[e.id]
    var key = JSON.stringify(Object.assign({}, e, { created: 0 }))
    var event = fresh === true || e.expiresAt !== undefined
    if (prev && prev.key === key && !event) return
    e.created = e.created || (prev && !event ? prev.created : Date.now())
    var next = Object.assign({}, sent)
    next[e.id] = { key: key, created: e.created }
    sent = next
    if (event && typeof island.liveDrop === "function") island.liveDrop(e.id)
    island.liveSet(e)
  }

  function drop(id) {
    if (sent[id] === undefined) return
    var next = Object.assign({}, sent)
    delete next[id]
    sent = next
    if (island && typeof island.liveDrop === "function") island.liveDrop(id)
  }

  function dropAll() {
    for (var id in sent) if (island && typeof island.liveDrop === "function") island.liveDrop(id)
    sent = ({})
  }

  onActiveChanged: if (!active) dropAll()
  Component.onDestruction: dropAll()

  PrivacySensor { sensors: root }
  BatterySensor { sensors: root }
  BluetoothSensor { sensors: root }
  NetworkSensor { sensors: root }
}
