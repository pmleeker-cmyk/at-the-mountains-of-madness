# Cosmic Horror Design Proposal

*Notes from the Northwing · proposal written for v6.3 · nothing in this document is implemented yet*

Eight mechanics, each built on a system the game already has. The aim throughout is the same: the player should stop trusting the instruments before they stop trusting the monsters. Nothing here adds a new tool, a new HUD panel or a new renderer feature.

## Ground rules every proposal keeps

- **Canon:** only the 1931 *Weird Tales* circle the game already draws on. All in-world text stays diegetic; no caption or line of dialogue names a real author.
- **Tools:** only what Dyer carries: Headlamp `[L]`, Ice Pick `[X]`, Flash Camera `[V]`, Flares `[F]`, Blasting Charges `[C]`, Flask `[Q]`, Radio `[R]`, Powder of Ibn-Ghazi.
- **HUD:** no new permanent element. Effects reuse what is on screen (surveyor strip, vitals, pocket strip, prompt, the one message slot).
- **Renderers:** every visual must work on `gl_compatibility` and Forward+. Use existing post-process uniforms (`sanity_strain`, `hatch_strength`, `chiaroscuro_steps`) and plain meshes; never a negative `scale.x` on a `.glb`.
- **Fairness:** a hallucination may mislead, but it never deals damage, never blocks progress and never fails a puzzle. Every false signal has a tell the player can learn.
- **Accessibility:** one journal option, *Steady Instruments*, turns off items 1 and 2's false HUD signals while keeping their audio and world dressing.

## Recommended order

| # | Mechanic | Player-facing payoff | Size | Build first? |
|---|---|---|---|---|
| 1 | Unreliable instruments | The HUD starts to lie at low Sanity | M | Yes |
| 2 | The Insight bargain | Knowledge pays, and is noticed | M | Yes |
| 3 | Carbide sputter and the dark | The lamp becomes a thing to nurse | S | Yes |
| 4 | Film that develops later | The camera shows what the eye missed | M | Second |
| 5 | Echo ecology | Sound carries differently in each place | S | Second |
| 6 | Shortwave bleed-through | The radio is not always talking to you | S | Second |
| 7 | Chapter signatures V–VIII | Each late chapter has one dread of its own | L | Third |
| 8 | Murals that move when unwatched | The ruins rearrange behind you | M | Third |

Sizes: S is about a day in one file, M is two to three days across two or three files, L is a week.

---

## 1. Unreliable instruments

**What the player experiences.** Below Sanity 45 the brass instruments Dyer relies on begin to report things that are not there, one at a time and never constantly:

- the surveyor strip shows a second sonar blip that drifts and fades when approached;
- a set of five-pointed footprints appears in the snow ahead and ends at a blank wall;
- the HEAT bar reads a few points low for a second, then corrects itself;
- a prompt reads `[E] Speak with Lake` at an empty bunk, and changes to the true prompt when the player presses it.

**The tell.** False signals are drawn without the brass hairline the real ones have, and they never appear while the headlamp is on *and* the player is standing still. Standing in lamplight is how the player checks what is real, which costs Battery and makes Echo. That trade is the mechanic.

**Hooks.** `ModalsUI.psychosis.get_psychosis_tier()` already grades Sanity into tiers and already drives phantom journal notes and tilted menus; this extends the same tiers to the HUD. The strip is `_SurveyorStrip` in `scripts/ui/hud_ui.gd`. Footprints reuse `spawn_snow_footprint` in `actors_3d.gd`, which already lays Dyer's own tracks.

**Rules.** At most one false signal on screen; none during a windup, an aim, the gate holdout or any `critical` banner; none in Chapter 0.

**Test.** With Sanity 30 and a fixed seed, step the simulation 60 s and assert: never more than one phantom alive, zero phantoms while a critical banner shows, and zero when *Steady Instruments* is on.

---

## 2. The Insight bargain

**What the player experiences.** Insight already helps at 30, 60 and 85 (wider creature windups, secret sense, puzzle clarity). At present it is free. The proposal gives each tier a matching cost, shown in the journal as a pair so the player chooses with open eyes:

| Insight | Already grants | Proposed cost |
|---|---|---|
| 30 | Longer creature windups | Ambient whispers start one Sanity tier early |
| 60 | Secret walls sensed | The chapter's stalker investigates Echo from 25% farther away |
| 85 | Puzzle clarity hint | One platform per zone exists only while the lamp is *off*; one cache is visible only while it is *on* |

