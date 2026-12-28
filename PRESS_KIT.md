# Notes from the Northwing — Press Kit (v6.0.0)

## Fact Sheet

- **Title:** Notes from the Northwing
- **Version:** v6.0.0 (Forward+ Graphic Novel Edition)
- **Genre:** 2.5D Atmospheric Stealth-Survival Horror / Dark Academia Investigative Action-RPG
- **Engine:** Godot 4.8 (Vulkan Forward+ with `gl_compatibility` fallback, 95+ custom Blender `.glb` assets, 100% procedural WAV audio)
- **Platforms:** Windows, Linux, macOS (Keyboard/Mouse & Full Gamepad + Haptics Support)
- **Release Window:** 2026 (itch.io / Steam)
- **Developer:** Paul Leeker (Independent Developer & Author)
- **Canon:** Strictly adapted from the 1931 *Weird Tales* Triumvirate — H. P. Lovecraft, Clark Ashton Smith, and Robert E. Howard.

---

## Elevator Pitch

*Autumn Term, 1931. Some footnotes should never be followed into the field.*

*Notes from the Northwing* is a Mignola-inspired chiaroscuro 2.5D investigative action-RPG and stealth-survival horror game set across Miskatonic University and eight global expeditions. Build your 1931 scholar across five academic disciplines, recruit Dr. Armitage, Prof. Pabodie, or Prof. Wilmarth on shortwave, slip between ink-drenched depth lanes rendered in Vulkan Forward+ with hand-wobbled pen-and-ink cross-hatching, photograph fifteen impossible anomalies with Pickman's Lens, prove red-string hypotheses on the Caseboard, and steer your career toward one of fifteen *Arkham Advertiser* front-page endings—or carry your build into a harder *1932 Return Expedition (NG+)*.

---

## Key Features

- **Forward+ Mignola Graphic Novel Visuals & 95+ Blender PBR Assets:** Desktop Vulkan Forward+ rendering with one-sided 3D depth+normal ink outlines (`720p`–`4K`), SSAO, SSIL, Volumetric Fog, stepped chiaroscuro, wobbly pen-and-ink shadow cross-hatching, and bespoke sculpted architecture, cover, and 1931 apparatus props across all 9 chapters.
- **9 Playable Chapters Across the 1931 Triumvirate Canon:** Explore the 3D Miskatonic Campus Hub (Northwing Study, Orne Memorial Library, Faculty Lounge) before launching into Antarctica (Ch. I–III), the Miskatonic Blackout (Ch. IV), Innsmouth (Ch. V), Dunwich (Ch. VI), Smith's frozen Commoriom (Ch. VII), and Howard's Black Stone of Stregoicavar (Ch. VIII).
- **Full 1931 Scholarly RPG Progression:** Level 5 academic skills (*Occultism*, *Fieldcraft*, *Stealth*, *Mechanics*, *Composure*), choose a starting Specialization, upgrade 4 tiers of expedition apparatus, earn Reputation across 3 Miskatonic Departments, study 5 Orne Library tomes, and unlock active 1×/chapter Shortwave Companion Directives.
- **Pickman's Lens, Animated Caseboard & Archival Field Honors:** Expose 15 archival photographic plates, link clues into 5 Scholarly Hypotheses, pair physical Dual-Curio Synergies in the Northwing Vitrine, earn post-run Miskatonic Field Honors, and track branching leads toward 15 distinct endings plus *1932 Return Expedition (NG+)*.
- **100% Procedural Synthesized Audio & Tactile Feel:** Zero stock sound libraries—chapter-specific surface footsteps, interactive prop foley, stealth cover muffling, Shepard-tone dread, and a dynamic 72-to-144 BPM Stregoicavar midnight drum ramp, paired with gamepad haptics and micro-hitstop.
- **Built-In Accessibility & Input Parity:** Full Keyboard/Mouse and Gamepad support plus persisted controls for Brightness (`50%–160%`), Ink Outlines, Ink Cross-Hatching, Gamepad Haptics, Screen Shake, Camera Roll Lock, and Chromatic Aberration.

---

## Recommended Screenshot Captions (for Press & Storefront)

