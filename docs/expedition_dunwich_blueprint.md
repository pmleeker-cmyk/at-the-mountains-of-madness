# Expedition Blueprint: *The Dunwich Horror* (Chapter VI / Autumn Hills Lead)

A complete, self-contained design blueprint for the third major expedition launchable from **Professor's Study (Northwing)** & **Orne Memorial Library** in *Notes from the Northwing*.

---

## 1. Premise & How It Starts on Campus
- **In-World Date:** `DUNWICH · OCTOBER 1931 · HARVEST FOG`
- **The Hook:** Inspecting **Dr. Henry Armitage's Restricted Stacks Ledger** in Orne Memorial Library reveals an urgent margin note: a folio of Latin *Necronomicon* translations was torn out during a break-in, and **whippoorwills have gathered along the Miskatonic upper valley** near Dunwich.
- **Preparation Synergy:** Bringing **Dr. Armitage's Ibn-Ghazi Reagent** (from Orne Library) and **Tillinghast's UV Quartz Filter** lets you reveal and track the invisible horror across the autumn hills.

---

## 2. Visual & Atmospheric Identity
- **Palette:** Russet oak foliage, burnt-orange birch woods, mist-grey dry-stone walls, weathered unpainted gambrel clapboard, bruised violet twilight sky, and eerie silver-white heat-shimmer distortion when the invisible Horror approaches.
- **Audio (`AudioEngine`):** Whippoorwill chorus rising in tempo when danger nears, crunching autumn leaves & dry gravel footsteps, creaking barn timbers, heavy invisible hoof-like thuds rattling the ground, and distant hill-wind moaning through standing stones.

---

## 3. Five Interconnected Valley Zones (2.5D Layout, ~86m)

| Zone | Setting & Architecture | Signature Gameplay & Hazards |
|---|---|---|
| **1. Osborn's General Store & Covered Bridge** (`0–17m`) | Timber covered bridge over the upper Miskatonic, faded autumn signage, abandoned farm wagon. | Calm briefing & local rumor notes; pick up spare **Salt-Powder Cartridges** and **Surveyor's Chalk**. |
| **2. Whateley Farmhouse & Boarding Loft** (`17–34m`) | Two-story weathered gambrel farmhouse (`y = 0` parlor + `y = 2.35` boarded attic loft with torn-out rafters). | Search Wilbur Whateley's locked desk for the **Encrypted Diary Cipher** while avoiding structural floor collapses and barn-owl startles. |
| **3. Cold Spring Glen & Crushed Orchard** (`34–52m`) | Mist-choked ravine with flattened apple trees, foul sulfur pools, and massive **invisible footprints** pressed into wet mud. | **Signature Set-Piece — Tracking the Unseen:** The Horror is invisible unless dusted with **Powder of Ibn-Ghazi Salt Flares** or swept with the **UV Headlamp Filter**. |
| **4. Devil's Hop Yard & Stone Walls** (`52–70m`) | Barren, grassless hillside of jagged granite outcrops and elevated dry-stone ledges (`y = 2.35`). | Multi-tier stealth & acoustic evasion: use stone overhangs (`low_tunnels` / ledges) when the invisible wind-pressure wave sweeps across the ridge. |
| **5. Sentinel Hill Standing Stones** (`70–86m`) | Ancient pre-colonial monolith ring overlooking the autumn valley under bruised storm clouds. | **Climax:** Dust the Horror with **Powder of Ibn-Ghazi** to materialize its silhouette, then complete **Dr. Armitage's Three-Verse Banishment Incantation** (harmonic timing puzzle) while dodging shockwaves. |

---

## 4. Signature Mechanics & 2.5D Threats
1. **The Invisible Horror (Acoustic & Dust-Tracked Boss):**
   - Completely invisible by default—signaled by **flattened autumn grass/leaves**, **heavy directional thuds**, **whippoorwill swarms**, and a subtle **silver-violet refraction shimmer** in `antarctic_noir.gdshader`.
   - Throwing an **Ibn-Ghazi Salt Flare** or sweeping the **UV Quartz Beam** materializes it for 8 seconds, revealing weak points and interrupting its charge.
2. **Whippoorwill Tension Meter (Diegetic Audio-Visual Cue):**
   - Perched birds along fence posts and eaves take flight and call louder as the Horror closes in—giving players a pure in-world warning without extra HUD clutter.
3. **Dr. Armitage's Banishment Ritual:**
   - Reuses the procedural `Control._draw()` tactile puzzle framework (`modals_ui.gd`) as a 3-chord Latin resonance alignment atop Sentinel Hill.

---

## 5. Endings & Museum Curio Rewards
1. **SILENCE ON SENTINEL HILL (True Ending):** Materialize the Horror with Ibn-Ghazi powder and complete Dr. Armitage's banishment ritual before midnight.
   - *Curio Unlocked:* **Armitage's Brass Powder Censer** (displays in Study Curio Vitrine; `+2` starting Ibn-Ghazi Salt Flares on all expeditions).
2. **FLIGHT OVER THE COVERED BRIDGE (Survival Ending):** Recover Wilbur's cipher notes from the farmhouse and escape back across the covered bridge before the Horror reaches the valley road.
   - *Curio Unlocked:* **Whateley Cipher Notebook** (`+1` starting Insight & faster journal decoding).
3. **THE CALL FROM THE SKY (Failure / Madness Ending):** Overwhelmed on Sentinel Hill as the standing stones resonate with the sky.
