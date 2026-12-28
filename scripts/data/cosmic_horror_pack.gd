class_name CosmicHorrorPack
extends RefCounted
## Curated 1931 cosmic horror narrative pack, accurate Field Bestiary counterplay
## cards, phantom REC-4 shortwave intercepts, Chapter V-VIII micro-observations,
## and unreliable Field Journal margin notes.
##
## Canon: 1931 Weird Tales Triumvirate (Lovecraft, Clark Ashton Smith, Robert E. Howard).
## All text is 100% diegetic and matches authentic in-game 1931 mechanics & controls.

# ---------------------------------------------------------------------------
# 1A. Low-Sanity Field Thoughts (14 Entries | Trigger: Sanity < 35% | <= 140 chars)
# ---------------------------------------------------------------------------
const LOW_SANITY_FIELD_THOUGHTS: Array[Dictionary] = [
	{
		"region": "Antarctica",
		"text": "Two sets of crampon prints behind me. Danforth is ahead. When did I start walking beside myself?",
	},
	{
		"region": "Antarctica",
		"text": "My pocket compass needle spins counterclockwise, then points straight down into the basalt ice.",
	},
	{
		"region": "Antarctica",
		"text": "Lake's voice crackled from the snowdrift—calm, clinical, still cataloguing specimens he died beside.",
	},
	{
		"region": "Antarctica",
		"text": "Those five-pointed bas-reliefs weren't facing the corridor a minute ago. Their eyes track my carbide beam.",
	},
	{
		"region": "Miskatonic",
		"text": "The Orne Library stacks stretch farther than the brick walls outside permit. My own footsteps answer two seconds late.",
	},
	{
		"region": "Miskatonic",
		"text": "Dr. Armitage's Pnakotic marginalia are still wet with fresh ink, though the volume has sat locked since 1928.",
	},
	{
		"region": "Innsmouth",
		"text": "The Gilman House floorboards are slick with brine, and every door bolt seems to have been worked from the inside.",
	},
	{
		"region": "Innsmouth",
		"text": "Salt water drips upward along the plaster wainscoting, keeping time with a pulse beneath the harbor pilings.",
	},
	{
		"region": "Dunwich",
		"text": "Whippoorwills are chanting in cadence outside the glen—and I swear they are pacing my own heartbeat.",
	},
	{
		"region": "Dunwich",
		"text": "The stone ring on Sentinel Hill has one more monolith than my survey sketch recorded ten minutes ago.",
	},
	{
		"region": "Hyperborea",
		"text": "Commoriom's white spires lean inward when I blink, as if the dead city is trying to remember my silhouette.",
	},
	{
		"region": "Hyperborea",
		"text": "The black snow beneath Mount Voormithadreth holds no tread—only three-toed impressions walking out of my own shadow.",
	},
	{
		"region": "Stregoicavar",
		"text": "The black monolith hums through my boot soles; Friedrich von Junzt's Unaussprechlichen Kulten warned of no pitch this low.",
	},
	{
		"region": "Stregoicavar",
		"text": "My carbide flame casts two shadows across the Watch-Fire Ridge, and the second one refuses to turn when I do.",
	},
]

# ---------------------------------------------------------------------------
# 1B. Phantom Shortwave Intercepts (8 Entries | REC-4 [R] | <= 175 chars)
# Frequencies calibrated to the in-game REC-4 band (88.0 - 108.0 MHz).
# ---------------------------------------------------------------------------
const PHANTOM_SHORTWAVE_INTERCEPTS: Array[Dictionary] = [
	{
		"region": "Antarctica",
		"text": "[91.4 MHz — STATIC] ...Dyer, don't cross the ridge... Lake's camp never stopped drilling... fourteen specimens, William, not twelve... [CARRIER LOST]",
	},
	{
		"region": "Miskatonic",
		"text": "[95.8 MHz — HISS] ...Orne Library night watch calling... the locked case is open, the Necronomicon pages are turning by themselves... [SIGNAL FADES]",
	},
	{
		"region": "Innsmouth",
		"text": "[93.4 MHz — WET CRACKLE] ...low water at Devil's Reef... the bell buoy rings from underneath the tide... do not answer the knock on Room 204...",
	},
	{
		"region": "Dunwich",
		"text": "[98.6 MHz — DRY STATIC] ...Wilbur's brother is past the Cold Spring fence... the dogs stopped barking at midnight... bring the powder, Armitage...",
	},
	{
		"region": "Hyperborea",
		"text": "[101.2 MHz — HOLLOW DRONE] ...Gaspard du Nord's Norman-French translation from the Hyperborean original... the black sleeper beneath Voormithadreth wakes...",
	},
	{
		"region": "Stregoicavar",
		"text": "[106.4 MHz — FLUTE OVERLAY] ...Midsummer Eve at Stregoicavar... the toad-thing on the Black Stone sees your lantern... extinguish the carbide now...",
	},
	{
		"region": "Antarctica",
		"text": "[104.8 MHz — BREATHING] ...Tekeli-li... Tekeli-li... not a bird, Danforth, it's imitating our wireless operator's cadence... turn off the REC-4...",
	},
	{
		"region": "Antarctica",
		"text": "[89.2 MHz — DEAD BAND] ...this is William Dyer, Miskatonic Expedition, February 1931... wait—I haven't recorded this log yet... why is my voice already on the wire?",
	},
]

