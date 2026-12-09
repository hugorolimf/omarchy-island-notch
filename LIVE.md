# Live activities: the contract

Anything that wants a place in the notch (a long task, Claude asking for
permission, the network dropping, a headset connecting) hands it a **live
entry**. The notch decides where it goes: the whole notch, one of the two small
slots beside it, a badge at its edge, or a card. Producers never draw anything.

## Where entries live

- Other processes: one JSON file per entry in `$XDG_RUNTIME_DIR/island-notch/live/<id>.json`
  (folder 0700). Write it atomically (temp file + rename). Delete the file to remove it.
  The helper `island-live` (next to this file) does all of this.
- Inside the shell (QML, on the notch root): `liveSet(entry)`, `liveDrop(id)`,
  and the merged list `liveEntries`. In-process entries are never written to disk.

## An entry

| field | meaning |
|---|---|
| `id` | unique, `[a-z0-9._-]`; also the file name |
| `source` | who sent it: `claude`, `progress`, `network`, `morning`, `battery`, `bluetooth`, `privacy`, `focus`, `shelf`… |
| `kind` | `activity` (competes for the notch), `badge` (a small static mark at the notch's right edge, never takes the notch), `card` (opens once as a big card, like the weather card) |
| `priority` | `critical` (waits for you: a permission, a question), `live` (something you started, running now), `timed` (has a deadline), `info` (passive: battery, headset, network back) |
| `icon` | a name from `Icons.js` |
| `title`, `detail` | the two lines; `detail` may be empty |
| `mini` | at most 8 characters for the small slot: `42%`, `02:14`, `3/7` |
| `body` | longer text shown when expanded (a command, a file list) |
| `progress` | 0..1, or -1 for indeterminate, or absent |
| `state` | `running`, `waiting`, `done`, `failed` |
| `color` | optional, only for state: `red`, `amber`, `green`, `blue` |
| `created` | ms since epoch |
| `expiresAt` | ms; the notch drops it after this |
| `sticky` | stays until answered or removed |
| `actions` | `[{id, label, style: "primary"/"danger"/"plain"}]`: buttons |
| `question` | `{text, multi, options: [{id, label, description}], allowOther}`: options to pick, one or several |
| `questions` | a list of `question` objects, answered together (Claude's AskUserQuestion can ask up to four) |
| `lines` | `[{label, value}]` for a card |
| `open` | optional command (array) run when the entry is clicked |

## Answers

When you press a button, pick options, or dismiss an entry, the notch writes
`$XDG_RUNTIME_DIR/island-notch/live/<id>.reply.json`:

```json
{"id": "…", "action": "allow", "answers": [["opt-a"], ["x", "y"]], "other": ["", "free text"], "at": 1765110000000}
```

`action` is the button id, `"answer"` for a question, or `"dismiss"`.
`answers[i]` and `other[i]` belong to `questions[i]` (or to `question`, at 0).
The notch hides the entry at once; the producer deletes both files.
A producer never brings back an entry the user dismissed for the same reason.

## How the notch picks

1. Dictation, the voice assistant, volume/brightness and a fresh notification
   take the notch for a moment, as before.
2. The rest is one queue: `critical` > `live` > `timed` > `info`, newest first
   inside each. Screen recording and media playing count as `live`, Claude at work as `live`,
   a reminder as `timed`.
3. The first takes the notch; the next two sit beside it, small, each showing
   one figure (`mini`, the cover, the step).
4. Nothing moves on its own: a change animates once, then everything stays still.
