class_name ScholarRPG
extends RefCounted
## Core v5.0 Call of Cthulhu Investigative Action-RPG ruleset for
## Notes from the Northwing. Defines the 5 Miskatonic Scholar Skills,
## Research XP upgrade costs, bounded gameplay multipliers, and field
## skill-check helpers.

const RANK_MIN := 1
const RANK_MAX := 5

const SKILL_ORDER: Array[String] = [
	"occultism",
	"fieldcraft",
	"stealth",
	"mechanics",
	"composure",
]

const SKILLS: Dictionary = {
	"occultism": {
		"name": "OCCULTISM",
		"dept": "Orne Memorial Library",
		"summary": "Reduces Sanity shock on murals & tomes, boosts Insight gain, and unlocks zero-shock mural decoding at Rank 3.",
	},
	"fieldcraft": {
		"name": "FIELDCRAFT",
		"dept": "Antarctic & Coastal Survey",
		"summary": "Slows polar/tide Heat drain and Carbide Headlamp Battery burn (capped at -28% to preserve survival tension).",
	},
	"stealth": {
		"name": "STEALTH",
		"dept": "Shadow-Lane Tradecraft",
		"summary": "Reduces Echo radius from footsteps and field tools across 2.5D depth lanes (capped at -32%).",
	},
	"mechanics": {
		"name": "MECHANICS",
		"dept": "Pabodie Engineering Wing",
		"summary": "Increases Ice Pick structural damage and salvages bonus field supplies from crates at Rank 3.",
	},
	"composure": {
		"name": "COMPOSURE",
		"dept": "Faculty Steadiness",
		"summary": "Resists eldritch piping & darkness Sanity drain (capped at -32%) and extends stagger recovery grace.",
	},
}

## XP cost to advance FROM rank N to N+1 (key = current rank).
const UPGRADE_COSTS: Dictionary = {
	1: 30,
	2: 55,
	3: 85,
	4: 120,
}

## Standard Research XP awards for scholarly fieldwork.
const XP_NEW_PLATE := 25
const XP_MURAL_DECODE := 15
const XP_PUZZLE_SOLVE := 25
const XP_CHAPTER_COMPLETE := 40
const XP_SKILL_CHECK := 10


static func default_skills() -> Dictionary:
	return {
		"occultism": RANK_MIN,
		"fieldcraft": RANK_MIN,
		"stealth": RANK_MIN,
		"mechanics": RANK_MIN,
		"composure": RANK_MIN,
	}


static func clamp_rank(rank: int) -> int:
	return clampi(rank, RANK_MIN, RANK_MAX)


static func upgrade_cost(current_rank: int) -> int:
	if current_rank < RANK_MIN or current_rank >= RANK_MAX:
		return -1
	return int(UPGRADE_COSTS.get(current_rank, -1))


## Fieldcraft: reduces Heat & Battery drain (1.0 at Rank 1, down to 0.72 at Rank 5).
static func fieldcraft_drain_mul(rank: int) -> float:
	var bonus := float(clamp_rank(rank) - 1) * 0.07
	return maxf(0.72, 1.0 - bonus)


## Stealth: reduces Echo emitted by movement & tools (1.0 at Rank 1, down to 0.68 at Rank 5).
static func stealth_echo_mul(rank: int) -> float:
	var bonus := float(clamp_rank(rank) - 1) * 0.08
	return maxf(0.68, 1.0 - bonus)


## Mechanics: boosts Ice Pick wall/ice damage (1.0 at Rank 1, up to 1.48 at Rank 5).
static func mechanics_pick_mul(rank: int) -> float:
	return 1.0 + float(clamp_rank(rank) - 1) * 0.12


## Occultism: reduces Sanity shock on mural/tome inspection (1.0 at Rank 1, down to 0.60 at Rank 5).
static func occultism_shock_mul(rank: int) -> float:
	var bonus := float(clamp_rank(rank) - 1) * 0.10
	return maxf(0.60, 1.0 - bonus)


## Occultism: boosts Insight gained from plates & murals (1.0 at Rank 1, up to 1.32 at Rank 5).
static func occultism_insight_mul(rank: int) -> float:
	return 1.0 + float(clamp_rank(rank) - 1) * 0.08


## Composure: reduces ambient Sanity drain (1.0 at Rank 1, down to 0.68 at Rank 5).
static func composure_sanity_mul(rank: int) -> float:
	var bonus := float(clamp_rank(rank) - 1) * 0.08
	return maxf(0.68, 1.0 - bonus)


## Composure: bonus invulnerability seconds after taking a hit.
static func composure_grace_bonus(rank: int) -> float:
	return float(clamp_rank(rank) - 1) * 0.12


