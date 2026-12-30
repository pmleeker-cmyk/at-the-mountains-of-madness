# Antigravity: next job

**Status:** CHANGES NEEDED
**Job:** 2. Two new rooms and free conversation
**Branch:** `feat/rpg-job-2-lounge-library`, a new branch from the latest `rpg`
**Pull request into:** `rpg`

## One line left on pull request #178

Reviewed at head commit `408f1d9`, on the branch and merged with the latest `rpg`. The new story rules work in the game, the validator finds no errors in the whole story, and the library windows are clean on High and on Low. 24 full playthroughs with real key and gamepad events found no hidden line and no dead end, and all 83 saves came back right. The playthrough suite passes (98). Thank you.

1. **One test is wrong, and it stops the merge.** `RPG Job 2 (Loader Rules)` fails with `case_six=false` (1546 passed, 1 failed), here and in GitHub's check. The game is right. In `tests/suites/test_rpg_job2_lounge_library.gd`, `end_game_probe` is a new `RpgState` that was never made active, so `advance_line()` returns at its first line and `game_ended` stays false. Add this after `end_game_probe._ensure_loaded()`:

   ```gdscript
   end_game_probe.active = true
   ```

   I tried exactly this on the merged code, and all 1547 tests pass. Merge the latest `rpg` first, run both suites, push, and then wait until GitHub's check is green.
2. **If it is quick, in the same push: the desk lamps up close.** From the game's camera they are good now. In the close picture, the glass is about half as tall as the brass discs, it is so bright that the green turns white, and a thin green line from the old shade floats above it. Make the glass as large as the discs, make it a deeper green with less glow, and hide the old line. This does not stop the merge.

Everything below is the job as it was first written.

Job 1B is finished: #175 and #176 are merged. Thank you. The study is now the room that every other room is measured against. Do not push to the old branches.

Pull request #177 is a second version of work that #176 had already finished. It will not be merged. Do not push to it, and do not take anything from it. It does not stop you from starting this job.

Read `AGENTS.md`, `docs/handoff/VISUAL_STANDARD.md` and `docs/handoff/JOB_2_NOTES.md` first, then `data/rpg/README.md`. The concept pictures are in `docs/handoff/concept/`. `northwing-2-talk-to-armitage.jpg` shows the library. Where files disagree, `AGENTS.md` and this file win.

## Goal

The player goes from Scene 1 to the end of Scene 3 without a break, and talks freely with two new people in two beautiful rooms.

## First, five small repairs in the study

1. The dark patch behind the room's name and date ends in a hard straight line, about 155 px from the top. It shows in the trunk, door and window shots. `RpgDlgHeaderBackdrop` still has some darkness at its lower edge. Make it fade to nothing before it ends, on every side. Check `RpgExploreHeaderBackdrop` too.
2. The wall lamp beside the trunk lights the wall, but its own glass looks gray and unlit. Make it glow.
3. The brass plates on the door beside the trunk still have the blotchy texture. Use the quiet bronze that you made for the hall door.
4. `dyer_key.light_specular` is set to 0.08 for the RPG and never set back. Restore it when the RPG ends.
5. In the action game, `dyer_rim` moved from a height of 1.55 to 1.62. Put it back. Changes for the RPG must not alter the action game.

## Build

1. **Scenes 2 and 3.** Play them from `data/rpg/case_one_first_half.json`, straight after Scene 1. Fade slowly between rooms, with the new date and time. Each scene's `room`, `date`, `time` and `description` are in the file. Move the end card to the end of Scene 3.
2. **The Faculty Lounge** (`lounge`, Scene 2, morning). A low coal fire is the main light, and pale October sun is the cool one. Leather chairs, a portrait of a former dean, cups that people have left behind, a newspaper on a stick. It should feel warm and a little stuffy.
3. **The Orne Library** (`library`, Scene 3, afternoon). Tall arched windows, gold dust in the light, iron railings, long tables and the dark stacks behind. It should feel larger than the player, and quiet.
4. **Dr. Evelyn Mercer.** A new character model. She is the university's chief physician: crisp, upright and unsentimental, in a plain dark suit, with a black medical satchel. Match the finish of the visitor in Scene 1. Give her a silhouette that nobody else has.
5. **Dr. Henry Armitage.** `char_armitage.glb` exists. Raise it to the same finish. He is seventy-four, and he holds a folio under his arm.
6. **Shots.** One fixed camera for each room, and a closer eased shot for each conversation. The camera must come from the data's room and the person being spoken to, never from line numbers.
7. **Free conversation.** Build sections 1, 2 and 3 of `JOB_2_NOTES.md`: questions in any order, showing something from the journal, and the new lines for Scene 1. The words are ready in `data/rpg/show_clues.json` and `docs/handoff/job_2_scene_one_lines.json`.
8. **The loader.** It must understand everything in `data/rpg/README.md`, including `variant_of`, `any`, and a line that is skipped when its `requires` is not met. Load every case file and every clue file, and let the validator check all of them. Only Scenes 1 to 3 are played in this job.

If anything in Scenes 2 or 3 asks for a room or an object that you cannot build well, say so in the pull request. Do not leave it out without a word.

## Finished when

- A new player can start the case, play Scenes 1, 2 and 3 in every way, and reach the end card.
- Saving and continuing works in the middle of each scene, in each room, and in the middle of a list of questions. Saves from the current version still load.
- Every room meets `VISUAL_STANDARD.md`, and nothing on its "Never" list can be seen. No more than 35% of a room's picture is almost black (below 16 of 255), on High and on Low.
- Both suites pass, with the new tests listed in `JOB_2_NOTES.md`. Tests use real key, mouse and gamepad events, and choose by line ID.
- Dyer stays in view everywhere he can stand, clear of the control strip. In a conversation, he and the other person stay left of the panel. Test this for both new rooms, as Job 1 does for the study. Do not loosen a test.

## Pictures for the pull request

For each new room: 1920x1080 on High and on Low, 320x180 and gray, with no story text. Then the study's trunk and door shots again, for the repairs. Put pictures with story text at the end, under SPOILERS, in a collapsed block. Give the frame time of each room on High and on Low.

## Coming next, not now

Paul plays Job 2 before Job 3 starts. Do not start Job 3 until this file says READY for it.

1. Job 3: Case One's second half, and the caseboard. The caseboard moved there, because Scene 5 is where the player first needs it.
2. Job 4: Case Two.
