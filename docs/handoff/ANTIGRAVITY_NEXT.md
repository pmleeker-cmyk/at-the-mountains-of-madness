# Antigravity: next job

**Status:** READY
**Job:** 2B. The drawn look, in one room and on one person
**Branch:** `feat/rpg-job-2b-drawn-look`, a new branch from the latest `rpg`
**Pull request into:** `rpg`

Job 2 is merged (#178). Thank you. Do not push to the old branches.

Paul compared three directions for the graphics and chose one: **ink lines, a closer camera and richer light, together.** This job builds it properly in one room, the Faculty Lounge, and on one person, Prof. Dyer. Paul looks at the result before any other room or person is changed. So finish these two completely, and leave the rest alone.

Read `AGENTS.md` and `docs/handoff/VISUAL_STANDARD.md` first. Then look at the pictures in `docs/handoff/look_c/`:

- `lounge-before.jpg`: the room now.
- `lounge-target.jpg`: a quick test of the new look. **Yours must be better than this one.**
- `library-first-test.jpg`: the same look in the library, for later. Its shelves are too dark. Do not make that mistake in the lounge.

## Why the rooms look plain now

1. In `scripts/world/main_game.gd`, `is_study` is true for all of chapter 0. That sets the ink lines, the tone steps and the hatching to 0 in the RPG rooms. The visual standard asks for a 1931 magazine illustration, and the effect that makes one is off.
2. The camera is high and far away. Dyer is less than a quarter of the picture's height, and the floor and the rugs fill most of the frame.
3. The light is soft and even. There is little bounced light, and nothing reflects.
4. The people are stiff pieces on pivots, with no skeleton. The newer models have about 10,000 triangles, and most of the model textures are 128 or 256 pixels wide.

## Part 1. The Faculty Lounge

1. **Ink.** Turn the ink lines, tone steps and hatching on for this room. The test used these values, as a start: outline strength 0.80, `chiaroscuro_steps` 0.22, `hatch_strength` 0.28, `contrast_boost` 0.10. Lines should be heavier on people and near things, and thin or absent far away. They must not turn small things into black blots. Make it a setting of each RPG room, so that the study and the library stay as they are until Paul has seen this. The player's settings for outline weight and cross-hatching must work here too.
2. **Camera.** One fixed camera, lower and closer. This one was tested: position (6.31, 2.92, 5.77), looking at (10.22, 0.57, 0.27), field of view 34.9. It keeps all of Dyer in the picture everywhere he can walk now, and makes him about half as tall again. It cuts off the portrait over the fire, so move or resize the portrait, or improve the camera. Dyer must be at least a third of the picture's height at his starting place.
3. **Light.** The fire is the main light, and the pale window is the cool one against it. Let the fire flicker slowly, and let it color the near side of people and chairs. Real bounced light, soft contact shadows, and dark corners that still show a shape. The test used SDFGI and screen-space reflections, the AgX tone mapper at exposure 1.50, contrast 1.20 and saturation 1.22, with low ambient light (0.16). Use something else if it looks better or runs faster, such as a baked lightmap or a reflection probe.
4. **Depth.** A gentle soft focus on the far end of the room only. Never on Dyer, on the person he talks to, or on anything the player can use.
5. **The floor.** The long runner and the large rug fill half of the picture, and their patterns are coarse. Make them smaller or quieter, with a finer weave, worn edges and a little unevenness. Show polished boards with a soft reflection of the fire. The floor must not look wet or white.
6. **Surfaces.** Textures of 1024 pixels or more on everything large or near the camera: wood grain, cracked leather, brass, stone, wool. Each one catches the light in its own way. Round off the hard edges of the furniture.
7. **Lived in.** Things that people left: a coat over a chair, an ashtray with a thread of smoke, a folded newspaper, a dent in a cushion, books out of line. Nothing evenly spaced. Nothing that looks like a clue, and no readable text that is not in the story files.

## Part 2. Prof. Dyer

1. Make a new model for the RPG, `assets/models/char_dyer_rpg.glb`, built by a script in `blender/` like the others. Do not change `char_professor.glb` or `char_dyer.glb`, because the action game uses them.
2. **A skeleton and skin**, so that shoulders, elbows, knees and coat bend without gaps or hard joints.
3. **A person, not a mannequin.** A tired, careful geologist in his fifties. Shoulders that slope, weight on one leg, a face with planes, brows and lines, real eyes behind the glasses, and hands with fingers. Keep his brown tweed, his glasses and his satchel, so that he is still himself. The jacket has folds, a collar and pockets.
4. About 30,000 to 60,000 triangles, with textures of 1024 or 2048 pixels for the face and the jacket.
5. **Movement:** standing and breathing, a walk with a proper turn, listening, talking with small gestures, and reaching to examine something. Ease from one to the next. No sliding feet.
6. He reads clearly against the dark room, by light and by line, with no white edge and no halo.

Use him in all three RPG rooms. Dr. Mercer and Dr. Armitage stay as they are in this job.

## Do not change

The story text, the conversation screen, the rules of play, the walking area and the furniture that Dyer bumps into, the study and the library (except for the new Dyer), and the action game. Its campus must still have no ink lines, as its test says.

## High and Low

High has everything above. Low may drop the bounced light, the reflections, the fog and the soft focus. It keeps the ink, the camera, the new Dyer and the main light, and it stays as readable as High. The aim is 60 frames a second on High at 1920x1080, on a mid-range graphics card. Give the frame time before and after, for both settings, and say which machine you measured on. If High takes more than one and a half times as long as before, say what costs the most and offer a cheaper way.

## Tests

- Both suites pass.
- **One test may change:** the lounge's camera angle may be 18 to 35 degrees, not 30 to 35. The study and the library keep theirs. Do not loosen anything else.
- New tests: the ink is on in the lounge with the RPG running, and off in the action game's campus. The outline and cross-hatching settings still work. All of Dyer is inside the picture at every corner of the walking area, and he stays clear of the control strip. He is at least a third of the picture's height at his starting place. The new Dyer has a skeleton, and each of his movements plays. High and Low can be switched during play.
- The last spoken line is still visible in every list, and saves from the current version still load.

## Pictures for the pull request

No story text in any of these:

1. The lounge at 1920x1080, on High and on Low. Then the High picture small (320x180) and in gray.
2. The same view before and after, side by side.
3. Dyer close up, from the front and from the side, in the light of the room.
4. Dyer walking, in four frames.
5. The study and the library with the new Dyer in them.

One picture of a conversation in the lounge goes at the end, under SPOILERS, in a collapsed block.

Look at every picture at full size before you send it. If the room or the man still looks like a simple 3D model, it is not finished.

## Finished when

- The lounge looks like a painted magazine illustration by firelight, and is clearly better than `lounge-target.jpg`.
- Dyer looks like a person at talking distance, standing still and walking.
- Nothing on the "Never" list in `VISUAL_STANDARD.md` can be seen.

If you cannot reach one of these, send what you have, and say plainly which part and why.

## Coming next, not now

Do not start any of these until this file says READY for it.

1. The same look for the study and the library, and for Dr. Mercer, Dr. Armitage and the visitor in Scene 1, after Paul has seen this job.
2. Job 3: Case One's second half, and the caseboard. Paul plays Job 2 first. Two small repairs go with it: the lead lines in the pointed tops of the library windows, and a check that a finished game is still finished after saving and loading.
3. Job 4: Case Two.
