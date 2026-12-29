# Changelog

All notable changes to **Notes from the Northwing** are documented in this file.

## [Unreleased] — Gameplay, Chapter Gating, Narrative & Visuals Pass
- **Tutorial Protection Fix (Part 1):** Scoped `is_tutorial_death_protected()` to Chapter I (`<= 180s` in ruins), credited steps out of order, held back Shoggoth attacks until `hiding` is taught or protection expires, and added a spare flare safety net at the `flares` step.
- **Fair, Frightening Shoggoth & Checkpoints (Part 2):** Tuned hunt speed to `3.6–5.6 m/s` (capped at `6.3 m/s` on Standard), lunge range to `4.8 m`, `1.4 s` post-hit recoil, real-cover stealth (`alcove` or foreground cover prop), `6–10 s` search with `1.5 s` cover-check warning, shove-only ordinary pick swings with wind-up parry stun + anti-chain immunity, `~5 m` final collapse pacing, and checkpoint recovery (`Heat`/`Sanity >= 55`) with optional `Permadeath` mutator.
- **Chapters V–VIII Playable Gating (Part 3):** Gated Innsmouth behind Zadok + harbor lamp + 1 tide surge, forced the Dunwich Horror to hide and require re-dusting after each verse, gated Commoriom behind leaf + brazier + obsidian name + flare + `25 s` arch hold, and gated Stregoicavar behind 3 strikes on the Black Stone between shadow passes.
- **Narrative, UI & Documentation (Part 4):** Fixed Study thought voice mismatch, suppressed HUD goal bar whenever an active tutorial prompt is shown, and updated `README.md`, `CHANGELOG.md`, and `docs/STOREFRONT_AND_TRAILER.md` to accurately note the **91 generated WAV files** (`tools/generate_audio_bank.py`, not recorded).

## [7.1.0 – 7.2.0] — 2026-12-29 (Polish, Typography, Trim & Finish Pass)
- Bundled EB Garamond and readable sans fonts with text scaling (`100%` / `125%` / `150%`), unified `menu_style.gd` layout, single-line goal bars at `1280×720`, clean stencil-masked Dyer lighting (`DyerPortraitKey`), 512 px parka/tweed textures, smooth uniform cover fade, Guided Opening tutorial, and scholar profile save-slot protection.
- Added the 91-file generated acoustic WAV bank via `tools/generate_audio_bank.py`.

## [6.1.0 – 6.12.0] — 2026-12-28 (Combat Clarity, Controls, Ch. V–VIII & Perf Pass)
- Overhauled combat clarity, damage attribution counters, controls feel, Ice-Pick parry & frost shield, Ch. V–VIII bespoke mechanics (`InnsmouthMechanics`, `DunwichMechanics`), cosmic horror narrative pack, performance caching, and save-schema integrity guards.

## [6.0.0] — 2026-12-28 (Forward+ Graphic Novel Edition)

### Forward+ Rendering, Mignola Chiaroscuro & Ink Pipeline
- **Desktop Vulkan Forward+ Renderer & 3D Depth+Normal Outlines:** Upgraded desktop rendering to **Forward+** (`project.godot`) with automatic `gl_compatibility` fallback (`is_forward_plus()`), true 3D depth+normal-buffer Mignola outlines (`assets/shaders/noir_depth_outline.gdshader`) using one-sided silhouette detection and viewport-scaled `ink_width` (`720p`–`4K`), plus guarded Forward+ **SSAO**, **SSIL**, **Volumetric Fog**, and 4-split directional shadows.
- **Mignola Chiaroscuro & Hand-Wobbled Cross-Hatching:** Added 5-band stepped tonal compression (`chiaroscuro_steps`) and resolution-independent diagonal pen-and-ink shadow cross-hatching (`hatch_strength`) in `assets/shaders/antarctic_noir.gdshader`, tuned per-renderer (`0.36 / 0.50` Forward+, `0.28 / 0.26` Compatibility, `0.0` in Campus) alongside reactive frost, flash-camera pulse, and magnesium flare-kiss VFX.
- **Calibrated Lighting, Skyline & Living Dyer:** Re-calibrated Antarctic snow albedo and outdoor sun, added towering parallax mountain silhouettes, three-point player visibility rim lighting (`dyer_rim` + `HeadlampLensGlint` + `ColdBreathVapor`), seamless Dunwich Sentinel Hill autumn-to-violet sky blending, and regraded Blender storefront capsules (`docs/storefront/`).

