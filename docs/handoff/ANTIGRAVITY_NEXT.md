# Antigravity: next job

**Status:** CHANGES NEEDED
**Job:** 1B. The look of the Study
**Branch:** `feat/rpg-job-1b-study-look`, the branch you already have
**Pull request into:** `rpg` (update #175, don't open a new one)

## Changes needed on #175

Reviewed at `35e7f19`. Both suites pass (1535 and 91), saving and continuing work, and nothing is outside the job. Keep the open door, clock, radiator, rain shadow, closer talking shot, panel, dice, High and Low, and the new camera code. The room itself is too dark to merge.

1. **Raise the light in the whole room.** In your 1920x1080 picture, 71% of the pixels are almost black (below 16 of 255), and the middle value is 8. In `concept/northwing-1-explore-the-study.jpg` those figures are 10% and 38. Aim for no more than 35% almost black and a middle value of 20 or more, on High and on Low. Keep the lamp as the main light and keep the corners darker than the desk. Darker than the desk still means that furniture and walls can be made out.
2. **Dyer must stand out everywhere he can walk.** Beside the trunk he nearly vanishes, and in the 320x180 and gray pictures he is lost even at the desk. Light him, or what is behind him, so that he is the first thing seen at the desk, the window, the trunk and the door.
3. **Light the trunk shot.** 90% of its left half is almost black. Give it a reason for light, such as the wall lamp that is already there. The trunk's metal straps now show as bright blue. Make them read as dark iron.
4. **Remove the pale outline on Dyer.** At the trunk and the door a thin white line runs around his legs and shoes, and a flat pale plate shows under each shoe. His collar has a torn white edge at the back of the neck. White edges are on the "Never" list.
5. **Fix the trousers.** Both men's legs change shade in a hard line at the knee.
6. **Remove the small bright red bar** below Gedney's book, at the front of his coat. If it is a bookmark, make it dull cloth that hangs from the book.
7. **Quiet the doorway.** The brass strip on the floor and the plate along the bottom of the open door are the brightest things on that side, and the plate's texture is blotchy. Dull them. Let the hallway lamp show, so that the opening reads as a lit hall and not as a black hole.
8. **Make the foreground chair readable.** The chair, table and right-hand bookcase are almost invisible. They should be a dark shape against a lighter floor.
9. **Don't search the whole room on every game change.** `_on_state_changed` calls `apply_graphics_quality`, which walks every node each time. Call it only when the setting changes or a room is built.

Send new pictures: the room at 1920x1080 on High and Low, the 320x180 and gray copies, and the desk, window, trunk and door shots at 1280x720. In the pull request, give the share of almost-black pixels for each. Run both suites again. Do not loosen a test.

The rest of this file is the original job, for reference.

Read `AGENTS.md` and `docs/handoff/VISUAL_STANDARD.md` first. The concept pictures are in `docs/handoff/concept/`. Where files disagree, `AGENTS.md` and this file win.

## Goal

Make Dyer's study the most beautiful room in the game. Every later room will be measured against it. Do not change the story, the rules or the controls.

## Build

1. **Composition.** Adjust the camera, furniture and props for this one view. Give it a dark foreground shape, the desk and Dyer in the middle, and the window beyond.
2. **Light.** The green desk lamp is the main light and the rain-blue window is the cool one. The corners fall into shadow. Try baked and real-time bounced light, keep the better one, and say why.
3. **Air.** Faint light through dust around the lamp and window. Rain running down the glass, with its moving shadow on the floor.
4. **Life.** The clock's pendulum, embers or a radiator's shimmer, and the lamp's slight flicker.
5. **Materials.** Rework the wood, brass, leather, paper, rug and glass so that each catches light differently at this camera distance.
6. **Dyer and Gedney.** Improve their faces, hands and coats for the talking shot. Add breathing, small shifts of weight, and turning to the person who is speaking.
7. **Talking shot.** A closer fixed camera at the door for the conversation, with an eased move to it. The door behind the visitor must stand open. At present it is shut.
8. **Panel and dice.** Polish the dialogue panel, the odds and the dice to match the concept pictures.
9. **Settings.** High and Low, with the frame time of each in the pull request.

## Finished when

The pictures meet the standard at full size, small and in gray, every item on the "Never" list is clear, both test suites pass, and a before-and-after pair is in the pull request.

## Seen in Job 1

Fix these as part of the work above.

- Lake's trunk still has a violet glow along its seams. It is an ordinary trunk here. Remove the glow.
- The dust shows as hard white squares. Make it soft, faint and lit only near the lamp and window.
- Faces lose all detail near a lamp. Light them so that eyes and mouth read from the talking shot.
- Dyer and Gedney have almost no shadow under their feet.
- The rug is brighter and busier than Dyer. Quiet it, so that the eye goes to him first.
- The room's right half is empty floor, and Dyer can no longer walk there. Use the new composition to fill it or to cut it from the picture.
- The top of the wall panels shines as a hard white line. Bring it down to a soft edge.
- A small red bar shows at the back of Dyer's collar. Tuck it in, or make it read as cloth.
- A cut-off piece of the library sign shows in the top left corner. Keep it out of the picture.
- In the window and door shots, the date under the room's name sits on bright glass or books. Give it a quiet background.

## One small code change

`camera_focus_for_state` picks the camera from line numbers, such as 70 to 89 for the trunk. Take it from the object the player chose instead. Line numbers can change, and later rooms need the same code.

## Keep working

Dyer stays in view everywhere he can stand, clear of the control strip, and he and the thing he is using stay left of the dialogue panel. The tests from Job 1 cover this. If the camera or the floor changes, keep those tests and make them pass. Do not loosen them.

## Coming next, not now

1. Job 2: the Faculty Lounge, the Orne Library and the caseboard.
2. Job 3: Case One's second half.
