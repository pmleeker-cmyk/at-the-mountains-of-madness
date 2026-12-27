# Changelog

All notable changes to **Notes from the Northwing** are documented in this file.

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
