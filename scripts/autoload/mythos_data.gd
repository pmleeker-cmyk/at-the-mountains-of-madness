extends RefCounted
class_name MythosData

# Centralized H.P. Lovecraft Mythos & Miskatonic University (1917-1936) data bank
# for At the Mountains of Madness v4.0.0.

const ENDINGS_TOTAL := 12

const ENDINGS_CATALOG := {
	"escape": {"stamp": "SURVIVED", "title": "EXPEDITION SURVIVOR", "danger": false},
	"sea_true": {"stamp": "WORLD UNSEALED", "title": "LIGHT ON THE ABYSS", "danger": false},
	"insight": {"stamp": "RECORDED", "title": "BEYOND THE MOUNTAINS", "danger": false},
	"cold": {"stamp": "LOST · EXPOSURE", "title": "FROZEN IN SILENCE", "danger": true},
	"madness": {"stamp": "LOST · PSYCHOSIS", "title": "THE FINAL WHISPER", "danger": true},
	"elder_kinship": {"stamp": "RECONCILED", "title": "MEN OF ANOTHER AGE", "danger": false},
	"yith_displacement": {"stamp": "DISPLACED · 1935", "title": "SHADOW OUT OF TIME", "danger": false},
	"trapezohedron_dark": {"stamp": "EXTINGUISHED", "title": "THREE-LOBED DARKNESS", "danger": true},
	"u29_temple": {"stamp": "SUBMERGED · 1917", "title": "THE IVORY DOLPHIN", "danger": true},
	"leng_mirage": {"stamp": "PLATEAU SEALED", "title": "THRESHOLD OF UNKNOWN KADATH", "danger": false},
	"starkweather_warn": {"stamp": "SUPPRESSED · 1933", "title": "THE STARKWEATHER-MOORE DOSSIER", "danger": false},
	"miskatonic_guardian": {"stamp": "ARKHAM SECURED", "title": "GUARDIANS OF MISKATONIC", "danger": false},
}

const VICTORY_ENDINGS := [
	"escape",
	"sea_true",
	"insight",
	"elder_kinship",
	"yith_displacement",
	"leng_mirage",
	"starkweather_warn",
	"miskatonic_guardian",
]

