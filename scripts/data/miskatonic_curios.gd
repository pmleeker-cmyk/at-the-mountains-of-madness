class_name MiskatonicCurios
extends RefCounted
## Persistent Special Collections relics curated in Miskatonic University's
## Geology Hall cabinet (saved in user://archive.json, equipped in settings.cfg).

const ORDER: Array[String] = [
	"none",
	"pickman_camera",
	"armitage_seal",
	"pabodie_drill",
	"munoz_flask",
	"innsmouth_tiara",
	"ibn_ghazi_phial",
	"eibon_seal",
	"black_stone_shard",
]

const CATALOG := {
	"none": {
		"name": "Standard Miskatonic Field Kit",
		"short": "Standard Kit",
		"desc": "Regulation 1931 polar gear with no museum relic equipped.",
		"unlock_hint": "Always available.",
	},
	"pickman_camera": {
		"name": "Pickman's Bellows Case",
		"short": "Pickman Case",
		"desc": "+2 Flashbulbs [V] at the start of every expedition and Arkham run.",
		"unlock_hint": "Expose at least 2 archival Flash Camera plates.",
	},
	"armitage_seal": {
		"name": "Armitage's Necronomicon Ward",
		"short": "Armitage Ward",
		"desc": "+1 Thermite Flare and +15% starting Insight.",
		"unlock_hint": "Complete Chapter IV (Guardians of Miskatonic) or solve 2 apparatus puzzles.",
	},
	"pabodie_drill": {
		"name": "Pabodie's Core-Drill Kit",
		"short": "Pabodie Kit",
		"desc": "+1 Blasting Charge [C] and tempered steel Ice Pick edge.",
		"unlock_hint": "Survive any Antarctic expedition ending.",
	},
	"munoz_flask": {
		"name": "Dr. Muñoz's Cold-Air Flask",
		"short": "Muñoz Flask",
		"desc": "+1 Kerosene Flask [Q] and 15% slower core heat loss.",
		"unlock_hint": "Finish a run with <=25% Heat remaining or complete Chapter IV.",
	},
	"innsmouth_tiara": {
		"name": "Marsh Gold Tiara Fragment",
		"short": "Innsmouth Tiara",
		"desc": "20% quieter acoustic Echo and +12% starting Insight.",
		"unlock_hint": "Complete Chapter V (Escape from Devil's Reef).",
	},
	"ibn_ghazi_phial": {
		"name": "Armitage's Ibn-Ghazi Phial",
		"short": "Ibn-Ghazi Phial",
		"desc": "Start with at least 2 Thermite/Salt Flares and 4 Magnesium Flashbulbs.",
		"unlock_hint": "Complete Chapter VI (Banished from Sentinel Hill).",
	},
	"eibon_seal": {
		"name": "Eibon's Hyperborean Seal (C. A. Smith)",
		"short": "Eibon Seal",
		"desc": "25% slower core heat loss, +1 Flask [Q], and +10% starting Insight.",
		"unlock_hint": "Complete Chapter VII (The Glacial Threshold of Commoriom).",
	},
	"black_stone_shard": {
		"name": "Shard of the Black Stone (R. E. Howard)",
		"short": "Black Stone Shard",
		"desc": "+25% Ice-Pick breach damage, +1 Blasting Charge [C], and tempered pick edge.",
		"unlock_hint": "Complete Chapter VIII (The Black Stone of Stregoicavar).",
	},
}

const ATLAS_CAMPAIGNS: Array = [
	{"name": "Ch. I · At the Mountains of Madness", "endings": ["escape", "sea_true", "insight"]},
	{"name": "Ch. II · The Subterranean Sea", "endings": ["sea_true", "insight"]},
	{"name": "Ch. III · Beyond the Mountains (Violet Rim)", "endings": ["insight"]},
	{"name": "Ch. IV · Miskatonic Blackout (Arkham)", "endings": ["miskatonic_guardian"]},
	{"name": "Ch. V · The Shadow Over Innsmouth", "endings": ["innsmouth_escape"]},
	{"name": "Ch. VI · The Dunwich Horror", "endings": ["dunwich_banished"]},
	{"name": "Ch. VII · Glacial Threshold of Commoriom (C. A. Smith)", "endings": ["hyperborea_threshold"]},
	{"name": "Ch. VIII · The Black Stone of Stregoicavar (R. E. Howard)", "endings": ["black_stone_shattered"]},
]


static func get_synergy(primary: String, secondary: String) -> Dictionary:
	if primary == "none" or secondary == "none" or primary == secondary:
		return {}
	var pair := [primary, secondary]
	pair.sort()
	var key := String(pair[0]) + "+" + String(pair[1])
	match key:
		"black_stone_shard+eibon_seal":
			return {"id": "triumvirate_relics", "name": "WEIRD TALES TRIUMVIRATE SYNERGY", "desc": "+10 Insight & +1 Thermite Flare", "insight": 10.0, "thermite_flares": 1}
		"ibn_ghazi_phial+innsmouth_tiara":
			return {"id": "essex_valley", "name": "NEW ENGLAND COAST & VALLEY SYNERGY", "desc": "+1 Kerosene Flask & +2 Flashbulbs", "flasks": 1, "flashbulbs": 2}
		"armitage_seal+pabodie_drill":
			return {"id": "miskatonic_faculty", "name": "MISKATONIC EXPEDITION SYNERGY", "desc": "+1 Blasting Charge & +10% Battery", "charges": 1, "battery": 10.0}
	return {}


static func format_expedition_atlas(arch: Dictionary) -> String:
	var endings: Array = arch.get("endings", [])
	var curios: Array = arch.get("curios", [])
	var cleared_n := 0
	var lines: Array[String] = []
	for camp in ATLAS_CAMPAIGNS:
		var done := false
		for eid in (camp["endings"] as Array):
			if endings.has(eid):
				done = true
				break
		if done:
			cleared_n += 1
		lines.append(("✓  [CLEARED]     " if done else "·  [UNEXPLORED]  ") + String(camp["name"]))
	var medals_dict: Dictionary = arch.get("medals", {}) if arch.get("medals") is Dictionary else {}
	var medal_n := 0
	for mk in medals_dict.keys():
		if medals_dict[mk] is Array:
			medal_n += (medals_dict[mk] as Array).size()
	var header := "MISKATONIC EXPEDITION ATLAS · %d / %d CAMPAIGNS CLEARED · %d / %d CURIOS · %d MEDALS" % [cleared_n, ATLAS_CAMPAIGNS.size(), curios.size(), ORDER.size() - 1, medal_n]
	lines.push_front(header)
	return "\n".join(lines)

