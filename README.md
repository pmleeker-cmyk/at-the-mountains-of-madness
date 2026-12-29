# Notes from the Northwing *(v7.x — Forward+ Graphic Novel Edition)*

A **100% native desktop 2.5D/3D Dark Academia & Lovecraftian Cosmic Horror Investigative Action-RPG** built in **Godot 4.8 (Vulkan Forward+ with `gl_compatibility` fallback)** using 95+ custom 3D **Blender** hero rigs, modular PBR architecture kits, faculty NPCs, relics, tomes, and environments, true 3D depth+normal Mignola ink-outline & pen-and-ink cross-hatching rendering, volumetric fog/SSAO/SSIL, woodcut triptych story cards, a 1931 Folding Bellows Flash Camera, 2.5D depth-lane stealth, multi-tier vertical platforming & Ice-Pick ledge mantling, 91 generated acoustic WAV sound cues (`tools/generate_audio_bank.py`) with procedural Godot fallback, full rebindable keyboard + mouse + twin-stick gamepad controls with haptics, and standalone Linux (`.AppImage` + `.tar.gz`), macOS (`.dmg` + `.zip`), and Windows (`.zip`) executables *(zero browser, zero Electron)*.

Begin your Autumn Term in **Chapter 0: Miskatonic University** (Northwing Study, Orne Memorial Library, and Faculty Lounge—with free 3D floor movement, correspondence, sculpted faculty patrons, Dual-Curio Vitrine, interactive RPG Study stations, and 1931 Wardrobe), then depart across **8 playable expeditions**: **Antarctica (Chapters I–III)**, **Miskatonic Blackout (Chapter IV)**, **The Shadow Over Innsmouth (Chapter V)**, **The Dunwich Horror (Chapter VI)**, **Glacial Threshold of Commoriom (Chapter VII · Clark Ashton Smith)**, and **The Black Stone of Stregoicavar (Chapter VIII · Robert E. Howard)**.

---

## Key v7.x Forward+ Graphic Novel & Scholarly Action-RPG Features

- **Forward+ Graphic Novel Visual Pipeline:** True 3D depth+normal-buffer Mignola outlines (`720p`–`4K` resolution-independent ink weight), SSAO, SSIL, Volumetric Fog, stepped chiaroscuro lighting, wobbly pen-and-ink shadow cross-hatching, clean stencil-masked Dyer visibility lighting, and sculpted Blender PBR modular architecture, foreground cover, and 1931 apparatus kits across all 8 chapters.
- **5 Miskatonic Scholar Skills, 3 Specializations & Gear Upgrades:** Level *Occultism*, *Fieldcraft*, *Stealth*, *Mechanics*, and *Composure* (Ranks 1–5) with Research XP, pick a 1931 Academic Specialization (*Field Geologist*, *Restricted-Stacks Archivist*, *Antiquarian Scout*), upgrade 4 expedition apparatus tiers, and pass live skill checks across dialogue and Chapters I–VIII.
- **Field Companions, Shortwave Directives & Department Standing:** Assign **Dr. Armitage**, **Prof. Pabodie**, or **Prof. Wilmarth** for passive perks, 1×/run emergency rescues, 24 chapter-specific shortwave callouts, and 1×/chapter active Field Directives via the Shortwave Radio (`R`); earn Reputation across 3 Miskatonic Departments to unlock 6 tiered perks and official 1931 Commendation Letters.
- **Playable Caseboard Deductions, Orne Tomes, Field Honors & 1932 Return Expedition (NG+):** Study 5 physical Orne Library tomes, link clues on the animated Red-String Caseboard to prove 5 cross-chapter **Scholarly Hypotheses**, earn post-run Miskatonic **Field Honors**, and carry your RPG build into a higher-stakes **1932 Return Expedition (NG+)**.
- **9 Playable Chapters, 15 Endings & 91 Generated Audio WAVs with Haptics:** Full Miskatonic Campus hub (Ch. 0) plus 8 expeditions spanning H. P. Lovecraft, Clark Ashton Smith, and Robert E. Howard—featuring 2.5D depth-lane stealth with acoustic muffling, 91 generated WAV files from `tools/generate_audio_bank.py` (with footstep variation slots ready for drop-in recordings), gamepad haptics, 3 journey save slots, cached startup audio, 120/144 Hz visual smoothing, and persistent Brightness, Ink Cross-Hatching, and comfort settings.

---

## Controls (Rebindable Keyboard, Mouse & Twin-Stick Gamepad)