# 4 Seeded Expedition Field Log Decks (Lake, Gedney, Pabodie, Armitage)
const EXPEDITION_LOG_DECKS := {
	"lake": [
		"LAKE'S DISSECTION LOG (1/4): \"The dogs bolted at 3 a.m. Not a wolf sound—more like a five-note flute coming straight out of the basalt.\"",
		"LAKE'S DISSECTION LOG (2/4): \"Specimen 4 shows no circulatory failure—its tough crinoid tissues appear freshly thawed after forty million years.\"",
		"LAKE'S DISSECTION LOG (3/4): \"Gedney found footprints leading DOWN from the camp tarp. Broad, webbed, and still warm in the slush.\"",
		"LAKE'S DISSECTION LOG (4/4): \"If you read this, do NOT unseal the star-door. Flares blind the black protoplasm only for seconds.\"",
	],
	"gedney": [
		"GEDNEY'S MISSING NOTEBOOK (1/4): \"Followed the lead husky past the ice-ridge. Found tiny five-pointed soapstone stars buried in pre-Cambrian slate—just like Gilman's Arkham folklore notes.\"",
		"GEDNEY'S MISSING NOTEBOOK (2/4): \"Something invisible whistled out of a floor grate and stamped five-toed circular prints across the frost. Fire didn't slow it—only dropping the stone bulkhead saved me.\"",
		"GEDNEY'S MISSING NOTEBOOK (3/4): \"Do not trust voices on the upper galleries! A winged pinkish-gray crustacean thing perched on the catwalk and called my name in Prof. Lake's voice.\"",
		"GEDNEY'S MISSING NOTEBOOK (4/4): \"Locked myself near an asymmetric crinkly iron box. When my carbide lamp flickered out, three burning lobes opened in the ceiling dark. Keep a light burning there!\"",
	],
	"pabodie": [
		"PABODIE'S ENGINEERING LOG (1/4): \"Our lightweight boring drill struck hollow obsidian masonry below the Permian schist. Geothermal steam vents cycle every six seconds—hot enough to sear anything pursuing you.\"",
		"PABODIE'S ENGINEERING LOG (2/4): \"Fitted a ultraviolet quartz filter from the Miskatonic Physics Wing onto a spare headlamp housing. It drains battery fast, but reveals refractive ice-glass and dimensional seams.\"",
		"PABODIE'S ENGINEERING LOG (3/4): \"Left clockwork geophone thumper spikes in the supply tins. Planting one hammers the bedrock rhythmically—draws subterranean hunters away while mapping hollow walls.\"",
		"PABODIE'S ENGINEERING LOG (4/4): \"A fallen aerolite on the ridge radiates a colour outside the visible solar spectrum. Keep batteries clear of its core, or toss a flare through its vapor to supercharge the burn.\"",
	],
	"armitage": [
		"ARMITAGE'S MISKATONIC CLIPPINGS (1/4): \"[Confidential — Orne Library, Sept 1930] William: Alhazred's Necronomicon warns that the Antarctic Old Ones boxed a Shining Trapezohedron that summons a light-fearing Haunter in total darkness.\"",
		"ARMITAGE'S MISKATONIC CLIPPINGS (2/4): \"[Orne Library] Enclosed two tins of Ibn-Ghazi chemical salt flares from our 1928 Dunwich affair. Their blue-green dust clings to invisible wind-entities and quiets acoustic mimicry.\"",
		"ARMITAGE'S MISKATONIC CLIPPINGS (3/4): \"[Pnakotic Fragment] Before the Great Rebellion, the Old Ones pacified sentries and sealed void fissures using five-reed harmonic counter-tones—much like the Rue d'Auseil viol manuscripts.\"",
		"ARMITAGE'S MISKATONIC CLIPPINGS (4/4): \"[Arkham Postscript] If you survive the polar barrier, bring your exposed camera plates and mineral assays straight to Geology Hall. Something beneath Miskatonic's own vaults is answering your drill.\"",
	],
}

# Polaris (1918) & Shadow Out of Time (1935) Sanity Psychosis Expansions
const POLARIS_HEADER_SLIPS := [
	"WATCHTOWER OF OLATHOË · LOMAR",
	"DO NOT SLEEP · THE INUTOS CREEP",
	"THE POLE STAR IS WATCHING",
]

const POLARIS_MARGINALIA := [
	"— Antarctica is the dream. Wake up on the marble tower of Olathoë.",
	"— Slumber, watcher, till the spheres six and twenty thousand years...",
	"— July 17, 1935: Great Sandy Desert. Why do I already remember Australia?",
	"— Five-toed tracks in the dust where nothing stood.",
	"— Three burning lobes in the ceiling dark. Keep the carbide lit.",
]

const YITH_PHANTOM_NOTES := [
	"[DATED JULY 17, 1935 · GREAT SANDY DESERT, W. AUSTRALIA]\nPeaslee and I lowered the cable into the Yithian basalt archive tonight. Inside a rustless metal scroll-case I found my own 1931 Antarctic field notes—written four years ago in a ten-foot conical body's curvilinear script.",
	"[WATCHMAN'S LOG · CITY OF OLATHOË, PLATEAU OF SARKIA]\nThe Pole Star winks like an evil eye above the frozen plateau. My eyelids grow heavy in the polar cold, yet if I sleep at my post the squat Inutos will breach the marble citadel of Lomar.",
	"[ORNE LIBRARY RESTRICTED STACK · ARKHAM]\nI counted six thousand basalt steps descending beneath Miskatonic's own quadrangle. The pit at the bottom smells of Antarctic tar and five-voiced piping.",
]