## Phase 3: 3-tier expedition gear upgrades (crafted with Research XP at Study Desk / Workbench).
const GEAR_TIER_MAX := 3
const GEAR_UPGRADE_COSTS: Dictionary = {
	1: 40,
	2: 75,
}

const GEAR_UPGRADES: Dictionary = {
	"condenser_lens": {
		"name": "CARBIDE CONDENSER LENS",
		"desc": "Precision ground optical glass reducing Carbide Headlamp battery burn (-10% per tier).",
	},
	"ice_pick_temper": {
		"name": "TEMPERED ICE PICK",
		"desc": "Pabodie foundry alloy head increasing structural & ice-wall damage (+15% per tier).",
	},
	"silver_plate_stock": {
		"name": "HIGH-SPEED SILVER PLATES",
		"desc": "Fine-grain emulsion expanding flashbulb capacity and Insight yield on Pickman's Lens.",
	},
	"expedition_lining": {
		"name": "OILSKIN COAT LINING",
		"desc": "Layered wool and oiled canvas reducing polar & coastal Heat drain (-10% per tier).",
	},
}


static func default_gear_tiers() -> Dictionary:
	return {
		"condenser_lens": 1,
		"ice_pick_temper": 1,
		"silver_plate_stock": 1,
		"expedition_lining": 1,
	}


static func gear_upgrade_cost(current_tier: int) -> int:
	if current_tier < 1 or current_tier >= GEAR_TIER_MAX:
		return -1
	return int(GEAR_UPGRADE_COSTS.get(current_tier, -1))


## Phase 3: 6 Faculty Side Commissions (1931 Weird Tales Triumvirate canon, 100% diegetic).
const FACULTY_COMMISSIONS: Dictionary = {
	"armitage_hyperborean_rubbing": {
		"id": "armitage_hyperborean_rubbing",
		"patron": "armitage",
		"title": "The Hyperborean Frieze Verification",
		"chapter": 2,
		"req_plate": "plate_mural",
		"letter_brief": "My dear colleague, Gaspard du Nord's translation of the Book of Eibon hints at pre-glacial reliefs beneath the ice. Should you locate any intact star-headed murals, secure a clear exposure for the Orne vault.",
		"objective_hint": "Expose a Pickman's Lens plate (plate_mural) of the subterranean star-headed murals.",
		"xp_reward": 40,
		"completion_reply": "Your plate confirms my darkest suspicions regarding the elder cartography. I have locked the negative in the restricted case and logged your research credit.",
	},
	"armitage_ibn_ghazi_census": {
		"id": "armitage_ibn_ghazi_census",
		"patron": "armitage",
		"title": "Spectral Residue in the Deep Gallery",
		"chapter": 6,
		"req_plate": "plate_sentinel_hill",
		"letter_brief": "Friedrich von Junzt's Unausprechlichen Kulten warns of unseen sentinels haunting cyclopean corridors. I have dispatched a phial of Powder of Ibn-Ghazi; dust the gallery threshold and record what manifests.",
		"objective_hint": "Apply Ibn-Ghazi dust on Sentinel Hill and capture the revealed altar on plate_sentinel_hill.",
		"xp_reward": 55,
		"completion_reply": "Good Lord—the emulsion captured an outline no human anatomy could cast. Your composure under such conditions does Miskatonic University immense honor.",
	},
	"pabodie_alloy_assay": {
		"id": "pabodie_alloy_assay",
		"patron": "pabodie",
		"title": "Non-Terrestrial Alloy Assay",
		"chapter": 3,
		"req_flag": "assay_shield",
		"letter_brief": "The drill-head fractures we observed near Lake's camp suggest a metallic stratum harder than chrome-vanadium steel. Run a field alloy assay on any worked metal fragments you uncover in the ice tunnels.",
		"objective_hint": "Complete an alloy assay on the worked metallic fragments embedded in the ice-tunnel wall.",
		"xp_reward": 45,
		"completion_reply": "Extraordinary metallurgy—zero carbon trace and a crystalline lattice unknown to our foundry. I am forwarding your assay notes to the Engineering Wing immediately.",
	},
	"pabodie_beacon_triangulation": {
		"id": "pabodie_beacon_triangulation",
		"patron": "pabodie",
		"title": "High-Plateau Beacon Triangulation",
		"chapter": 7,
		"req_plate": "plate_commoriom_arch",
		"letter_brief": "Magnetic anomalies above the foothills are scrambling our shortwave bearings from the brig Arkham. If you can ignite and calibrate the ridge beacons, we can fix your elevation against the plateau.",
		"objective_hint": "Activate the Hyperborean ward-brazier and expose plate_commoriom_arch for triangulation.",
		"xp_reward": 60,
		"completion_reply": "Your carrier wave came through sharp as a tuning fork across the static. With those beacons locked, our rescue bearings are finally reliable.",
	},
	"wilmarth_watchfire_vigil": {
		"id": "wilmarth_watchfire_vigil",
		"patron": "wilmarth",
		"title": "The Watch-Fire & the Whispering Wind",
		"chapter": 1,
		"req_plate": "plate_ski_plane",
		"letter_brief": "Old Vermont hill-folk swear that certain sub-zero winds carry voices that mimic the living. Maintain a steady watch-fire during your first night's bivouac and note whether the piping ceases near flame.",
		"objective_hint": "Keep the camp watch-fire burning at Lake's Camp and expose plate_ski_plane.",
		"xp_reward": 35,
		"completion_reply": "Fascinating—the exact same acoustic retreat appears in the Black Book folklore of the northern hills. Thank you for keeping your nerve and your notebook steady.",
	},
	"wilmarth_abyssal_mural_sequence": {
		"id": "wilmarth_abyssal_mural_sequence",
		"patron": "wilmarth",
		"title": "The Final Decline Mural Sequence",
		"chapter": 8,
		"req_plate": "plate_black_stone",
		"letter_brief": "Every myth-cycle from the Commoriom fragments to the Necronomicon ends with a degenerate age of servitude. If the deepest monoliths depict the city's twilight, photograph the final panel before you ascend.",
		"objective_hint": "Photograph the octagonal Black Stone summit using Pickman's Lens (plate_black_stone).",
		"xp_reward": 55,
		"completion_reply": "This plate bridges five millennia of forbidden folklore in a single frame. Please burn your spare prints if the dreams return—I shall keep this one under lock.",
	},
}


