# Antigravity: next job

**Status:** READY
**Job:** 1C. Light and finish for the Study
**Branch:** `feat/rpg-job-1c-study-light`, a new branch from the latest `rpg`
**Pull request into:** `rpg`

Job 1B (#175) is merged, at Paul's request. Do not push to its old branch. The room works and the additions are good. It is still too dark for the visual standard, so this short job finishes it before new rooms start.

Read `AGENTS.md` and `docs/handoff/VISUAL_STANDARD.md` first. The concept pictures are in `docs/handoff/concept/`. Where files disagree, `AGENTS.md` and this file win.

Keep the open door, clock, radiator, rain shadow, closer talking shot, panel, dice, High and Low, and the new camera code. Do not change the story, the rules or the controls.

## Build

1. **Raise the light in the whole room.** In the 1920x1080 picture from #175, 71% of the pixels are almost black (below 16 of 255), and the middle value is 8. In `concept/northwing-1-explore-the-study.jpg` those figures are 10% and 38. Aim for no more than 35% almost black and a middle value of 20 or more, on High and on Low. Keep the lamp as the main light and keep the corners darker than the desk. Darker than the desk still means that furniture and walls can be made out.
2. **Dyer must stand out everywhere he can walk.** Beside the trunk he nearly vanishes, and in the 320x180 and gray pictures he is lost even at the desk. Light him, or what is behind him, so that he is the first thing seen at the desk, the window, the trunk and the door.
3. **Light the trunk shot.** 90% of its left half is almost black. Give it a reason for light, such as the wall lamp that is already there. The trunk's metal straps now show as bright blue. Make them read as dark iron.
4. **Remove the pale outline on Dyer.** At the trunk and the door a thin white line runs around his legs and shoes, and a flat pale plate shows under each shoe. His collar has a torn white edge at the back of the neck. White edges are on the "Never" list.
5. **Fix the trousers.** Both men's legs change shade in a hard line at the knee.
6. **Remove the small bright red bar** below Gedney's book, at the front of his coat. If it is a bookmark, make it dull cloth that hangs from the book.
7. **Quiet the doorway.** The brass strip on the floor and the plate along the bottom of the open door are the brightest things on that side, and the plate's texture is blotchy. Dull them. Let the hallway lamp show, so that the opening reads as a lit hall and not as a black hole.
8. **Make the foreground chair readable.** The chair, table and right-hand bookcase are almost invisible. They should be a dark shape against a lighter floor.
9. **Don't search the whole room on every game change.** `_on_state_changed` calls `apply_graphics_quality`, which walks every node each time. Call it only when the setting changes or a room is built.

## Finished when

Every item above is done, the "Never" list is clear, and both test suites pass. Send new pictures: the room at 1920x1080 on High and Low, the 320x180 and gray copies, and the desk, window, trunk and door shots at 1280x720. In the pull request, give the share of almost-black pixels for each. Include a before-and-after pair. Do not loosen a test.

## Keep working

Dyer stays in view everywhere he can stand, clear of the control strip, and he and the thing he is using stay left of the dialogue panel. The tests from Job 1 cover this. If the camera or the floor changes, keep those tests and make them pass. Do not loosen them.

## Coming next, not now

1. Job 2: the Faculty Lounge, the Orne Library and the caseboard.
2. Job 3: Case One's second half.
