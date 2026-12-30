# Notes from the Northwing — Detective RPG Technical Plan

**Branch:** `rpg` · **Scope:** Systems architecture, asset reuse, and data-driven story loading  
**Status:** Technical blueprint (story, mystery, cast, clues, and endings to be supplied separately in Section 4)

---

## 1. How the Detective RPG Will Work

The RPG pivots *Notes from the Northwing* from a side-scrolling action-platformer into a focused, dialogue- and deduction-driven investigative RPG set strictly in **two locations**: the **Arkham campus (Miskatonic University)** and the **Antarctic** (camp, glacier, and ruins).

### 1.1 Core Gameplay Loop
1. **Explore deeper 3D rooms** — walk freely across the floor (`X` and `Z`) of self-contained rooms in Arkham and Antarctica, moving between rooms through doors and exits (smooth fade/cut transitions).
2. **Talk, examine, and search** — interact with characters, desks, apparatus, field specimens, and locked containers.
3. **Attempt transparent skill checks** — roll `2d6 + skill` against a visible difficulty with exact odds shown beforehand; failures always push the scene forward with a cost or alternate route.
4. **Link clues on the Caseboard** — one clue is a **lead**; linking **two clues** proves a conclusion and unlocks new dialogue topics and expedition progress.
5. **Manage time, party, and exposure** — advance calendar periods in Arkham, assemble the expedition party (**Tom Halvorsen** always joins, plus **two more** chosen from Pabodie, Wilmarth, Danforth, and Mercer), and survive sparse, high-tension stealth or escape beats in Antarctica.

### 1.2 Rooms and Fixed Cameras
- **Deeper 3D stages:** Each room extends the existing enclosed-room layout (`CampusRooms`) into a navigable 3D floor footprint (`X/Z` walkable bounds with furniture/prop collision polygons).
- **Fixed, angled cameras:** Every room defines one fixed, angled `Camera3D` (set to one side and looking down roughly 30 to 35 degrees) tuned to frame focal objects and Dyer clearly—classic graphic-novel composition with **no free camera**, **no orbit control**, and **no platforming, jumping, or mantling**.
- **Occlusion & readability:** Keeps the Forward+ depth-ink pass (`noir_depth_outline.gdshader`), Dyer's clean-finish stencil/light layer (`DYER_LIGHT_LAYER`), and smooth `0.15s` foreground cover fade so Dyer never disappears behind foreground desks, pillars, or crates.

### 1.3 Controls (Strict 5-Action Surface)
All prompts render live keyboard and gamepad glyphs from Godot's `InputMap` (never hard-coded key names):

| Action | InputMap Action(s) | Purpose |
| :--- | :--- | :--- |
| **Move** | `move_left`, `move_right`, `move_up`, `move_down` (WASD / Arrows / Left Stick) | Walk across the room floor (`X/Z`) |
| **Interact** | `interact` (`E` / Enter / Gamepad Confirm) | Talk, examine, search, open doors, use cover during stealth beats |
| **Lamp** | `toggle_lamp` (`L` / Gamepad North) | Toggle carbide headlamp / lantern (reveals details in dark rooms; raises visibility in stealth beats) |
| **Journal** | `toggle_journal` (`Tab` / Gamepad Back) | Open Journal, Clues, Caseboard, Skills, Companions, and Calendar |
| **Pause** | `ui_cancel` (`Esc` / Gamepad Start) | Pause menu, Save/Load, and Settings |

*Note:* No other gameplay actions (jump, dash, ice-pick attack, flare throw, blasting charge) are bound in RPG mode. If a later stealth/escape beat benefits from an extra input (e.g., hold-to-sneak), we will ask before adding it rather than expanding the control set silently.

### 1.4 Skill Checks (`2d6 + Skill`, Upfront Odds, Fail-Forward)
- **Skills:** Reuses the five Miskatonic Scholar skills from `ScholarRPG` (`occultism`, `fieldcraft`, `stealth`, `mechanics`, `composure`, ranks `1–5`), initialized from `data/rpg/start.json`.
- **Roll formula:** `total = randi_range(1, 6) + randi_range(1, 6) + skill_rank`, compared against a `difficulty` target (`7` to `13`).
- **Upfront odds:** Every check choice displays the skill, difficulty, and exact odds before the player commits (for example, `Fieldcraft 3 against 8: 83% chance`), computed from the exact 36-combination `2d6` distribution.
- **Fail-forward rule (enforced by schema):** Every check node requires both `on_pass` and `on_fail` targets. Failure **never blocks story progression**; instead it applies a tangible cost (trust shifts, flags, missed clues, or alternate branches) and moves the scene forward.

### 1.5 Companions (Halvorsen Plus Two)
- **Selection:** **Tom Halvorsen** always joins the expedition. In Arkham, the player picks **two more** companions from **Pabodie, Wilmarth, Danforth, and Mercer** before departing for Antarctica.
- **Per-companion runtime state:** `skills` (passive/dialogue assist bonuses), `trust` (integer track from `0` to `5`), `secret_state` (`hidden` / `suspected` / `exposed`), `status` (`active` / `estranged` / `left` / `dead`), and arbitrary story `flags`.
- **Agency:** Dialogue and event rules can check companion `trust`, `secret_state`, and `status` so companions can interject, offer skewed or dishonest testimony (lie), walk out of the party (leave), or perish in Antarctic hazards/escapes (die)—with all story consequences driven by data conditions rather than hardcoded per-character scripts.