## Phase 3: 10 Skill-Gated Campus Faculty Dialogue Branches (2 per skill, 100% diegetic).
const SKILL_DIALOGUE_CHECKS: Dictionary = {
	"check_occultism_eibon_gloss": {
		"id": "check_occultism_eibon_gloss",
		"npc": "armitage",
		"skill": "occultism",
		"min_rank": 2,
		"choice_label": "[OCCULTISM 2] Cite Gaspard du Nord's Hyperborean gloss",
		"response": "Armitage lowers his spectacles. 'Precisely—Gaspard du Nord warned that the Voormis were not the first to carve those ice-buried spires. Keep that passage in mind if you find five-pointed masonry.'",
		"xp_bonus": 15,
	},
	"check_occultism_von_junzt_cults": {
		"id": "check_occultism_von_junzt_cults",
		"npc": "wilmarth",
		"skill": "occultism",
		"min_rank": 4,
		"choice_label": "[OCCULTISM 4] Cross-reference Unausprechlichen Kulten",
		"response": "Wilmarth pales slightly. 'You actually read the 1839 Düsseldorf quarto? Then you know Friedrich von Junzt's black-stone monoliths predate every human dynasty. Carry the Powder of Ibn-Ghazi at all times.'",
		"xp_bonus": 25,
	},
	"check_fieldcraft_kerosene_prime": {
		"id": "check_fieldcraft_kerosene_prime",
		"npc": "pabodie",
		"skill": "fieldcraft",
		"min_rank": 2,
		"choice_label": "[FIELDCRAFT 2] Check kerosene viscosity at forty below",
		"response": "Pabodie nods approvingly. 'Good eye—paraffin waxes up fast on the Barrier. Pre-warm your Kerosene Flask inside your parka before priming a watch-fire or you will freeze waiting for a spark.'",
		"xp_bonus": 15,
	},
	"check_fieldcraft_ice_pick_soundings": {
		"id": "check_fieldcraft_ice_pick_soundings",
		"npc": "wilmarth",
		"skill": "fieldcraft",
		"min_rank": 3,
		"choice_label": "[FIELDCRAFT 3] Discuss ice-pick acoustic soundings",
		"response": "Wilmarth taps his briar pipe against the desk. 'Smart practice. Hollow blue ice rings flat under an Ice Pick, and the old whalers' yarns say the things beneath the shelf hate the percussion.'",
		"xp_bonus": 20,
	},
	"check_stealth_carbide_shutter": {
		"id": "check_stealth_carbide_shutter",
		"npc": "wilmarth",
		"skill": "stealth",
		"min_rank": 2,
		"choice_label": "[STEALTH 2] Ask about baffling the Carbide Headlamp",
		"response": "Wilmarth leans closer. 'A brass hood over the Carbide Headlamp cuts your silhouette in half. Whatever stalks those galleries tracks sudden glare faster than footsteps on packed snow.'",
		"xp_bonus": 15,
	},
	"check_stealth_silent_exposure": {
		"id": "check_stealth_silent_exposure",
		"npc": "armitage",
		"skill": "stealth",
		"min_rank": 3,
		"choice_label": "[STEALTH 3] Time Pickman's Lens flash with wind gusts",
		"response": "Armitage gives a grim smile. 'Clever—the shutter click and flash-pan hiss are unmistakable in a dead vault. Wait for the katabatic draft to howl through the shafts before you expose a plate.'",
		"xp_bonus": 20,
	},
	"check_mechanics_shortwave_coil": {
		"id": "check_mechanics_shortwave_coil",
		"npc": "pabodie",
		"skill": "mechanics",
		"min_rank": 2,
		"choice_label": "[MECHANICS 2] Recalibrate the Shortwave Radio coil",
		"response": "Pabodie grins, wiping grease from his thumb. 'You actually know your heterodyne windings. Trim the Shortwave Radio capacitor half a turn clockwise once you clear the ridge, and you will punch right through the aurora.'",
		"xp_bonus": 15,
	},
	"check_mechanics_blasting_tamp": {
		"id": "check_mechanics_blasting_tamp",
		"npc": "pabodie",
		"skill": "mechanics",
		"min_rank": 4,
		"choice_label": "[MECHANICS 4] Calculate Blasting Charge shear angles",
		"response": "Pabodie whistles softly. 'That is textbook quarry engineering—tamp the Blasting Charges along the five-sided mortar seams, not the basalt core. You will clear the blockage without bringing the vault down on your head.'",
		"xp_bonus": 25,
	},
	"check_composure_steady_breath": {
		"id": "check_composure_steady_breath",
		"npc": "armitage",
		"skill": "composure",
		"min_rank": 2,
		"choice_label": "[COMPOSURE 2] Hold steady while viewing the Danforth sketch",
		"response": "Armitage studies your eyes, then closes the folio. 'Not even a flinch. Most juniors drop the page when they see the geometries Danforth sketched; that steadiness will keep you sane beyond the mountains.'",
		"xp_bonus": 15,
	},
	"check_composure_flare_discipline": {
		"id": "check_composure_flare_discipline",
		"npc": "wilmarth",
		"skill": "composure",
		"min_rank": 3,
		"choice_label": "[COMPOSURE 3] Keep Crimson & Thermite Flares in reserve",
		"response": "Wilmarth exhales slowly. 'Panic burns through a pack of Crimson Flares in ten minutes flat. Save your Thermite Flares for the moments when the dark starts moving against the wind.'",
		"xp_bonus": 20,
	},
}


