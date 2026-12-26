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
