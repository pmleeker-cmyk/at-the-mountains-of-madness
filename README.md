# At the Mountains of Madness *(v3.5.0 — Native Godot 4.8 Edition)*

A **100% native desktop 2.5D Antarctic cosmic horror survival game** built in **Godot 4.8** using real 3D **Blender 4.0** environments, Mignola-style chiaroscuro ink-outline rendering, volumetric carbide headlamp cones, multi-tier vertical platforming & Ice-Pick ledge mantling, procedural spatial audio, full keyboard + mouse + gamepad support, and standalone Linux/Windows/macOS executables *(zero browser, zero Electron)*.

Guide solo expedition geologist **Prof. William Dyer** from **Lake's Wrecked Forward Camp** across the katabatic polar ridges, over multi-tier cyclopean catwalks and low basalt culverts inside the **Elder Thing city**, and—if you align the **Five-Pointed Star-Lock**—down into **Chapter II: The Subterranean Sea**.

---

## Key v3.5.0 Gameplay & Engine Features

- **Multi-Tier Vertical Platforming & Ice-Pick Ledge Mantling:** Traverse elevated five-sided basalt catwalks, crumbling stone stairways, glacial ice shelves, and low crawl/slide culverts across Chapter I & Chapter II—vaulting over the patrolling **Shoggoth** or sliding beneath an **Awakened Elder Thing**'s sightline. Includes one-way platform drop-through (`S`/`Down` + `Space` or double-tap `S`) and **Ice-Pick Ledge Mantling** (jumping near an elevated lip hooks the forged-steel pick in with sparks & hauls Dyer smoothly onto the ledge) leading to rewarding upper-tier flare, blasting-charge, and Star-Tablet caches.
- **Bespoke Blender 4.0.2 Hero Assets & Living Creatures:**
  - **Prof. Dyer (`char_dyer.glb`):** Carved heavy-parka folds, backpack rope coil, physical swinging brass belt storm-lantern (`Rig_BeltLantern`), and a gleaming forged-steel **Ice Pick** (`Rig_IcePick`) attached to Dyer's right hand once recovered.
  - **Living Shoggoth (`creature_shoggoth.glb`):** Articulated reaching pseudopods (`Rig_Pseudopod_0..5`) and tracking crimson eye-clusters (`Rig_EyeCluster_0..2`) that orient toward Dyer's elevation during `HUNT` / `WINDUP` / `LUNGE`, leaving transient viscous tar trails across the stone.
  - **1931 Antarctic Landmarks:** Wrecked 1931 high-wing Antarctic ski-plane fuselage at Lake's Camp and colossal distant parallax **Elder City** five-sided towers silhouetted behind the glacier.
- **Tactile 3-Ring Star-Lock Dial & Interactive Charcoal Rubbing:** Scrape frost off Elder murals with charcoal, then rotate a concentric **3-ring basalt-and-brass Five-Pointed Star-Lock** (`A`/`D` or mouse drag/wheel to spin rings, `W`/`S` or `1`–`3` to switch rings, `E`/`Enter` to engage) with subtle, 100% readable Sanity psychosis effects.
- **Aimable Flare & Blasting Charge Throwing + Volumetric Atmosphere:** Hold `F` (Crimson Flare) or `C` (Blasting Charge) to project a subtle dotted chalk parabola trajectory (steered with mouse cursor or `W`/`A`/`S`/`D`) onto upper ledges or behind the Shoggoth before releasing to throw—complete with a soft volumetric carbide headlamp beam, persistent snow footprints, and scorched floor marks.
- **Native Procedural Audio Engine (`AudioEngine`):** Pre-synthesized 16-bit PCM `AudioStreamWAV` bank with real-time Master Bus `AudioEffectLowPassFilter` and cavernous `AudioEffectReverb` — featuring multi-voice *"Tekeli-li!"* alien piping, ice-pick hook clinks, basalt wheel clicks, polar gale loops, and Bakelite shortwave static.
- **Seamless Linux Desktop Launcher:** Linux `.tar.gz` releases bundle `icon.png` and one-command `./install-desktop-entry.sh` to install `~/.local/share/applications/mountains-of-madness.desktop` automatically.