### 24+ Sculpted Blender PBR Modular Kits & Hero Assets (Chapters I–VIII)
- **Complete Replacement of Raw Primitives:** Added 24 sculpted single-node Blender PBR `.glb` kits (`blender/build_expedition_kits.py`) across all 8 expedition chapters:
  - *Architecture & Traversal:* `kit_cyclopean_catwalk`, `kit_ice_shelf`, `kit_basalt_arch`, `kit_catwalk_corbel`, `kit_catwalk_pillar`, `kit_stair_steps`, `tile_glacier_snow`, and `tile_cyclopean_flagstone` (extending into Chapter III Violet Rim).
  - *Chapter-Specific 2.5D Foreground Cover:* `kit_fg_cover_basalt` (Ch. I–III/VII), `kit_fg_cover_library` (Ch. IV), `kit_fg_cover_wharf` (Ch. V), `kit_fg_cover_fieldstone` (Ch. VI/VIII), and overhead `kit_fg_silhouette_arch`.
  - *Interactable Hero Props & Apparatus:* `kit_expedition_crate`, `kit_camp_stove` (1931 cast-iron potbelly stove with kettle & firebox grate), `kit_mural_frame`, `kit_bulkhead_lever`, `kit_sea_beacon`, `kit_astral_pylon`, and all 5 sculpted scientific apparatus stations (`kit_apparatus_zann_pipe`, `kit_apparatus_gilman_sextant`, `kit_apparatus_yith_scroll`, `kit_apparatus_u29_hydrophone`, `kit_apparatus_geology_assay`).
- **Dyer & Mythos Creature PBR Readability Pass:** Broadened wet/matte roughness separation and silhouette contrast across `char_dyer.glb`, `creature_shoggoth.glb`, `creature_elder_thing.glb`, `creature_deep_one.glb`, and `creature_dunwich_horror.glb`.

### Gameplay Feel, Procedural Foley, UI Declutter & Hygiene Guards
- **Tactile Game Feel & Gamepad Haptics:** Added persistent `fx_haptics` controller rumble and micro-hitstop across Ice-Pick mantles, pick strikes, 1931 Flash Camera shots, bulkhead levers, Star Lock turns/unlocks, and apparatus puzzles; widened Ice-Pick ledge-mantle reach and added underside ceiling collision & bonk feedback without the Ice Pick.
- **Chapter Surface Footsteps, Prop Foley & Stealth Acoustics:** Synthesized 7 new procedural WAV cues (`step_wharf`, `step_leaves`, `step_obsidian`, `step_shale`, `kettle_simmer`, `lever_clank`, `mantle_pick`) plus progressive low-pass acoustic muffling inside low crawl-arches and 2.5D foreground depth cover.
- **Decluttered HUD, Expanded Settings & Archival Field Honors:** Softened corner HUD plates and suppressed passive hazard clutter when `[E]` prompts are active; added persisted **Brightness** (`50%–160%`), **Ink Cross-Hatching**, and **Gamepad Haptics** controls to the Journal Settings tab; added animated Caseboard red/gold twine reveal and Miskatonic **Field Honors** commendations on *The Arkham Advertiser* ending ledger.

### Verification
- **1,257 / 1,257** headless unit & hygiene tests passing (`tests/test_runner.tscn`), including automated zero-negative-scale GLB winding guards and full `MODEL_PATHS` resolution checks.
- **61 / 61** automated full-campaign playthrough tests passing (`tests/playthrough_runner.tscn`), 0 script or shader errors.

## [5.2.0] — 2026-12-27 (Scholarly Action-RPG, Companions, Relics & Return Expedition NG+)

