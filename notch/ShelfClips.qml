import QtQuick
import Quickshell
import Quickshell.Io
import "../notifications/DigestLogic.js" as DigestLogic

// Island Notch: the last 20 texts copied, for the shelf card (IslandShelf).
// `wl-paste --watch` (data-control: no window, no focus) runs a small script
// on each new selection; only plain text is kept, in memory, never on disk.
// Skipped: what a password manager marks (x-kde-passwordManagerHint, which
// wl-paste reports as CLIPBOARD_STATE=sensitive) and what looks like a
// password or a code. Runs on the leader only.
Item {
  id: clips
  property bool running: false
  visible: false

  readonly property int maxItems: 20
  property var srcItems: []   // {id, text, at}, newest first
  property int seq: 0

  // One line per kept selection: "T\t<the text as a JSON string>". Texts
  // over 100 kB are left out (recopying a cut text would be wrong).
  readonly property string script: "cat >/dev/null\n"
    + "case ${CLIPBOARD_STATE:-data} in data) ;; *) exit 0 ;; esac\n"
    + "types=$(wl-paste -l 2>/dev/null) || exit 0\n"
    + "case $types in *x-kde-passwordManagerHint*) exit 0 ;; esac\n"
    + "for t in 'text/plain;charset=utf-8' text/plain UTF8_STRING STRING TEXT; do\n"
    + "  printf '%s\\n' \"$types\" | grep -qxF -- \"$t\" || continue\n"
    + "  wl-paste -n -t \"$t\" 2>/dev/null | head -c 100001 | "
    + "jq -Rsr 'if utf8bytelength > 100000 or length == 0 then empty else \"T\\t\" + tojson end'\n"
    + "  exit 0\n"
    + "done\n"

  Process {
    id: watch
    command: ["setpriv", "--pdeathsig", "TERM", "wl-paste", "--watch", "sh", "-c", clips.script, "island-clip"]
    running: clips.running
    stdout: SplitParser { onRead: function(line) { clips.take(line) } }
    onExited: if (clips.running) retry.restart()
  }
  Timer { id: retry; interval: 15000; onTriggered: watch.running = clips.running }
  // (the retry breaks the binding above: this keeps it following)
  onRunningChanged: { watch.running = running; if (!running) srcItems = [] }
  Component.onDestruction: watch.running = false

  function take(line) {
    if (String(line).slice(0, 2) !== "T\t") return
    var text
    try { text = JSON.parse(line.slice(2)) } catch (e) { return }
    if (typeof text !== "string" || text.trim() === "" || looksSecret(text)) return
    var list = srcItems.filter(function(c) { return c.text !== text })
    list.unshift({ id: "c" + (++seq), text: text, at: Date.now() })
    srcItems = list.slice(0, maxItems)
  }

  // A code (4 to 8 digits), a short text that speaks of a code or a password
  // (the notifications' own test, DigestLogic), or one word that reads like
  // a password or a key: letters and digits mixed with case or symbols, or
  // a long run of letters and digits. Paths, links, e-mails and file names
  // are not taken for one.
  function looksSecret(text) {
    var t = String(text).trim()
    if (/^\d{4,8}$/.test(t)) return true
    if (t.length <= 200 && DigestLogic.looksSecret({ title: "", body: t })) return true
    if (/\s/.test(t) || t.length < 8 || t.length > 256) return false
    if (t.indexOf("://") >= 0 || /^[\/~.]/.test(t) || /^[^@]+@[^@]+\.[a-z]{2,}$/i.test(t)) return false
    if (/^[\w-]+\.[a-z0-9]{1,5}$/i.test(t)) return false
    if (!/\d/.test(t) || !/[a-z]/i.test(t)) return false
    if (t.length >= 20) return true
    return (/[a-z]/.test(t) && /[A-Z]/.test(t)) || /[^A-Za-z0-9]/.test(t)
  }

  function clear() { srcItems = [] }

  // ---- copying again: the text goes through stdin, never an argument
  property var queue: []
  property string pending: ""
  function copy(text) {
    queue = queue.concat([String(text)])
    next()
  }
  function next() {
    if (copyProc.running || queue.length === 0) return
    pending = queue[0]
    queue = queue.slice(1)
    copyProc.stdinEnabled = true
    copyProc.running = true
  }
  Process {
    id: copyProc
    command: ["wl-copy"]
    onStarted: { write(clips.pending); stdinEnabled = false; clips.pending = "" }
    onExited: Qt.callLater(clips.next)
  }
}
