import QtQuick
import Quickshell
import Quickshell.Io
import "../Icons.js" as Icons

// Island Notch: the live entries of LIVE.md. Files in $XDG_RUNTIME_DIR/
// island-notch/live/ (watched by the leader) plus the in-process ones
// (liveSet/liveDrop, kept on the leader so every notch sees the same list);
// what was answered or dismissed is hidden at once, expired ones drop out.
IslandMedia {
  id: root

  readonly property string liveDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/island-notch/live"
  function liveIdOk(id) { return /^[a-z0-9._-]{1,80}$/.test(String(id || "")) }
  readonly property int liveDoneMs: 180000

  // ---- the store, on the leader
  property var srcLiveFiles: []       // entries read from the folder
  property var srcLiveMem: ({})       // id → in-process entry
  property var srcLiveHidden: ({})    // id → true: answered or dismissed
  property var srcLiveDone: ({})      // id → when it was first seen done
  property var srcLiveCardSeen: ({})  // id → true: its card was opened once
  readonly property var liveStore: leader || root
  readonly property var liveAll: leader ? leader.srcLiveAll : []
  property var srcLiveAll: []
  // the in-process producers (IslandSensors) listen here, on the leader
  signal liveReplied(var reply)

  // ---- what the notch uses: the live ones, newest first
  property real liveNow: Date.now()
  readonly property var liveEntries: {
    var now = liveNow
    var hidden = leader ? leader.srcLiveHidden : ({})
    return liveAll.filter(function(e) {
      if (hidden[e.id]) return false
      if (e.expiresAt && e.expiresAt <= now) return false
      if (e.doneAt && now - e.doneAt >= root.liveDoneMs) return false
      return true
    }).sort(function(a, b) { return (b.created || 0) - (a.created || 0) })
  }

  function liveNormal(e, id, origin) {
    var out = {}
    for (var k in e) out[k] = e[k]
    out.id = id
    out.kind = String(e.kind || "activity")
    out.priority = String(e.priority || "info")
    out.created = Number(e.created) || 0
    out.expiresAt = Number(e.expiresAt) || 0
    out.origin = origin
    return out
  }

  // ---- in-process API (any notch; the leader keeps them)
  function liveSet(entry) {
    if (!entry || !liveIdOk(entry.id)) return false
    if (leader && !isLeader) return leader.liveSet(entry)
    var id = String(entry.id)
    var e = liveNormal(entry, id, "mem")
    if (!e.created) e.created = srcLiveMem[id] ? srcLiveMem[id].created : Date.now()
    if (srcLiveMem[id] && JSON.stringify(srcLiveMem[id]) === JSON.stringify(e)) return true
    var m = Object.assign({}, srcLiveMem)
    m[id] = e
    srcLiveMem = m
    liveMerge()
    return true
  }

  function liveDrop(id) {
    if (leader && !isLeader) return leader.liveDrop(id)
    id = String(id || "")
    liveUnhide(id)
    if (srcLiveMem[id] === undefined) return false
    var m = Object.assign({}, srcLiveMem)
    delete m[id]
    srcLiveMem = m
    liveMerge()
    return true
  }

  function liveUnhide(id) {
    if (srcLiveHidden[id]) { var h = Object.assign({}, srcLiveHidden); delete h[id]; srcLiveHidden = h }
    if (srcLiveDone[id]) delete srcLiveDone[id]
    if (srcLiveCardSeen[id]) delete srcLiveCardSeen[id]
  }

  // Files and memory into one list (on the leader); a done entry without a
  // deadline gets the moment it was first seen done.
  function liveMerge() {
    var all = srcLiveFiles.slice()
    var seen = {}
    for (var i = 0; i < all.length; i++) seen[all[i].id] = true
    for (var id in srcLiveMem) if (!seen[id]) all.push(srcLiveMem[id])
    var now = Date.now()
    for (var d in srcLiveDone) if (!seen[d] && srcLiveMem[d] === undefined) delete srcLiveDone[d]
    all = all.map(function(e) {
      if (e.state !== "done" || e.expiresAt) return e
      if (!root.srcLiveDone[e.id]) root.srcLiveDone[e.id] = now
      var c = Object.assign({}, e)
      c.doneAt = root.srcLiveDone[e.id]
      return c
    })
    srcLiveAll = all
  }

  // ---- answers: a reply file for the others, the signal for in-process ones
  function liveAnswer(entry, action, answers, other) {
    if (!entry || !liveIdOk(entry.id)) return
    var reply = { id: String(entry.id), action: String(action || "dismiss"),
      answers: answers || [], other: other || [], at: Date.now() }
    var store = liveStore
    var h = Object.assign({}, store.srcLiveHidden)
    h[reply.id] = true
    store.srcLiveHidden = h
    if (entry.origin === "mem") store.liveReplied(reply)
    else liveWriteReply(reply)
  }

  property var liveReplyQueue: []
  property string liveReplyText: ""
  function liveWriteReply(reply) {
    liveReplyQueue = liveReplyQueue.concat([reply])
    liveReplyNext()
  }
  function liveReplyNext() {
    if (liveReplyProc.running || liveReplyQueue.length === 0) return
    var reply = liveReplyQueue[0]
    liveReplyQueue = liveReplyQueue.slice(1)
    liveReplyText = JSON.stringify(reply)
    liveReplyProc.command = ["sh", "-c",
      "umask 077; mkdir -p \"$1\" && chmod 700 \"$1\" || exit 1; "
      + "t=$(mktemp \"$1/.tmp-reply.XXXXXX\") || exit 1; cat > \"$t\" && mv -f \"$t\" \"$1/$2.reply.json\" || rm -f \"$t\"",
      "island-live-reply", liveDir, reply.id]
    liveReplyProc.stdinEnabled = true
    liveReplyProc.running = true
  }
  // The answer may hold free text: it goes through stdin, never an argument.
  Process {
    id: liveReplyProc
    onStarted: { write(root.liveReplyText); stdinEnabled = false; root.liveReplyText = "" }
    onExited: Qt.callLater(root.liveReplyNext)
  }

  // ---- the folder, on the leader: inotify says which file changed; a
  // removed entry, or one whose answer was removed, is no longer hidden.
  Process {
    id: liveWatch
    command: ["setpriv", "--pdeathsig", "TERM", "sh", "-c",
      "umask 077; mkdir -p \"$1\" && chmod 700 \"$1\" || exit 1; "
      + "exec inotifywait -m -q -e close_write,moved_to,moved_from,delete --format '%e %f' \"$1\"", "sh", root.liveDir]
    running: root.isLeader
    stdout: SplitParser {
      onRead: function(line) {
        var cut = line.indexOf(" ")
        var ev = line.slice(0, cut), name = line.slice(cut + 1)
        var gone = ev.indexOf("DELETE") >= 0 || ev.indexOf("MOVED_FROM") >= 0
        if (name.charAt(0) === "." || name.slice(-5) !== ".json") return
        // `island-live set` removes the old answer: a new entry under an old id
        if (name.slice(-11) === ".reply.json") { if (gone) root.liveUnhide(name.slice(0, -11)); return }
        if (gone) root.liveUnhide(name.slice(0, -5))
        liveKick.restart()
      }
    }
    onRunningChanged: if (running) liveKick.restart()
    onExited: if (root.isLeader) liveWatchRetry.restart()
  }
  Timer { id: liveWatchRetry; interval: 15000; onTriggered: liveWatch.running = root.isLeader }

  // bursts (a progress bar every few ms) are read once
  Timer {
    id: liveKick
    interval: 120
    onTriggered: { if (liveRead.running) { restart(); return } liveRead.running = true }
  }

  // One line per entry: "<file>\t<json on one line>" (JSON whitespace only
  // turns into spaces; newlines inside strings are always escaped).
  Process {
    id: liveRead
    command: ["sh", "-c",
      "cd \"$1\" 2>/dev/null || exit 0\n"
      + "for f in *.json; do\n"
      + "  case $f in *.reply.json) continue ;; esac\n"
      + "  [ -f \"$f\" ] || continue\n"
      + "  printf '%s\\t' \"$f\"; head -c 262144 -- \"$f\" | tr '\\n\\r\\t' '   '; echo\n"
      + "done", "sh", root.liveDir]
    stdout: StdioCollector { waitForEnd: true; onStreamFinished: root.liveParse(text) }
  }

  function liveParse(text) {
    var list = []
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var tab = lines[i].indexOf("\t")
      if (tab < 0) continue
      var id = lines[i].slice(0, tab).replace(/\.json$/, "")
      if (!liveIdOk(id)) continue
      try {
        var e = JSON.parse(lines[i].slice(tab + 1))
        if (e && typeof e === "object" && (e.id === undefined || String(e.id) === id)) list.push(liveNormal(e, id, "file"))
      } catch (err) {}
    }
    if (JSON.stringify(list) === JSON.stringify(srcLiveFiles)) return
    srcLiveFiles = list
    liveMerge()
  }

  // ---- time: one timer armed for the next deadline, nothing ticking
  onLiveAllChanged: Qt.callLater(liveArm)
  function liveArm() {
    var now = Date.now(), next = Infinity
    liveNow = now
    for (var i = 0; i < liveAll.length; i++) {
      var e = liveAll[i]
      if (e.expiresAt > now) next = Math.min(next, e.expiresAt)
      if (e.doneAt && e.doneAt + liveDoneMs > now) next = Math.min(next, e.doneAt + liveDoneMs)
    }
    if (next === Infinity) { liveClock.stop(); return }
    liveClock.interval = Math.max(200, Math.min(3600000, next - now + 50))
    liveClock.restart()
  }
  Timer { id: liveClock; onTriggered: root.liveArm() }

  Component.onDestruction: liveWatch.running = false
}