| Action | Default Keyboard / Mouse | Default Gamepad |
|---|---|---|
| Move Left / Right | `A` / `D` or `←` / `→` | Left Stick / D-Pad |
| 2.5D Depth Lane (Campus & Expedition Cover) | `W`/`S` (Campus) · `I`/`K` (rebindable) or `Shift + W`/`S` (Expedition) | Left Stick `↑` / `↓` |
| Jump & Ice-Pick Ledge Mantle | `W` / `↑` (variable height) | `A` |
| Crouch / Slide / Low Arch Culvert | `S` / `Shift` / `↓` | `LB` |
| Platform Drop-Through | `S` + `Space` (or double-tap `S`) | `LB` + `B` |
| Dash / Air-Dash (Expeditions only) | `Space` | `B` |
| Swing Ice Pick (or Sever Lash) | `X` | `RB` |
| 1931 Flash Camera (Stun & 15 Plates) | `V` | `R3` (click right stick) |
| Inspect / Interact / Workbench | `E` / `Enter` | `X` |
| Aim & Throw Flare (Crimson/Thermite) | Hold `F` (Mouse / `W·A·S·D`), release | Hold `LT` + Right Stick |
| Aim & Throw Blasting Charge | Hold `C` (Mouse / `W·A·S·D`), release | Hold `RT` + Right Stick |
| Use Kerosene Flask | `Q` | `D-Pad Up` |
| Toggle Carbide Headlamp | `L` | `Y` |
| Shortwave Radio | `R` | `Start` |
| Field Journal, Red-String Caseboard & Plates | `Tab` | `Back` / `Select` |
| 3-Ring Star-Lock Dial | `1`–`3` or `W`/`S` ring · `A`/`D` or Drag spin · `E` lock | `D-Pad`/Stick `↑`/`↓` ring · `←`/`→` spin · `A` lock · `Y` force |
| Menus: Move Highlight / Select / Back | Mouse · `Esc` backs out | `D-Pad` or Left Stick · `A` · `B` |
| Tune Radio Dial | `A` / `D` or drag | `D-Pad` or Left Stick (hold to sweep) |
| Journal Tabs / Scroll | Mouse | `LB` / `RB` · Right Stick |
| Cancel Aim or Rebind | `Esc` | — |
| Mute / Unmute Audio | `M` | — |

---

## 1931 Miskatonic Field Manual

- **Survival Vitals:** Balance **Body Heat** (Antarctic/Commoriom sub-zero cold vs. temperate New England autumn chill), **Mental Sanity** (driving 4-tier Insight perception & dynamic Shepard-Tone dread without ever sabotaging your controls), **Headlamp Battery** (with a dim ambient emergency filament halo at `0%` charge so ledges stay readable), and **Flares** (capped at `5` Crimson / `4` Thermite Flares).
- **2.5D Depth-Lane Stealth:** On expedition floors, press `I`/`K`, `Shift + W`/`S`, or Gamepad Left Stick `↑`/`↓` to step into foreground cover silhouettes or background shadow lanes (`-35%` movement echo; crouching deep in cover with headlamp off grants full stealth). Elevated catwalks automatically recenter to `Z = 0.0` for crisp platforming.
- **Pickman's Lens (15 Plates):** Press `V` (or `R3`) to fire a blinding magnesium flash cone and expose 15 archival silver-gelatin plates across Chapters I–VIII.
- **Dual-Curio Synergies & 1931 Wardrobe:** Pair any two unlocked curios in the Study Vitrine for named synergies (multiplicatively balanced so survival tension stays intact), and switch between 5 period coats at the Study Desk before departing via the **Red-String Investigation Corkboard** (`Tab`).

---

## Project Layout

```text
project.godot                     # Godot 4.8 project (v7.3.0), autoloads, InputMap
export_presets.cfg                # Native Linux, Windows (.exe), and macOS presets (7.3.0)
build/
  install-desktop-entry.sh        # One-command Linux .desktop launcher installer
  package-appimage.sh             # Single-file Linux x86_64 AppImage builder
  package-macos-dmg.sh            # Universal macOS .dmg disk-image builder
scenes/
  main.tscn                       # Main 2.5D 3D world + PostFX + native CanvasLayer UI
scripts/
  autoload/
    game_state.gd                 # Run state, world layout per chapter, save/load, settings
    audio_engine.gd               # Procedural WAV synth, surface footsteps & Reverb bus
  world/
    main_game.gd                  # The game scene: frame loop, input routing, run start/save/resume
    gameplay/                     # What happens in a run, one file per concern:
      player_controller.gd        #   movement, jumping, mantling, aiming throws
      field_tools.gd              #   ice pick, flash camera & plates, flasks, crafting
      hazards.gd                  #   gales, crevasses, vents, tendrils, icicles, flares & charges
      predators.gd                #   Shoggoth AI, penguins, Elder Thing, predator clash
      interactions.gd             #   everything the Interact key does
      survival.gd                 #   heat, battery & echo drain, ambient sound
    world_builder.gd              # 3D Blender .glb bays, Violet Rim open-sky & parallax ranges
    actors_3d.gd                  # Dyer camera/pick rigs, Flying Elder Thing, Shoggoth lash
  ui/
    hud_ui.gd                     # 1931 minimal HUD, surveyor strip, thermite/chalk throw arc
    modals_ui.gd                  # Owns every menu; builds the parts in menus/
    menus/                        # One file per screen: title, chapter card, journal, radio,
                                  #   dialog panel, ending, mural rubbing, star lock,
                                  #   plus low-Sanity menu effects and shared style
    widgets/                      # Drawn controls: rubbing slate, star-lock dial,
                                  #   woodcut triptych, photo plate art
assets/
  models/*.glb                    # Real-time glTF 2.0 3D models exported from Blender 4.0.2
  shaders/antarctic_noir.gdshader # Mignola ink-outline & chiaroscuro Sobel post-processing shader
blender/
  scenes/*.blend                  # Editable source Blender 4.0 3D scenes
  export_glb.py                   # Batch Blender 4.0.2 hero rig, creature & GLB generator
tests/
  run_headless_tests.gd           # Automated Godot 4.8 headless verification suite
  run_playthrough_tests.gd        # A bot plays whole runs to each of the five endings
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
4. **Run Single-File Linux AppImage or Install `.desktop` Launcher:**
   ```bash
   chmod +x NotesFromTheNorthwing-linux-x86_64.AppImage
   ./NotesFromTheNorthwing-linux-x86_64.AppImage
   ```
