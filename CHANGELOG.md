# Changelog

All notable changes to **Notes from the Northwing** are documented in this file.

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
