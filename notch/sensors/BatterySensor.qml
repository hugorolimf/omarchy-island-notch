import QtQuick
import Quickshell.Services.UPower

// The laptop battery (UPower's display device), only when it crosses a line:
// down through 20 % and 10 % while discharging, up to 100 % while charging.
// Each line warns once per crossing; it is armed again only a little past it
// (22 %, 12 %, 95 %), so a level wobbling on the line stays quiet. Entry id
// "battery-low" (the 10 % warning replaces the 20 % one and stays until the
// charger is plugged in) and "battery-full".
Item {
  id: root
  property var sensors
  visible: false

  readonly property bool active: sensors !== null && sensors !== undefined && sensors.active

  readonly property var device: UPower.displayDevice
  readonly property bool present: device !== null && device !== undefined && device.isPresent === true
  readonly property int level: present ? Math.round(Number(device.percentage || 0) * 100) : -1
  readonly property bool unplugged: UPower.onBattery
  readonly property bool charging: present && !unplugged
    && (device.state === UPowerDeviceState.Charging || device.state === UPowerDeviceState.FullyCharged)

  property bool armed20: false
  property bool armed10: false
  property bool armedFull: false
  property bool started: false

  // From the level at start: nothing warns for a line already crossed.
  function start() {
    if (!active || level < 0) { started = false; return }
    armed20 = level > 20
    armed10 = level > 10
    armedFull = level < 100
    started = true
  }

  function check() {
    if (!active || level < 0) return
    if (!started) { start(); return }
    if (level > 22) armed20 = true
    if (level > 12) armed10 = true
    if (level < 95) armedFull = true

    if (unplugged) {
      if (armed10 && level <= 10) {
        armed10 = false
        armed20 = false
        warn(level, "Bateria muito fraca", "Ligue o carregador", "red", 0)
      } else if (armed20 && level <= 20) {
        armed20 = false
        warn(level, "Bateria fraca", "Ligue o carregador em breve", "amber", 8000)
      }
    } else {
      sensors.drop("battery-low")
      if (armedFull && charging && level >= 100) {
        armedFull = false
        sensors.put({ id: "battery-full", source: "battery", kind: "activity", priority: "info",
          icon: "battery-full", title: sensors.tr("Bateria carregada"), detail: sensors.tr("Pode tirar da tomada"),
          mini: "100%", color: "green", state: "done", expiresAt: Date.now() + 8000 })
      }
    }
  }

  // ms 0: stays (sticky) until the charger is plugged in
  function warn(pct, title, detail, color, ms) {
    var e = { id: "battery-low", source: "battery", kind: "activity", priority: "timed", icon: "battery-low",
      title: sensors.tr(title), detail: sensors.tr(detail), mini: pct + "%", color: color, state: "waiting" }
    if (ms > 0) e.expiresAt = Date.now() + ms
    else e.sticky = true
    sensors.put(e, true)
  }

  onLevelChanged: check()
  onUnpluggedChanged: check()
  onChargingChanged: check()
  onActiveChanged: { started = false; check() }
  Component.onCompleted: check()
}
