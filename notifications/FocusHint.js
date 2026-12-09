.pragma library

// A notification may say which terminal it came from (claude-notch-notify):
// the hint x-island-focus = "<window address>|<tmux pane>". Only that data
// travels; the notch builds the command itself, and a value that is not a
// plain window address or pane id is dropped. So a sender can at most bring
// a window (and its tmux pane) forward — never run anything.

function parse(value) {
  var parts = String(value || "").split("|")
  var address = /^0x[0-9a-fA-F]{4,20}$/.test(parts[0] || "") ? parts[0] : ""
  var pane = /^%[0-9]{1,6}$/.test(parts[1] || "") ? parts[1] : ""
  return address || pane ? { address: address, pane: pane } : null
}

// Brings the window forward even when it is minimized, hidden on another
// workspace or behind others: windowing_present (the Hyprland windowing
// script) restores it; without that script, a plain focus.
function argv(target) {
  if (!target) return null
  var lua = 'if windowing_present then windowing_present("@A@") '
    + 'else hl.dispatch(hl.dsp.focus({ window = "address:@A@" })) end'
  return ["bash", "-c",
    'if [ -n "$2" ]; then tmux select-window -t "$2"; tmux select-pane -t "$2"; fi; '
    + '[ -n "$1" ] && hyprctl eval "$3" >/dev/null; exit 0',
    "--", target.address, target.pane, lua.replace(/@A@/g, target.address)]
}
