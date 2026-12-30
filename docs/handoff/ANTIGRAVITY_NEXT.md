# Antigravity: next job

**Status:** CHANGES NEEDED
**Job:** 2B, new version. A Blender-made room
**Pull request:** #180, branch `feat/rpg-job-2b-blender-lounge`. Push the changes to that branch. Do not open a new pull request.
**Into:** `rpg`

## Changes needed on #180

Claude reviewed #180 at head commit ae7547e on December 30, 2026. The method is right and the room is a big step forward. Keep the projection, the two cameras and the clean cut between them, the walnut, the stone, the herringbone boards, the smaller rugs, the ink settings and the High and Low switch. Both suites pass (1560 and 98). 24 random games finished with no dead ends and no hidden lines. The room is also faster than before: about 39% on High and 21% on Low, on Claude's machine.

It is not merged yet. Please do these:

1. **Take out the new Prof. Dyer.** You began from an earlier version of this file, which asked for him. Since then, Paul chose a face, and Claude is making that Dyer on `feat/rpg-dyer-model`, with the same file names. Remove every `assets/models/char_dyer_rpg*` file, `blender/build_dyer_rpg.py`, his credits, his pictures, and the parts of `actors_3d.gd` and the tests that load or move him. The old Dyer goes back into all three rooms. Keep what the room needs for any Dyer: the lounge lights, the shadow under each shoe, the floor reflection and `set_rpg_room_id`. Make them work with the old Dyer.
2. **Black holes in the fireplace arch.** Black wedges show between the arch stones, in both camera views. They are in the Blender picture itself. Fix the stones and render again.
3. **A black line across the whole floor**, in front of the hearth and on to the far right wall. It is also in the Blender picture, where two pieces of floor meet. Close the gap.
4. **Dyer's long shadow does not move.** It stays on the rug at his starting place when he stands somewhere else. This can be seen in your own pictures `dyer_pos_2` to `dyer_pos_5`. The cause: `RpgLoungeCharShadowSpot` has a `light_cull_mask` that leaves out Dyer's layer, so Godot does not redraw its shadow when he moves. Claude added his layer to that mask as a test, and the shadow followed him. But the green light then tints him, so find a way without the tint. Add a test or a picture that shows the shadow in two places.
5. **The long shadows are made of dots.** At 1280x720 and at 1920x1080 a grid of dots shows in them, most of all on the pale floor. Make them smooth.
6. **The window light on the floor is too bright.** The two patches are almost pure white, and they pull the eye away from the fire and from Dyer. Bring them down to a pale, cool blue-gray that still shows the boards. The fire must be the brightest thing in the picture.
7. **The fire.** The coals are one flat white shape, with flat orange circles on top. The live flames are tiny. Make glowing coals with dark gaps between them, and flames that fill the grate. Let the back wall of the fireplace fall off into soot and shadow.
8. **Surfaces that still look like plain 3D.** The rugs are flat color with no weave. The footstool in front is pink and looks like plastic. The red-orange wall is one even tone. The coat on the chair cannot be recognized as a coat. Use `lounge-target.jpg` for the depth of the leather.
9. **New engine errors.** `Parameter "material" is null` is printed many times when the lounge is left or built again. There were none before this job. Find the cause and remove it.
10. **The "partly hidden" picture and the furniture test** use places where Dyer can never stand (outside the walking area). Use places that he can reach. If no furniture can hide him there, say so.

Then run both suites, make the room pictures again with the old Dyer, and update the text of the pull request. The Study and the Library must look the same as they do on `rpg`.

**Pull request #179 is the old version of this job.** Leave it alone. It will not be merged.

---

The rest of this file is the job as it was. It still counts, except where the list above says otherwise.

