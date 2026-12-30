# Antigravity: next job

**Status:** CHANGES NEEDED
**Job:** 1. The Study, playable from start to finish
**Branch:** `feat/rpg-job-1-study` (pull request #174, still open)
**Pull request into:** `rpg`

Read `AGENTS.md` and `docs/handoff/VISUAL_STANDARD.md` first. `docs/RPG_PLAN.md` is the background. Where they disagree, `AGENTS.md` and this file win.

## Changes needed (reviewed at `ed6fb51`, December 29, 2026)

This is good work. Both suites passed, the scene plays from start to finish with real key, mouse and gamepad events, and a save made by closing the window mid-scene came back intact. Seven things to fix on the same branch. First merge the latest `rpg` into it.

1. **Dyer can walk out of the picture.** At about x 10, z 3.2 he is completely off screen. Limit the walkable floor, or move the camera, so that his whole body is in view everywhere he can stand and never under the control strip.
2. **The trunk scene hides Dyer and the trunk.** The dark side of the dialogue panel covers both. Whenever the panel is open, Dyer and the thing he is using must be in the clear left part of the picture. An eased shift of the camera is fine.
3. **A name is wrong in the journal.** The trust list gives Clara the wrong surname. Names now live in `data/rpg/speakers.json`. Read them from there and delete `SPEAKER_NAMES` from the code.
4. **NEW CASE erases a saved case without asking.** On a slot that is in use, ask first, the way the classic game does. Cancel is the default.
5. **The journal works only with a mouse.** With a keyboard or gamepad, nothing in it can be selected, so a gamepad player cannot reach "Save & Return to Title." Give it a starting focus and let every button be reached.
6. **An orange patch sits on Dyer's back.** It is the end of the scarf, and this camera shows it from behind for most of the scene. Fix the scarf so that it reads as cloth around his collar, or remove the back piece in the RPG.
7. **The title screen still describes the old game.** Replace the line under the title with: "Arkham, October 1931. A professor of geology, a locked drawer, and a report he must confirm by Wednesday." Show the RPG's keys at the bottom, not Jump and Dash.

**Tests to add:** one for each of items 1 to 5. In the walking test, stand Dyer at each corner of the floor and check that his head and feet are inside the picture. Send real events with `Input.parse_input_event`, and press on-screen buttons with a mouse click at their position. Do not call `_unhandled_input` or emit `pressed` directly.

**Finished when** all seven are fixed, both suites pass, and the pull request shows new pictures of the trunk scene, the journal, Dyer from behind, and the title screen. The richer look comes next, in Job 1B, so do not start it here.

The original job follows, for reference.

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
- `data/rpg/speakers.json` holds the names to show. `data/rpg/clues_case_one.json` holds the clues and `data/rpg/start.json` the starting skills and trust.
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
