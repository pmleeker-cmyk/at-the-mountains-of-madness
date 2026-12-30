class_name RpgDice
extends RefCounted
## Exact 2d6 + skill check odds and dice roller for the Detective RPG.


## Exact number of passing outcomes out of all 36 (d1, d2) pairs in 1..6 x 1..6.
static func passing_outcomes(skill_rank: int, difficulty: int) -> int:
	var hits := 0
	for d1 in range(1, 7):
		for d2 in range(1, 7):
			if d1 + d2 + skill_rank >= difficulty:
				hits += 1
	return hits


## Exact pass chance rounded to the nearest integer percent (0..100).
static func pass_chance_percent(skill_rank: int, difficulty: int) -> int:
	return roundi(float(passing_outcomes(skill_rank, difficulty)) * 100.0 / 36.0)


## Formats the upfront odds readout shown before the player commits,
## e.g. "Fieldcraft 3 against 8: 83% chance".
static func format_odds_label(skill_key: String, skill_rank: int, difficulty: int) -> String:
	var pct := pass_chance_percent(skill_rank, difficulty)
	return "%s %d against %d: %d%% chance" % [
		RpgContentLoader.skill_display_name(skill_key),
		skill_rank,
		difficulty,
		pct,
	]


## Rolls 2d6 + skill_rank against difficulty. Uses rng when supplied for repeatable runs.
static func roll_check(skill_key: String, skill_rank: int, difficulty: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var d1: int = rng.randi_range(1, 6) if rng != null else randi_range(1, 6)
	var d2: int = rng.randi_range(1, 6) if rng != null else randi_range(1, 6)
	var total := d1 + d2 + skill_rank
	return {
		"skill": skill_key,
		"skill_name": RpgContentLoader.skill_display_name(skill_key),
		"skill_rank": skill_rank,
		"difficulty": difficulty,
		"d1": d1,
		"d2": d2,
		"sum": total,
		"passed": total >= difficulty,
	}
