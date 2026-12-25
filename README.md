# At the Mountains of Madness *(v4.0.0 — Complete Native Godot 4.8 Edition)*

A **100% native desktop 2.5D Antarctic cosmic horror survival game** built in **Godot 4.8** using real 3D **Blender 4.0.2** hero rigs & environments, Mignola-style chiaroscuro ink-outline rendering, woodcut triptych story cards, a 1931 Folding Bellows Flash Camera, multi-tier vertical platforming & Ice-Pick ledge mantling, emergent predator clashes, procedural surface acoustics, full rebindable keyboard + mouse + twin-stick gamepad controls, and standalone Linux (`.AppImage` + `.tar.gz`), macOS (`.dmg` + `.zip`), and Windows (`.zip`) executables *(zero browser, zero Electron)*.

Guide solo expedition geologist **Prof. William Dyer** from **Lake's Wrecked Forward Camp** across katabatic polar ridges, through multi-tier cyclopean catwalks inside the **Elder Thing city**, down into **Chapter II: The Subterranean Sea**, and—at full expedition Insight—up the western basalt stair into **Chapter III: The Violet Rim**, facing the colossal forbidden range beyond the western mirage.

---

## Key v4.0.0 Complete Edition Features

- **Playable Chapter III (*The Violet Rim*) & Mignola Woodcut Triptychs:** Igniting all 3 Chapter II Elder Beacons at `95%+ Insight` unlocks an ascent to **Chapter III: The Violet Rim**—four open-sky zones of shattered five-sided sky-bridges, Ice-Pick mantle shafts, violet mirage lightning storms, the colossal parallax *Range Beyond the Mountains*, and **3 Astral Survey Pylons** culminating in the *Beyond the Mountains* ending. All Chapter transitions (I, II, III) and all 5 Ending Dispatches render bespoke **3-panel Mignola woodcut ink triptychs**.
- **Living Ecosystem, Vertical Predator Counterplay & Surface Acoustics:**
  - **Vertical Shoggoth Catwalk Lash:** Lingering on an elevated catwalk during `HUNT` triggers a telegraphed upward pseudopod spike & crimson reticle—counterable by dashing, dropping through (`S + Space`), firing the 1931 Flash Camera (`V`), throwing a flare, or severing the pseudopod mid-lash with the Ice Pick (`X`).
  - **Flying Awakened Elder Thing & Emergent Predator Clash:** Articulated five-winged **Elder Thing** (`Rig_WingLeft`, `Rig_WingRight`, `Rig_HeadStar`, `Rig_Tentacles`) ascends to upper galleries when provoked—and when an Elder Thing and the Shoggoth cross paths in the same vault, they erupt into a violent **Predator Clash**, stunning the Shoggoth and opening a tactical bypass window.
  - **Diegetic Surface-Material Acoustics:** Distinct procedural audio & physics across `snow`, `ice`, hollow `catwalk` basalt (`1.35×` echo), `sea` stone, and viscous Shoggoth `tar` (`0.74×` drag + sticky echo).
- **1931 Folding Bellows Flash Camera, Field Workbenches & Seed Mutators:**
  - **1931 Magnesium Flash Camera (`V`):** Fires a blinding magnesium flash cone that stuns the coiling/lashing Shoggoth, repels the Elder Thing, and exposes **10 collectible silver-gelatin Photographic Plates** archived with custom monochrome artwork in the Field Journal (`user://archive.json`).
  - **Camp Stove & Field Workbench Tinkering:** Craft **Cyan-White Thermite Flares** (long-burn warming flares), recharge **Magnesium Flashbulbs** from headlamp battery, rig **Improvised Blasting Charges**, or **Temper your Ice Pick** (`2.2×` ice-wall breach & wider `1.24m` ledge-mantle reach).
  - **Daily Polar Dispatch & Expedition Mutators:** One-click deterministic UTC **Daily Dispatch** seed plus 3 stackable mutators (*Polar Night*, *Shattered Mind*, *Resonant Halls*).
- **Accessibility, Rebindable Controls & Twin-Stick Aiming:** Live keyboard & gamepad button remapping in `Controls & Settings`, right-stick twin-stick trajectory aiming for flares & blasting charges, and a `0%–150%` **Ink Outline Weight** shader slider persisted in `user://settings.cfg`.
- **Single-File Linux AppImage, macOS Universal DMG & Windows Portable Builds:** Automated Node-24 GitHub Actions pipeline exporting `MountainsOfMadness-linux-x86_64.AppImage`, `MountainsOfMadness-linux-x86_64.tar.gz` (with `./install-desktop-entry.sh`), `MountainsOfMadness-macos-universal.dmg`, `MountainsOfMadness-macos-universal.zip`, and `MountainsOfMadness-windows-x86_64.zip`.

---

## Controls (Rebindable Keyboard, Mouse & Twin-Stick Gamepad)

| Action | Default Keyboard / Mouse | Default Gamepad |
|---|---|---|
| Run | `A` / `D` or `←` / `→` | Left Stick / D-Pad |
| Jump & Ice-Pick Ledge Mantle | `W` / `↑` (variable height) | `A` |
| Crouch / Slide / Low Arch Culvert | `S` / `Shift` / `↓` | `LB` |
| Platform Drop-Through | `S` + `Space` (or double-tap `S`) | `LB` + `B` |
| Dash / Air-Dash | `Space` | `B` |
| Swing Ice Pick (or Sever Lash) | `X` | `RB` |
| 1931 Flash Camera (Stun & Plate) | `V` | `R3` (click right stick) |
| Inspect / Interact / Workbench | `E` / `Enter` | `X` |
| Aim & Throw Flare (Crimson/Thermite) | Hold `F` (Mouse / `W·A·S·D`), release | Hold `LT` + Right Stick |
| Aim & Throw Blasting Charge | Hold `C` (Mouse / `W·A·S·D`), release | Hold `RT` + Right Stick |
| Use Kerosene Flask | `Q` | `D-Pad Up` |
| Toggle Carbide Headlamp | `L` | `Y` |
| Shortwave Radio | `R` | `Start` |
| Field Journal, Plates & Keybinds | `Tab` | `Back` / `Select` |
| 3-Ring Star-Lock Dial | `1`–`3` or `W`/`S` ring · `A`/`D` or Drag spin · `E` lock | `D-Pad`/Stick `↑`/`↓` ring · `←`/`→` spin · `A` lock · `Y` force |
| Menus: Move Highlight / Select / Back | Mouse · `Esc` backs out | `D-Pad` or Left Stick · `A` · `B` |
| Tune Radio Dial | `A` / `D` or drag | `D-Pad` or Left Stick (hold to sweep) |
| Journal Tabs / Scroll | Mouse | `LB` / `RB` · Right Stick |
| Cancel Aim or Rebind | `Esc` | — |
| Mute / Unmute Audio | `M` | — |

---

## Project Layout

```text
project.godot                     # Godot 4.8 project (v4.0.0), autoloads, InputMap
export_presets.cfg                # Native Linux, Windows (.exe), and macOS presets (4.0.0)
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
   chmod +x MountainsOfMadness-linux-x86_64.AppImage
   ./MountainsOfMadness-linux-x86_64.AppImage
   ```
