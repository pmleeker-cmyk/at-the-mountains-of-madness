# At the Mountains of Madness *(v4.0.0 — Mythos & Miskatonic University Edition · Native Godot 4.8)*

A **100% native desktop 2.5D Antarctic & Arkham cosmic horror survival game** built in **Godot 4.8** using real 3D **Blender 4.0** hero rigs, Mignola-style chiaroscuro ink-outline rendering, volumetric carbide & ultraviolet headlamp cones, multi-tier vertical platforming & Ice-Pick ledge mantling, zero external audio/texture dependencies, procedural 16-bit spatial audio, full keyboard + mouse + gamepad support, and standalone Linux/Windows/macOS executables *(zero browser, zero Electron)*.

Guide solo Miskatonic University geologist **Prof. William Dyer** from **Lake's Wrecked Forward Camp** across katabatic polar ridges, through the cyclopean halls of the **Elder Thing city**, down into **The Subterranean Sea**, the **Wreck of U-29 & Dagon Trench**, or the **24,000-ft Plateau of Leng**—and return home to **Arkham, Massachusetts (Autumn 1931)** for **Act III / Campaign II: Miskatonic University**, where the recovered Antarctic relics awaken across five interconnected campus and sub-campus zones.

---

## What's New in v4.0.0 — H.P. Lovecraft Mythos & Miskatonic University Expansion

### 1. Post-Antarctic Campaign: Miskatonic University (Arkham, 1931–1935)
Triggered seamlessly after surviving Antarctica—or launched directly from the Title Screen via **Expedition Dossier `1931-MISKATONIC`** (or the post-expedition **Enter Miskatonic University** dispatch):
- **5 Interconnected 1931 Miskatonic Campus & Catacomb Zones** rendered in Mignola chiaroscuro ink-outline 2.5D with wind-lashed Arkham autumn rain, Georgian brick & limestone Gothic arches, gas/electric campus lamps, and wrought-iron balconies:
  1. **Geology Hall & Miskatonic Museum Special Collections:** Dyer's laboratory burner & darkroom plate developer, mineralogy assay bench, the awakened **Shining Trapezohedron** blackout vault, and the persistent **Miskatonic Museum Display Cabinet** (`user://archive.json` equippable Curio loadouts).
  2. **Orne Memorial Library — Restricted Stacks:** Multi-tier cast-iron bookstack catwalks, dumbwaiter crawl-shafts, Dr. Henry Armitage's locked *Necronomicon* / *Pnakotic* Ward, and Prof. Peaslee's **Yithian Custodial Scroll-Case**.
  3. **Physics Wing & Gilman's Non-Euclidean Rafters:** Tillinghast UV resonators, `37°/143°` violet folded-space corner portals, and **Brown Jenkin** rat-thing attic crawlways.
  4. **Wilmarth Folklore Archive & Phonograph Study:** Leaded-glass upper galleries patrolled by voice-mimicking **Mi-Go** infiltrators hunting the Antarctic relics and brass **Brain-Cylinder**.
  5. **Sub-Campus Arkham Catacombs & The Six-Thousand-Step Well:** 17th-century foundations beneath campus with phosphorescent *Shunned House* mold, Crookes cathode locks, wind-vortex **Flying Polyps**, and the Arkham-to-Antarctica abyssal conduit climax.
- **Persistent Miskatonic Museum Curios & 6 Expedition Dossiers:** Unlock and equip 7 persistent Museum Curios (*Pickman's Camera*, *Tillinghast UV Lens*, *Armitage's Ibn-Ghazi Kit*, *Dr. Muñoz's Ammonia Case*, *Pabodie's Geophone*, *Yuggoth Brain-Cylinder*) and launch 6 seeded Dossiers (`1931-ARKHAM`, `1931-MISKATONIC`, `1935-HAUNTER`, `1930-YUGGOTH`, `1935-PEASLEE`, and `1930-KN-YAN` Endless Subterranean Descent across Blue-Lit K'n-yan, Red-Lit Yoth, and Lightless N'kai).
- **12 Canonical Endings & Arkham Gazette Dispatches:** Including *Guardians of Miskatonic*, *Men of Another Age*, *The Shadow Out of Time*, *Three-Lobed Darkness*, *The Ivory Dolphin*, *The Plateau of Leng*, and *The Starkweather-Moore Dossier*.

