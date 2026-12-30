# Notes for Job 2B: a Blender picture as the room

Claude built a quick test of this on December 30, 2026, in Godot 4.8 and Blender 5.3, with the lounge as it is on `rpg`. It works. `look_c/lounge-target.jpg` and `look_c/lounge-target-walking.jpg` are screenshots of the running game. The method below is what made them. Improve on it.

## The idea

The room is seen by fixed cameras. Blender renders the room once for each camera, slowly and beautifully, with no people in it. In the game, the real 3D room is still there, but every surface shows that picture, projected from the same camera. So the picture has true depth. Furniture hides Dyer when he walks behind it, he bumps into the same things as before, and the ink pass still finds real edges.

## Making the picture

1. Take the finished room out of Godot with `GLTFDocument.append_from_scene`, so that the picture and the game match exactly. Leave out lights, particles, halos, flames and light shafts. Or build the room in Blender and export it to the game. Either way there is one source, and a script that makes the picture again.
2. Turn Godot's (x, y, z) into Blender's (x, -z, y). Use the same position, target and vertical field of view.
3. Render with Cycles, with denoising. No depth of field in the picture. Do the soft focus in the game, or not at all.
4. The light in the test: a wide, warm area light in the hearth (color 1, 0.40, 0.11) with a small warm point light. Cool blue spotlights and area lights inside the two windows (about 0.5, 0.7, 1). A weak warm light from the front, so that nothing goes black. A very thin haze. AgX with high contrast.
5. Every material got a bevel node (radius 0.014) and a fine bump, so that edges catch the light. The boards got uneven roughness, from 0.16 to 0.48. This alone changed the room a great deal.

## Showing it in the game

The test used this on every opaque surface in the room:

```glsl
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
uniform sampler2D tex : source_color, filter_linear;
void fragment() { ALBEDO = texture(tex, SCREEN_UV).rgb; }
```

Three things to do better than the test:

- **Project it from the render camera, not from the screen.** `SCREEN_UV` is right only at 16:9 and with the camera perfectly still. Use the render camera's own matrix to find the place in the picture. Render the picture wider than the screen, at least 21:9, so that wide windows have no empty edges.
- **Color.** The picture is already graded. The test set the tone mapper to linear, with exposure 1, and turned the game's fog and glow off in this room. Otherwise the picture is graded twice. Then match the people to the picture.
- **Shadows.** What worked: the shader above also darkens the picture near each person. It gets each person's place on the floor and the place of the fire, and draws a tight dark spot under the shoes and a long soft shadow away from the fire, on surfaces lower than 0.35. Real shadows of the moving body would be better still.
- **Light on the people.** With the tone mapper on linear, this worked in the lounge: a warm light at the fire (energy 7.5), a softer warm one from the front left (5.0), two cool ones at the windows (4.5 and 4.0), a little cool ambient light, and the room's old lights off.

The flames in the test are the old ones, live, in front of the picture. They look right there.

The test's outline strength was 0.62, `chiaroscuro_steps` 0.08, `hatch_strength` 0.14 and `contrast_boost` 0.03. The mortar lines on the hearth are a little heavy.

## Making the people

This is from Claude's own test, with one still pose for each person. The real Prof. Dyer is on the branch `feat/rpg-dyer-model`, and Paul is choosing his face. Use these steps for Dr. Mercer and the others.

1. **The base.** The MakeHuman base mesh, its 163-bone skeleton with weights, and its shape sliders. All of it is CC0.
2. **Age and build.** Blend the old and the young shapes. Dyer was 72% old and Dr. Mercer 50%, with a build between average and thin.
3. **The face makes the person.** Small amounts of many sliders, from 0.15 to 0.7. For Dyer: a rectangular head, a hump and more length in the nose, a lower tip, less volume in the cheeks, stronger cheekbones, eye bags, a longer jaw, lowered brows, mouth corners down, laugh lines. For Dr. Mercer: an oval head, stronger cheekbones, a firm chin, brows angled up, a longer and thinner neck. A little unevenness from left to right helps.
4. **Clothes** are fitted to the shaped body, and take their bone weights from it. Dyer wore `male_elegantsuit01`, with a new 2048 texture: herringbone tweed on the jacket, wool on the trousers, a red striped tie, and a normal map for the weave. Dr. Mercer wore `toigo_female_suit`, with the skirt made longer. The body under the clothes was removed.
5. **Hair, eyes, brows and lashes** are separate meshes. The eyes need their transparent outer layer, or they turn black. The inside of the nose can show through the skin, so remove it.
6. **Glasses, strap and satchel** were made in Blender and fixed to the bones.
7. **The pose.** Arms down with bent elbows, forearms turned so that the palms face the legs, curled fingers, weight on one leg, a slight stoop for Dyer. The stiff default pose ruins everything.
8. The test models are still: one pose each, with no movement. They have about 19,000 and 26,000 faces.