### 1.6 Tension Without Combat (Hide, Escape, and the Shoggoth)
- **No regular combat:** Weapon swings, enemy HP, and combat pickups are disabled.
- **Rare hide/escape scenes:** Selected Antarctic rooms run a lightweight tension state (alert meter + cover hotspots + exit lock). Players use `move`, `interact` (slip into cover or clear a latch), and `lamp` (hood the light to stay unseen) to evade danger.
- **Rare, mostly unseen Shoggoth:** Represented primarily through spatial audio cues, frost/vibration shaders, flickering light, and distant silhouette/shadow glimpses rather than recurring chase arenas.

---

## 2. Code & Asset Reuse Plan

Existing action-adventure chapters and mechanics (**Innsmouth, Dunwich, Commoriom, Stregoicavar, combat, and platforming**) remain untouched in the repository on `rpg` and are simply not loaded by the RPG entry flow—**nothing is deleted**.

| Category | Reuse As-Is | Adapt for RPG Mode | Leave Out of RPG (Kept Intact in Repo) |
| :--- | :--- | :--- | :--- |
| **RPG Data & Progression** | `scripts/data/scholar_rpg.gd` (5 skills, backgrounds, XP, tomes), `scripts/data/campus_correspondence.gd` (calendar periods & mail), `scripts/data/campus_faculty.gd` (dialogue patterns) | `scripts/rpg/rpg_dice.gd` (`2d6` odds helper), `scripts/rpg/rpg_state.gd` (skills, trust 0–5, clues, flags, used choices), `scripts/rpg/rpg_content_loader.gd`; adapt `CaseboardMapCanvas` (`scripts/ui/menus/caseboard_map_canvas.gd`) for clue-linking in Job 2 | `scripts/data/weird_tales_archive.gd`, `scripts/data/cosmic_horror_pack.gd`, Ch. V–VIII chapter entries |
| **Menus, UI & Typography** | `scripts/ui/menus/menu_style.gd`, `editorial_type.gd`, `menu_focus.gd`, `title_screen.gd`, `ending_screen.gd`, `chapter_card.gd`, `assets/fonts/` (EB Garamond + Inter + licenses) | `scripts/rpg/rpg_study_ui.gd` (right-hand dialogue panel over dark fade, upfront `2d6` odds, dice result card, RPG Journal for clues/skills/trust, floating world labels) | `star_lock_screen.gd`, `mural_rubbing_screen.gd`, `mythos_puzzle_screen.gd`, `radio_screen.gd` (available later if a case requests them) |
| **Core State & Persistence** | `scripts/autoload/save_store.gd` (atomic JSON writes + `.bak` recovery), `scripts/autoload/audio_engine.gd` | Separate RPG save slots (`save_rpg_slot_1..3.json`) managed by `RpgState` via `SaveStore` so classic action saves never collide | Action-run checkpoint, flare/pick/charge, and Ch. IV–VIII flags in `game_state.gd` |
| **3D Rooms, Lighting & Shaders** | `assets/shaders/antarctic_noir.gdshader`, `noir_depth_outline.gdshader`, `dyer_rim_silhouette.gdshader`, `scripts/world/campus_materials.gd`, `campus_textures.gd`, `study_textures.gd`, `campus_ambience.gd`, `wall_art.gd`, `window_views.gd` | `campus_rooms.gd` (`enhance_study_for_rpg` deepens floor & seals walls + stages Gedney), `scripts/rpg/rpg_study_stage.gd` (fixed 32° camera & furniture collision), `actors_3d.gd` (3D `X/Z` walk + fixed camera lock) | `scripts/world/town_builder.gd`, `weird_tales_scenery.gd`, `gameplay/dunwich_mechanics.gd`, `innsmouth_mechanics.gd`, `mythos_creatures.gd`, `predators.gd`, `field_tools.gd`, platforming in `player_controller.gd` |
| **3D Models & Audio** | `assets/audio/` (182 files), `assets/models/char_dyer.glb`, `char_professor.glb`, `char_armitage*.glb`, `char_pabodie*.glb`, `char_wilmarth*.glb`, `char_danforth.glb`, `char_gedney.glb`, `prop_campus_*.glb`, `prop_tome_*.glb`, `prop_curio_*.glb`, `prop_camp_*.glb`, `env_camp.glb`, `env_glacier.glb`, `env_ruins*.glb`, `creature_shoggoth.glb`, `creature_penguin.glb` | Assemble deeper Arkham & Antarctic room scenes from existing modular `prop_campus_*`, `prop_camp_*`, and `kit_*` GLBs | `prop_innsmouth_*`, `prop_dunwich_*`, `prop_commoriom_*`, `prop_stregoicavar_*`, `char_zadok.glb`, `creature_deep_one.glb`, `creature_dunwich_horror.glb`, `creature_voormis.glb`, `creature_black_stone_entity.glb` |

