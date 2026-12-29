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
4. **Link clues on the Caseboard** — connect discovered clues in the Journal/Caseboard to unlock conclusions, new dialogue topics, and expedition leads.
5. **Manage time, party, and exposure** — advance calendar periods in Arkham, choose three companions for the ice, and survive sparse, high-tension stealth or escape beats in Antarctica.

### 1.2 Rooms and Fixed Cameras
- **Deeper 3D stages:** Each room extends the existing enclosed-room layout (`CampusRooms`) into a navigable 3D floor footprint (`X/Z` walkable bounds with furniture/prop collision polygons).
- **Fixed, angled cameras:** Every room defines one fixed, angled `Camera3D` (position, target, FOV) tuned to frame focal objects and Dyer clearly—classic graphic-novel composition with **no free camera**, **no orbit control**, and **no platforming, jumping, or mantling**.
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
- **Skills:** Reuses the five Miskatonic Scholar skills from `ScholarRPG` (`occultism`, `fieldcraft`, `stealth`, `mechanics`, `composure`, ranks `1–5`), with starting bonuses from Scholar Backgrounds (`field_geologist`, `stacks_archivist`, `antiquarian_scout`).
- **Roll formula:** `total = randi_range(1, 6) + randi_range(1, 6) + skill_rank + companion_bonus + item_bonus`, compared against a `difficulty` target (typical band `7` routine, `9` challenging, `11` hard, `13` extreme).
- **Upfront odds:** Every check choice displays `[SKILL · 2d6 + mod vs DC · XX%]` before the player commits, computed from the exact 36-combination `2d6` distribution.
- **Fail-forward rule (enforced by schema):** Every check node requires both `on_pass` and `on_fail` targets. Failure **never blocks story progression**; instead it applies a tangible cost (Sanity strain, Heat/Lamp loss, Calendar period spent, lost Companion Trust, damaged evidence, or alerting a threat) or routes the investigation down a different branch.

### 1.5 Companions (Three-Member Party)
- **Selection:** In Arkham, Dyer recruits **three companions** from the available roster before departing for Antarctica.
- **Per-companion runtime state:** `skills` (passive/dialogue assist bonuses), `trust` (integer track), `secret_state` (`hidden` / `suspected` / `exposed`), `status` (`active` / `estranged` / `left` / `dead`), and arbitrary story `flags`.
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
| **RPG Data & Progression** | `scripts/data/scholar_rpg.gd` (5 skills, backgrounds, XP, tomes), `scripts/data/campus_correspondence.gd` (calendar periods & mail), `scripts/data/campus_faculty.gd` (dialogue patterns) | Extend `ScholarRPG` with `2d6` odds helper, 3-companion party state, and data-loaded dialogue/clue hooks; adapt `CaseboardMapCanvas` (`scripts/ui/menus/caseboard_map_canvas.gd`) for clue-linking | `scripts/data/weird_tales_archive.gd`, `scripts/data/cosmic_horror_pack.gd`, Ch. V–VIII chapter entries |
| **Menus, UI & Typography** | `scripts/ui/menus/menu_style.gd`, `editorial_type.gd`, `menu_focus.gd`, `title_screen.gd`, `ending_screen.gd`, `chapter_card.gd`, `assets/fonts/` (EB Garamond + Inter + licenses) | `dialog_panel.gd` (add `2d6` odds badge + roll toast + speaker portrait slot), `journal_screen.gd` (Clues, Companions, Caseboard, Calendar tabs), `hud_ui.gd` (minimal room HUD: goal, lamp, vitals when relevant) | `star_lock_screen.gd`, `mural_rubbing_screen.gd`, `mythos_puzzle_screen.gd`, `radio_screen.gd` (available later if a case requests them) |
| **Core State & Persistence** | `scripts/autoload/save_store.gd` (atomic JSON writes + `.bak` recovery), `scripts/autoload/audio_engine.gd` | Add RPG save namespace (`save_rpg_slot_*.json`) in `SaveStore` so classic action saves never collide; add lightweight `RpgState` + `RpgContentLoader` | Action-run checkpoint, flare/pick/charge, and Ch. IV–VIII flags in `game_state.gd` |
| **3D Rooms, Lighting & Shaders** | `assets/shaders/antarctic_noir.gdshader`, `noir_depth_outline.gdshader`, `dyer_rim_silhouette.gdshader`, `scripts/world/campus_materials.gd`, `campus_textures.gd`, `study_textures.gd`, `campus_ambience.gd`, `wall_art.gd`, `window_views.gd` | `campus_rooms.gd` (deepen floor footprints + fixed angled cameras), `actors_3d.gd` (3D `X/Z` walk + companion NPC rigs + clean-finish shader/lighting), `depth_cover_props.gd` (smooth `0.15s` cover fade) | `scripts/world/town_builder.gd`, `weird_tales_scenery.gd`, `gameplay/dunwich_mechanics.gd`, `innsmouth_mechanics.gd`, `mythos_creatures.gd`, `predators.gd`, `field_tools.gd`, platforming in `player_controller.gd` |
| **3D Models & Audio** | `assets/audio/` (182 files), `assets/models/char_dyer.glb`, `char_professor.glb`, `char_armitage*.glb`, `char_pabodie*.glb`, `char_wilmarth*.glb`, `char_danforth.glb`, `prop_campus_*.glb`, `prop_tome_*.glb`, `prop_curio_*.glb`, `prop_camp_*.glb`, `env_camp.glb`, `env_glacier.glb`, `env_ruins*.glb`, `creature_shoggoth.glb`, `creature_penguin.glb` | Assemble deeper Arkham & Antarctic room scenes from existing modular `prop_campus_*`, `prop_camp_*`, and `kit_*` GLBs | `prop_innsmouth_*`, `prop_dunwich_*`, `prop_commoriom_*`, `prop_stregoicavar_*`, `char_zadok.glb`, `creature_deep_one.glb`, `creature_dunwich_horror.glb`, `creature_voormis.glb`, `creature_black_stone_entity.glb` |

