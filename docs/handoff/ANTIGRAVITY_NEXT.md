# Antigravity: next job

**Status:** CHANGES NEEDED
**Job:** 2. Two new rooms and free conversation
**Branch:** `feat/rpg-job-2-lounge-library`, a new branch from the latest `rpg`
**Pull request into:** `rpg`

## Changes needed on pull request #178, second round

Reviewed at head commit `3edb8f4`. Very good work. The last spoken line is visible in every list now: 24 full playthroughs with real key and gamepad events, 636 lists, none hidden, no row cut in half, no dead end, and all 83 saves came back right. The shelves, the fire, the portrait and the books are good too. Keep all of it. Three things are left.

Push to the same branch, `feat/rpg-job-2-lounge-library`. **Merge the latest `rpg` into it first.** The story on `rpg` has grown since your last merge.

1. **GitHub's check fails, and this stops the merge.** On your branch alone, both suites pass. Merged with `rpg`, two tests fail (1545 passed, 2 failed), because the second half of Case Six uses rules that the loader does not know yet. They are explained in `data/rpg/README.md` on `rpg`. Support them in the game and check them in the validator:
   - `trust` in `requires`: the least trust the player must have, such as `{"clara": 4, "gedney": 4}`.
   - `unless` in `requires`: holds another `requires`, and is met only when that one is not met.
   - `count_of` in `requires`: `n`, and a list `of` other `requires`. Met when at least `n` of them are met.
   - `requires` on a scene: skip the scene if it is not met.
   - `next` may be `END_GAME`.
   - These may be nested, so check them with the same function at every depth. `requirements_met` needs the trust values as well as the clues and flags. Add a small test for each rule, met and not met.
   - Before you push, run both suites on your branch **after** the merge with `rpg`. Then wait for GitHub's check and see that it is green.
2. **The library windows still show white shapes outside the stone.** The mask has no effect that can be seen: the edges are still straight, on High and on Low. I colored the parts to find the cause. The shapes are the `WindowSky` quads, 0.48 x 0.44 at a height of 2.84 and 0.24 x 0.26 at a height of 3.17, at z = -3.16. They lie behind the stone arch, and the camera looks from the side, so it sees them past the edge of the arch. A mask made for a view from the front cannot hide that. Cut the panes as real geometry that sits inside the arch opening, or fill the wall around each arch with stone, or remove the upper panes. Then look at `library_high_1080p.png` at full size, above and beside all four arches. The test `sky_masked` passes while the fault is there, so replace it with one that would fail today.
3. **The desk lamps in the library do not look like lamps.** The green smear is gone, which is right. What is left reads as two brass discs with a thin green line between them, like a cable reel. Give each lamp a full green glass shade, a half cylinder over the bulb, that glows softly from inside. There are three: two on the reading table and one on the card catalog.

Send new pictures of the library: wide, on High and on Low, and one close picture of the reading table with a window behind it.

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