# ---------------------------------------------------------------------------
# 2. 1931 Field Bestiary & Accurate Diegetic Counterplay Cards (10 Threats)
# Observations <= 180 chars; Counterplay <= 120 chars using real in-game mechanics.
# ---------------------------------------------------------------------------
const FIELD_BESTIARY: Dictionary = {
	"shoggoth": {
		"name": "SHOGGOTH",
		"observation": "A protoplasmic tide of iridescent black slime and temporary eyes, rolling through cyclopean tunnels while piping 'Tekeli-li' in stolen voices.",
		"counterplay": "Hide in alcoves (auto-hoods [L]), Flash [V] to blind, decoy with Flare [F], or time Ice Pick [X] during windup to Parry.",
	},
	"elder_thing": {
		"name": "AWAKENED ELDER THING",
		"observation": "Barrel-bodied crinoid intellect with five-lobed head and leathery wings; ancient, territorial, and acutely sensitive to carbide light and seismic shocks.",
		"counterplay": "Back clear of its sonic piping telegraph, repel with Flash Camera [V], or solve the Five-Reed Pipe [E] to pacify it.",
	},
	"mi_go": {
		"name": "MI-GO SCOUT",
		"observation": "Crustacean-winged fungoid entity from Yuggoth, buzzing in unnatural tonal speech while harvesting specimens along remote ridges and mineshafts.",
		"counterplay": "Watch for its buzzing swoop, stun its sensory antennae with Flash Camera [V], and break line of sight behind cover.",
	},
	"flying_polyp": {
		"name": "FLYING POLYP",
		"observation": "Half-material wind horror from pre-human basalt vaults; bends air currents into whistling gales and vanishes between breaths like heat shimmer.",
		"counterplay": "Intangible to Ice Pick [X]. Stay crouched behind cover as its wind-wake passes, or disrupt it with Flash [V] / Flare [F].",
	},
	"night_gaunt": {
		"name": "NIGHT-GAUNT",
		"observation": "Faceless, obsidian-skinned flyer with backward-curving horns and rubbery wings; strikes silently from high ledges to carry prey into the abyss.",
		"counterplay": "Trigger Flash Camera [V] the instant its shadow descends along sky-bridges, or dash [SPACE] clear of its snatch arc.",
	},
	"brown_jenkin": {
		"name": "BROWN JENKIN",
		"observation": "A bearded, human-faced rodent scuttling along acute angles of Arkham woodwork; carries fevered whispers from witch-house walls and cellar beams.",
		"counterplay": "Sweep corridors with Carbide Headlamp [L], hold steady composure, and drive it back with Ice Pick [X] or Flash [V].",
	},
	"deep_one": {
		"name": "DEEP ONE (INNSMOUTH)",
		"observation": "Batrachian hybrid with bulging lidless eyes and ribbed gill-slits; hunts in surging packs along flooded wharves whenever the spring tide rises.",
		"counterplay": "Bolt Gilman House Room 204 [E], drop Wharf Sea-Gates, move under Fog-Horn blasts, and blind pursuers with Flash [V].",
	},
	"dunwich_horror": {
		"name": "DUNWICH HORROR",
		"observation": "An unseen mountain of trampling hooves, grasping trunks, and half-formed faces; Dr. Armitage's Pnakotic marginalia confirm it only shows under alchemical dust.",
		"counterplay": "Scatter Powder of Ibn-Ghazi [E] to expose it, evade its telegraphed shockwave, and chant 3x at Sentinel Hill Altar.",
	},
	"voormis": {
		"name": "VOORMIS STALKER (HYPERBOREA)",
		"observation": "Feral three-toed cave-dweller from the slopes of Mount Voormithadreth; hunts by scent and echoing bark through Commoriom's ice-choked ruins.",
		"counterplay": "Warm beside burning Flares [F], stagger lunges with Ice Pick [X], and blind stalkers with Flash Camera [V].",
	},
	"black_stone_entity": {
		"name": "BLACK STONE ENTITY (STREGOICAVAR)",
		"observation": "The bloated, toad-like horror squatting atop the Stregoicavar monolith at midnight—recorded in Friedrich von Junzt's Unaussprechlichen Kulten.",
		"counterplay": "Kindle the Watch-Fire [E] to slow midnight and hold warmth; avoid loud blasts and confront the Stone before midnight.",
	},
}

