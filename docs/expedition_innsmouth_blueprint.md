# Expedition Blueprint: *The Shadow Over Innsmouth* (Chapter V / Coastal Lead)

A complete, self-contained design blueprint for the next Lovecraftian expedition launchable directly from **Professor's Study (Northwing)** in *Notes from the Northwing* once Fable's Campus & Blender upgrade wraps up.

---

## 1. Premise & How It Starts in the Study
- **In-World Date:** `INNSMOUTH · NOVEMBER 1931 · SPRING TIDE`
- **The Hook:** After finding the **Card Catalog Slip** in Orne Memorial Library and the **Devil's Reef Coast Guard clipping** in the Faculty Lounge, a salt-stained **Newburyport Bus Ticket & Marsh Refining Co. Assay Envelope** appears on the Study Desk.
- **Departure Choice:** At the **Study Door** (`campus_gate`), the player can now choose between:
  1. **Sail South — Ross Island, Antarctica** (*At the Mountains of Madness*, Ch. I–III)
  2. **Take the Coastal Bus — Innsmouth, Massachusetts** (*The Shadow Over Innsmouth*, Ch. V)
  3. **Unlatch the Humming Crate** (*Arkham Blackout*, Ch. IV)

---

## 2. Visual & Atmospheric Identity
- **Palette:** Salt-bleached clapboard grey, wet slate roofs, bruised Atlantic indigo fog, sickly sea-green bioluminescence on tide-slicked pilings, and warm amber gaslight from the Gilman House windows.
- **Weather & Shaders:** Horizontal coastal drizzle, rolling sea-fog banks, glistening wet cobblestone reflections, and subtle bioluminescent tide-foam pulses (reusing `antarctic_noir.gdshader` with a sea-mist teal-indigo preset).
- **Audio (`AudioEngine`):** Distant foghorn blasts every 18–25s, lapping harbor surf, creaking wooden pier pilings, wet cobblestone footsteps, and rhythmic *croaking/webbed-foot* patrols in the alleys.

---

## 3. Five Interconnected Coastal Zones (2.5D Layout, ~88m)

| Zone | Setting & Architecture | Signature Gameplay & Hazards |
|---|---|---|
| **1. Federal Street & Bus Depot** (`0–18m`) | Sagging Georgian clapboard storefronts, boarded windows, salt-rusted streetlamps, Joe Sargent's idling bus. | Low-threat investigation intro. Talk/read **Zadok Allen's rum-stained wharf notes** (reveals Marsh Refinery secret & tide timetable). |
| **2. Gilman House Hotel** (`18–36m`) | 2-tier 2.5D interior: rain-streaked corridor, locked guest rooms (`y = 0`), creaking upper fire-escape/roof ledge (`y = 2.35`). | **Signature Set-Piece — The Bolt-Locking Chase:** Cultists & hybrids try the doors below; bolt transoms (`[E]`), slip out the second-story window onto the mansard roof catwalk, and evade searchlights. |
| **3. Esoteric Order of Dagon Hall** (`36–54m`) | Converted Masonic hall with tarnished gold-alloy reliefs, leaded marine stained glass, and flooded cellar culverts (`low_tunnels`). | **Innsmouth Gold-Alloy Assay Puzzle** (already built in `modals_ui.gd`!) unlocks the seawall floodgate key and reveals Marsh's ledger. |
| **4. Innsmouth Tidal Docks & Breakwater** (`54–72m`) | Rotting timber wharves, rusted Marsh Refining Co. cranes, and **Rising Tide Waterlines** (periodic surge floods low walkways—climb pilings/catwalks `y = 2.35` to stay dry!). | **Deep One Stalkers** patrol the tide-line; sensitive to sound/light. Counter with **Magnesium Flash Camera**, **Salt Flares**, or acoustic diversion spikes. |
| **5. Devil's Reef Lighthouse & Sea Cave** (`72–88m`) | Jagged basalt breakwater overlooking Devil's Reef, ruined brass lighthouse lens tower, and glowing abyssal tide-pool. | **Climax:** Align the **Brass Fresnel Lighthouse Lens** (3-ring prism alignment) to signal the **USCG Cutter *Vigilant*** offshore—or descend into the luminous reef trench. |

---

## 4. New Mechanics & Orthogonal 2.5D Threats
1. **Rising Spring Tide (`tide_level`)**: Every 22s, a black Atlantic surge swells `+0.65m` across low pier sections (`y = 0`), slowing movement and drawing Deep Ones unless you mantle onto elevated pilings or roof walkways (`y = 2.35`).
2. **Gilman House Bolt & Transom Stealth**: Wooden hallway doors can be bolted (`[E]`) to buy 6s against pursuing **Innsmouth Cultists** while you climb to the upper roof eaves.
3. **Deep One Amphibian Predators**:
   - Emerge from water edges with a distinct wet-gurgle telegraph.
   - Blinded briefly by the **1931 Flash Camera `[V]`** or **Ibn-Ghazi Salt Flare**, and driven back into the surf by the **Lighthouse Fresnel Beam**.
4. **Radio Ghost Frequencies (Coastal Band)**:
   - `95.4 kHz` — USCG *Vigilant* Devil's Reef sonar relay (marks submerged Deep One positions on `_SurveyorStrip`).
   - `99.2 kHz` — Newburyport Harbor Dispatch (warns 4s before each Spring Tide surge).

---

## 5. Four Endings & Persistent Museum Curio Rewards
1. **DAWN OVER NEWBURYPORT (Escape Ending):** Signal the USCG Cutter *Vigilant* from the Devil's Reef Lighthouse and outrun the harbor pursuit to the Rowley road.
   - *Curio Unlocked:* **Marsh Refining Assay Weight** (`+15%` stamina recovery & quiet footsteps in wet/coastal zones).
2. **THE FEDERAL RAID (Investigation Ending):** Recover both Zadok Allen's testimony and the Marsh Refinery gold ledger before signaling the Treasury agents.
   - *Curio Unlocked:* **Innsmouth Gold-Alloy Tiara Fragment** (displays in the Study Curio Vitrine; `+1` starting Insight & highlights secret seawall latches).
3. **THE CALL OF Y'HA-NTHLEI (Secret / Low-Sanity Ending):** At `sanity < 25` and full Insight, step voluntarily into the luminous Devil's Reef tide-pool—discovering an unsettling family resemblance in the Marsh family tree.
4. **TAKEN BY THE TIDE (Failure Ending):** Overwhelmed on the Gilman House stairs or dragged beneath the breakwater surge.

---

## 6. Clean Integration Hooks for `GameState` & `WorldBuilder3D`
- `GameState.enter_innsmouth_harbor()` → sets `chapter = 5`, populates 5 coastal zones, tide cycle state, and Gilman House bolt flags (all serializable in `RUN_SAVE_FIELDS`).
- `InnsmouthBuilder` (`scripts/world/innsmouth_builder.gd`) → mirrors `MiskatonicBuilder` using 1:1 `PlaneMesh`/`QuadMesh` coastal textures (`StudyTextures` pattern) and Blender `.glb` hero props (`prop_gilman_sign.glb`, `prop_fresnel_lens.glb`, `creature_deep_one.glb`).
- Reuses existing **Innsmouth Gold-Alloy Geological Assay** puzzle in `modals_ui.gd` and **95.4 kHz USCG Devil's Reef** radio band with zero duplicate systems.