---

## Controls (Keyboard, Mouse & Gamepad)

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Run | `A` / `D` or `←` / `→` | Left Stick / D-Pad |
| Jump & Ice-Pick Ledge Mantle | `W` / `↑` (variable height) | `D-Pad Up` |
| Crouch / Slide / Low Arch Culvert | `S` / `Shift` / `↓` | `LB` |
| Platform Drop-Through | `S` + `Space` (or double-tap `S`) | `LB` + `B` |
| Dash / Air-Dash | `Space` | `B` |
| Swing Ice Pick | `X` | `X` |
| Inspect / Interact / Lock Ring | `E` / `Enter` | `A` |
| Aim & Throw Crimson Flare | Hold `F` (steer Mouse / `W·A·S·D`), release | `RB` |
| Aim & Throw Blasting Charge | Hold `C` (steer Mouse / `W·A·S·D`), release | `RT` |
| Use Kerosene Flask | `Q` | `LT` |
| Toggle Carbide Headlamp | `L` | `Y` |
| Shortwave Radio | `R` | `Start` |
| Field Journal & Notes | `Tab` | `Back` / `Select` |
| 3-Ring Star-Lock Dial | `1`–`3` or `W`/`S` ring · `A`/`D` or Drag spin · `E` lock | Click / Keys |
| Close Modal / Cancel Aim | `Esc` | — |
| Mute / Unmute Audio | `M` | — |

---

## Project Layout

```text
project.godot                     # Godot 4.8 project (v3.5.0), autoloads, InputMap
export_presets.cfg                # Native Linux, Windows (.exe), and macOS (.zip) presets
build/
  install-desktop-entry.sh        # One-command Linux .desktop launcher installer
scenes/
  main.tscn                       # Main 2.5D 3D world + PostFX + native CanvasLayer UI
scripts/
  autoload/
    game_state.gd                 # Seeded world, multi-tier platforms/tunnels, vitals, save data
    audio_engine.gd               # Native procedural WAV synth + LowPassFilter & Reverb bus
  world/
    world_builder.gd              # 3D Blender .glb zones, parallax Elder skyline, multi-tier catwalks
    actors_3d.gd                  # Solo Dyer rigs, Living Shoggoth tracking rigs, volumetric cone, decals
    main_game.gd                  # Core loop, platform physics, ledge mantling, aimed throws, AI
  ui/
    hud_ui.gd                     # 1931 minimal HUD, dotted chalk throw arc & 3D-projected prompts
    modals_ui.gd                  # Title, Journal, Bakelite Radio, Charcoal Rubbing, 3-Ring Star-Lock
assets/
  models/*.glb                    # Real-time glTF 2.0 3D models exported from Blender 4.0.2
  shaders/antarctic_noir.gdshader # Mignola ink-outline & chiaroscuro Sobel post-processing shader
blender/
  scenes/*.blend                  # Editable source Blender 4.0 3D scenes
  export_glb.py                   # Batch Blender 4.0.2 hero rig, landmark & GLB generator
tests/
  run_headless_tests.gd           # Automated Godot 4.8 headless verification suite
```

---

## Development & Building Locally

1. **Open in Godot 4.8:** Open `project.godot` in Godot 4.8 and press **F5** to play natively.
2. **Re-export Blender 4.0.2 scenes:**
   ```bash
   blender -b --python-exit-code 1 -P blender/export_glb.py
   ```
3. **Run headless verification tests:**
   ```bash
   godot --headless --path . --import --quit
   godot --headless --path . res://tests/test_runner.tscn
   ```
4. **Install Linux Desktop Launcher (from extracted release archive):**
   ```bash
   ./install-desktop-entry.sh
   ```