# ---------------------------------------------------------------------------
# 3. Chapter V-VIII Micro-Observations & Midnight Escalations (16 Lines | <= 145 chars)
# ---------------------------------------------------------------------------
const CHAPTER_MICRO_OBSERVATIONS: Dictionary = {
	5: [
		"The spring tide slaps the rotting wharves like wet palms; every shuttered window along Water Street feels occupied.",
		"A sour fish-oil reek clings to the Gilman House staircase, and the transom bolt above Room 204 has been filed bright.",
		"Low bells toll from Devil's Reef beneath the fog—too slow for a buoy, too rhythmic for the surf.",
	],
	6: [
		"Cold Spring Glen smells of crushed hemlock and burnt sulfur; even the brook sounds hushed beneath the overhanging birches.",
		"Fresh, barrel-wide hoofprints vanish mid-pasture on Sentinel Hill, as though something vast stepped off the earth itself.",
		"Dr. Armitage's Pnakotic marginalia warned of the whippoorwills—hundreds now wait in the black timber, silent as jurors.",
	],
	7: [
		"White marble towers rise out of an impossible twilight; Gaspard du Nord's Norman-French translation did not exaggerate their scale.",
		"No wind stirs the ash-pale streets of Commoriom, yet my carbide flame bends steadily toward the crater of Mount Voormithadreth.",
		"Half-erased glyphs along the basalt stair depict a sleek, bat-winged sleeper worshipped before the first glacier fell.",
	],
	8: [
		"Peasants along Watch-Fire Ridge still stack birch pyres against Midsummer Eve—not for warmth, but to keep the valley's eyes shut.",
		"The Black Stone rises like a charred fang above the Hungarian scrub; its worn carvings seem to shift whenever I look away.",
		"Friedrich von Junzt's Unaussprechlichen Kulten named this clearing an altar. The iron taste on my tongue says the rite never ended.",
	],
}

const MIDNIGHT_ESCALATION_CALLOUTS: Dictionary = {
	5: "The harbor water climbs the street cobbles. Wet, dragging footsteps gather outside the hotel door.",
	6: "The standing stones begin to vibrate. Something unseen drags itself up the ridge, snapping saplings.",
	7: "A glacial tremor shakes the Voormithadreth caldera. Three-toed silhouettes spill from the tunnel mouths.",
	8: "Thin, maddening flutes pierce the ridge wind. A bloated shadow settles onto the monolith's summit.",
}

