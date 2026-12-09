// Summaries: when three or more notifications of one app arrive within ten
// minutes and none was opened, the notch stops showing them one by one and
// shows a single card marked RESUMO, a sentence or two by Claude Haiku over
// the short list of what came; the originals are a click away (the pinned
// card lists them, its main button opens the history, where they all are).
// It also writes the card for a focus batch (FocusGate.flush).
//
// Never summarized: urgent or sticky notifications, codes and passwords
// (DigestLogic.looksSecret, the same codes the notch offers to copy), and
// Claude Code's and the assistant's own. With no answer from the Haiku the
// card shows only the count and the list.
//
// One per notch instance; the leader's is the one in use.

import QtQuick

import "DigestLogic.js" as DigestLogic

Item {
  id: digest
  visible: false

  property var island: null
  property var focusGate: null

  // app key -> { app, key, items: [{ uid, at, p, solo, done }], due, busy }
  property var groups: ({})

  readonly property var inboxOpen: ["omarchy-shell", "-q", "io.github.hugorolimf.inbox", "toggle"]

  HaikuSummary {
    id: haiku
    portuguese: digest.island ? digest.island.portuguese : true
  }

  function fmt(text, n) { return island.tr(text).replace("%1", String(n)) }

  // true: show it now; false: it goes into the app's summary.
  function pass(p) {
    if (!DigestLogic.summarizable(p)) return true
    var key = DigestLogic.appKey(p)
    var now = Date.now()
    prune(now)
    var g = groups[key] || { app: p.app, key: key, items: [], due: 0, busy: false }
    g.items = g.items.filter(function(it) { return now - it.at < DigestLogic.WINDOW_MS })
    // an update of one already here: shown alone if it was shown alone
    if (p.uid !== "") {
      for (var i = 0; i < g.items.length; i++) {
        if (g.items[i].uid !== p.uid) continue
        g.items[i].p = p
        groups[key] = g
        return g.items[i].solo && !g.items[i].done
      }
    }
    var item = { uid: p.uid, at: now, p: p, solo: false, done: false }
    g.items.push(item)
    g.app = p.app
    groups[key] = g
    if (g.items.length < DigestLogic.MIN_GROUP) {
      item.solo = true
      return true
    }
    // the burst settles a moment, then one card for all of it
    // a summary already shown is redone at most every REPEAT_MS
    g.due = Math.max(now + DigestLogic.SETTLE_MS, (g.lastCard || 0) + DigestLogic.REPEAT_MS)
    settle.start()
    return false
  }

  // Bursts long over (and not waiting on a summary) are forgotten.
  function prune(now) {
    for (var key in groups) {
      var g = groups[key]
      if (g.due > 0 || g.busy) continue
      var last = g.items.length ? g.items[g.items.length - 1].at : 0
      if (now - last >= DigestLogic.WINDOW_MS) delete groups[key]
    }
  }

  // A notification of this app was opened: its burst counts as read.
  function markRead(app) {
    var key = String(app || "").trim().toLowerCase()
    var g = groups[key]
    if (!g || g.due > 0 || g.busy) return
    delete groups[key]
  }

  Timer {
    id: settle
    interval: 500
    repeat: true
    onTriggered: {
      var now = Date.now()
      var waiting = false
      for (var key in digest.groups) {
        var g = digest.groups[key]
        if (!g || g.due <= 0) continue
        if (g.due <= now && !g.busy) digest.summarizeGroup(g)
        else waiting = true
      }
      if (!waiting) stop()
    }
  }

  function summarizeGroup(g) {
    g.due = 0
    g.busy = true
    var items = g.items.slice()
    var payloads = items.map(function(it) { return it.p })
    var lines = DigestLogic.haikuInput(payloads, false)
    haiku.summarize(lines ? "App: " + g.app + "\n" + lines : "", function(summary) {
      g.busy = false
      g.lastCard = Date.now()
      for (var i = 0; i < items.length; i++) items[i].done = true
      digest.deliver(digest.groupCard(g, payloads, summary))
    })
  }

  function groupCard(g, payloads, summary) {
    var last = payloads[payloads.length - 1]
    var list = DigestLogic.listLines(payloads, false, island.tr("(código)"), island.tr("+%1 outros"))
    return card("digest:" + g.key, g.app,
      fmt(summary ? "RESUMO · %1 avisos" : "%1 avisos", payloads.length),
      summary ? summary + "\n\n" + list : list,
      last.kind === "iphone" ? "" : last.icon, last.desktopEntry)
  }

  function card(uid, app, title, body, icon, desktopEntry) {
    return {
      uid: uid, app: app, title: title, body: body,
      icon: String(icon || ""), desktopEntry: String(desktopEntry || ""),
      kind: "digest", copy: "", open: inboxOpen, openLabel: island.tr("VER NO HISTÓRICO"),
      urgent: false, sticky: false, reply: false, replyHint: "", actions: []
    }
  }

  // A summary that lands while focus is on waits with the rest.
  function deliver(c) {
    if (!island) return
    if (focusGate && focusGate.active) focusGate.hold(c)
    else island.routeNotification(c)
  }

  // Focus turned on: what was waiting for a summary waits for focus to end
  // instead (a summary already asked for is held when it lands).
  function handOver() {
    settle.stop()
    var all = groups
    groups = ({})
    for (var key in all) {
      var g = all[key]
      if (!g || g.busy) continue
      for (var i = 0; i < g.items.length; i++) {
        var it = g.items[i]
        if (!it.solo && !it.done && focusGate) focusGate.hold(it.p)
      }
    }
  }

  // Focus ended with several kept: one card, summarized when there are many.
  function deliverBatch(list) {
    var count = list.length
    var show = function(summary) {
      var lines = DigestLogic.listLines(list, true, island.tr("(código)"), island.tr("+%1 outros"))
      island.routeNotification(card("focus:" + Date.now(), island.tr("Foco"),
        fmt(summary ? "RESUMO · %1 avisos do foco" : "%1 avisos durante o foco", count),
        summary ? summary + "\n\n" + lines : lines, "", ""))
    }
    var input = count >= DigestLogic.BIG_BATCH ? DigestLogic.haikuInput(list, true) : ""
    if (!input) { show(""); return }
    haiku.summarize(input, show)
  }

  // Opening (pinning) a notification marks its app's burst as read; the
  // leader keeps the bursts.
  Connections {
    target: digest.island
    function onNotifPinnedChanged() {
      var isl = digest.island
      var n = isl ? isl.notif : null
      if (!isl || !isl.notifPinned || !n) return
      var lead = isl.leader || isl
      if (lead.digestGate) lead.digestGate.markRead(n.app)
    }
  }
}