## v5.1: Miskatonic Department Reputation & Faction Perks (tied to our 3 patrons).
const DEPT_RANK1_REP := 25
const DEPT_RANK2_REP := 60

const PATRON_TO_DEPT: Dictionary = {
	"armitage": "orne_library",
	"pabodie": "engineering_wing",
	"wilmarth": "folklore_dept",
}

const DEPARTMENTS: Dictionary = {
	"orne_library": {
		"name": "ORNE MEMORIAL LIBRARY",
		"patron": "Dr. Henry Armitage",
		"rank1_title": "Library Fellow",
		"rank1_perk": "+15% Research XP from plates & murals.",
		"rank2_title": "Keeper of the Stacks",
		"rank2_perk": "Start expeditions with +1 Flashbulb and +10 Insight.",
	},
	"engineering_wing": {
		"name": "PABODIE ENGINEERING WING",
		"patron": "Prof. Frank H. Pabodie",
		"rank1_title": "Field Machinist",
		"rank1_perk": "Start expeditions with +1 Blasting Charge.",
		"rank2_title": "Chief Assayer",
		"rank2_perk": "Start with Tempered Ice Pick & -10% Headlamp Battery burn.",
	},
	"folklore_dept": {
		"name": "DEPARTMENT OF FOLKLORE",
		"patron": "Prof. Albert N. Wilmarth",
		"rank1_title": "Field Archivist",
		"rank1_perk": "Start expeditions with +1 Crimson Flare.",
		"rank2_title": "Northwing Laureate",
		"rank2_perk": "-10% Echo emission & +1 Kerosene Flask on expedition start.",
	},
}


static func default_dept_reputation() -> Dictionary:
	return {
		"orne_library": 0,
		"engineering_wing": 0,
		"folklore_dept": 0,
	}


static func dept_rank(rep: int) -> int:
	if rep >= DEPT_RANK2_REP:
		return 2
	if rep >= DEPT_RANK1_REP:
		return 1
	return 0


