import QtQuick
import Quickshell
import "../Icons.js" as Icons

// Island Notch: the one queue (LIVE.md, "How the notch picks"). Screen
// recording, music and Claude at work count as `live`, a reminder as `timed`,
// and the `activity` entries by their priority: critical > live > timed >
// info, newest first inside each. The first takes the notch, the next two sit
// beside it, small; `badge` entries are marks at its right edge.
IslandLive {
  id: root

  // When each source started, for "newest first".
  property real mediaAt: 0
  property real claudeAt: 0
  property real reminderAt: 0
  onPlayingChanged: if (playing) mediaAt = Date.now()
  onClaudeActiveChanged: if (claudeActive) claudeAt = Date.now()
  onReminderChanged: if (reminder) reminderAt = reminderAt || Date.now(); else reminderAt = 0
  Component.onCompleted: {
    var now = Date.now()
    if (playing) mediaAt = now
    if (claudeActive) claudeAt = now
    if (reminder) reminderAt = now
  }

  // Paused music stays queued while its own expanded view is hovered
  // (IslandCards sets this); hovering another view must not pull it in.
  property bool mediaHeld: false
  readonly property bool mediaQueued: player !== null && title !== ""
    && (playing || pauseLinger || mediaPinned || mediaHeld)

  function liveRank(priority) {
    return priority === "critical" ? 0 : priority === "live" ? 1 : priority === "timed" ? 2 : 3
  }

  readonly property var liveBadges: liveEntries.filter(function(e) { return e.kind === "badge" }).reverse()

  // A click on a small slot brings it to the front (critical ones still lead).
  property string liveFront: ""
  readonly property var liveQueue: {
    var q = []
    if (screenRecording) q.push({ key: "screen", view: "screen", rank: 1, at: screenStartMs })
    if (mediaQueued) q.push({ key: "media", view: "media", rank: 1, at: mediaAt })
    if (claudeActive) q.push({ key: "claude", view: "claude", rank: 1, at: claudeAt })
    if (reminder) q.push({ key: "reminder", view: "reminder", rank: 2, at: reminderAt })
    var list = liveEntries
    for (var i = 0; i < list.length; i++) {
      if (list[i].kind !== "activity") continue
      q.push({ key: "live:" + list[i].id, view: "live", rank: liveRank(list[i].priority), at: list[i].created, entry: list[i] })
    }
    var front = liveFront
    return q.sort(function(a, b) {
      if ((a.rank === 0) !== (b.rank === 0)) return a.rank === 0 ? -1 : 1
      if (a.key === front || b.key === front) return a.key === front ? -1 : 1
      if (a.rank !== b.rank) return a.rank - b.rank
      return (b.at || 0) - (a.at || 0)
    })
  }
  // the promoted one left: the order is the queue's again
  onLiveQueueChanged: if (liveFront !== "") Qt.callLater(function() {
    for (var i = 0; i < root.liveQueue.length; i++) if (root.liveQueue[i].key === root.liveFront) return
    root.liveFront = ""
  })
  readonly property var liveMain: liveQueue.length > 0 ? liveQueue[0] : null
  readonly property var liveSlots: liveQueue.slice(1, 3)
  readonly property var liveMainEntry: liveMain && liveMain.entry ? liveMain.entry : null

  // What the entry pages draw: kept while the notch folds away.
  property var liveShown: null
  property string liveShownId: ""
  onLiveMainEntryChanged: {
    if (!liveMainEntry) return
    liveShown = liveMainEntry
    if (liveShownId !== liveMainEntry.id) {
      liveShownId = liveMainEntry.id
      livePinned = false
      if (liveForced) liveFoldTimer.restart()  // a new request gets its own moment
    }
  }

  // A click pins the expanded entry until a click elsewhere; a critical
  // sticky one (Claude asking) opens expanded by itself for a moment, like a
  // notification, then folds into the notch and waits there, small, until it
  // is answered: hovering or a click opens it again with its options.
  property bool livePinned: false
  readonly property bool liveCriticalSticky: liveMainEntry !== null && liveMainEntry.priority === "critical" && liveMainEntry.sticky === true
  property var liveFolded: ({})
  readonly property bool liveForced: liveCriticalSticky && liveFolded[liveMainEntry.id] !== true
  onLiveForcedChanged: if (liveForced) liveFoldTimer.restart()
  Timer {
    id: liveFoldTimer
    interval: 6000
    onTriggered: {
      if (!root.liveCriticalSticky) return
      var f = {}
      for (var i = 0; i < root.liveQueue.length; i++) {
        var e = root.liveQueue[i].entry
        if (e && root.liveFolded[e.id] === true) f[e.id] = true
      }
      f[root.liveMainEntry.id] = true
      root.liveFolded = f
    }
  }
  // the pointer is on a small slot or a badge: hovering there doesn't expand
  property bool liveSlotHover: false

  function livePromote(key) {
    if (!key) return
    liveFront = key
    hoverExpanded = false
    livePinned = false
  }

  // A click on an entry runs its `open` command, or pins it expanded.
  function liveClick(e) {
    if (!e) return
    if (liveList(e.open).length > 0) {
      Quickshell.execDetached(liveList(e.open).map(function(a) { return String(a) }))
      return
    }
    livePinned = true
  }

  // ---- what the pages show of an entry
  function liveColor(e) {
    var c = e ? String(e.color || "") : ""
    if (c === "red") return red
    if (c === "amber") return amber
    if (c === "green") return green
    if (c === "blue") return blue
    var s = e ? String(e.state || "") : ""
    return s === "failed" ? red : s === "waiting" ? amber : s === "done" ? green : strong
  }
  function liveHasProgress(e) { return !!e && typeof e.progress === "number" }
  // the one figure of the small slot: `mini`, else the progress
  function liveFigure(e) {
    if (!e) return ""
    if (e.mini) return String(e.mini).slice(0, 8)
    if (typeof e.progress === "number" && e.progress >= 0) return Math.round(Math.min(1, e.progress) * 100) + "%"
    return ""
  }
  // An entry's list as a plain JS array. Lists inside an entry that went
  // through a Repeater (modelData) arrive as Qt sequences, which
  // Array.isArray turns down: that hid a question's options.
  function liveList(v) {
    if (!v || typeof v === "string" || typeof v.length !== "number") return []
    var out = []
    for (var i = 0; i < v.length; i++) out.push(v[i])
    return out
  }
  function liveQuestions(e) {
    if (!e) return []
    var qs = liveList(e.questions)
    if (qs.length > 0) return qs.filter(function(q) { return q && typeof q === "object" })
    if (e.question && typeof e.question === "object") return [e.question]
    return []
  }
  // Claude in a small slot: the verb of its step, or that it waits.
  readonly property string claudeFigure: {
    if (claudeState === "waiting") return tr("espera")
    if (claudeState === "done" || claudeSteps.length === 0) return ""
    var st = claudeSteps[claudeSteps.length - 1]
    var verb = claudeVerbs[st.tool]
    var word = verb === undefined ? String(st.tool || "") : tr(verb).split(" ")[0]
    return word.replace(/:$/, "").slice(0, 9)
  }
}
