// Focus mode: while it is on, the notch shows only urgent notifications and
// the ones waiting on you (sticky: Claude asking, a question); the rest is
// kept here quietly (the notification server already filed it in history)
// and comes back as one card, with the count and a short list, when focus
// ends. Not Omarchy's Do Not Disturb, which the server applies before the
// notch and which keeps working as it was.
//
// On by its key (IPC `focus`), and on its own while the screen is recorded;
// the end of a recording only turns it off if the recording turned it on.
// While on, a badge rides the notch's edge (LIVE.md, source "focus").
//
// One per notch instance; the leader's is the one in use.

import QtQuick

Item {
  id: gate
  visible: false

  property var island: null
  property var digest: null

  property bool active: false
  // turned on by a screen recording (and not by hand since)
  property bool automatic: false
  // notch payloads kept while on, oldest first
  property var held: []

  readonly property bool leading: island !== null && island.isLeader

  function setOn(value, byRecording) {
    value = !!value
    if (value === active) {
      // taken over by hand: it stays on after the recording
      if (value && !byRecording) automatic = false
      return active
    }
    active = value
    automatic = value && !!byRecording
    if (value) {
      if (digest) digest.handOver()
      showBadge()
    } else {
      dropBadge()
      flush()
    }
    return active
  }

  function toggle() { return setOn(!active, false) }

  // true: show it now; false: kept for when focus ends.
  function pass(p) {
    if (!active || p.urgent || p.sticky) return true
    hold(p)
    return false
  }

  function hold(p) {
    var list = held
    // the same notification updated (a new text, progress) keeps one place
    if (p.uid !== "") list = list.filter(function(x) { return x.uid !== p.uid })
    held = list.concat([p])
    showBadge()
  }

  // A notification its sender took back (`retract`) is not brought back.
  function forget(uid) {
    var before = held.length
    held = held.filter(function(x) { return x.uid !== String(uid) })
    if (held.length !== before) showBadge()
  }

  // Everything kept, together: one as itself, more as one card.
  function flush() {
    var list = held
    held = []
    if (list.length === 0 || !island) return
    if (list.length === 1 || !digest) {
      for (var i = 0; i < list.length; i++) island.routeNotification(list[i])
      return
    }
    digest.deliverBatch(list)
  }

  function showBadge() {
    if (!active || !island || typeof island.liveSet !== "function") return
    try {
      island.liveSet({
        id: "focus", source: "focus", kind: "badge", icon: "moon", priority: "info",
        title: island.tr("Foco"),
        detail: held.length > 0 ? island.tr("%1 guardados").replace("%1", String(held.length)) : ""
      })
    } catch (e) { console.warn("island focus: liveSet failed:", e) }
  }

  function dropBadge() {
    if (!island || typeof island.liveDrop !== "function") return
    try { island.liveDrop("focus") } catch (e) { console.warn("island focus: liveDrop failed:", e) }
  }

  // Screen recording turns it on, and off again only if it was the one that
  // turned it on.
  Connections {
    target: gate.island
    function onScreenRecordingChanged() {
      if (!gate.leading) return
      if (gate.island.screenRecording) {
        if (!gate.active) gate.setOn(true, true)
      } else if (gate.active && gate.automatic) {
        gate.setOn(false, true)
      }
    }
  }
}