Job 2 is merged (#178). Do not push to the old branches.

Paul wants a visually stunning game, and the rooms still look basic. He chose a drawn look: ink lines, a closer camera and rich light. This job builds it properly in one room, the Faculty Lounge, and Claude makes new models of the two people in it, Prof. Dyer and Dr. Mercer. Paul looks at the result before any other room or person is changed. So finish the room completely, and leave the rest alone.

Read `AGENTS.md`, `docs/handoff/VISUAL_STANDARD.md` and `docs/handoff/JOB_2B_NOTES.md` first. Then look at the pictures in `docs/handoff/look_c/`:

- `lounge-before.jpg`: the room now.
- `lounge-target.jpg`: a quick test of this method with new people, running in the game. **Yours must be clearly better.**
- `lounge-target-walking.jpg`: an earlier test, with the old Dyer in another place.
- `people-target.jpg` and `people-old-and-new.jpg`: the test people, close up.

## The method

Blender renders the room for each fixed camera. The game shows that picture on the real 3D room, so depth, furniture and walking all still work. The people stay live and in 3D. The notes explain it, with what worked in the test and what did not.

## Part 1. The Faculty Lounge

1. **The picture.** Render it with Cycles, 2160 pixels high, wider than 16:9, with no people and no flames in it. Two cameras: walking around, and the talk with Dr. Mercer. Fade or cut between them. Do not slide the camera, because the picture is true from one place only.
2. **Camera.** Lower and closer. This one was tested: position (6.31, 2.92, 5.77), looking at (10.22, 0.57, 0.27), field of view 34.9. It keeps all of Dyer in the picture everywhere he can walk. It cuts off the portrait over the fire, so move or resize the portrait, or improve the camera.
3. **Light.** Firelight is warm and strong, window light is pale and cool, and the corners are dark but still show a shape. Shadows fall away from the fire.
4. **Surfaces.** Use scanned materials for the boards, stone, leather, brass, wood panels and wool, at 2048 pixels or more near the camera. Add the wear by hand: scuffed boards, cracked leather, soot on the hearth, a worn path in the rug.
5. **The floor.** The two rugs fill half of the picture. Make them smaller and quieter, with a fine weave and real thickness, and show more of the boards with the fire reflected in them.
6. **Lived in.** A coat over a chair, an ashtray, a folded newspaper, a dent in a cushion, books out of line. Nothing evenly spaced. Nothing that looks like a clue, and no readable text that is not in the story files.
7. **Moving things, live, over the picture:** flames, a slow flicker of warm light on the hearth and the nearest chairs, a few sparks, dust in the window light, a thread of smoke or steam. Two or three quiet movements.
8. **Ink.** Lines on top, heavier on people and near things, thin or absent far away, and never black blots. Only in this room for now. The player's settings for outline weight and cross-hatching must work.

## Part 2. Prof. Dyer and Dr. Mercer

**Claude is making the people. Skip this part.** Prof. Dyer is on the branch `feat/rpg-dyer-model`: a realistic body with a skeleton, five movements, and the scripts that build him. Do not change that branch. Dr. Mercer comes after him, made in the same way. Do Part 1 and Part 3 with the old Dyer and the old Dr. Mercer, and open the pull request. The new people come in afterwards. The tests and pictures below that need them wait too. The list below stays here as the standard for them.

Paul asked for much better people. Claude tested a method and it works. `people-target.jpg` and `people-old-and-new.jpg` in `docs/handoff/look_c/` show the result, and both people in `lounge-target.jpg` were made with it. The steps are in `JOB_2B_NOTES.md`. **Yours must be better.**

1. New models for the RPG: `assets/models/char_dyer_rpg.glb` and `assets/models/char_mercer_rpg.glb`. Do not change `char_professor.glb`, `char_dyer.glb` or `char_mercer.glb`.
2. **Start from the MakeHuman base with its skeleton**, never from simple shapes. Shape the face, dress the body, then pose and move the skeleton.
3. **Prof. Dyer:** a tired, careful geologist in middle age. A long face with a strong nose, hollow cheeks, bags under gray eyes, and a downturned mouth. Dark hair combed back and going gray at the temples. Round wire glasses, a brown herringbone jacket, a red tie, gray trousers, a satchel on a strap.
4. **Dr. Mercer:** crisp, upright and unsentimental. High cheekbones, a level look, dark hair pulled back into a tight bun. A plain dark suit, a white blouse with a brooch, a skirt to the middle of the calf, dark stockings and shoes. Nobody else has her outline.
5. **Finish what the test did not:** hair with separate strands at the edge, not a smooth cap. Skin with pores and uneven color. Folds where cloth bends. A strap that lies on the jacket. Hands that rest naturally. No red spot beside the nose. About 30,000 to 60,000 triangles each, with textures of 2048 pixels for the face and the jacket.
6. **Movement for both:** standing and breathing, small shifts of weight, blinking, turning the head and eyes to the speaker, listening, and talking with small gestures. The mouth moves a little while a line of theirs appears. For Dyer also a walk with a proper turn, and reaching to examine something. Ease from one to the next. No sliding feet.
7. **In the conversation picture** their faces must hold up. That is where the player looks at them longest.

Use the new Dyer in all three RPG rooms. Dr. Armitage and the visitor in Scene 1 stay as they are in this job.

## Part 3. Making the people belong in the picture

This is what makes or breaks the method. A person who does not match looks pasted on.

1. Light the people with a few live lights in the same places, colors and strengths as in Blender. By the fire, a face is warm on one side and cool on the other. Far from it, he is dimmer.
2. A soft, dark contact shadow under each shoe, always. A longer soft shadow that falls away from the fire and moves as he moves.
3. A faint reflection of him in the polished boards, if it can be done well.
4. The same black level, contrast and color as the picture.
5. He reads clearly against the room at every place where he can stand, with no white edge and no halo.

## Things from outside

You may download from these, and from nowhere else: Poly Haven and ambientCG for materials and objects, MPFB or MakeHuman and its CC0 asset packs for people, clothes and hair (the npm package `ara3d-data` holds the same CC0 data; use only its data files), and the CMU motion capture library for movement, with the thanks that it asks for. The repository is public, so check the license of each item. It must allow use in a game and sharing the file. List every item in `docs/CREDITS_ASSETS.md`, with its name, its address and its license. If you are not sure about one, leave it out. Anything else, ask Paul first.

Keep the scripts that build the room, the picture and Dyer in `blender/`, so that they can be made again. Keep the new files under 80 MB in total.

## Do not change

The story text, the conversation screen, the rules of play, the walking area, the furniture that Dyer bumps into, the study and the library, and the action game. Its campus must still have no ink lines, as its test says.

## Speed

This method should run faster than the room does now. The aim is 60 frames a second at 1920x1080 on a mid-range graphics card, on High. Give the frame time before and after, for High and Low, and say which machine you measured on. High and Low show the same picture. Low may drop dust, reflections and the flicker.

## Tests

- Both suites pass.
- **One test may change:** the lounge's camera angle may be 18 to 35 degrees, not 30 to 35. The study and the library keep theirs. Do not loosen anything else.
- New tests: the picture lines up with the 3D room at 16:9, 16:10 and 21:9. Furniture in front of Dyer hides him. All of Dyer is inside the picture at every corner of the walking area, and clear of the control strip. He is at least a third of the picture's height at his starting place. The new Dyer and Dr. Mercer have skeletons, and each movement plays. The ink is on in the lounge with the RPG running, and off in the action game's campus. High and Low can be switched during play.
- The last spoken line is still visible in every list, and saves from the current version still load, also in the middle of the lounge.

## Pictures for the pull request

No story text in any of these. They must be screenshots of the running game, not renders from Blender.

1. The lounge at 1920x1080, on High and on Low. Then the High picture small (320x180) and in gray.
2. Before and after, side by side.
3. Dyer in five places: by the fire, far right, far left, at the front, and partly hidden by furniture.
4. Dyer and Dr. Mercer close up, from the front and from the side.
5. Dyer walking, in four frames.
6. The study and the library with the new Dyer in them.

One picture of a conversation in the lounge goes at the end, under SPOILERS, in a collapsed block.

Look at every picture at full size before you send it. If the room or the people still look like simple 3D models, it is not finished.

## If it is too much for one pull request

Finish the walking-around picture with Part 3 first, and open the pull request. Say that the conversation picture comes next. Do not send a half-finished room.

## Finished when

- The lounge looks like a painted magazine illustration by firelight, and is clearly better than `lounge-target.jpg`.
- The people, old models or new, look like they are standing in that room.
- Nothing on the "Never" list in `VISUAL_STANDARD.md` can be seen.

If you cannot reach one of these, send what you have, and say plainly which part and why.

## Coming next, not now

Do not start any of these until this file says READY for it.

1. The same method for the study and the library, and for Dr. Armitage and the visitor in Scene 1, after Paul has seen this job.
2. Job 3: Case One's second half, and the caseboard. Paul plays Job 2 first. Two small repairs go with it: the lead lines in the pointed tops of the library windows, and a check that a finished game is still finished after saving and loading.
3. Job 4: Case Two.
