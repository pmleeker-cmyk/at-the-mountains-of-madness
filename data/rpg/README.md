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
| `talk` | On a choice group: the person being talked to. The player may also show this person a clue. See `docs/handoff/JOB_2_NOTES.md` |
| `check` | The skill, the difficulty, and where to go on a pass or a fail |
| `requires` | Clues or flags the player must have (`has`), must not have (`lacks`), must have at least one of (`any`), or must have at least two of (`two_of`). Clue IDs are a letter and a number, such as `A1`. Everything else is a flag. On a choice, hide the choice if this is not met. On a line with no `variant_of`, skip the line and go to its `next` |
| `variant_of` | When `next` points at a line with `variant_of`, show the one line in that set whose `requires` is met |
| `room` on a line | Fade to this room before showing the line. Do nothing if the player is already there |
| `effects` | Applied when the line is shown: `clue`, `trust` with `delta`, `flag`, `open` (a screen) or `prove` (a conclusion) |

`requires` may also hold these, from Case Six on. All parts of one `requires` must be met.

| Key | Meaning |
|---|---|
| `trust` | The least trust the player must have, such as `{"clara": 4, "gedney": 4}` |
| `unless` | Holds another `requires`. Met only when that one is not met |
| `count_of` | `n`, and a list `of` other `requires`. Met when at least `n` of them are met |

A scene may have `requires`. Skip the scene if it is not met. Each player gets exactly one of Scenes 37 to 41. `next` may be `END_GAME`: the game is over. Show the last line for a while, then the credits, then the title.

An effect of `prove` proves the conclusion even if fewer than two clues are held.

An effect of `clue` may have `as`, such as `{"clue": "G3", "as": "G3_CLARA"}`. The clue counts as `G3`, but the journal shows the title and summary of `G3_CLARA`, because another person told it.

`speakers.json` holds the name to show for each speaker ID. Read names from it, in the dialogue panel and in the journal. Never write them in code.

`clues_case_two.json` to `clues_case_six.json` list most clues without their conclusion. Show such a clue in the journal as an ordinary note, with no hint about what it means. The conclusions in `clues_case_five.json` and `clues_case_six.json` are proved by the script. Never show a title before that. Where a conclusion is proved, the script also sets a flag such as `proved_g`.

In Case Two, `mercer_ally` wins over `mercer_hostile`. From Case Three on, ignore `mercer_hostile`. Every player then has exactly one of `mercer_ally`, `voyage_log_confessed` and `voyage_log_denied`.

From Case Four on, companions add 1 to a skill, in the odds shown and in the roll: `crew_pabodie` to Mechanics, `crew_wilmarth` to Occultism, `crew_danforth` and `crew_mercer` to Fieldcraft. A skill never gets more than 1 in this way.