# Additional Antarctic Indoor Hall Archetypes (Phase 2)
const EXTRA_HALL_ARCHETYPES := [
	{
		"key": "trapezohedron_vault",
		"name": "TRAPEZOHEDRON VAULT",
		"tint": Color(0.32, 0.12, 0.18),
		"icicle_mul": 1.15,
		"heat_mul": 0.95,
		"note": "An asymmetric iron box of the Antarctic Old Ones—total darkness wakes something overhead!",
	},
	{
		"key": "nameless_crawlway",
		"name": "SUNKEN CRAWL-GALLERY",
		"tint": Color(0.20, 0.24, 0.16),
		"icicle_mul": 1.25,
		"heat_mul": 1.05,
		"note": "Low reptilian vaults swept by a howling abyssal draft toward a brazen valve.",
	},
	{
		"key": "shunned_fungal",
		"name": "PHOSPHORESCENT MOLD VAULT",
		"tint": Color(0.26, 0.34, 0.14),
		"icicle_mul": 1.1,
		"heat_mul": 1.12,
		"note": "Sulphurous yellow-cyan fungus outlines a vast sleeping form across the stone.",
	},
	{
		"key": "witch_angle_hall",
		"name": "NON-EUCLIDEAN ANGLE HALL",
		"tint": Color(0.24, 0.14, 0.36),
		"icicle_mul": 1.0,
		"heat_mul": 1.0,
		"note": "Acute stone corners gleam violet—behaving like obtuse fourth-dimensional folds.",
	},
]

# Miskatonic Museum Special Collections (Persistent Equippable Curios in user://archive.json)
const MUSEUM_CURIOS := {
	"none": {
		"key": "none",
		"name": "Standard 1931 Kit",
		"story": "Miskatonic Dept. of Geology",
		"desc": "Standard carbide lamp, crimson flares, and survey journal.",
	},
	"geophone": {
		"key": "geophone",
		"name": "Pabodie's Spare Geophone",
		"story": "AtMoM / Juan Romero",
		"desc": "Start with 2 Clockwork Geophone Thumper Spikes [G] to lure threats & scan secret walls.",
	},
	"uv_lens": {
		"key": "uv_lens",
		"name": "Tillinghast's UV Quartz Lens",
		"story": "From Beyond (1920)",
		"desc": "Start with Tillinghast UV Headlamp Mode [U] unlocked to reveal invisible Polyps, Eryx ice & 4D folds.",
	},
	"ibn_ghazi": {
		"key": "ibn_ghazi",
		"name": "Armitage's 1928 Ward Tin",
		"story": "The Dunwich Horror (1928)",
		"desc": "Start with +2 Ibn-Ghazi Chemical Salt Flares [T/F] that expose invisible horrors & quiet mimicry.",
	},
	"munoz_flask": {
		"key": "munoz_flask",
		"name": "Dr. Muñoz's Ammonia Flask",
		"story": "Cool Air (1926)",
		"desc": "Start with 2 Ammonia Cooling Ampoules [G] for emergency thermal invisibility & steam immunity.",
	},
	"pickman_camera": {
		"key": "pickman_camera",
		"name": "Pickman's Folding Graflex",
		"story": "Pickman's Model (1926)",
		"desc": "Start with the 1931 Folding Plate Camera [V] & 3 Silver-Gelatin Flash Plates.",
	},
	"brain_cylinder": {
		"key": "brain_cylinder",
		"name": "Yuggoth Brass Cylinder",
		"story": "The Whisperer in Darkness (1930)",
		"desc": "Start with Mi-Go Brain-Cylinder Transceiver translating alien piping & revealing Seal I.",
	},
}

const CURIO_ORDER := ["none", "pickman_camera", "uv_lens", "ibn_ghazi", "geophone", "munoz_flask", "brain_cylinder"]

