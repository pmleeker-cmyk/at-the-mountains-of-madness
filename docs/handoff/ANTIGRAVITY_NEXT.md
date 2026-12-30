# Antigravity: next job

**Status:** READY
**Job:** 2B, new version. A Blender-made room
**Branch:** `feat/rpg-job-2b-blender-lounge`, a new branch from the latest `rpg`
**Pull request into:** `rpg`

This replaces the job of the same number that was here for a short time this morning. **If you started that one, stop.**

**Pull request #179 is that old version.** It is not this job's pull request, so its being open is no reason to stop. Do not push to it, and do not build on its branch. Start the new branch named above from the latest `rpg`. Claude reviewed #179 at head commit 7d5fa1a on December 30, 2026. Both test suites pass (1552 and 102), but it will not be merged, because this job replaces it.

You may copy these from #179, if they still fit:

- The smaller rug, and the idea of showing more of the boards.
- The coat, cushion, ashtray, newspaper and books, after new surfaces.
- The per-room ink settings, with the live outline and cross-hatching controls, and the tests for them.
- The tests that all of Dyer stays inside the picture at every corner, and that High and Low can be switched during play.

Leave the rest behind: its live lighting, its camera, its surfaces, and its Prof. Dyer. Its `char_dyer_rpg.glb` has the same file name as the new Dyer that Claude is making, so do not bring it, or the changes to `actors_3d.gd` that belong to it, into this job.

Do not repeat these faults, which can be seen in its pictures:

1. Dyer stands as a dark shape against the brightest part of the fireplace, and his face cannot be read.
2. The whole hearth wall is one bright orange. The fire should be the brightest thing, and the stone around it should fall off into shadow.
3. Fine stripes from the hatching and the weave cover the floor, the wood panels and the clothes.
4. The leather is speckled like stone, and the floor reads as gray tiles, not as polished boards.
5. The top of the portrait is cut off by the edge of the picture.
6. People and furniture still look like simple 3D models.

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