## v5.1: 5 Curated 1931 Orne Library Study Tomes (spend 1 Campus Period to earn XP & Dept Standing).
const LIBRARY_TOMES: Dictionary = {
	"tome_eibon_folio": {
		"id": "tome_eibon_folio",
		"title": "Gaspard du Nord's Book of Eibon (Norman-French Folio)",
		"skill": "occultism",
		"dept": "orne_library",
		"xp_gain": 20,
		"rep_gain": 12,
		"note": "Marginalia on pre-glacial Hyperborean thresholds sharpens your esoteric decoding (+20 XP, +12 Orne Library).",
	},
	"tome_polar_survey": {
		"id": "tome_polar_survey",
		"title": "Shackleton & Pabodie Polar Survival Compendium",
		"skill": "fieldcraft",
		"dept": "engineering_wing",
		"xp_gain": 20,
		"rep_gain": 12,
		"note": "Sub-zero kerosene priming and glacier bivouac protocols (+20 XP, +12 Engineering Wing).",
	},
	"tome_coast_almanac": {
		"id": "tome_coast_almanac",
		"title": "1846 Newburyport & Innsmouth Tidal Almanac",
		"skill": "stealth",
		"dept": "folklore_dept",
		"xp_gain": 20,
		"rep_gain": 12,
		"note": "Harbor fog-horn intervals and shadowed wharf approaches (+20 XP, +12 Folklore Dept).",
	},
	"tome_pabodie_drill": {
		"id": "tome_pabodie_drill",
		"title": "Pabodie Rotary Core-Drill & Blasting Manual",
		"skill": "mechanics",
		"dept": "engineering_wing",
		"xp_gain": 20,
		"rep_gain": 12,
		"note": "Basalt fault-line shear tables and heterodyne radio calibration (+20 XP, +12 Engineering Wing).",
	},
	"tome_von_junzt": {
		"id": "tome_von_junzt",
		"title": "Friedrich von Junzt's Unausprechlichen Kulten (1839)",
		"skill": "composure",
		"dept": "orne_library",
		"xp_gain": 20,
		"rep_gain": 12,
		"note": "Steeling the mind against non-Euclidean reliefs and nocturnal piping (+20 XP, +12 Orne Library).",
	},
}


## v5.2: Expedition Field Companions (assign 1 colleague before departing; passive + once-per-run rescue).
const COMPANIONS: Dictionary = {
	"armitage": {
		"id": "armitage",
		"name": "DR. HENRY ARMITAGE",
		"role": "Occult Counsel",
		"passive": "-15% Sanity shock from horrors.",
		"rescue": "Emergency Ward (1x/run): negates fatal Sanity collapse, restoring Sanity to 25.",
		"rescue_toast": "DR. ARMITAGE'S COUNTER-VERSE STEADIES YOUR MIND! (+25 SANITY)",
		"directive_name": "LATIN COUNTER-CHANT",
		"directive_desc": "Halts Sanity shock for 25s & restores +8 Sanity (1x/chapter).",
		"directive_toast": "DR. ARMITAGE'S LATIN COUNTER-CHANT SHIELDS YOUR MIND (25s · +8 SANITY)!",
	},
	"pabodie": {
		"id": "pabodie",
		"name": "PROF. FRANK H. PABODIE",
		"role": "Polar Engineer",
		"passive": "+1 Blasting Charge on start & -15% Carbide Battery burn.",
		"rescue": "Thermal Reserve (1x/run): negates fatal hypothermia, restoring Heat to 25.",
		"rescue_toast": "PROF. PABODIE'S EMERGENCY THERMAL PACK IGNITES! (+25 HEAT)",
		"directive_name": "THERMAL OVERDRIVE",
		"directive_desc": "Restores +18 Heat & +20% Carbide Battery via dynamo pulse (1x/chapter).",
		"directive_toast": "PROF. PABODIE'S THERMAL OVERDRIVE: +18 HEAT · +20% BATTERY!",
	},
	"wilmarth": {
		"id": "wilmarth",
		"name": "PROF. ALBERT N. WILMARTH",
		"role": "Folklore Scout",
		"passive": "-15% Echo emission, marks upper caches & +10% Research XP on all discoveries.",
		"rescue": "Scout's Warning: keeps upper caches marked & boosts field XP every run.",
		"rescue_toast": "",
		"directive_name": "FOLKLORE BEARING",
		"directive_desc": "Marks upper caches & pulses +10s Sonar bearing (1x/chapter).",
		"directive_toast": "PROF. WILMARTH'S FOLKLORE BEARING: CACHES & +10s SONAR MARKED!",
	},
}


