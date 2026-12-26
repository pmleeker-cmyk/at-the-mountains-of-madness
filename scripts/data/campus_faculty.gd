class_name CampusFaculty
extends RefCounted
## Reactive October 1931 faculty conversations and date-aware Arkham Advertiser
## headlines for Miskatonic University (Chapter 0).

const COLLEAGUES: Array[String] = ["armitage", "wilmarth", "pabodie"]


static func get_advertiser_headline(campus_day: int) -> Dictionary:
	var day_num := CampusCorrespondence.START_OCT_DAY + maxi(0, campus_day)
	if campus_day <= 0:
		return {
			"date": "OCT %d, 1931" % day_num,
			"headline": "MISKATONIC RELIEF PARTY TO SAIL — Brig ARKHAM chartered for the Ross Sea — No word from Prof. Lake since Tuesday.",
			"sub": "The night watchman at Geology Hall has requested a transfer, citing a noise in the specimen room.",
		}
	if campus_day == 1:
		return {
			"date": "OCT %d, 1931" % day_num,
			"headline": "ROSS ISLAND WIRELESS STILL SILENT — Coast Guard warns of unusually high October spring tides off Devil's Reef.",
			"sub": "Passengers report the Newburyport-Innsmouth motor coach running after dark despite the rail spur closure.",
		}
	return {
		"date": "OCT %d, 1931" % day_num,
		"headline": "HIGH TIDE & GALE WARNING ALONG ESSEX COAST — Strange lightning reported over Sentinel Hill near Dunwich.",
		"sub": "Capt. J. B. Douglas advises Miskatonic faculty to finalize boarding manifests before the autumn equinoctial storm breaks.",
	}