1. **Northwing Study (Ch. 0):** *Prepare between expeditions in Miskatonic University's Northwing Study—cross-reference leads on the Red-String Corkboard and pair Dual-Curio Synergies.*
2. **Lake's Camp & Violet Rim (Ch. I–III):** *Arc magnesium flares across the ink-drenched Antarctic plateau while managing body heat and dwindling carbide headlamp battery.*
3. **Gilman House & Marsh Wharf (Ch. V):** *Slip into 2.5D shadow lanes along rotting Innsmouth catwalks as the spring tide rises beneath Devil's Reef.*
4. **Sentinel Hill (Ch. VI):** *Scatter the Powder of Ibn-Ghazi into the October gale to reveal what stalks the standing stones above Dunwich.*
5. **Eibon's Saturnian Threshold (Ch. VII):** *Cross translucent glacial bridges beneath Mount Voormithadreth where Hyperborean ruins still radiate unnatural warmth.*
6. **Watch-Fire Ridge (Ch. VIII):** *Outlast the dynamic 72-to-144 BPM midnight countdown beside the octagonal Black Stone of Stregoicavar.*

---

## Storefront Capsule Assets

All five capsules are Blender renders staged from the game's own `.glb` models (Prof. Dyer, the Study desk, bookcase and globe, the Innsmouth gambrel house, the Dunwich standing stones, the Lake's Camp mountain range) plus a few shot-only props modelled in the same script, with the game's flat ink-outline chiaroscuro look. No AI-generated imagery is used in them.

- `steam_main_capsule_616x353.png` — Steam Main Capsule (`616 × 353`)
- `steam_header_capsule_460x215.png` — Steam Header Capsule (`460 × 215`)
- `steam_small_capsule_231x87.png` — Steam Small Capsule (`231 × 87`)
- `steam_library_hero_3840x1240.png` — Steam Library Hero (`3840 × 1240`, text-free)
- `itch_cover_630x500.png` — itch.io Cover Image (`630 × 500`)

To regenerate them (Blender 5.x, from the project folder): `blender -b -P blender/render_storefront.py`. Add `-- --only main,itch` to redo just some, or `-- --no-title` for text-free versions; the notes at the top of that script explain the rest, and `blender/storefront_kit.py` names the title font.

---

## Developer Bio

Developed in Godot 4.8 by Paul Leeker, *Notes from the Northwing* blends period 1931 academic research, graphic-novel chiaroscuro lighting, and classic *Weird Tales* cosmic dread into a self-contained indie survival experience built with custom Blender assets and 100% procedural audio.

---

## v4.0.0 Release Announcement Copy (itch.io Devlog / Reddit / Godot Communities)

### Notes from the Northwing (v4.0.0) — Autumn Term, 1931 Is Live

After months of building in **Godot 4.8**, *Notes from the Northwing* v4.0.0 is feature-complete: 9 playable chapters, 46+ custom Blender `.glb` models rendered in Mignola-style chiaroscuro ink-outlines, 100% procedural synthesized audio (zero external WAV/MP3 files), and 15 distinct *Arkham Advertiser* front-page endings.

Start in the 3D Miskatonic University Campus Hub—consulting Dr. Armitage, Prof. Wilmarth, and Prof. Pabodie—before heading into 2.5D depth-lane stealth expeditions strictly drawn from the 1931 *Weird Tales* Triumvirate: **Lovecraft** (Antarctica, Orne Library, Innsmouth, Dunwich), **Clark Ashton Smith** (glacial Commoriom beneath Mount Voormithadreth), and **Robert E. Howard** (the Black Stone of Stregoicavar).

**What's New in v4.0.0:**

- All 15 *Arkham Advertiser* front-page dispatches, 12 Chapter V–VIII catwalk field notes, and 6 post-expedition faculty debriefs wired directly into the ending and campus progression loops.
- All 15 Pickman's Lens silver-gelatin plates upgraded with diegetic Orne Library archival catalog captions.
- Full procedural audio mastering (`-1.0 dB FS` limiter, separated `GameplaySFX` and filtered `Ambience` buses, plus a dynamic 72-to-144 BPM Stregoicavar midnight drum ramp).
- Verified Keyboard/Mouse & Gamepad parity plus persisted accessibility toggles (screen shake, camera roll lock, chromatic aberration).
- Automated headless unit & full-campaign playthrough test suites passing on `main`.

*Report to the Northwing. Keep your carbide lamp shuttered when the floorboards creak.*