---

## 3. Loading Story Text & Case Content from Data Files

All prose, room definitions, characters, clues, skill checks, and endings live in plain UTF-8 **JSON files** under `res://data/rpg/`, completely decoupled from GDScript logic. Story updates require **zero code edits**.

### 3.1 Directory Layout
```text
data/rpg/
  manifest.json              # Case list, starting room, calendar start, enabled settings
  rooms/<room_id>.json       # Fixed camera, walkable X/Z bounds, scene/props, hotspots, exits
  characters/<char_id>.json  # Name, model/portrait ID, skills, starting trust, story metadata
  dialogue/<scene_id>.json   # Branching dialogue nodes, 2d6 skill checks, flag/trust effects
  clues/<case_id>.json       # Clue cards and multi-clue deduction rules (Caseboard links)
  tomes_and_mail.json        # Readable library tomes, correspondence, and calendar events
  endings/<ending_id>.json   # Condition predicates and ending epilogue text
```

### 3.2 Core File Schemas (Minimal Examples)

**Room (`data/rpg/rooms/<room_id>.json`):**
```json
{
  "id": "arkham_study",
  "setting": "arkham",
  "title": "Professor Dyer's Study",
  "scene_builder": "campus_study",
  "camera": { "pos": [10.5, 3.8, 7.6], "look_at": [10.5, 1.2, -0.8], "fov": 38.0 },
  "walk_bounds": { "x_min": 2.2, "x_max": 18.8, "z_min": -1.4, "z_max": 3.4 },
  "hotspots": [
    {
      "id": "hs_desk_report",
      "label": "Expedition Draft",
      "pos": [12.4, 0.0, -0.9],
      "kind": "examine",
      "dialogue_id": "dlg_study_draft",
      "show_if": ["!flag:draft_sealed"]
    }
  ],
  "exits": [
    { "id": "to_library", "label": "Orne Library", "pos": [9.8, 0.0, -1.2], "target_room": "arkham_library", "spawn": [2.8, 0.4] }
  ]
}
```

**Dialogue & Skill Check (`data/rpg/dialogue/<scene_id>.json`):**
```json
{
  "id": "dlg_example_interview",
  "start": "n1",
  "nodes": {
    "n1": {
      "speaker": "npc_placeholder",
      "text": "Dialogue body text loaded directly from JSON. Press {interact} to continue.",
      "choices": [
        {
          "label": "Press the contradiction in the ledger",
          "show_if": ["clue:example_clue_a"],
          "skill_check": {
            "skill": "composure",
            "difficulty": 9,
            "companion_assist": "any",
            "on_pass": "n2_admit",
            "on_fail": "n2_evade"
          }
        },
        { "label": "Drop the subject", "next": "n2_close" }
      ]
    },
    "n2_admit": {
      "speaker": "npc_placeholder",
      "text": "Pass branch text.",
      "effects": [{ "add_clue": "example_clue_b" }, { "set_flag": "contradiction_admitted" }]
    },
    "n2_evade": {
      "speaker": "npc_placeholder",
      "text": "Fail-forward branch text (never blocks progress).",
      "effects": [{ "trust": { "char": "npc_placeholder", "delta": -1 } }, { "add_clue": "example_clue_c" }]
    }
  }
}
```

**Clues & Deductions (`data/rpg/clues/<case_id>.json`):**
```json
{
  "clues": [
    { "id": "clue_01", "title": "Placeholder Clue", "summary": "Shown in Journal & Caseboard.", "tags": ["camp"] }
  ],
  "conclusions": [
    {
      "id": "conc_01",
      "title": "Placeholder Conclusion",
      "min_clues": 2,
      "valid_clues": ["clue_01", "clue_02", "clue_03"],
      "unlock_effects": [{ "set_flag": "conc_01_proved" }]
    }
  ]
}
```

### 3.3 Loader, Token Substitution & Validation Pipeline
- **`RpgContentLoader` (`scripts/rpg/rpg_content_loader.gd`):** Loads and caches JSON files via `FileAccess` + `JSON.parse_string()`. Supports an optional `user://rpg_override/` lookup in dev builds so prose edits can be tested live without re-importing assets.
- **Dynamic input tokens:** Strings may contain `{move}`, `{interact}`, `{lamp}`, `{journal}`, or `{pause}`; the loader substitutes the player's current keyboard or gamepad binding before handing text to `DialogPanel` or `HudUI`.
- **Headless content validator (automated test):** A unit test suite loads every file under `res://data/rpg/` and verifies:
  1. Valid JSON syntax and required keys for all rooms, characters, dialogues, clues, and endings.
  2. Zero dangling references (`target_room`, `dialogue_id`, `next`, `on_pass`, `on_fail`, `speaker`, `clue` IDs).
  3. Every `skill_check` defines both `on_pass` and `on_fail` (guaranteeing fail-forward integrity).
  4. Every key conclusion lists at least three valid clue sources (guaranteeing no dead-end investigations).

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
