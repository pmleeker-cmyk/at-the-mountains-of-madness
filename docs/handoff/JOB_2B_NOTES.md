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
- **Shadows.** The test's shadows under the people did not show, and the people were too dark. This is the hardest part of the job, and it decides whether the picture is believable. See Part 3 of the job.

The flames in the test are the old ones, live, in front of the picture. They look right there.

The test's outline strength was 0.62, `chiaroscuro_steps` 0.08, `hatch_strength` 0.14 and `contrast_boost` 0.03. The mortar lines on the hearth are a little heavy.
