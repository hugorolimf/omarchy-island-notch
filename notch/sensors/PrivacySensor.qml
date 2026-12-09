import QtQuick
import Quickshell.Services.Pipewire

// Microphone, camera and screen in use, as still badges at the notch's edge
// (ids privacy-mic, privacy-camera, privacy-screen; like Waybar's privacy
// module). Read from PipeWire's link groups: an active link from a source
// into a capture stream means an app is recording from it right now. Apps
// that open the camera straight through V4L2 (Chrome, Zoom) come from
// CameraDevices. Dictation (voxtype), the voice assistant while it listens
// and Omarchy's screen recording are left out: the notch shows those already.
Item {
  id: root
  property var sensors
  visible: false

  readonly property bool active: sensors !== null && sensors !== undefined && sensors.active

  // apps the notch already draws, or the plumbing between nodes
  readonly property var ignored: ["voxtype", "gpu-screen-recorder", "wf-recorder", "quickshell",
    "pipewire", "wireplumber", "peak detect", "pavucontrol"]
  // the voice assistant records with pw-record, but only while the notch listens
  readonly property bool assistantListening: active && sensors.island && sensors.island.listening === true

  function prop(node, key) {
    var p = node && node.properties ? node.properties : null
    return p && p[key] !== undefined && p[key] !== null ? String(p[key]) : ""
  }

  function appName(node) {
    return prop(node, "application.name") || prop(node, "application.process.binary")
      || prop(node, "node.name") || (node ? String(node.name || "") : "")
  }

  function skip(node) {
    if (prop(node, "stream.monitor") === "true" || prop(node, "node.link-group") !== "") return true
    var tag = [prop(node, "application.name"), prop(node, "application.process.binary"),
      prop(node, "node.name"), prop(node, "media.name")].join(" ").toLowerCase()
    for (var i = 0; i < ignored.length; i++) if (tag.indexOf(ignored[i]) >= 0) return true
    if (assistantListening && prop(node, "application.process.binary") === "pw-record") return true
    return false
  }

  // A video source made by the screen-cast portal is the screen; any other
  // (a webcam, the iPhone's camera) is a camera.
  function isScreen(source) {
    var name = (prop(source, "node.name") + " " + prop(source, "media.name")).toLowerCase()
    return /xdph|xdpw|xdg-desktop-portal|screen/.test(name)
  }

  function addName(list, name) {
    if (name !== "" && list.indexOf(name) < 0) list.push(name)
  }

  // Re-evaluated whenever a link group comes, goes or changes state, or a
  // node's properties change: no polling.
  readonly property string pwKey: {
    var out = { mic: [], camera: [], screen: [] }
    if (!active) return JSON.stringify(out)
    var groups = Pipewire.linkGroups ? Pipewire.linkGroups.values : []
    for (var i = 0; i < groups.length; i++) {
      var g = groups[i]
      if (!g || g.state !== PwLinkState.Active) continue
      var target = g.target
      var source = g.source
      if (!target || !source || skip(target)) continue
      var tClass = prop(target, "media.class")
      var sClass = prop(source, "media.class")
      if (tClass === "Stream/Input/Audio" && sClass.indexOf("Audio/Source") === 0) addName(out.mic, appName(target))
      else if (tClass === "Stream/Input/Video" && sClass.indexOf("Video/Source") === 0)
        addName(isScreen(source) ? out.screen : out.camera, appName(target))
    }
    return JSON.stringify(out)
  }

  // Links settle in a few steps when a stream starts or stops: wait for quiet.
  onPwKeyChanged: settle.restart()
  Timer { id: settle; interval: 400; onTriggered: root.apply() }

  CameraDevices { id: v4l2; active: root.active; onNamesChanged: settle.restart() }

  function badge(id, icon, names, detail) {
    if (names.length === 0) { sensors.drop(id); return }
    sensors.put({ id: id, source: "privacy", kind: "badge", priority: "live", icon: icon,
      title: names.join(", "), detail: sensors.tr(detail), color: "amber", state: "running" })
  }

  function apply() {
    if (!active) return
    var d = JSON.parse(pwKey)
    var cams = d.camera.slice()
    for (var i = 0; i < v4l2.names.length; i++) addName(cams, v4l2.names[i])
    badge("privacy-mic", "mic", d.mic, "Usando o microfone")
    badge("privacy-camera", "camera", cams, "Usando a câmera")
    badge("privacy-screen", "screen-share", d.screen, "Compartilhando a tela")
  }

  onActiveChanged: if (active) settle.restart()
}
