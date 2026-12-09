.pragma library

// Pure helpers for the notch's focus mode and notification summaries
// (FocusGate.qml, DigestGate.qml, HaikuSummary.qml): what a notch payload
// looks like, which notifications may be summarized, and the text of the
// summary cards. Nothing here touches files or processes.

// Notifications of one app inside this window count as one burst.
var WINDOW_MS = 600000
// From this many unread notifications of one app, the notch shows a summary.
var MIN_GROUP = 3
// A focus batch this big is summarized too (smaller ones are only listed).
var BIG_BATCH = 5
// The burst settles this long before it is summarized (a burst arrives at once).
var SETTLE_MS = 2500
// More of the same burst after its card: a new card at most this often
// (fewer Haiku calls, and the card does not come back at every message).
var REPEAT_MS = 45000

// The notch's own payload, from the `notify` IPC, NotchBridge or the
// notification server. `plain` strips markup (the notch's root.plain).
function normalize(n, plain) {
  return {
    app: String(n.app || ""),
    title: plain(n.title),
    body: plain(n.body),
    icon: String(n.icon || ""),
    desktopEntry: String(n.desktopEntry || ""),
    copy: n.copy === undefined || n.copy === null ? "" : String(n.copy),
    open: Array.isArray(n.open) ? n.open.map(function(a) { return String(a) }) : null,
    kind: String(n.kind || ""),
    uid: String(n.uid || ""),
    urgent: n.urgent === true,
    sticky: n.sticky === true,
    openLabel: String(n.openLabel || ""),
    reply: n.reply === true,
    replyHint: String(n.replyHint || ""),
    actions: Array.isArray(n.actions) ? n.actions.filter(function(a) { return a && a.label && Array.isArray(a.open) }).slice(0, 2)
      .map(function(a) { return { label: String(a.label), open: a.open.map(function(x) { return String(x) }) } }) : []
  }
}

// Claude Code (claude-notch-notify sends as "Claude") and the voice
// assistant: never grouped, never summarized.
function isOwnApp(app) {
  return /^(claude|claude code|assistente|assistant)$/i.test(String(app || "").trim())
}

var SECRET_WORDS = /(senha|password|passcode|passphrase|c[oó]digo de (verifica|seguran|acesso|confirma)|verification code|security code|one[- ]time|\botp\b|\b2fa\b|\bmfa\b|token|autentica|authenticat|\bpin\b)/i
var CODE_WORDS = /(c[oó]digo|code|\bpin\b|token|verifica|verif|login|acesso|access)/i

// A verification code or a password: the notch offers it to copy (`copy`),
// or the text speaks of one. Never sent to the Haiku, never listed in full.
function looksSecret(p) {
  if (!p) return true
  if (p.copy) return true
  var text = String(p.title || "") + " " + String(p.body || "")
  if (SECRET_WORDS.test(text)) return true
  return /(?:^|\D)\d{4,8}(?!\d)/.test(text) && CODE_WORDS.test(text)
}

// Can this notification join a summary? Urgent and sticky ones (waiting on
// you) always show on their own.
function summarizable(p) {
  return !!p && p.app !== "" && p.kind !== "digest" && !p.urgent && !p.sticky
    && !isOwnApp(p.app) && !looksSecret(p)
}

function clip(text, max) {
  var t = String(text || "").replace(/\s+/g, " ").trim()
  return t.length > max ? t.slice(0, max - 1) + "…" : t
}

// What goes to the Haiku, on its stdin: one line per notification.
function haikuInput(items, withApp) {
  var lines = []
  for (var i = 0; i < items.length && lines.length < 20; i++) {
    var p = items[i]
    if (!summarizable(p)) continue
    var head = (withApp ? p.app + " — " : "") + clip(p.title, 80)
    lines.push("- " + head + (p.body ? ": " + clip(p.body, 200) : ""))
  }
  return lines.join("\n")
}

// The short list on the card: "• title" (or "• App · title" for a focus
// batch); a secret reads only as its app.
function listLines(items, withApp, secretLabel, moreLabel) {
  var lines = []
  var max = 12
  for (var i = 0; i < items.length && i < max; i++) {
    var p = items[i]
    var what = looksSecret(p) ? secretLabel : clip(p.title || p.body, 70)
    lines.push("• " + (withApp ? clip(p.app, 24) + " · " : "") + what)
  }
  if (items.length > max) lines.push(moreLabel.replace("%1", String(items.length - max)))
  return lines.join("\n")
}

// The Haiku's answer, as a line or two of plain text.
function cleanSummary(text) {
  var t = String(text || "").replace(/[*_`#>]/g, "").replace(/\s+/g, " ").trim()
  if (t.length < 8) return ""
  return clip(t, 320)
}

// The app that a payload belongs to, as a key.
function appKey(p) {
  return String(p && p.app || "").trim().toLowerCase()
}