---

## 3. Loading Story Text & Case Content from Data Files

All prose, starting skills and trust, clues, conclusions, and skill checks live in plain UTF-8 **JSON files** under `res://data/rpg/`, completely decoupled from GDScript logic. Story updates require **zero code edits**, and `export_presets.cfg` includes `data/rpg/*.json` so exported desktop builds read them directly from `res://data/rpg/`.

### 3.1 Directory Layout
```text
data/rpg/
  start.json                 # Starting skills (1-5) and character trust (0-5)
  clues_case_one.json        # Clue definitions and conclusions (needs: 2; 1 clue is a lead)
  case_one_first_half.json   # Case One scenes S1, S2, S3 with flat line arrays and choice groups
```

### 3.2 Core File Schemas (Actual Format)

**Starting State (`data/rpg/start.json`):**
```json
{
  "skills": { "occultism": 2, "fieldcraft": 3, "stealth": 1, "mechanics": 2, "composure": 3 },
  "trust": { "armitage": 2, "whitmore": 1, "clara": 3, "gedney": 3 },
  "trust_min": 0,
  "trust_max": 5
}
```

**Scenes, Lines, Choices & Skill Checks (`data/rpg/case_one_first_half.json`):**
- Each scene has `id`, `room`, `title`, `date`, `time`, `description`, `start`, and a flat `lines` array.
- `next` points to the next line ID; `"END"` ends the scene.
- When `next` points to a line with a `group`, every choice line sharing that `group` is offered.
- A choice with `once` disappears after its key is used.
- `spoken: true` means Dyer says the choice aloud (rendered as his spoken line).
- `check` holds `skill`, `difficulty` (`7` to `13`), `on_pass`, and `on_fail`.
- `effects` (array of `{ "clue": "..." }`, `{ "trust": "...", "delta": +/-1 }`, or `{ "flag": "..." }`) are applied when the line is shown.
- `type` controls presentation: `"says"` shows speaker name and quotation marks; `"thinks"` and `"examine"` render in italics with no speaker name.

```json
{
  "id": "S1-041",
  "speaker": "dyer",
  "type": "choice",
  "text": "Hold the strip to the lamp and read it.",
  "spoken": false,
  "check": { "skill": "fieldcraft", "difficulty": 8, "on_pass": "S1-050", "on_fail": "S1-060" },
  "group": "S1-041"
}
```

**Clues & Conclusions (`data/rpg/clues_case_one.json`):**
- One clue is a **lead**; **two clues** prove a conclusion (`needs: 2`).
```json
{
  "clues": [
    { "id": "A1", "title": "The January weather", "summary": "The pressure held steady all that week. There was no hurricane." }
  ],
  "conclusions": [
    { "id": "A", "title": "The January report was a lie", "needs": 2, "clues": ["A1", "A2", "A3"] }
  ]
}
```

### 3.3 Loader & Validation Pipeline
- **`RpgContentLoader` (`scripts/rpg/rpg_content_loader.gd`):** Loads and indexes all scenes (`S1`–`S3`), clues, conclusions, and starting state from `res://data/rpg/*.json` via `FileAccess` + `JSON.parse_string()`.
- **Headless content validator (`RpgContentLoader.validate_all()`):** Automated tests load every file under `res://data/rpg/` and verify:
  1. Valid JSON syntax, skill ranks (`1–5`), trust bounds (`0–5`), and conclusion clue links (`needs: 2`).
  2. Zero missing targets (`start`, `next`, `check.on_pass`, `check.on_fail`, effect `clue` and `trust` keys).
  3. Every `check` defines both `on_pass` and `on_fail` (guaranteeing fail-forward integrity).
  4. Every line in every scene is reachable from `start`, and no line is a dead end (every reachable line can reach `"END"`).

---

## 4. Story Content (Supplied Separately)

<!-- =========================================================================
     STORY CONTENT PLACEHOLDER — TO BE SUPPLIED BY THE AUTHOR
     Replace each subsection below before building the first playable case.
     ========================================================================= -->

> **[MARKED SPACE FOR AUTHOR-SUPPLIED STORY]**
>
> The narrative content below is intentionally left blank and will be provided separately, then encoded into `res://data/rpg/` JSON files:
>
> - **4.1 The Mystery & Timeline** — *[To be supplied: what really happened to Lake's January 1931 party, what Dyer omitted from his report, and what each faction/person believes.]*
> - **4.2 Companions & Suspects** — *[To be supplied: full roster, skill affinities, secrets, reasons for going, and lie / leave / die triggers.]*
> - **4.3 Clues & Deduction Map** — *[To be supplied: clue list and conclusion links (at least three independent clues per key conclusion).]*
> - **4.4 Endings** — *[To be supplied: ending states, disclosure choices (whom Dyer tells and when), and epilogues.]*
> - **4.5 First 20-Minute Case Outline** — *[To be supplied: opening rooms, beats, and target conclusion for the vertical slice in Part C.]*
