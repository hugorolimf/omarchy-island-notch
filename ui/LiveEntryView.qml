import QtQuick
import ".."
import "../Icons.js" as Icons

// A live entry opened up: icon, title, detail, progress, the card's lines,
// the body, the questions and the buttons. Used by the expanded page
// ("liveX") and, larger, by the card (kind "card").
Column {
  id: view
  property var root
  property var entry: null
  property bool card: false
  spacing: root.u(5)

  // Questions and what was picked stay put while the entry is updated (a
  // progress tick must not wipe a half-typed answer); a new entry resets them.
  property var questions: []
  property var picks: []
  property var others: []
  property string shownId: ""
  property string shownQuestions: ""
  onEntryChanged: sync()
  Component.onCompleted: sync()
  function sync() {
    var qs = root.liveQuestions(entry)
    var key = JSON.stringify(qs)
    var id = entry ? String(entry.id) : ""
    if (id === shownId && key === shownQuestions) return
    if (id !== shownId) {
      picks = qs.map(function() { return [] })
      others = qs.map(function() { return "" })
    }
    shownId = id
    shownQuestions = key
    questions = qs
  }
  readonly property var actions: root.liveList(entry ? entry.actions : null)
  readonly property var lines: root.liveList(entry ? entry.lines : null)
  // one question with one answer goes at the first pick; the rest need ENVIAR
  readonly property bool quick: questions.length === 1 && questions[0].multi !== true
  readonly property bool ready: {
    if (questions.length === 0) return false
    for (var i = 0; i < questions.length; i++)
      if (!((picks[i] || []).length > 0 || String(others[i] || "").trim() !== "")) return false
    return true
  }

  function toggle(i, id) {
    var p = picks.slice()
    var cur = (p[i] || []).slice()
    var at = cur.indexOf(id)
    if (questions[i].multi === true) { if (at >= 0) cur.splice(at, 1); else cur.push(id) }
    else cur = [id]
    p[i] = cur
    picks = p
    if (quick) send()
  }
  function setOther(i, text) {
    var o = others.slice()
    o[i] = text
    others = o
  }
  function send() {
    if (!ready) return
    root.liveRespond(entry, "answer", picks, others.map(function(t) { return String(t || "").trim() }))
  }

  // ---- head: icon, title, the figure and the close mark
  Item {
    width: view.width
    height: Math.max(titleText.implicitHeight, root.u(22))
    LiveIcon {
      id: headIcon
      root: view.root
      entry: view.entry
      size: root.u(view.card ? 18 : 14)
      anchors.left: parent.left
      anchors.verticalCenter: parent.verticalCenter
    }
    Text {
      id: titleText
      anchors.left: headIcon.right
      anchors.leftMargin: root.u(view.card ? 10 : 8)
      anchors.right: figureText.left
      anchors.rightMargin: root.u(8)
      anchors.verticalCenter: parent.verticalCenter
      elide: Text.ElideRight
      text: view.entry ? String(view.entry.title || "") : ""
      color: root.strong
      font.family: view.card ? root.sansFont : root.monoFont
      font.pixelSize: root.fontPx(view.card ? 15 : 13)
      font.weight: view.card ? Font.DemiBold : Font.Medium
      textFormat: Text.PlainText
    }
    Sub {
      id: figureText
      root: view.root
      anchors.right: closeMark.left
      anchors.rightMargin: text !== "" ? root.u(6) : 0
      anchors.verticalCenter: parent.verticalCenter
      text: root.liveFigure(view.entry)
      font.features: ({ "tnum": 1 })
    }
    IconButton {
      id: closeMark
      root: view.root
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
      width: root.u(22)
      height: root.u(22)
      iconSize: root.u(11)
      path: Icons.close
      onActivated: root.liveRespond(view.entry, "dismiss")
    }
    MouseArea {
      anchors.left: parent.left
      anchors.right: closeMark.left
      height: parent.height
      z: -1
      enabled: !!view.entry && view.root.liveList(view.entry.open).length > 0
      cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
      onClicked: root.liveClick(view.entry)
    }
  }

  Sub {
    root: view.root
    x: headIcon.width + root.u(view.card ? 10 : 8)
    width: view.width - x
    visible: text !== ""
    wrapMode: Text.Wrap
    maximumLineCount: 3
    elide: Text.ElideRight
    color: view.entry && view.entry.state === "waiting" ? root.amber : root.muted
    text: view.entry ? String(view.entry.detail || "") : ""
  }

  LiveProgress {
    root: view.root
    width: view.width
    visible: root.liveHasProgress(view.entry)
    value: view.entry ? view.entry.progress : 0
    color: root.liveColor(view.entry)
  }

  // ---- the card's rows: label on the left, value on the right
  Repeater {
    model: view.lines
    delegate: Item {
      required property var modelData
      width: view.width
      height: lineValue.implicitHeight + root.u(2)
      Sub { root: view.root; anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; text: String(modelData.label || "") }
      Label {
        id: lineValue
        root: view.root
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, view.width * 0.6)
        horizontalAlignment: Text.AlignRight
        elide: Text.ElideRight
        text: String(modelData.value !== undefined ? modelData.value : "")
      }
    }
  }

  Text {
    width: view.width
    visible: text !== ""
    topPadding: root.u(2)
    text: view.entry ? String(view.entry.body || "") : ""
    wrapMode: Text.WrapAnywhere
    maximumLineCount: view.card ? 14 : 8
    elide: Text.ElideRight
    color: root.hi
    font.family: root.monoFont
    font.pointSize: root.fontPt(10)
    textFormat: Text.PlainText
  }

  Repeater {
    model: view.questions
    delegate: LiveQuestion {
      required property var modelData
      required property int index
      root: view.root
      width: view.width
      question: modelData
      picked: view.picks[index] || []
      other: view.others[index] || ""
      onToggled: function(optionId) { view.toggle(index, optionId) }
      onOtherEdited: function(text) { view.setOther(index, text) }
      onSubmit: view.send()
    }
  }

  // ---- buttons; ENVIAR when the questions are answered together
  Flow {
    width: view.width
    visible: view.actions.length > 0 || (view.questions.length > 0 && !view.quick)
    spacing: root.u(8)
    topPadding: root.u(4)
    layoutDirection: Qt.RightToLeft
    LiveButton {
      root: view.root
      visible: view.questions.length > 0 && !view.quick
      label: root.tr("ENVIAR")
      style: "primary"
      active: view.ready
      onActivated: view.send()
    }
    Repeater {
      model: view.actions
      delegate: LiveButton {
        required property var modelData
        root: view.root
        label: String(modelData.label || modelData.id || "")
        style: String(modelData.style || "plain")
        onActivated: root.liveRespond(view.entry, String(modelData.id || ""))
      }
    }
  }
}
