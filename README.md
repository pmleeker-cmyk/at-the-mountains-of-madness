# At the Mountains of Madness *(v3.0.0 — Native Godot 4 Edition)*

A **100% native desktop 2.5D Antarctic cosmic horror survival game** built in **Godot 4.8** using real 3D **Blender 4.0** environments, dynamic hardware shadows & volumetric headlamp beams, procedural spatial audio, full keyboard + gamepad support, and standalone Windows/macOS/Linux executables *(zero browser, zero Electron)*.

Lead **Prof. Dyer** and **Danforth** from **Lake's Forward Camp** across the polar ridges, into the cyclopean halls of the **Elder Thing city**, and—if you unseal the **Five-Pointed Gate**—down into **Chapter II: The Subterranean Sea**.

---

## Key Gameplay & Engine Features

- **True 2.5D Real-Time 3D Engine (Godot 4.8 + Blender 4.0):** All 12 Blender scenes (`env_camp`, `env_glacier`, `env_ruins`, `env_ruins_b`, `env_gate`, `env_sea`, `prop_alcove`, `char_dyer`, `char_danforth`, `creature_shoggoth`, `creature_penguin`, `creature_elder_thing`) run natively in 3D space with real-time `SpotLight3D` headlamp beams, `OmniLight3D` brass storm lanterns, blazing crimson flares, glowing cyan Elder Beacons, Filmic tonemapping, glow bloom, exponential fog, and 3D `GPUParticles3D` Antarctic snow.
- **Native Procedural Audio Engine (`AudioEngine`):** Pre-synthesized 16-bit PCM `AudioStreamWAV` bank with real-time Master Bus `AudioEffectLowPassFilter` (muffles acoustics when hidden in shadow alcoves or paused) and cavernous `AudioEffectReverb` — featuring multi-voice *"Tekeli-li!"* alien piping, polar gale loops, stove crackle, footsteps, explosions, and radio static.
- **Two-Act Seeded Expeditions:** Enter or roll any seed (`81S-492`) and choose **Expedition** or **Polar Gale (Hard)** mode.
- **Stealth, Alcoves & Headlamp Discipline:** Crouch (`Shift` / `LB`) inside shadowed basalt alcoves and kill your headlamp (`L` / `Y`) to let the **Shoggoth** glide past unseen while avoiding **Giant Blind Albino Penguins** and the **Awakened Elder Thing**.
- **Tactical Shortwave Radio (`R` / `Start`):**
  - **Arkham Ship:** Steadies Danforth's morale and restores Sanity once per expedition.
  - **Lake's Relay:** Reveals the cracked masonry secret cache zone and decodes a missing Star Lock glyph.
  - **Subterranean Abyss:** Pings the Shoggoth's exact distance, direction, and pulsing 3D crimson sonar ring at the cost of Echo.
- **Tabbed Field Journal (`Tab` / `Back`):** Review vitals, decoded Star Seal glyphs (`I / II / III`), collected field notes & mural transcriptions, persistent audio settings, and your **5-ending expedition archive**.
- **Chapter II: The Subterranean Sea:** Unseal the Five-Pointed Gate, hold the threshold, and descend into a four-zone warm subterranean ocean to ignite three **Elder Beacons** against an escalating Shoggoth pursuit.
- **Five Endings:** *Expedition Survivor*, *Light on the Abyss*, *Beyond the Mountains* (full Insight), *Frozen in Silence*, and *The Final Whisper*.

---

## Controls (Keyboard & Gamepad)

| Action | Keyboard | Gamepad |
|---|---|---|
| Walk | `A` / `D` or `←` / `→` | Left Stick / D-Pad |
| Sneak / Hide in Alcove | Hold `Shift` (+ `L` lamp off) | Hold `LB` (+ `Y`) |
| Dash | `Space` | `B` |
| Swing Ice Pick | `X` | `X` |
| Inspect / Interact / Steady Danforth | `E` / `Enter` | `A` |
| Throw Crimson Flare | `F` | `RB` |
| Use Kerosene Flask | `Q` | `LT` |
| Plant Blasting Charge | `C` | `RT` |
| Toggle Headlamp | `L` | `Y` |
| Shortwave Radio | `R` | `Start` |
| Field Journal & Notes | `Tab` | `Back` / `Select` |
| Select Log / Star Lock Choice | `1`–`5` | Click |
| Close Modal / Step Back | `Esc` | — |
| Mute / Unmute Audio | `M` | — |

---

## Project Layout

```text
project.godot                     # Godot 4.8 project, autoloads, keyboard + gamepad InputMap
export_presets.cfg                # Native Linux, Windows (.exe), and macOS (.zip) presets
scenes/
  main.tscn                       # Main 2.5D 3D world + native CanvasLayer UI scene
scripts/
  autoload/
    game_state.gd                 # Seeded world blueprint, difficulty, vitals, Journal, save data
    audio_engine.gd               # Native procedural WAV synth + LowPassFilter & Reverb bus
  world/
    world_builder.gd              # 3D Blender .glb zone assembly, dynamic lights, fog, snow
    actors_3d.gd                  # Dyer, Danforth, Shoggoth, Penguins, Elder Thing, 2.5D camera
    main_game.gd                  # Core loop, menu pause, combat, AI, Star Lock & Chapter II
  ui/
    hud_ui.gd                     # 1931 minimal HUD, subtitles & 3D-projected prompts
    modals_ui.gd                  # Title, Tabbed Journal, Bakelite Radio, Star Lock, Endings
assets/
  models/*.glb                    # 12 real-time glTF 2.0 3D models exported from Blender 4.0
blender/
  scenes/*.blend                  # Editable source Blender 4.0 3D scenes
  export_glb.py                   # One-command batch Blender -> GLB exporter
tests/
  run_headless_tests.gd           # Automated Godot 4 headless verification suite
```

---

## Development & Building Locally

1. **Open in Godot 4.8:** Open `project.godot` in Godot 4.8 and press **F5** to play natively.
2. **Re-export edited Blender scenes:**
   ```bash
   blender -b -P blender/export_glb.py
   ```
3. **Run headless verification tests:**
   ```bash
   godot --headless --path . --import --quit
   godot --headless --path . res://tests/test_runner.tscn
   ```
4. **Download Pre-Built Native Binaries:** Standalone Windows, macOS, and Linux builds are published automatically on the **[Releases page](https://github.com/pmleeker-cmyk/at-the-mountains-of-madness/releases)**.
