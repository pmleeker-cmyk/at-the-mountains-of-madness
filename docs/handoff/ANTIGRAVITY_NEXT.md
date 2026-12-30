# Antigravity: next job

**Status:** READY
**Job:** 1B. The look of the Study
**Branch:** `feat/rpg-job-1b-study-look`, a new branch from the latest `rpg`
**Pull request into:** `rpg`

Job 1 is merged. Thank you: all seven fixes work. Do not push to its old branch.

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