## v5.2: 24 Chapter-Specific Companion Shortwave / Field Callouts (3 companions x Ch. 1-8, <= 175 chars, 100% diegetic).
const COMPANION_FIELD_LINES: Dictionary = {
	"armitage": {
		1: "Dyer, Lake's pentagonal star-mounds match the Pnakotic Manuscripts. Photograph every bas-relief with Pickman's Lens before the gale buries them.",
		2: "Four miles beneath the Ross Shelf, and the air still carries brine. Keep your Carbide Headlamp trimmed; the Necronomicon warns of what sleeps in lightless tides.",
		3: "Those cyclopean black peaks beyond the Violet Rim were never meant for mortal survey. Keep the Powder of Ibn-Ghazi ready if the air begins to shimmer.",
		4: "The Arkham grid failed the moment the Orne vault seals cracked. Sweep the catacombs with your Carbide Headlamp and secure the restricted folios.",
		5: "Gilman House reeks of kelp and older vows, William. Keep your Shortwave Radio low and document Marsh Wharf before the tide turns at Devil's Reef.",
		6: "Sentinel Hill still bears the scorch of '28, Dyer. Dust the Whateley barn rafters with Powder of Ibn-Ghazi—some horrors refuse to cast a shadow.",
		7: "Gaspard du Nord's translation of the Book of Eibon spoke of this Saturnian ice-arch under Mount Voormithadreth. Record the glyphs; touch nothing.",
		8: "Friedrich von Junzt's Unausprechlichen Kulten names that octagonal Black Stone above Stregoicavar. Midnight is upon us—do not let the flames die.",
	},
	"pabodie": {
		1: "Dyer, Lake's camp drills are sheared clean through. Test the ice-crust with your Ice Pick and keep a Crimson Flare handy in case the whiteout closes in.",
		2: "Barometer is haywire down by this subterranean sea. Check your Kerosene Flask seals—wet fuel won't light if the basalt ceiling drops.",
		3: "Basalt sheer as a milled plate along the Violet Rim. If the scree shifts, set a Blasting Charge to clear the pass and don't look back.",
		4: "Backup dynamos under Miskatonic are dead, William. Run your Carbide Headlamp on lean burn and watch the flooded steam tunnels.",
		5: "Rot's eaten every piling on Marsh Wharf. Keep your Ice Pick hooked on your belt and a Thermite Flare ready if the locals corner you in the alleys.",
		6: "The timber in Whateley's barn is bone-dry, Dyer. Watch where you spill your Kerosene Flask down in Cold Spring Glen—one spark lights the whole hollow.",
		7: "No drill I ever built could cut an ice-arch like Commoriom's. Tap the fissures with your Ice Pick; if it rings hollow, back off and prime a Blasting Charge.",
		8: "Steep shale on that Hungarian footpath, William. Keep your footing toward the Black Stone and save a Thermite Flare for the ridge.",
	},
	"wilmarth": {
		1: "The folklore of the southern wastes never prepared me for Lake's carvings. Catch those frieze angles with Pickman's Lens—Arkham won't believe us without plates.",
		2: "Listen to the echo off that buried sea, Dyer. Every coastal myth from Greenland to Innsmouth hints at a sunless basin just like this.",
		3: "The Violet Rim hums like a struck bell on the Shortwave Radio. I've heard that cadence in Vermont hill-tales, and it never bodes well.",
		4: "Students swear they heard chanting under the Northwing before the blackout. Keep your Shortwave Radio tuned to my band—we'll map the catacombs together.",
		5: "Innsmouth folk still whisper of Obed Marsh's bargain at Devil's Reef. Slip past the Gilman House lobby and get a clean plate with Pickman's Lens.",
		6: "Whippoorwills are gathering along Cold Spring Glen, William. That's the old Dunwich sign—keep your Carbide Headlamp bright on the climb to Sentinel Hill.",
		7: "Hyperborean legend calls Commoriom the white-spired doom of Eibon's age. Every archway under Voormithadreth is a warning carved in frost.",
		8: "The Stregoicavar villagers won't climb this footpath after dusk. Von Junzt swore the Black Stone wakes at midnight—keep your flares within reach.",
	},
}


