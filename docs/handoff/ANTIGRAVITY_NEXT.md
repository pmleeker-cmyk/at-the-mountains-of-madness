# Antigravity: next job

**Status:** READY
**Job:** 1. The Study, playable from start to finish
**Branch:** `feat/rpg-job-1-study`, from the latest `rpg`
**Pull request into:** `rpg`

Read `AGENTS.md` first. `docs/RPG_PLAN.md` is the background. Where they disagree, `AGENTS.md` and this file win.

## Goal

A player opens the game, starts the new case and plays Scene 1 in Dyer's study to its end. It takes about three minutes. It should look like `docs/handoff/concept/northwing-1-explore-the-study.jpg`, and talking should look like `northwing-2-talk-to-armitage.jpg`. The pictures show the look. The words come from the data files.

## Build

1. **Start.** The title screen's main button starts the case. A smaller "Classic expedition" button still opens the old game.
2. **Room.** Use the existing study from `campus_rooms.gd`. Deepen its floor so that Dyer can walk in both directions, and stop him walking through furniture.
3. **Camera.** One fixed camera, set to one side and looking down about 30 to 35 degrees. The sample in `RPG_PLAN.md` is too close to side-on. Dyer must never be hidden behind furniture. No white edges or missing walls may show.
4. **Things to use.** The desk drawer, Lake's trunk, the window and Whitmore's letter get a label when Dyer is near. Each label runs the matching choice in the S1-030 group. When the player uses the letter to end the evening, Gedney arrives at the door.
5. **Dialogue panel.** On the right, over a dark fade, with the room still visible. Earlier lines dim. Choices are numbered and work with mouse, keyboard and gamepad. "thinks" and "examine" lines are in italics with no speaker name, and "says" lines have quotation marks and the name.
6. **Skill checks.** The choice shows the skill, the difficulty and the exact chance, such as "Fieldcraft 3 against 8: 83% chance". After the choice, show both dice, the sum, and Passed or Failed.
7. **Journal.** Clues found, skills and trust changes. The caseboard comes in Job 2.
8. **Saving.** Save at the start of each scene and on quit, in separate RPG slots. Continue must return to the right place with clues, trust and used choices intact.
9. **Gedney.** Build a simple model with the same Blender pipeline as the other faculty. He is a graduate student in a damp wool overcoat and thin gloves, gentle and tired. Nothing about him looks monstrous.
10. **End of scene.** Fade to a card that reads "October 13, 1931, morning", then return to the title.

## Data

- `data/rpg/case_one_first_half.json` holds Scenes 1 to 3. Build only Scene 1 now, but write the loader for all three.
- `data/rpg/clues_case_one.json` holds the clues and `data/rpg/start.json` the starting skills and trust.
- Use these files as they are. They replace the dialogue and clue formats in `RPG_PLAN.md`.
- `next` is the line that follows. `END` ends the scene.
- When `next` points at a line with a `group`, show every choice in that group.
- A choice with `once` disappears after it is used.
- `check` holds the skill, the difficulty and where to go on a pass or a fail.
- `effects` are applied when the line is shown.
- `spoken: true` means Dyer says the choice aloud. Show it as his line.

## Also in this job

- Correct `docs/RPG_PLAN.md`: Halvorsen plus two companions, one clue is a lead, and the data format above.
- Add `data/rpg/*.json` to the export filters and confirm that the exported build can read the files.
- Make the GitHub checks run on pull requests into `rpg` as well as `main`.

## Tests

- Check every data file: no missing targets, no dead ends, and every line reachable.
- Check the odds against all 36 dice results.
- A bot plays Scene 1 with player inputs only, once with a passed check and once with a failed one.
- Save during the scene, quit, continue and finish.
- The existing suites still pass.

## Finished when

The tests pass and the pull request shows screenshots of the study, a choice with odds, a dice result, Gedney at the door and the journal. List anything you left out or were unsure about.

## Coming next, not now

1. Job 1B: the look of the Study (`docs/handoff/JOB_1B_STUDY_LOOK.md`). It comes before Job 2, so that every later room has a standard to match.
2. Job 2: the Faculty Lounge, the Orne Library and the caseboard.
3. Job 3: Case One's second half.
