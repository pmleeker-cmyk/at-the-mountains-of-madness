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