## v5.2: 6 Official 1931 Miskatonic Department Rank-Up Commendation Letters (archived in Field Journal).
const DEPT_COMMENDATION_LETTERS: Dictionary = {
	"orne_library_1": {
		"title": "ORNE LIBRARY · APPOINTMENT AS LIBRARY FELLOW",
		"sender": "Dr. Henry Armitage",
		"body": "My dear Dyer, the Trustees concur in naming you Library Fellow. Your field plates have illuminated our darkest folios; henceforth you hold cage-key privileges and extended Powder of Ibn-Ghazi requisitions.",
	},
	"orne_library_2": {
		"title": "ORNE LIBRARY · KEEPER OF THE STACKS",
		"sender": "Dr. Henry Armitage",
		"body": "Professor Dyer, by unanimous vote you are installed as Keeper of the Stacks. The restricted vaults—including our chained Latin folios and Gaspard du Nord's transcripts—now open at your signature alone.",
	},
	"engineering_wing_1": {
		"title": "ENGINEERING WING · FIELD MACHINIST CITATION",
		"sender": "Prof. Frank H. Pabodie",
		"body": "Fine work out there, William. The Engineering Wing hereby certifies you as Field Machinist. My shop has cleared you for high-yield Carbide Headlamp mantles and reinforced Ice Pick tempering.",
	},
	"engineering_wing_2": {
		"title": "ENGINEERING WING · CHIEF ASSAYER COMMISSION",
		"sender": "Prof. Frank H. Pabodie",
		"body": "Dyer, your structural logs from the abyssal trenches are unmatched. You are named Chief Assayer, with full quartermaster priority on Thermite Flares, Blasting Charges, and distilled Kerosene Flasks.",
	},
	"folklore_dept_1": {
		"title": "FOLKLORE DEPT · FIELD ARCHIVIST APPOINTMENT",
		"sender": "Prof. Albert N. Wilmarth",
		"body": "William, your oral histories and glass plates have vindicated our department. Welcome as Field Archivist—I have tuned our Shortwave Radio relays and stocked fresh Pickman's Lens plates for your pack.",
	},
	"folklore_dept_2": {
		"title": "FOLKLORE DEPT · NORTHWING LAUREATE",
		"sender": "Prof. Albert N. Wilmarth",
		"body": "My dear colleague, Miskatonic proudly names you Northwing Laureate. Your chronicle bridges the Hyperborean and Stregoicavar cycles; every departmental archive and encrypted Shortwave band is now yours.",
	},
}


## v5.2: 1931 Miskatonic Scholarly Backgrounds (starting specialization selectable in Campus Hub).
const BACKGROUND_ORDER: Array[String] = ["field_geologist", "stacks_archivist", "antiquarian_scout"]

const BACKGROUNDS: Dictionary = {
	"field_geologist": {
		"id": "field_geologist",
		"name": "FIELD GEOLOGIST",
		"tagline": "Pabodie's ice-core veteran — steady with drill, pick, and carbide.",
		"bonuses": {"fieldcraft": 1, "mechanics": 1},
		"dept": "engineering_wing",
		"dept_rep": 10,
		"summary": "+1 Fieldcraft · +1 Mechanics · +10 Engineering Wing Rep",
	},
	"stacks_archivist": {
		"id": "stacks_archivist",
		"name": "RESTRICTED-STACKS ARCHIVIST",
		"tagline": "Orne Library locked-case scholar — versed in Latin wards and forbidden folios.",
		"bonuses": {"occultism": 1, "composure": 1},
		"dept": "orne_library",
		"dept_rep": 10,
		"summary": "+1 Occultism · +1 Composure · +10 Orne Library Rep",
	},
	"antiquarian_scout": {
		"id": "antiquarian_scout",
		"name": "ANTIQUARIAN SCOUT",
		"tagline": "Wilmarth's Vermont hill-country surveyor — silent tread and keen lantern eye.",
		"bonuses": {"stealth": 1, "fieldcraft": 1},
		"dept": "folklore_dept",
		"dept_rep": 10,
		"summary": "+1 Stealth · +1 Fieldcraft · +10 Folklore Dept Rep",
	},
}


static func scholar_academic_title(skills: Dictionary, dept_rep: Dictionary) -> String:
	if dept_rank(int(dept_rep.get("orne_library", 0))) >= 2:
		return "Keeper of the Stacks"
	if dept_rank(int(dept_rep.get("engineering_wing", 0))) >= 2:
		return "Chief Expedition Assayer"
	if dept_rank(int(dept_rep.get("folklore_dept", 0))) >= 2:
		return "Northwing Laureate"
	var best_sk := ""
	var best_r := 1
	for sk in SKILL_ORDER:
		var r := clamp_rank(int(skills.get(sk, 1)))
		if r > best_r:
			best_r = r
			best_sk = sk
	if best_r <= 1:
		return "Miskatonic Visiting Fellow"
	match best_sk:
		"occultism":
			return "Senior Occult Archivist"
		"fieldcraft":
			return "Polar Fieldcraft Master"
		"stealth":
			return "Shadow Surveyor"
		"mechanics":
			return "Master Apparatus Machinist"
		"composure":
			return "Iron-Willed Scholar"
	return "Miskatonic Visiting Fellow"


