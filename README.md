# At the Mountains of Madness *(v2.7.0)*

A stark Antarctic cosmic horror survival game inspired by H.P. Lovecraft's 1931 novella, featuring Blender 4.0 Cycles 2.5D art, volumetric lighting, spatial 3D Web Audio, seeded procedural expeditions, and a two-act descent.

Lead **Prof. Dyer** and **Danforth** from **Lake's Forward Camp** across the polar ridges, into the cyclopean halls of the **Elder Thing city**, and—if you dare unseal the **Five-Pointed Gate**—down to **Chapter II: The Subterranean Sea**.

---

## Key Gameplay Mechanics

- **Two-Act Seeded Expeditions:** Enter or roll any expedition seed (`81S-492`) and choose **Expedition** or **Polar Gale (Hard)** mode. Every seed rearranges outdoor zones, procedural basalt hall archetypes, radio frequencies, murals, and the Star Lock glyph code.
- **Stealth, Alcoves & Headlamp Discipline:** Hold `Shift` to sneak quietly; crouch inside shadowed basalt alcoves and kill your headlamp (`L`) to let the **Shoggoth** glide past unseen. Flash your lamp near **Giant Blind Albino Penguins** or the **Awakened Elder Thing** and they will shriek or drone back.
- **Action Survival Combat & Tools:** Recover Lake's tempered **Ice Pick** (`X` / Click) to sever erupting tendrils, shatter falling icicles, and chip frost from murals; **Dash** (`Space`) through lunges; throw **Crimson Flares** (`F`) to stun or lure the Shoggoth; drink **Kerosene Flasks** (`Q`) for heat and battery; and plant **Blasting Charges** (`C`) to breach glacial barriers and hidden masonry caches.
- **Tactical Shortwave Radio (`R`):** Sweep the bakelite dial to lock onto three live bands:
  - **Arkham Ship:** Steadies Danforth's morale and restores Sanity once per expedition.
  - **Lake's Relay:** Reveals the cracked masonry secret cache zone and decodes a missing Star Lock glyph.
  - **Subterranean Abyss:** Triggers a directional Shoggoth sonar ping at the cost of Echo.
- **Field Journal & Star Lock (`Tab`):** Review vitals, decoded Star Seal glyphs (`I / II / III`), collected field notes & mural transcriptions, controls, persistent audio settings, and your 5-ending expedition archive.
- **Chapter II: The Subterranean Sea:** Unseal the Five-Pointed Gate, hold the threshold, and descend into a four-zone warm phosphorescent ocean to ignite three **Elder Beacons** while evading an escalating Shoggoth pursuit.
- **Five Endings:** *Expedition Survivor*, *Light on the Abyss*, *Beyond the Mountains* (full Insight), *Frozen in Silence*, and *The Final Whisper*.

---

## Download Desktop Apps *(Auto-Updating)*

Pre-built **Windows**, **macOS**, and **Linux** downloads are published automatically on the **[Releases page](https://github.com/pmleeker-cmyk/at-the-mountains-of-madness/releases)**.

The Electron desktop app starts instantaneously from its local/cached build and checks GitHub in the background using ETag caching so new game updates arrive automatically on your next launch.

### One-Line Terminal Launch
- **macOS / Linux:**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/pmleeker-cmyk/at-the-mountains-of-madness/main/scripts/play.sh | bash
  ```
- **Windows (PowerShell):**
  ```powershell
  irm https://raw.githubusercontent.com/pmleeker-cmyk/at-the-mountains-of-madness/main/scripts/play.ps1 | iex
  ```

---

## Controls

| Action | Key |
|---|---|
| Walk | `A` / `D` or `←` / `→` |
| Sneak / Hide in Shadow Alcove | Hold `Shift` (+ `L` to kill headlamp) |
| Dash | `Space` |
| Swing Ice Pick | `X` or Click |
| Inspect / Interact / Steady Danforth | `E`, `Enter`, or Click hotspot |
| Throw Crimson Flare | `F` |
| Use Kerosene Flask | `Q` |
| Plant Blasting Charge | `C` |
| Toggle Headlamp | `L` |
| Analog Shortwave Radio | `R` |
| Field Journal, Notes & Settings | `Tab` |
| Select Log / Star Lock Choice | `1`–`5` |
| Close Modal / Step Back | `Esc` |
| Mute / Unmute Audio | `M` |

---

## Development & Architecture

Source files live modularly under `src/game/` and bundle into the single-file deliverable `src/index.html` (which preserves compatibility with the Electron background auto-updater):

```text
src/game/
  template.html     # Semantic HTML layout & modals
  styles.css        # 1931 Miskatonic brass/parchment/bakelite UI
  assets.json       # Embedded Blender 4.0 Cycles sprites & backdrops
  js/
    constants.js    # Viewport, difficulty presets, PRNG, lore pools
    state.js        # Game state, settings & archive persistence
    audio.js        # Spatial 3D Web Audio & multi-voice piping synth
    combat.js       # Combat, items, flares, blasting charges & feedback
    world.js        # Seeded Act I & Chapter II world generators
    ui.js           # HUD, Journal tabs/notes, Radio payoffs, Star Lock
    update.js       # Simulation loop, menu pause & AI behaviors
    render.js       # 2.5D Cycles renderer, volumetric lighting & prompts
    main.js         # Asset loader, letterbox input mapping & RAF loop
scripts/
  build.js          # Zero-dependency bundler -> src/index.html
  verify.js         # Automated integrity & gameplay regression checks
```

### Run & Test from Source

```bash
npm install
npm run build   # Bundle src/game/* -> src/index.html
npm test        # Run automated build, DOM, asset & logic verification
npm start       # Build and launch the Electron desktop app
```
