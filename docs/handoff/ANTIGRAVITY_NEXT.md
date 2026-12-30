# Antigravity: next job

**Status:** CHANGES NEEDED
**Job:** 2. Two new rooms and free conversation
**Branch:** `feat/rpg-job-2-lounge-library`, a new branch from the latest `rpg`
**Pull request into:** `rpg`

## Changes needed on pull request #178

Reviewed at head commit `5e597a1`. Both suites pass (1546 and 97), on the branch and merged with the latest `rpg`. 24 full playthroughs with real key and gamepad events found no dead end, and every save came back right. The two rooms, both people, the clue list and the five repairs in the study are good. Keep all of it.

Push these changes to the same branch, `feat/rpg-job-2-lounge-library`. Merge the latest `rpg` into it first.

1. **The last spoken line is hidden. This one stops the merge.** When a list of choices appears, the text above it is not scrolled to the end. In 303 of 386 lists, the last line could not be read. After a question, the player often never sees the answer. `spoiler_s3_library_armitage_720p.png` shows it too. The cause: `_scroll_transcript_bottom` runs in the same frame as `_fit_choices_scroll_height`, before the new layout exists, so it scrolls to the old end. Waiting two process frames before reading `max_value` fixed it in a trial (0 of 165). Do it in a way that does not flicker, and scroll again whenever the size of either area changes. The same fault cuts plain lines that have no choices.
2. **Test it with real frames.** For every list in Scenes 1 to 3, wait for the layout, then check that the whole last line is inside the visible area. Check it after an answer, after showing a clue, and after continuing a saved game. The present tests step the game without a layout pass, so they cannot see this.
3. **The seventh choice is cut in half** at the lower edge at 1280x720. Show whole rows only. If the list has to scroll, make it plain that there is more below. The last spoken line must stay visible at the same time.
4. **White edges in the library.** In the wide shot, on High and on Low, the front edges of the shelves in the middle shine pure white, and so does the edge of the gallery floor. White edges are on the "Never" list. Dull the wood, or move the light that hits it. The closer talking shot is fine.
5. **The library windows.** White shapes stick out past the pointed tops of the windows. Keep the sky inside the stone.
6. **The green lamps in the library.** The glow sits above and to the right of each shade, like a smear. Put it on the shade.
7. **Three small things in the lounge.** The sparks from the fire are square. The dean's face in the portrait looks like a cartoon, with round staring eyes: make it a dim, serious oil painting. One small pile of books lies alone in the middle of the empty floor on the right: move it to a table.
8. **The loader must not list the files by name.** The whole story is on `rpg` now, to the last scene, and more conversation is coming. Read every `case_*.json` and `clues_case_*.json` in `data/rpg/`. `data/rpg/README.md` has grown. Support and validate everything in it: `two_of`, `trust`, `unless` and `count_of` in `requires`, `requires` on a scene, `END_GAME`, and `as` in a `clue` effect, with `counts_as` in the clue file. Tests must not expect a fixed number of scenes or clues.

Send new pictures of the library (wide, High and Low), the lounge fire and portrait, and one talk in each new room after a question has been answered.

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

1. Job 3: Case One's second half, and the caseboard. The caseboard moved there, because Scene 5 is where the player first needs it.
2. Job 4: Case Two.