# 6 Selectable Expedition Dossiers (Canonical Story Mutators & Campaigns)
const EXPEDITION_DOSSIERS := {
	"1931-ARKHAM": {
		"key": "1931-ARKHAM",
		"label": "1931-ARKHAM · Mountains of Madness",
		"desc": "Full Antarctic expedition from Lake's Camp through the Elder City into Act II & Miskatonic.",
	},
	"1931-MISKATONIC": {
		"key": "1931-MISKATONIC",
		"label": "1931-MISKATONIC · Arkham Campus Act",
		"desc": "Direct focus on Miskatonic University (Geology Hall, Orne Library, Physics Rafters, Wilmarth Study & Catacombs).",
	},
	"1935-HAUNTER": {
		"key": "1935-HAUNTER",
		"label": "1935-HAUNTER · Blackout Protocol",
		"desc": "Every indoor hall enforces Haunter of the Dark rules—darkness wakes the Three-Lobed Eye; +2 extra flares.",
	},
	"1930-YUGGOTH": {
		"key": "1930-YUGGOTH",
		"label": "1930-YUGGOTH · Whisperer Protocol",
		"desc": "Elevated catwalks are patrolled by voice-mimicking Mi-Go scouts & fake supply crates.",
	},
	"1935-PEASLEE": {
		"key": "1935-PEASLEE",
		"label": "1935-PEASLEE · Polyp Wind Protocol",
		"desc": "Invisible whistling Flying Polyps stalk the ruins—track 5-toed frost prints & use UV/Bulkheads/Charges!",
	},
	"1930-KN-YAN": {
		"key": "1930-KN-YAN",
		"label": "1930-KN-YAN · Endless Strata Descent",
		"desc": "Descend through cyan K'n-yan, crimson reptilian Yoth, and pitch-black tar N'kai strata (*The Mound*).",
	},
}

const DOSSIER_ORDER := [
	"1931-ARKHAM",
	"1931-MISKATONIC",
	"1935-HAUNTER",
	"1930-YUGGOTH",
	"1935-PEASLEE",
	"1930-KN-YAN",
]

# Alternate 3-Ring Star-Lock Triads for Branching Act II Routes
const TRIAD_U29_TRENCH := ["WAVE", "EYE", "SPIRE"]
const TRIAD_LENG_PLATEAU := ["STAR", "SPIRE", "WING"]


static func build_seeded_radio_freqs(rng: RandomNumberGenerator) -> Dictionary:
	# 10 non-overlapping shortwave bands across 88.0 - 108.0 kHz (min gap >= 0.8 kHz; lock <= 0.35 kHz)
	return {
		"armitage": snappedf(88.6 + rng.randf() * 0.4, 0.2),    # ~88.8 kHz (Dunwich Horror, 1928)
		"wilmarth": snappedf(91.6 + rng.randf() * 0.4, 0.2),    # ~91.8 kHz (Whisperer in Darkness, 1930)
		"ship": snappedf(93.2 + rng.randf() * 1.0, 0.2),        # ~93.2-94.2 kHz (Arkham Ship)
		"devils_reef": snappedf(95.2 + rng.randf() * 0.4, 0.2), # ~95.4 kHz (Shadow Over Innsmouth, 1931)
		"lake": snappedf(97.4 + rng.randf() * 2.0, 0.2),        # ~97.4-99.4 kHz (Lake's Relay)
		"vigilant": snappedf(101.0 + rng.randf() * 0.4, 0.2),   # ~101.2 kHz (Call of Cthulhu, 1926)
		"abyss": snappedf(103.2 + rng.randf() * 1.4, 0.2),      # ~103.2-104.6 kHz (Subterranean Tekeli-li)
		"u29": snappedf(105.8 + rng.randf() * 0.4, 0.2),        # ~106.0 kHz (The Temple U-29, 1917)
		"aurora": 107.0,                                        # 107.0 kHz (Nyarlathotep Condenser Static, 1920)
		"yith_1935": 107.8,                                     # 107.8 kHz (Shadow Out of Time 1935 Drift)
	}


static func translate_alien_utterance(kind: String, shoggoth_state: String) -> String:
	if kind == "elder":
		return "[CYLINDER TRANSLATION]: \"We were scientists, not monsters... step back from our thawed kin or sound the five-fold harmony.\""
	match shoggoth_state:
		"HUNT", "LUNGE":
			return "[CYLINDER TRANSLATION]: \"TEKELI-LI! IMITATING THE OLD MASTERS' VOICE — SURGING TOWARD WARM FLESH!\""
		"WINDUP":
			return "[CYLINDER TRANSLATION]: \"PROTOPLASM COILING TO STRIKE — VAULT UPWARD OR BLIND WITH FIRE!\""
		"INVESTIGATE":
			return "[CYLINDER TRANSLATION]: \"VIBRATION DETECTED IN THE MASONRY — CONVERGING ON ECHO SOURCE...\""
		_:
			return "[CYLINDER TRANSLATION]: \"HAULING BLOCKS... FIVE NOTES... NO MORE MASTERS BELOW THE ICE...\""
