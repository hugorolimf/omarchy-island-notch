import QtQuick
import Quickshell
import Quickshell.Hyprland

// Island Notch: the shelf (as NotchDrop does on macOS). Files dragged up to
// the notch are kept by reference only (their file:// address; nothing is
// copied or touched) for an hour, in memory: a `tray` badge counts them and
// opens the card (pages/ShelfCard), where each one can be dragged out to
// another window, opened, shown in its folder or taken off. The card also
// lists the last texts copied (ShelfClips).
//
// The store lives on the leader; every notch has its own card and its own
// drop targets (ui/ShelfDrop: one over the bar's centre, one on the notch).
// The card is always passive: no keyboard and no click-away grab (a grab
// would keep a drag out of the card from reaching other windows); it folds
// a moment after the pointer leaves it.
Item {
  id: shelf
  property var island
  visible: false

  readonly property bool active: !!island && island.isLeader === true
  readonly property var store: island && island.leader && island.leader.shelf ? island.leader.shelf : shelf
  readonly property int keepMs: 3600000
  readonly property int maxFiles: 30
  readonly property var imageExts: ["png", "jpg", "jpeg", "gif", "webp", "bmp", "svg", "avif", "tif", "tiff", "ico"]

  // ---- the store (used on the leader's shelf)
  property var srcFiles: []          // {id, url, path, name, dir, ext, image, at}, newest first
  property int srcSeq: 0
  property bool srcDragOut: false    // a file is being dragged out of a card
  readonly property var clipsStore: clipsItem
  ShelfClips { id: clipsItem; running: shelf.active }

  // ---- what the cards read
  readonly property var files: store.srcFiles
  readonly property var clips: store.clipsStore.srcItems
  readonly property bool dragOut: store.srcDragOut

  function pathOf(url) {
    var u = String(url || "")
    if (u.indexOf("file://") !== 0) return ""
    var rest = u.slice(7)
    if (rest.charAt(0) !== "/") {  // file://host/path
      var cut = rest.indexOf("/")
      if (cut < 0) return ""
      rest = rest.slice(cut)
    }
    rest = rest.split("?")[0].split("#")[0]
    try { rest = decodeURIComponent(rest) } catch (e) {}
    return rest
  }
  function urlOf(path) { return "file://" + path.split("/").map(encodeURIComponent).join("/") }

  // Adds the file:// ones of a drop; returns how many.
  function addUrls(urls) {
    if (store !== shelf) return store.addUrls(urls)
    var now = Date.now(), list = srcFiles.slice(), added = 0
    for (var i = 0; i < (urls ? urls.length : 0); i++) {
      var path = pathOf(urls[i]).replace(/(.)\/+$/, "$1")
      if (path === "") continue
      list = list.filter(function(f) { return f.path !== path })
      var cut = path.lastIndexOf("/")
      var name = path.slice(cut + 1) || path
      var dot = name.lastIndexOf(".")
      var ext = dot > 0 ? name.slice(dot + 1).toLowerCase() : ""
      list.unshift({ id: "f" + (++srcSeq), url: urlOf(path), path: path, name: name,
        dir: path.slice(0, cut) || "/", ext: ext, image: imageExts.indexOf(ext) >= 0, at: now })
      added++
    }
    if (added > 0) srcFiles = list.slice(0, maxFiles)
    return added
  }
  function remove(id) {
    if (store !== shelf) return store.remove(id)
    srcFiles = srcFiles.filter(function(f) { return f.id !== id })
  }
  function clearFiles() {
    if (store !== shelf) return store.clearFiles()
    srcFiles = []
  }

  // ---- an hour on the shelf: one timer armed for the oldest, nothing ticking
  onSrcFilesChanged: if (store === shelf) { arm(); publish() }
  function arm() {
    if (srcFiles.length === 0) { expiry.stop(); return }
    var oldest = Infinity
    for (var i = 0; i < srcFiles.length; i++) oldest = Math.min(oldest, srcFiles[i].at)
    expiry.interval = Math.max(500, oldest + keepMs - Date.now() + 100)
    expiry.restart()
  }
  Timer {
    id: expiry
    onTriggered: {
      var now = Date.now()
      shelf.srcFiles = shelf.srcFiles.filter(function(f) { return now - f.at < shelf.keepMs })
    }
  }

  // ---- the badge at the notch's edge (LIVE.md, kind "badge"); a click on
  // it comes back through the IPC (`shelf`)
  readonly property string shellCmd: (Quickshell.env("OMARCHY_PATH") || "/usr/share/omarchy") + "/bin/omarchy-shell"
  function publish() {
    if (!island || typeof island.liveSet !== "function") return
    var n = srcFiles.length
    if (n === 0) { island.liveDrop("shelf"); return }
    island.liveSet({ id: "shelf", source: "shelf", kind: "badge", priority: "info", icon: "tray",
      title: island.tr("Prateleira"), detail: n === 1 ? island.tr("1 arquivo") : island.tr("%1 arquivos").arg(n),
      mini: String(n), sticky: true, open: [shellCmd, "-q", island.moduleName, "shelf"] })
  }
  Component.onDestruction: if (store === shelf && island && srcFiles.length > 0) island.liveDrop("shelf")

  // ---- the card on this notch
  property string tab: "files"       // "files" | "clips"
  property bool dropMode: false      // the card is the drop target
  property bool openedForDrop: false
  property bool hoveredOnce: false
  property real now: Date.now()      // for "há 3 min", read when the card opens
  property string copiedId: ""

  function open(forDrop) {
    if (!island) return
    // another card goes its own way first (a live card answers "dismiss")
    if (island.cardName !== "" && island.cardName !== "shelf") island.closeCard()
    now = Date.now()
    dropMode = !!forDrop
    openedForDrop = !!forDrop
    hoveredOnce = false
    tab = forDrop || files.length > 0 ? "files" : "clips"
    if (island.cardName === "shelf") return
    island.cardPassive = true
    island.cardName = "shelf"
    island.hoverExpanded = false
  }
  function close() { if (island && island.cardName === "shelf") island.closeCard() }

  // `card shelf` from the IPC opens it taking the keys: hand them back at
  // once, before the click-away grab is armed (200 ms, BarWidget)
  Connections {
    target: shelf.island
    function onCardNameChanged() {
      if (shelf.island.cardName !== "shelf") { shelf.dropMode = false; shelf.openedForDrop = false; return }
      if (!shelf.island.cardPassive) Qt.callLater(function() { if (shelf.island.cardName === "shelf") shelf.island.cardPassive = true })
    }
    function onHoveredChanged() { if (shelf.island.hovered && shelf.island.cardName === "shelf") shelf.hoveredOnce = true }
  }
  // folds a moment after the pointer leaves (longer if it never came)
  Timer {
    interval: shelf.hoveredOnce ? 900 : 6000
    running: !!shelf.island && shelf.island.cardName === "shelf" && !shelf.island.hovered
      && !shelf.dragging && !shelf.dragOut && !shelf.dropMode
    onTriggered: shelf.close()
  }

  // The `shelf` IPC (and the badge): toggles the card on the focused monitor.
  function ipcToggle() {
    var items = island.bar && typeof island.bar.moduleWidgets === "function" ? island.bar.moduleWidgets(island.moduleName) : [island]
    if (!items || items.length === 0) items = [island]
    var focused = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    var target = items[0]
    for (var j = 0; j < items.length; j++) if (items[j] && items[j].screenName === focused) target = items[j]
    for (var k = 0; k < items.length; k++) if (items[k] && items[k] !== target && items[k].cardName === "shelf") items[k].closeCard()
    if (!target || !target.shelf) return "none"
    if (target.cardName === "shelf") { target.closeCard(); return "closed" }
    target.shelf.open(false)
    return "ok"
  }

  // ---- drags from other apps (ui/ShelfDrop): which targets hold one now
  property var dragHere: ({})
  readonly property bool dragging: Object.keys(dragHere).length > 0
  function dragEnter(tag) {
    var h = Object.assign({}, dragHere)
    h[tag] = true
    dragHere = h
    leaveTimer.stop()
    if (!island) return
    // another card in use keeps the notch; the drop still lands on the shelf
    if (island.cardName === "") open(true)
    else if (island.cardName === "shelf") dropMode = true
  }
  function dragLeave(tag) {
    if (dragHere[tag] === undefined) return
    var h = Object.assign({}, dragHere)
    delete h[tag]
    dragHere = h
    if (!dragging) leaveTimer.restart()
  }
  // from the bar onto the notch is a leave and an enter: wait a moment
  Timer {
    id: leaveTimer
    interval: 350
    onTriggered: {
      if (shelf.dragging || !shelf.dropMode) return
      shelf.dropMode = false
      if (shelf.openedForDrop) shelf.close()
    }
  }
  function dropUrls(tag, urls) {
    dragLeave(tag)
    leaveTimer.stop()
    dragHere = ({})
    var n = addUrls(urls)
    dropMode = false
    openedForDrop = false
    tab = "files"
    now = Date.now()
    hoveredOnce = false
    if (n > 0 && island && island.cardName === "") open(false)
    return n
  }

  // ---- a file dragged out of the card (ui/ShelfFile)
  function dragOutBegin() { store.srcDragOut = true }
  function dragOutEnd() { store.srcDragOut = false; hoveredOnce = true }

  // ---- actions
  function openFile(f) {
    if (!f) return
    Quickshell.execDetached(["xdg-open", f.path])
    close()
  }
  // the file manager selects it (FileManager1), or its folder opens
  function reveal(f) {
    if (!f) return
    Quickshell.execDetached(["sh", "-c",
      'gdbus call --session --dest org.freedesktop.FileManager1 --object-path /org/freedesktop/FileManager1 '
      + '--method org.freedesktop.FileManager1.ShowItems "[\\"$1\\"]" "" >/dev/null 2>&1 || exec xdg-open "$2"',
      "sh", f.url, f.dir])
    close()
  }
  function copyClip(c) {
    if (!c) return
    store.clipsStore.copy(c.text)
    copiedId = c.id
    copiedReset.restart()
  }
  Timer { id: copiedReset; interval: 1500; onTriggered: shelf.copiedId = "" }
  function clearTab() {
    if (tab === "files") clearFiles()
    else store.clipsStore.clear()
  }

  function ago(at) {
    var m = Math.floor((now - at) / 60000)
    if (m < 1) return island.tr("agora")
    if (m < 60) return island.tr("há %1 min").arg(m)
    return island.tr("há %1 h").arg(Math.floor(m / 60))
  }
}