## v5.2: Playable Caseboard Deductions — link 2 discovered clues/tomes/skills to prove a Scholarly Hypothesis.
const CASEBOARD_HYPOTHESES: Array[Dictionary] = [
	{
		"id": "hyp_polar_lineage",
		"title": "ANTARCTIC–COASTAL LINEAGE",
		"clues": ["plate:plate_specimen", "tome:tome_coast_almanac"],
		"clue_labels": ["Pickman Plate: Lake's Specimen", "Tome: Arkham Folklore Almanac"],
		"dept": "folklore_dept",
		"xp": 35,
		"rep": 15,
		"insight": 5.0,
		"flare": 0,
		"summary": "Correlates Antarctic star-headed anatomy with Esoteric Order coastal oral histories (+35 XP, +15 Folklore Rep, +5 Insight).",
	},
	{
		"id": "hyp_eibon_glacial",
		"title": "HYPERBOREAN GLACIAL CONTINUITY",
		"clues": ["tome:tome_eibon_folio", "skill:occultism:2"],
		"clue_labels": ["Tome: Book of Eibon (Gaspard du Nord)", "Skill: Occultism Rank 2+"],
		"dept": "orne_library",
		"xp": 35,
		"rep": 15,
		"insight": 5.0,
		"flare": 0,
		"summary": "Maps Commoriom's ice-arches to pre-human Antarctic stonework (+35 XP, +15 Orne Library Rep, +5 Insight).",
	},
	{
		"id": "hyp_basalt_resonance",
		"title": "CYCLOPEAN ACOUSTIC FAULT",
		"clues": ["tome:tome_pabodie_drill", "skill:mechanics:2"],
		"clue_labels": ["Tome: Pabodie's Drilling Logs", "Skill: Mechanics Rank 2+"],
		"dept": "engineering_wing",
		"xp": 35,
		"rep": 15,
		"insight": 5.0,
		"flare": 0,
		"summary": "Explains subterranean five-note piping via hollow basalt waveguides (+35 XP, +15 Engineering Rep, +5 Insight).",
	},
	{
		"id": "hyp_black_stone_cycle",
		"title": "STREGOICAVAR SOLSTICE ALIGNMENT",
		"clues": ["tome:tome_von_junzt", "skill:composure:2"],
		"clue_labels": ["Tome: Unausprechlichen Kulten", "Skill: Composure Rank 2+"],
		"dept": "orne_library",
		"xp": 40,
		"rep": 15,
		"insight": 5.0,
		"flare": 0,
		"summary": "Cross-indexes von Junzt's octagonal monolith with Sentinel Hill's altar (+40 XP, +15 Orne Library Rep, +5 Insight).",
	},
	{
		"id": "hyp_polar_survivor",
		"title": "ROSS SHELF FIELD DOCTRINE",
		"clues": ["tome:tome_polar_survey", "skill:fieldcraft:2"],
		"clue_labels": ["Tome: Polar Expedition Gear Manual", "Skill: Fieldcraft Rank 2+"],
		"dept": "engineering_wing",
		"xp": 35,
		"rep": 15,
		"insight": 0.0,
		"flare": 1,
		"summary": "Synthesizes cold-weather survival rations and magnesium flare reserves (+35 XP, +15 Engineering Rep, +1 Flare).",
	},
]


## v5.3: Old Zadok Allen — Marsh Wharf Specialization & 1932 NG+ Reactions (<= 200 chars, 100% diegetic).
const ZADOK_SPEC_LINES: Dictionary = {
	"field_geologist": "Heh—rock-hammer man from Arkham, ain't ye? Ye can tap the basalt off Devil's Reef till yer knuckles bleed, Doc, but them stones down yonder weren't laid by God's tide.",
	"stacks_archivist": "Got that dusty Orne Library smell on ye, Mister. Read all the chained books ye like—ain't no Latin folio gonna wash the brine out of Obed Marsh's bargain.",
	"antiquarian_scout": "Walkin' soft like a man who's tracked things in the hills, eh? Keep yer boots off the wet pilings at Marsh Wharf—things down here hear a heartbeat through fog.",
	"ng_plus_1932": "Back again in '32, Professor? Thought ye'd had yer fill of the Reef last winter. Same cold eyes, same camera—only this time the tide's already callin' yer name.",
}


## v5.3: Companion Field Cache Satchel Handoffs — 1x/Run (<= 175 chars, 100% diegetic).
const COMPANION_CACHE_HANDOFF: Dictionary = {
	"armitage": "Take this satchel, William—fresh kerosene, sealed Orne wards, and notes from the locked stacks. The library will wait; your survival will not.",
	"pabodie": "Caught up with you just in time, Dyer. Here's my field kit—distilled kerosene, fresh carbide mantles, and a blasting cap. Make them count.",
	"wilmarth": "I packed spare Pickman's Lens plates and dry shortwave batteries in this satchel, William. Bring back proof Arkham can't bury.",
}