The third row is the centre of it. Lamp-dependent platforms already exist (`sync_dual_state_platforms`, the `phase_mode` meta and `dual_mat` shimmer) and already read the Insight tier. The proposal places a few more of them off the critical path, present only at Insight 85, opening short alternative routes that a low-Insight player never sees.

**Why it works.** The player who reads every mural gets a larger, stranger map and a more attentive pursuer. The player who refuses to look keeps a smaller, safer one. Neither is wrong.

**Hooks.** `GameState.insight`, `has_insight_secret_sense()`, `has_insight_puzzle_clarity()`, the stalker hearing radius in `predators.gd` and `mythos_creatures.gd`.

**Rules.** Insight-only platforms are never on the critical path, and a route they open must be closable by walking back.

**Test.** Build the same seed at Insight 0 and 90; assert the critical path is identical, the high-Insight build has at least one extra reachable cache, and the stalker's investigate radius is 1.25× larger.

---

## 3. Carbide sputter and the dark

**What the player experiences.** The headlamp stops being a plain meter. Below 25% the flame sputters: the beam narrows and widens on an irregular beat, with a dry hiss. Three things can be done about it, all with tools already carried:

- **Shield the flame** by crouching `[S]`: steady light, but slow movement.
- **Knock the lamp** with the Ice Pick key while standing still: three seconds of full brightness, a sharp tick of Echo.
- **Let it go dark**: Sanity drains, but the stalker loses the player sooner.

In a katabatic gust the sputter starts at 50% instead of 25%.

**Hooks.** `GameState.battery`, `lamp_on`, `lamp_hooded`, `gust_state`; beam cone scale in `actors_3d.gd`; the hiss is one more procedural WAV built the way `ammonia_hiss` is.

**Rules.** Sputter never drops the beam below the range at which a prompt can be read. No screen flash faster than 3 Hz.

**Test.** At Battery 20 the beam range oscillates between two bounds and never below the prompt-reading floor; knocking the lamp adds Echo once and restores range for 3 s.

---

## 4. Film that develops later

**What the player experiences.** The flash camera currently pays out at once. Proposal: each exposure is a plate, and plates are developed only at a camp stove or the Study darkroom. Until then the journal lists them as *undeveloped*. On developing:

- most plates show what the player expects, and pay their Insight;
- one plate in five, weighted up by low Sanity at the moment of exposure, shows something the player did not see: a figure at the edge of the frame, a mural with a different seal, the player's own lamp seen from behind;
- such a plate gives extra Insight and costs a little Sanity, and its caption is the only place that detail is ever stated.

There is tension in the walk back: plates are lost if the player is downed before reaching a stove. The pocket strip's existing camera counter shows carried plates as hollow pips.

**Hooks.** `GameState.flashbulbs`, `camera_cd`, the camera pips in the pocket strip, `add_journal_note`, the camp stove and campus darkroom hotspots, the `darkroom_flash` prep.

**Rules.** No plate is ever required for progress. Art for plates uses in-engine captures or renders of repository models only.

**Test.** Expose three plates, save and resume, develop at a stove: the journal gains three notes, Insight rises once per plate, and a downed run returns with zero plates.

---

## 5. Echo ecology

**What the player experiences.** Echo is one number today. Proposal: each kind of place treats sound in its own way, and the player learns to read the place.

| Place | Behaviour |
|---|---|
| Open snow | Sound dies quickly; wind masks footsteps during a gust |
| Basalt vault | Sound returns: every Echo event fires a second, weaker one 1.2 s later from the far wall |
| Sunless sea | Water carries it: Echo radius doubled along the pier, halved on stone |
| Innsmouth wharf | Planks: running makes Echo, walking makes none |
| Stregoicavar | The drum under the Black Stone covers sound on its beat; moving on the beat is silent |

Penguins, already in the game as startle-able animals, become an early warning: they fall silent a second before the stalker turns toward the player.

**Hooks.** `GameState.emit_echo(wx, amount, radius)` is the single entry point, so a per-zone multiplier and a delayed second call cover the first four rows. `spawn_echo_ring` already draws the ring; the returning echo reuses it at lower alpha.

**Rules.** The zone's rule is stated once, diegetically, by a field thought on first entry.

**Test.** The same `emit_echo` call in a vault zone produces two ring events 1.2 s apart; on the wharf, walking for 5 s produces none.

---

## 6. Shortwave bleed-through

**What the player experiences.** The radio now speaks only when opened. Proposal: at Sanity tier 2 or with a ghost band logged, the closed set occasionally leaks.

