import QtQuick

// A drop target for files from other apps (text/uri-list with at least one
// file:// address; a link dragged from a browser doesn't count), for the
// shelf (notch/IslandShelf). One sits over the bar's centre, which takes
// input even while the notch is folded away; one fills the notch's body.
// A file dragged out of a shelf card is not taken back.
DropArea {
  id: area
  property var shelf
  property string tag: ""
  keys: ["text/uri-list"]

  function hasFile(urls) {
    for (var i = 0; i < (urls ? urls.length : 0); i++) if (String(urls[i]).indexOf("file://") === 0) return true
    return false
  }

  onEntered: function(drag) {
    var urls = []
    try { urls = drag.urls } catch (e) {}
    if (!area.shelf || area.shelf.dragOut || !area.hasFile(urls)) { drag.accepted = false; return }
    drag.accept(Qt.CopyAction)
    area.shelf.dragEnter(area.tag)
  }
  onExited: if (area.shelf) area.shelf.dragLeave(area.tag)
  onDropped: function(drop) {
    if (!area.shelf || area.shelf.dragOut || !drop.hasUrls) return
    // copy, so the source never deletes anything (a move would)
    drop.accept(Qt.CopyAction)
    area.shelf.dropUrls(area.tag, drop.urls)
  }
}
