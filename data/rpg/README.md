# RPG data format

This folder holds approved story text. Do not change the words. SPOILERS: Paul should not read these files.

Each case file has `scenes`. Each scene has a `room`, a `start` line and `lines`.

| Key | Meaning |
|---|---|
| `type` | `thinks`, `examine`, `says` or `choice` |
| `spoken` | On a choice: true means Dyer says it aloud |
| `next` | The line that follows. `END` ends the scene |
| `group` | When `next` points at a line with a `group`, show every choice in that group |
| `once` | The choice disappears after it is used |
| `check` | The skill, the difficulty, and where to go on a pass or a fail |
| `requires` | Clues the player must have (`has`) or must not have (`lacks`) |
| `variant_of` | When `next` points at a line with `variant_of`, show the one line in that set whose `requires` is met |
| `room` on a line | Fade to this room before showing the line |
| `effects` | Applied when the line is shown: `clue`, `trust` with `delta`, `flag`, `open` (a screen) or `prove` (a conclusion) |

An effect of `prove` proves the conclusion even if fewer than two clues are held.