static func get_dialogue(colleague_id: String, campus_day: int, letters_received: Dictionary, tri: Dictionary, innsmouth: Dictionary, cleared_endings: Array = []) -> Dictionary:
	var date_str := "Oct %d, 1931" % (CampusCorrespondence.START_OCT_DAY + maxi(0, campus_day))
	match colleague_id:
		"armitage":
			var lines: Array[String] = [
				"Dr. Henry Armitage lowers his spectacles over the green-shaded reading lamp (%s)." % date_str,
				"\"William, I do not like the silence from Lake's camp. If you must sail south—or north to Dunwich—keep your magnesium flashbulbs dry and never read the Pnakotic margins aloud.\"",
			]
			if bool(letters_received.get("armitage_reagent", false)):
				lines.append("\"I see my Ibn-Ghazi reagent memorandum reached your desk. Dust the air whenever the wind whistles without a source; invisible things hate mineral salt.\"")
			if bool(tri.get("complete", false)):
				lines.append("\"And those Weird Tales tear-sheets you brought from the Lounge... Providence, Auburn, and Cross Plains all citing Wormius, Eibon, and von Junzt. Either coincidence is dead, or someone has been dreaming too clearly.\"")
			if cleared_endings.has("dunwich_banished") or cleared_endings.has("dunwich_legacy"):
				lines.append("\"Word reached Orne Library of what you accomplished on Sentinel Hill. Dunwich sleeps easier tonight because you stood your ground at the altar.\"")
			return {
				"name": "DR. HENRY ARMITAGE · ORNE LIBRARY",
				"tag": "Librarian's Counsel · +5 Insight",
				"body": "\n\n".join(lines),
				"note_title": "ARMITAGE'S COUNSEL · ORNE LIBRARY",
			}
		"wilmarth":
			var lines: Array[String] = [
				"Prof. Albert N. Wilmarth taps a cold briar pipe beside the Faculty Lounge Chesterfield (%s)." % date_str,
				"\"If you hear a colleague's voice calling from an upper gallery in the dark, Dyer—do not answer it. In Vermont I learned how well those winged things mimic human timber.\"",
			]
			if bool(letters_received.get("wilmarth_cylinder", false)):
				lines.append("\"My annotated wax-cylinder transcript is in your folio now. Keep a flare ready when the buzzing starts.\"")
			if int(innsmouth.get("found", 0)) >= 1:
				lines.append("\"So you've been pulling the Innsmouth harbor cards too? Stay off the ground streets when the October spring tide rolls in—and bolt your hotel door if you ever stay at Gilman House.\"")
			if int(tri.get("count", 0)) >= 1:
				lines.append("\"Funny thing about those pulp stories on the table—the fellow in Auburn writes of Hyperborea and Eibon as though he'd read Armitage's locked cage.\"")
			if cleared_endings.has("innsmouth_escape") or cleared_endings.has("innsmouth_bargain"):
				lines.append("\"You actually made it back from Devil's Reef? I'll never look at Newburyport's harbor charts the same way again.\"")
			return {
				"name": "PROF. ALBERT N. WILMARTH · FOLKLORE",
				"tag": "Colleague's Counsel · +5 Insight",
				"body": "\n\n".join(lines),
				"note_title": "WILMARTH'S WARNING · FACULTY LOUNGE",
			}
		"pabodie":
			var lines: Array[String] = [
				"Prof. Frank H. Pabodie unrolls a coffee-ringed blueprint near the Faculty Lounge hearth (%s)." % date_str,
				"\"I packed extra blasting caps and a fresh dry-cell for your lamp, Dyer. Remember: a burning flare softens glacier ice and floor mold alike—one pick swing will shatter it cleanly.\"",
			]
			if bool(letters_received.get("pabodie_schematics", false)):
				lines.append("\"With my bulkhead schematics in your pack, you'll know which seams give under a charge—and remember a blast also pulls stalkers away from your path.\"")
			if campus_day >= 1:
				lines.append("\"Douglas says the Arkham's boilers are banked. Take another day if you're waiting on Essex County post, but don't linger past the gale.\"")
			if cleared_endings.has("black_stone_shattered") or cleared_endings.has("hyperborea_threshold"):
				lines.append("\"Hyperborean ice-vaults and Hungarian monolith seams—you're testing my engineering tables on geology that predates the continents, William!\"")
			return {
				"name": "PROF. FRANK H. PABODIE · ENGINEERING",
				"tag": "Engineering Counsel · +10% Battery",
				"body": "\n\n".join(lines),
				"note_title": "PABODIE'S BRIEFING · FACULTY LOUNGE",
			}
	return {}


static func get_calendar_event(campus_day: int, campus_period: int) -> Dictionary:
	if campus_day == 1 and campus_period >= 1:
		return {
			"id": "event_dean_cable",
			"title": "OCT 13 · DEAN'S ROSS ISLAND CABLE",
			"tag": "Campus Event",
			"body": "A university messenger slips a yellow cablegram under your study door: the Dean has cleared emergency funding for your relief kit, and Capt. Douglas reports clear skies past Cape Horn.",
			"toast": "CAMPUS EVENT (OCT 13): Dean's Ross Island cablegram delivered to your Study!",
		}
	if campus_day == 2 and campus_period >= 2:
		return {
			"id": "event_orne_flicker",
			"title": "OCT 14 · ORNE LIBRARY LAMP FLICKER",
			"tag": "Campus Event",
			"body": "As rain lashes the North Wing at dusk, every green-shaded lamp in Orne Memorial Library dims for three seconds while the Ross Island specimen crate beside your door hums at 38 Hz.",
			"toast": "CAMPUS EVENT (OCT 14): North Wing lamps flicker as the specimen crate hums!",
		}
	if campus_day >= 3:
		return {
			"id": "event_final_sail",
			"title": "OCT 15 · FINAL SAILING ADVISORY",
			"tag": "Campus Event",
			"body": "Pier 4's harbor bell tolls through the autumn fog. The brig Arkham, the Newburyport coastal coach, and the Dunwich valley road all stand open whenever you choose to step through your study door.",
			"toast": "CAMPUS EVENT (OCT 15): Final sailing advisory posted for Pier 4!",
		}
	return {}