- A two-second burst of static and half a sentence, heard in play. Half the time it is a true warning about the stalker's direction; half the time it is a line the player has already heard, played out of order.
- Opening the radio straight after a leak shows the needle resting on a frequency the player did not leave it on. Tuning away is free; listening costs a little Sanity and may log a new ghost band.
- On the abyss band, the chapter's stalker (the band already names it correctly per chapter as of v6.3) can be heard *answering* a sonar ping one beat late. The delay shortens as it closes.

**Hooks.** `RadioScreen.abyss_threat()`, `signal_proximity()`, `GameState.GHOST_BANDS`, `AudioEngine.set_radio_static`, `play_sfx_at` for direction.

**Rules.** A leak never plays over dialogue or a windup cue. True and false leaks differ audibly: true ones end on the Morse ping, false ones do not.

**Test.** Over a seeded 5-minute run at tier 2, leaks number between two and six, none overlap a banner of kind `critical`, and every true leak is followed by the `morse_ping` cue.

---

## 7. Chapter signatures V–VIII

One dread per chapter, each using that chapter's existing set and stalker.

### V · Innsmouth: the tide and the Look
- **Rising tide.** The spring-tide counter already on the pocket strip becomes a clock. Low routes under the wharf flood in stages; water slows movement and puts the lamp out if it reaches the chest.
- **The Look.** Each time the player is seen by a townsperson, a hidden count rises. Past a threshold, shop windows show Dyer's reflection a half-second late, and the Deep One stops hunting by sound and starts walking straight toward him. Staying out of lamplight in the square lowers the count.

### VI · Dunwich: dust that walks
- The Horror is unseen until dusted. Proposal: a pinch of Powder of Ibn-Ghazi thrown on the *ground* shows its footprints forming in real time for eight seconds, each print wider than a barrel, so the player can see where it is going rather than where it is.
- Whippoorwills keep time with its breathing; their tempo is the proximity meter, and no number is shown.

### VII · Hyperborea: cold mirages
- In the Commoriom ice, heat-haze works backwards. At low HEAT, warm lights appear across gaps that have no floor. A thrown flare lands on real ground and falls through a mirage, so flares become a way to test the ice.
- The Voormis leaves real tracks; the mirages leave none.

### VIII · Stregoicavar: midsummer midnight
- The chapter runs on a visible sky. As the moon climbs toward midnight the monolith's shadow sweeps the lane; inside the shadow, Sanity drains and the drum is loudest. The route is a matter of crossing between sweeps.
- At midnight exactly, for ten seconds, the dual-state platforms all show at once and the entity stands still. It is the one safe window, and the player has to be in the right place to use it.

**Hooks.** `STALKER_KIND` and the stalker dictionary in `mythos_creatures.gd`; the tide readout in the HUD; the Powder of Ibn-Ghazi counter; `dual_mat` platforms; backdrop builders in `town_builder.gd` and `weird_tales_scenery.gd` (edge symmetry must hold for any new sky).

**Test, per chapter.** The bot playthrough still completes each chapter on the standard seed; each signature has one assertion of its own (flooded route blocked at high tide, footprints spawned after ground dusting, flare falls through a mirage, zero Sanity drain outside the shadow).

---

## 8. Murals that move when unwatched

**What the player experiences.** A decoded mural is trusted. Proposal: at Insight 60 and above, one decoded mural per chapter changes while off screen. On returning, its relief shows a different scene and its journal entry has a second paragraph in a slightly different hand. Rubbing it again gives a new, true piece of information (a cache, a seal, the stalker's patrol end) at a Sanity cost.

At Sanity tier 3 the opposite happens once: a mural the player has *not* decoded shows as decoded on the surveyor strip. Walking to it finds it untouched.

**Hooks.** `GameState.murals_decoded`, the `Relief` and `MuralLight` nodes (names must be kept), the rubbing screen's clarity gate added in v6.3, `add_journal_note`.

**Rules.** The star-lock code never changes. A moved mural adds information; it never invalidates a seal already learned.

**Test.** Decode a mural, move two zones away and back at Insight 70: the relief seed differs, `gate_code` is unchanged, and a second rubbing adds exactly one journal paragraph.

---

## What this does not propose

- No new weapon, no new tool, no stamina meter.
- No jump scares that take control from the player.
- No hallucination that deals damage or fails a puzzle.
- No permanent HUD addition; items 1, 3, 4 and 7 reuse existing strips.

## Open questions for the designer

1. Should *Steady Instruments* be on by default at the lowest difficulty?
2. Item 4 changes when camera Insight is paid. Is delayed payment acceptable for the current balance, or should half be paid at exposure?
3. Item 7 is four separate pieces of work. Which chapter should go first? Dunwich reuses the most existing code.