# ---------------------------------------------------------------------------
# 4. Unreliable Field Journal Margin Notes (Sanity < 35% or Insight >= 75%)
# ---------------------------------------------------------------------------
const JOURNAL_MARGIN_CORRUPTIONS: Dictionary = {
	"Antarctica": {
		"title": "MARGIN NOTE · LAKE'S HANDWRITING",
		"subtitle": "Added in wet graphite (unremembered)",
		"body": "Dyer—your compass bearing to the Five-Pointed Gate drifted 7 degrees east since yesterday. Do not count the footprints behind you.",
	},
	"Miskatonic": {
		"title": "MARGIN NOTE · RESTRICTED STACKS",
		"subtitle": "Penciled beside Orne Library catalogue",
		"body": "I do not recall numbering a thirteenth aisle behind the Physics Wing, yet my own initials sign the survey column.",
	},
	"Innsmouth": {
		"title": "MARGIN NOTE · GILMAN HOUSE REGISTER",
		"subtitle": "Salt-blistered ink",
		"body": "Room 204's bolt was scratched from the inside before I ever turned the brass key. Trust the timber, not the ledger.",
	},
	"Dunwich": {
		"title": "MARGIN NOTE · SENTINEL HILL SKETCH",
		"subtitle": "Extra standing stone inked in",
		"body": "My ridge sketch now shows one monolith more than I surveyed an hour ago. Armitage warned the hill bends ink as well as grass.",
	},
	"Hyperborea": {
		"title": "MARGIN NOTE · EIBON FOLIO GLOSS",
		"subtitle": "Norman-French marginalia",
		"body": "The white towers of Commoriom appear taller on every page I turn back to check. Keep the flame between yourself and the caldera.",
	},
	"Stregoicavar": {
		"title": "MARGIN NOTE · WATCH-FIRE SKETCH",
		"subtitle": "Written in cramped hurry",
		"body": "The monolith's shadow points toward the Watch-Fire regardless of the moon. Keep listening for the flutes on the ridge.",
	},
}

const PLATE_TO_BESTIARY: Dictionary = {
	"plate_shoggoth": "shoggoth",
	"plate_clash": "shoggoth",
	"plate_elder": "elder_thing",
	"plate_specimen": "elder_thing",
	"plate_devils_reef": "deep_one",
	"plate_sentinel_hill": "dunwich_horror",
	"plate_commoriom_arch": "voormis",
	"plate_black_stone": "black_stone_entity",
}

const NGPLUS_FORESHADOW_LINES: Array[String] = [
	"Wait—these Antarctic bas-reliefs weren't here in 1931: hexagonal ice spires like Gaspard du Nord's Commoriom!",
	"A second frieze has been cut beneath the star-seal—an octagonal Hungarian monolith crowned by a bloated shadow.",
	"My REC-4 already holds bearings I haven't logged yet; phantom upper caches blink along the ridge like warning lamps.",
]


static func region_for_chapter(ch: int) -> String:
	match ch:
		0, 4:
			return "Miskatonic"
		5:
			return "Innsmouth"
		6:
			return "Dunwich"
		7:
			return "Hyperborea"
		8:
			return "Stregoicavar"
		_:
			return "Antarctica"


static func pick_low_sanity_thought(ch: int, idx: int = 0) -> String:
	var region := region_for_chapter(ch)
	var pool: Array[String] = []
	for entry in LOW_SANITY_FIELD_THOUGHTS:
		if String(entry.get("region", "")) == region:
			pool.append(String(entry.get("text", "")))
	if pool.is_empty():
		return String(LOW_SANITY_FIELD_THOUGHTS[idx % LOW_SANITY_FIELD_THOUGHTS.size()]["text"])
	return pool[posmod(idx, pool.size())]


static func pick_phantom_intercept(ch: int, idx: int = 0) -> String:
	var region := region_for_chapter(ch)
	var pool: Array[String] = []
	for entry in PHANTOM_SHORTWAVE_INTERCEPTS:
		if String(entry.get("region", "")) == region:
			pool.append(String(entry.get("text", "")))
	if pool.is_empty():
		return String(PHANTOM_SHORTWAVE_INTERCEPTS[posmod(idx, PHANTOM_SHORTWAVE_INTERCEPTS.size())]["text"])
	return pool[posmod(idx, pool.size())]


static func get_micro_observation(ch: int, zone_idx: int) -> String:
	if not CHAPTER_MICRO_OBSERVATIONS.has(ch):
		return ""
	var arr: Array = CHAPTER_MICRO_OBSERVATIONS[ch]
	if zone_idx < 0 or zone_idx >= arr.size():
		return ""
	return String(arr[zone_idx])


static func get_midnight_escalation(ch: int) -> String:
	return String(MIDNIGHT_ESCALATION_CALLOUTS.get(ch, ""))


static func get_bestiary_entry(threat_id: String) -> Dictionary:
	return FIELD_BESTIARY.get(threat_id, {})


static func bestiary_id_for_plate(plate_id: String) -> String:
	return String(PLATE_TO_BESTIARY.get(plate_id, ""))


static func get_margin_corruption(ch: int) -> Dictionary:
	return JOURNAL_MARGIN_CORRUPTIONS.get(region_for_chapter(ch), {})