### 2. Expanded Antarctica: 10-Band Shortwave Radio, 4 Log Decks, Colour Shader & Psychosis
- **10-Band `REC-4` Shortwave Radio:** Every seeded run includes the 3 core expedition bands (*S.S. Arkham*, *Lake's Camp*, *Sub-Glacial Relay*) plus **7 Mythos Ghost Frequencies** with real tactical payoffs:
  - `~88.8 kHz` (*The Dunwich Horror* — Dr. Armitage, 1928): Unlocks **Powder of Ibn-Ghazi** Salt Flare synthesis & grants `+1` Salt Flare.
  - `~91.8 kHz` (*The Whisperer in Darkness* — Prof. Wilmarth, 1930): Marks elevated upper-catwalk caches on the Brass Surveyor Strip.
  - `~95.4 kHz` (*The Shadow Over Innsmouth* — USCG Devil's Reef): Extends Shoggoth sonar blip duration.
  - `~101.2 kHz` (*The Call of Cthulhu* — *S.S. Vigilant*): Highlights `37°` non-Euclidean spatial folds and secret masonry seams.
  - `~106.0 kHz` (*The Temple* — *U-29* Hydrophone, Ch. II): Remotely pre-charges the nearest Elder Beacon & marks sunken cache coordinates.
  - `~107.0 kHz` (*Nyarlathotep* — Geomagnetic Aurora): Inductively recharges Headlamp Battery to `100%` (`+Echo`).
  - `~107.8 kHz` (*The Shadow Out of Time* — July 1935 Drift): Dyer hears his own 1935 voice from Australia, decoding Ring III's Star Seal glyph.
- **4 Seeded Expedition Log Decks:** Recover multi-author field notes from *Lake's Dissections*, *Young Gedney's Missing Notebook*, *Pabodie's Drill & Bulkhead Notes*, and *Armitage's Restricted Clippings*.
- ***The Colour Out of Space* Shader & Readable Psychosis:** `antarctic_noir.gdshader` keeps crisp Mignola chiaroscuro ink-and-paper everywhere except around meteoric **Aerolite Craters**, where an unnatural phase-shifted magenta-chartreuse halo (`colour_presence` / `colour_uv`) drains batteries at `2.2x` while supercharging flares into **Spectrum Flares**. At low Sanity (`< 28`), phantom 5th webbed footprints stalk `1.8m` behind Dyer (vanishing immediately when illuminated), *Polaris* & 1935 *Shadow Out of Time* phantom entries haunt the journal, and *Rats in the Walls* sub-masonry scurrying doubles as a secret-wall proximity tell.

### 3. New Mythos Zones, Orthogonal 2.5D Creatures, 1931 Tools & 5 Tactile `_draw()` Puzzles
- **New Antarctic Zones & Alternate Act II Routes:** *Aerolite Craters*, *Shining Trapezohedron Light-Inversion Vaults*, *Nameless City Suction Crawlways*, *In the Walls of Eryx Refractive Crystal Barriers*, *Shunned House Phosphorescent Mold*, and *Witch-House `37°/143°` Corner Folds*—plus alternate Five-Pointed Star-Lock glyph triads (`[WAVE · EYE · STAR]` for **Act II-B: Wreck of U-29 & Dagon Trench** and `[SPIRE · WING · STAR]` for **The Plateau of Leng**).
- **Orthogonal 2.5D Threats:** **The Haunter of the Dark** (manifests in darkness near Trapezohedron vaults; banished by light), **Flying Polyps** (wind-vortex predators immune to crimson flare stun; countered by Basalt Bulkheads, Ibn-Ghazi dust, Blasting Charges, or Crookes discharge), **Mi-Go Fungoid Scouts** (elevated `y = 2.35` sentries projecting fake crate lures), **Brown Jenkin Rat-Things** (contesting low crawlways unless flushed by fast Slide + Headlamp), **Silent Night-Gaunts** (zero-audio high-shelf swoopers broken by `[X]` Ice-Pick swings), **Colour Globules**, and **Dormant Star-Spawn** `38 Hz` telepathic swells (warded by Elder Beacons).
- **1931 Miskatonic Tools & Relics:**
  - **1931 Folding Plate Camera ("Pickman's Lens") `[V]`:** Fires a magnesium flash-powder stun cone and exposes glass plates developed at Stoves/Darkrooms for `+20 Insight` (revealing eerie background figures at low Sanity).
  - **Tillinghast UV Quartz Headlamp Filter `[U]`:** Secondary ultraviolet beam (`2.4x` battery drain) revealing invisible Polyps, Eryx walls, Mi-Go illusions, and `37°` spatial folds.
  - **Powder of Ibn-Ghazi Salt Flares `[T]` / `[F]`**, **Dr. Muñoz's Ammonia Cooling Ampoules** (`-28% Heat` for `12s` thermal cloak & steam/mold immunity), **Pabodie's Geophone Thumper Spike**, **Crookes Cathode-Ray Discharge Tube** (`35%` battery electrical burst), and the cursed **Yuggoth Brass Brain-Cylinder** (live English subtitles for alien piping & buzzing).
- **5 Procedural `Control._draw()` Tactile Puzzles** (full keyboard, mouse, and gamepad support + synthesized audio): *Erich Zann's 5-Reed Harmonic Pitch-Pipe* (allowing peaceful scientific reconciliation with an Awakened Elder Thing), *Gilman's Non-Euclidean Brass Sextant* (`225°` hyperbolic fold), *Yithian Curvilinear Scroll-Case*, *U-29 Brass Hydrophone & Morse Key*, and *Miskatonic Mineralogy & Gold-Alloy Assay*.

---

## Controls (Keyboard, Mouse & Gamepad)

| Action | Keyboard / Mouse | Gamepad |
|---|---|---|
| Run | `A` / `D` or `←` / `→` | Left Stick / D-Pad |
| Jump, Ice-Pick Ledge Mantle & `37°` Fold Up | `W` / `↑` (variable height) | `D-Pad Up` |
| Crouch / Slide / Low Culvert & `143°` Fold Down | `S` / `Shift` / `↓` | `LB` |
| Platform Drop-Through | `S` + `Space` (or double-tap `S`) | `LB` + `B` |
| Dash / Air-Dash | `Space` | `B` |
| Swing Ice Pick | `X` | `X` |
| Inspect / Interact / Engage Puzzle | `E` / `Enter` | `A` |
| Aim & Throw Active Flare (Crimson / Ibn-Ghazi) | Hold `F` (steer Mouse / `W·A·S·D`), release | `RB` |
| Cycle Flare Type (Crimson ↔ Ibn-Ghazi Salt) | `T` | — |
| Aim & Throw Blasting Charge | Hold `C` (steer Mouse / `W·A·S·D`), release | `RT` |
| Use Kerosene Flask | `Q` | `LT` |
| Toggle Carbide Headlamp | `L` | `Y` |
| Toggle Tillinghast UV Quartz Filter | `U` | — |
| Fire 1931 Plate Camera ("Pickman's Lens") | `V` | — |
| Use Active Field Gadget (Ammonia / Thumper / Crookes) | `G` | `R3` |
| Cycle Field Gadget | `B` | `L3` |
| Shortwave Radio (10 Seeded Bands) | `R` | `Start` |
| Field Journal & Notes | `Tab` | `Back` / `Select` |
| Star-Lock & Mythos Tactile Puzzles | `W·A·S·D` / `1`–`5` / Mouse Drag · `Space` Aux · `E` Lock | D-Pad / `A` / `X` |
| Close Modal / Cancel Aim | `Esc` | — |
| Mute / Unmute Audio | `M` | — |

---

## Project Layout

```text
project.godot                     # Godot 4.8 project (v4.0.0), autoloads, InputMap
export_presets.cfg                # Native Linux, Windows (.exe), and macOS (.zip) presets
build/
  install-desktop-entry.sh        # One-command Linux .desktop launcher installer
scenes/
  main.tscn                       # Main 2.5D 3D world + PostFX + native CanvasLayer UI
scripts/
  autoload/
    mythos_data.gd                # v4.0.0 Mythos & Miskatonic catalog, 12 endings, curios, dossiers, radio
    game_state.gd                 # Seeded Antarctica, U-29, Leng, 5-zone Miskatonic University, saves
    audio_engine.gd               # Procedural 16-bit WAV synth (piping, Zann chords, hydrophone, UV, rats)
  world/
    world_builder.gd              # 3D Blender .glb zones, parallax Elder skyline, catwalks, Miskatonic rain
    mythos_world_ext.gd           # Procedural 3D Miskatonic bays, Mythos zone architecture & creature rigs
    actors_3d.gd                  # Solo Dyer rigs, Living Shoggoth, orthogonal 2.5D threats, phantom prints
    main_game.gd                  # Core loop, platform physics, 1931 tools, Mythos hazards, Act III climax
  ui/
    hud_ui.gd                     # 1931 minimal HUD, gadget/flare badges, Surveyor Strip & chalk throw arc
    modals_ui.gd                  # Title Dossiers/Curios, 10-band Radio, Rubbing, Star-Lock, 12 Dispatches
    mythos_puzzles_ui.gd          # 5 procedural Control._draw() tactile puzzles (keyboard/mouse/gamepad)
assets/
  models/*.glb                    # Real-time glTF 2.0 3D models exported from Blender 4.0.2
  shaders/antarctic_noir.gdshader # Mignola ink-outline Sobel shader + Colour Out of Space intrusion
blender/
  scenes/*.blend                  # Editable source Blender 4.0 3D scenes
  export_glb.py                   # Batch Blender 4.0.2 hero rig, landmark & GLB generator
tests/
  run_headless_tests.gd           # 125-assertion automated Godot 4.8 headless verification suite
```

---

## Development & Building Locally

1. **Open in Godot 4.8:** Open `project.godot` in Godot 4.8 and press **F5** to play natively.
2. **Re-export Blender 4.0.2 scenes:**
   ```bash
   blender -b --python-exit-code 1 -P blender/export_glb.py
   ```
3. **Run the 125-check headless verification suite:**
   ```bash
   godot --headless --path . --import
   godot --headless --path . res://tests/test_runner.tscn
   ```
4. **Install Linux Desktop Launcher (from extracted release archive):**
   ```bash
   ./install-desktop-entry.sh
   ```