### v5.1–v5.2 Scholarly RPG Systems
- **Miskatonic Department Standing & Commendation Letters:** Earn Reputation across the **Orne Memorial Library**, **Engineering Wing**, and **Folklore Department** to unlock 6 tiered departmental perks (Rank 1 @ 25 rep, Rank 2 @ 60 rep) and automatically archive 6 official 1931 Miskatonic Commendation Letters in the Field Journal.
- **Orne Library Study Tomes & Ch. V–VIII Field Skill Checks:** Study 5 restricted Orne Library tomes (advancing 1 Campus Period for `+20 XP` & `+12 Dept Rep`), plus live `[MECHANICS 2]`, `[OCCULTISM 3]`, `[FIELDCRAFT 2]`, and `[COMPOSURE 3]` field skill checks across Innsmouth, Dunwich, Commoriom, and Stregoicavar.
- **Expedition Field Companions & Active Shortwave Directives:** Assign **Dr. Henry Armitage**, **Prof. Frank H. Pabodie**, or **Prof. Albert N. Wilmarth** for passive expedition bonuses, 1×/run emergency rescues (*Emergency Ward* +25 Sanity, *Thermal Reserve* +25 Heat), **24 chapter-specific shortwave callouts**, and **1×/chapter active Field Directives** (*Latin Counter-Chant*, *Thermal Overdrive*, *Folklore Bearing*) triggered directly from the Shortwave Radio (`R`).
- **1931 Scholarly Backgrounds & Academic Ending Dossier:** Choose a starting specialization (*Field Geologist*, *Restricted-Stacks Archivist*, *Antiquarian Scout*) in the Scholar Sheet and receive an official Academic Citation column on *The Arkham Advertiser* ending screen.
- **Playable Caseboard Red-String Deductions:** Link discovered plates, studied tomes, and Scholar Ranks inside the Caseboard to prove 5 cross-chapter **Scholarly Hypotheses** for bonus XP, Department Reputation, Insight, and Flares.
- **1932 Return Expedition (New Game+):** Carry over Scholar Ranks, Gear Tiers, and Department Standing into a harder Second Term (`1.25×` cold/battery drain, `1.20×` predator echo sensitivity, `+25%` Dean's Commendation XP bonus).

### 3D Campus & Field Character / Relic Assets
- **Sculpted 1931 Faculty & Field NPCs:** Added sculpted Blender rigs for Dr. Armitage, Prof. Wilmarth, Prof. Pabodie, Old Zadok Allen (Marsh Wharf), and field variants of Armitage & Pabodie.
- **Physical Relics, Study Tomes & Interactive Campus Stations:** Populated the Northwing Study Curio Vitrine with 8 physical `.glb` relics, the Orne Library with 5 physical `.glb` Study Tomes, and tiered Study gear stations wired directly to live RPG menus.

### Verification
- **1,124 / 1,124** headless unit tests passing (`tests/test_runner.tscn`), 0 script errors.
- **61 / 61** automated full-campaign playthrough tests passing (`tests/playthrough_runner.tscn`), 0 script errors.

## [5.0.0] — 2026-12-26 (Scholarly RPG & Complete 9-Chapter Scenery)

### v5.0 "Call of Cthulhu" Scholarly RPG Expansion
- **5 Miskatonic Scholar Skills (`scripts/data/scholar_rpg.gd`):** *Occultism*, *Fieldcraft*, *Stealth*, *Mechanics*, and *Composure* (Ranks 1–5) leveled with Research XP earned from Pickman's Lens plates, murals, skill checks, and commissions.
- **Live Field Skill Checks:** `[OCCULTISM 3]` zero-Sanity-shock mural decoding and `[MECHANICS 3]` bonus flashbulb crate salvage, plus bounded survival, echo, structural damage, and composure multipliers.
- **6 Faculty Side Commissions & 10 Skill-Gated Dialogue Branches:** 100% diegetic 1931 correspondence commissions and faculty discourse choices for Dr. Armitage, Prof. Pabodie, and Prof. Wilmarth.
- **4 3-Tier Expedition Gear Upgrades:** *Carbide Condenser Lens*, *Tempered Ice Pick*, *High-Speed Silver Plates*, and *Oilskin Coat Lining*.
- **Scholar Sheet Journal Tab:** Interactive 6th `Scholar` tab inside the streamlined Journal UI to spend Research XP, upgrade gear tiers, and claim completed commissions.

### Complete 9-Chapter Bespoke Scenery, Hero Rigs & Unified UI
- **Dedicated Scenery Across All 9 Chapters:** Added bespoke Blender prop kits & 3D bay scenery for Chapters V–VI (Innsmouth & Dunwich) and Chapters VII–VIII (Glacial Commoriom & The Black Stone of Stregoicavar), plus sculpted Hero Shoggoth, Awakened Elder Thing, and Prof. Dyer Polar Parka rigs.
- **Unified Streamlined UI:** One cohesive editorial design system (`MenuStyle`, `EditorialType`) across the HUD, dialogs, journal, title, ending, and instrument screens, with persisted accessibility toggles and dynamic gamepad polling.
- **100% Authentic Blender Storefront Capsules & Press-Kit Screenshots:** All 5 Steam/itch.io capsules rendered directly in Blender from authentic `.glb` models (`docs/storefront/`), plus 7 updated 1280×720 in-engine screenshots (`docs/screenshots/`).

### Verification
- **869 / 869** headless unit tests passing (`tests/test_runner.tscn`), 0 script errors.
- **61 / 61** automated full-campaign playthrough tests passing (`tests/playthrough_runner.tscn`), 0 script errors.

## [4.0.0] — 2026-12-26 (Autumn Term, 1931)

### Campaign & Narrative
- **9 Playable Chapters (Chapters 0–VIII):** Full 3D Miskatonic University Campus Hub (Northwing Study, Orne Memorial Library, Faculty Lounge) plus eight expeditions strictly adapted from the 1931 *Weird Tales* Triumvirate (H. P. Lovecraft, Clark Ashton Smith, Robert E. Howard): Antarctica (Ch. I–III), Miskatonic Blackout (Ch. IV), Innsmouth (Ch. V), Dunwich (Ch. VI), Glacial Commoriom (Ch. VII), and the Black Stone of Stregoicavar (Ch. VIII).
- **1931 Narrative Pack:** All 15 *Arkham Advertiser* front-page ending dispatches, 12 Chapter V–VIII elevated catwalk field notes, and 6 post-expedition faculty debriefs (Dr. Armitage, Prof. Wilmarth, Prof. Pabodie) wired into live progression.
- **Pickman's Lens (15 Archival Plates):** All 15 silver-gelatin plates upgraded with 100% diegetic, <= 180-character Orne Library archival catalog captions.
- **Grand Archival Epilogue & Mastery Medals:** Persistent per-chapter medals (*Scholar*, *Ghost*, *Unscathed*, *Swift*), 1931 Professor Wardrobe (5 outfits), and the *Dean of the Northwing* epilogue.

### Gameplay & Mechanics
- **2.5D Expedition Depth Stealth:** Z-lane movement (`I`/`K`, `Shift+W`/`S`, or Left Stick Y) with foreground occluders, `-35%` echo reduction, and enemy Z-steering.
- **Live Dual-State Lantern/Shadow Platforms:** Placed `"lantern_solid"` and `"shadow_solid"` secret bridges with elevated caches across Chapters V–VIII, with translucent/emissive visual sync matching `PlayerController.is_platform_solid()` and Insight Tier >= 2.
- **Anti-Soft-Lock Guardrails:** 15% emergency filament headlamp floor at 0% battery, 4-flare thermite cap, Dual-Curio Vitrine synergies, and deterministic fixed-tick 60Hz `_physics_process` simulation (`MainGame.step_simulation(delta)`).
- **Red-String Investigation Corkboard:** Procedural visual caseboard inside the Journal with direct expedition departure.

### Audio, Visuals & Accessibility
- **100% Procedural Audio Mastering:** Zero external WAV/MP3 files; separated unfiltered `GameplaySFX` and filtered `Ambience` buses, Master Bus 0 `-1.0 dB FS` peak limiter, seamless Shepard-tone dread loop, and bespoke Ch. V–VIII cues (Innsmouth surf/foghorn, Dunwich Ibn-Ghazi shimmer, Commoriom glacial resonance, and Stregoicavar 72-to-144 BPM midnight drum ramp).
- **Custom Blender 3D Assets:** 46+ custom `.glb` assets including Prof. Dyer's polar parka rig (Chapters I–III), campus hero props, and Innsmouth/Dunwich prop kits.
- **Accessibility & Parity:** Full Keyboard/Mouse & Gamepad support, persisted toggles for screen shake, camera roll lock, and chromatic aberration, plus the 1931 Miskatonic Field Manual in `README.md` and `PRESS_KIT.md`.

### Verification
- **703 / 703** headless unit tests passing (`tests/test_runner.tscn`), 0 script errors.
- **61 / 61** automated full-campaign playthrough tests passing (`tests/playthrough_runner.tscn`), 0 script errors.
