class_name Interactions
extends RefCounted
## Everything the Interact key does: stove, workbenches, crates, murals, the
## specimen, the gate and its star lock, beacons, pylons and levers.
##
## One of the gameplay parts owned by MainGame (scripts/world/main_game.gd).

var game: MainGame

var actors: Actors3D:
	get:
		return game.actors

var hud: HudUI:
	get:
		return game.hud

var modals: ModalsUI:
	get:
		return game.modals

var world_builder: WorldBuilder3D:
	get:
		return game.world_builder


func _init(main_game: MainGame) -> void:
	game = main_game


func _update_field_observations() -> void:
	if GameState.callout_cd > 0.0 or GameState.hidden_full:
		return
	for h in GameState.hotspots:
		var kind: String = h.get("kind", "")
		if kind in ["flask", "charge", "crate", "bulkhead_lever"] and not GameState.crates_looted.has(h["id"]) and not GameState.spotted_caches.has(h["id"]):
			var d := absf(float(h["x"]) - GameState.player_x)
			if d < 7.8 and d > 2.4:
				GameState.spotted_caches[h["id"]] = true
				GameState.callout_cd = 8.0
				var msg := "A brass counterweight lever ahead—could drop that bulkhead behind me." if kind == "bulkhead_lever" else ("Blasting charge resting by the masonry." if kind == "charge" else ("Kerosene flask left along the wall." if kind == "flask" else "Abandoned Miskatonic crate ahead."))
				GameState.field_thought.emit(msg, 2.8)
				break


func _on_workbench_craft(recipe: String, title: String, is_stove: bool) -> void:
	game.tools.craft_workbench_item(recipe)
	_open_workbench_modal(title, is_stove)


func _on_claim_companion_supply(title: String, is_stove: bool) -> void:
	var res := GameState.claim_companion_field_supply()
	if bool(res.get("ok", false)):
		AudioEngine.play_sfx("pickup")
		GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.4, "COMPANION FIELD SATCHEL CLAIMED!", Color(0.61, 0.90, 0.93))
	hud.refresh()
	_open_workbench_modal(title, is_stove)


func _open_workbench_modal(title: String, is_stove: bool) -> void:
	var pick_status := "TEMPERED (2x breach & wider mantle)" if GameState.pick_tempered else ("Ready to temper" if GameState.has_pickaxe else "Not yet recovered")
	var intro := "Warm kerosene heat restores core temperature and tops up your headlamp battery. Checkpoint saved.\n\n" if is_stove else "A 1931 Miskatonic field vice, brass blowtorch, and reagent tin allow on-site expedition tinkering.\n\n"
	var inv := "Stock: %d Flares · %d Thermite · %d Flasks · %d Charges · %d/%d Flashbulbs · %d%% Battery\nIce Pick: %s" % [
		GameState.flares,
		GameState.thermite_flares,
		GameState.flasks,
		GameState.charges,
		GameState.flashbulbs,
		GameState.max_flashbulbs(),
		roundi(GameState.battery),
		pick_status,
	]
	var choices: Array = []
	if GameState.equipped_companion != "none" and not GameState.dialogue_checks_done.has("companion_field_supply"):
		var cname := String(GameState.ScholarRPGScript.COMPANIONS.get(GameState.equipped_companion, {}).get("short", "Companion"))
		choices.append({
			"label": "Claim %s's Field Supply (once per run)" % cname,
			"action": _on_claim_companion_supply.bind(title, is_stove),
		})
	if GameState.flares >= 1 and GameState.flasks >= 1 and GameState.thermite_flares < 4:
		choices.append({
			"label": "Bind Cyan-White Thermite Flare (1 Flare + 1 Flask -> +1 Long-Burn Warming Flare)",
			"action": _on_workbench_craft.bind("thermite", title, is_stove),
		})
	if GameState.battery >= 20.0 and GameState.flashbulbs < GameState.max_flashbulbs():
		choices.append({
			"label": "Charge Magnesium Flashbulbs (-15% Battery -> +2 Camera Flashbulbs [V])",
			"action": _on_workbench_craft.bind("flashbulbs", title, is_stove),
		})
	if GameState.flares >= 1 and GameState.flasks >= 1:
		choices.append({
			"label": "Rig Improvised Blasting Charge (1 Flare + 1 Flask -> +1 Charge [C])",
			"action": _on_workbench_craft.bind("charge", title, is_stove),
		})
	if GameState.has_pickaxe and not GameState.pick_tempered and GameState.flasks >= 1:
		choices.append({
			"label": "Temper & Sharpen Ice Pick (1 Flask -> 2x Ice Breach & Wider Mantle Reach)",
			"action": _on_workbench_craft.bind("temper_pick", title, is_stove),
		})
	choices.append({"label": "Step Away from Workbench", "subtle": true, "action": modals.dialog.close_log})
	var tag := "Heat 100% · Battery +40% · Saved" if is_stove else "1931 Field Tinkering"
	modals.dialog.open_log(title, intro + inv, tag, choices)


func scatter_dunwich_powder_at_player() -> void:
	var d_res := game.dunwich.dust_with_ibn_ghazi(GameState.player_x)
	GameState.ch6_horror_visible = game.dunwich.is_entity_visible()
	GameState.ch6_horror_x = game.dunwich.entity_x
	AudioEngine.play_sfx("ibn_ghazi_shimmer")
	if bool(d_res.get("dusted", false)):
		GameState.record_bestiary_encounter("dunwich_horror")
		GameState.float_text_requested.emit(game.dunwich.entity_x, 2.5, "IBN-GHAZI DUSTED! HORROR REVEALED!", Color(0.76, 0.95, 1.0))
		GameState.toast_requested.emit("The Dunwich Horror stands revealed in glowing mineral dust — rush to Sentinel Hill Altar!", 3.2)
	else:
		var dir_word := "east" if game.dunwich.entity_x > GameState.player_x else "west"
		GameState.toast_requested.emit("Nothing in the dust here — heavy unseen footsteps echo to the %s." % dir_word, 2.6)


func interact(h: Dictionary) -> void:
	if h.is_empty() or GameState.is_menu_paused() or GameState.ended:
		return
	GameState.note_tutorial_use()
	var hid: String = h["id"]
	var kind: String = h.get("kind", "")

	match kind:
		"museum_cabinet":
			_open_museum_curio_cabinet()
		"casebook_desk":
			GameState.save_run("History Office Desk")
			AudioEngine.play_sfx("paper")
			GameState.float_text_requested.emit(float(h["x"]), 2.1, "CASEBOOK SAVED", Color(0.86, 0.75, 0.54))
			_open_study_desk()
		"lead_antarctica":
			AudioEngine.play_sfx("paper")
			AudioEngine.play_sfx("radio_tune", -9.0)
			GameState.campus_clues["telegram_read"] = true
			modals.dialog.open_log(
				"PROF. LAKE'S ANTARCTIC TELEGRAM",
				"\"FOUND FOURTEEN BARREL-SHAPED SPECIMENS IN SUB-GLACIAL LIMESTONE — FIVE-POINTED SYMMETRY — SURGICAL DISSECTION IN PROGRESS — WIND RISING — SEND RELIEF PARTY AT ONCE. — LAKE\"\n\nThe wireless fell silent four hours ago. The university's brig S.S. Arkham is steaming at the wharf.",
				"Antarctic Relief Lead · " + GameState.get_campus_date_label(),
				[
					{"label": "Board S.S. Arkham for Ross Island (Begin Antarctica Expedition)", "action": _on_depart_antarctica},
					{"label": "Tune Study Cathedral Shortwave (1931 Broadcasts)", "action": _open_study_shortwave},
					{"label": "Return to Campus", "subtle": true, "action": modals.dialog.close_log},
				]
			)
		"lead_arkham_blackout":
			AudioEngine.play_sfx("brass")
			GameState.campus_clues["crate_inspected"] = true
			modals.dialog.open_log(
				"HUMMING ANTARCTIC CRATE · SPECIAL COLLECTIONS",
				"A banded pine crate from the Ross Island advance shipment vibrates with a low 38 Hz thrum. Frost crystals bloom along its brass hasp even in the warm October air.\n\nUnlatching it now may trip the campus breakers and wake whatever sleeps inside.",
				"Arkham Crisis Lead",
				[
					{"label": "Unlatch the Crate (Trigger Arkham Blackout · Chapter IV)", "danger": true, "action": _on_depart_arkham_blackout},
					{"label": "Leave it Sealed for Now", "subtle": true, "action": modals.dialog.close_log},
				]
			)
		"campus_lore_orne":
			AudioEngine.play_sfx("paper")
			var new_arm := not bool(GameState.campus_preps.get("armitage_folio", false))
			GameState.campus_preps["armitage_folio"] = true
			GameState.campus_preps["wilmarth_notes"] = true
			GameState.add_journal_note(
				"campus_orne_folio",
				"log",
				"ARMITAGE'S FOLIO & WILMARTH'S LETTERS",
				"Study Lectern",
				"Dr. Henry Armitage's penciled Pnakotic notes and Prof. Albert Wilmarth's Vermont letters warn of five-pointed masonry and hidden upper-gallery caches beneath the ice."
			)
			if new_arm:
				GameState.float_text_requested.emit(float(h["x"]), 2.1, "PREP: +12 INSIGHT · CACHES MARKED", Color(0.61, 0.90, 0.93))
			modals.dialog.open_log(
				"STUDY LECTERN · ARMITAGE & WILMARTH",
				"Resting open on your walnut lectern are Dr. Armitage's annotated Pnakotic folio and Prof. Wilmarth's letters from Brattleboro:\n\n\"My dear colleague — the sketches wired from Ross Island match fragments in our locked cage. Watch the upper galleries and listen closely to the shortwave dial.\"\n\n[PREPARATIONS READY: +12 Insight & Upper Caches Marked on departure]",
				"Prep Logged · Field Journal",
				[]
			)
		"campus_lore_wilmarth":
			AudioEngine.play_sfx("paper")
			var new_wil := not bool(GameState.campus_preps.get("wilmarth_notes", false))
			GameState.campus_preps["wilmarth_notes"] = true
			GameState.add_journal_note(
				"campus_wilmarth_letters",
				"log",
				"PROF. WILMARTH'S FOLKLORE LETTERS",
				"Orne Gallery",
				"Prof. Albert Wilmarth's Vermont clippings compare five-voiced buzzing recordings from the hills to the eerie 'Tekeli-li' echoes reported on southern shortwave frequencies."
			)
			if new_wil:
				GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.35)) + 1.8, "PREP: CACHES MARKED", Color(0.61, 0.90, 0.93))
			modals.dialog.open_log(
				"PROF. WILMARTH'S FOLKLORE LETTERS",
				"Stacked on the upper cast-iron gallery are Prof. Wilmarth's letters from Brattleboro:\n\n\"Listen carefully to the shortwave dial when you are out in the field. Not every voice on the airwaves belongs to our expedition.\"\n\n[CAMPUS PREP READY: Upper gallery caches marked on Surveyor Strip]",
				"Prep Logged · Field Journal",
				[]
			)
		"campus_faculty_hearth":
			AudioEngine.play_sfx("flask")
			var new_fac := not bool(GameState.campus_preps.get("faculty_kit", false))
			GameState.campus_preps["faculty_kit"] = true
			GameState.add_journal_note(
				"campus_faculty_briefing",
				"log",
				"HEARTH PACK · DYER & PABODIE",
				"Study Fireplace",
				"Prof. William Dyer and engineer Frank Pabodie left a canvas field pack warming beside your fireplace—an extra kerosene flask and signal flare for the southern voyage."
			)
			if new_fac:
				GameState.float_text_requested.emit(float(h["x"]), 2.1, "PREP: +1 FLASK · +1 FLARE", Color(0.86, 0.75, 0.54))
			modals.dialog.open_log(
				"STUDY FIREPLACE · DYER & PABODIE'S PACK",
				"Warmth radiates from the brick hearth beside the canvas pack Prof. Dyer and Frank Pabodie dropped off this morning:\n\n\"Lake's party knew the ice better than anyone, yet their wireless went dead mid-sentence. Take our spare kerosene flask and flare—you'll need both once the katabatic gale rises.\"\n\n[PREPARATION READY: +1 Kerosene Flask & +1 Flare on departure]",
				"Field Provisions · " + GameState.get_campus_date_label(),
				[
					{"label": "Sit by the Fire & Pass Time (+1 Period)", "action": func(): _pass_campus_time(1)},
					{"label": "Retire Until Next Morning (Wait for Mail)", "action": func(): _pass_campus_time(3 - GameState.campus_period)},
					{"label": "Step Back", "subtle": true, "action": modals.dialog.close_log},
				]
			)
		"campus_noticeboard":
			AudioEngine.play_sfx("paper")
			var new_pin := not bool(GameState.campus_preps.get("gilman_battery", false))
			GameState.campus_preps["gilman_battery"] = true
			GameState.campus_preps["darkroom_flash"] = true
			var nb_rng := GameState.make_rng(GameState.seed_code + "|noticeboard")
			var gazette_leads: Array[Dictionary] = [
				{
					"title": "ARKHAM GAZETTE · DEVIL'S REEF SURVEY",
					"tag": "Innsmouth Lead",
					"body": "Pinned under a brass tack is a folded Gazette clipping: federal hydrographers off Innsmouth logged a low metallic hum along Devil's Reef matching the 95.4 kHz shortwave carrier. Below it sit Walter Gilman's dry-cell battery and two fresh magnesium flashbulbs.",
				},
				{
					"title": "ARKHAM GAZETTE · DUNWICH HILL STORMS",
					"tag": "Dunwich Lead",
					"body": "A faded 1928 clipping from Sentinel Hill rests beside your camera case: 'Should anything unseen stalk the halls, tune the REC-4 dial low and keep magnesium flashbulbs ready.' You pack two fresh flashbulbs and Gilman's spare dry-cell.",
				},
				{
					"title": "ARKHAM GAZETTE · KINGSPORT FOG BELL",
					"tag": "Kingsport Lead",
					"body": "Harbor notices warn of anomalous autumn fog banks rolling up the Miskatonic from Kingsport Head, carrying a faint five-voiced piping seaward. Beneath the pinboard you gather Gilman's dry-cell battery and two fresh magnesium flashbulbs.",
				},
			]
			var lead: Dictionary = gazette_leads[nb_rng.randi_range(0, gazette_leads.size() - 1)]
			var arch := GameState.load_archive()
			var plate_cnt := (arch.get("plates", []) as Array).size()
			GameState.add_journal_note("campus_gazette_lead", "log", String(lead["title"]), String(lead["tag"]), String(lead["body"]))
			if new_pin:
				GameState.float_text_requested.emit(float(h["x"]), 2.1, "PREP: +15% LAMP · +2 FLASHBULBS", Color(0.95, 0.78, 0.44))
			modals.dialog.open_log(
				String(lead["title"]),
				String(lead["body"]) + "\n\nSilver-Gelatin Archive: %d / %d plates exposed.\n[PREPARATIONS READY: +15%% Headlamp Battery & +2 Flashbulbs [V] on departure]" % [plate_cnt, GameState.PLATES_TOTAL],
				String(lead["tag"]) + " · Study Gear & Commissions",
				[
					{"label": "Upgrade Field Gear Tiers (Condenser Lens, Ice Pick, Plates, Coat)", "action": _open_gear_upgrade_menu},
					{"label": "Assign Expedition Field Companion (Armitage / Pabodie / Wilmarth)", "action": _open_companion_menu},
					{"label": "Open Scholar Sheet (Skills, Commissions & Standing)", "action": _open_scholar_sheet},
				]
			)
		"campus_lead_gilman":
			AudioEngine.play_sfx("dial_lock")
			var new_gil := not bool(GameState.campus_preps.get("gilman_battery", false))
			GameState.campus_preps["gilman_battery"] = true
			GameState.add_journal_note(
				"campus_gilman_slate",
				"log",
				"WALTER GILMAN'S CHALKBOARD",
				"Science Annex",
				"Mathematics student Walter Gilman covered the Physics Annex slate in 37°/143° acute-angle equations—and wired a spare dry-cell capacitor to top up your headlamp."
			)
			if new_gil:
				GameState.float_text_requested.emit(float(h["x"]), 2.1, "PREP: +15% HEADLAMP", Color(0.74, 0.46, 0.96))
			modals.dialog.open_log(
				"WALTER GILMAN'S CHALKBOARD & COILS",
				"Acute 37° and 143° chalk lines converge toward the violet corner fold at the end of the hall. Beside the slate sits a fresh brass dry-cell pack labeled 'FOR THE SOUTH POLE RELIEF'.\n\n[CAMPUS PREP READY: +15% Headlamp Battery on departure]",
				"Prep Logged · Science Annex",
				[]
			)
		"campus_darkroom":
			AudioEngine.play_sfx("camera_flash")
			var new_dk := not bool(GameState.campus_preps.get("darkroom_flash", false))
			GameState.campus_preps["darkroom_flash"] = true
			var arch := GameState.load_archive()
			var plate_cnt := (arch.get("plates", []) as Array).size()
			if new_dk:
				GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.35)) + 1.8, "PREP: +2 FLASHBULBS", Color(0.95, 0.78, 0.44))
			modals.dialog.open_log(
				"SILVER-GELATIN DARKROOM LOFT",
				"Under the crimson safelight, %d of %d expedition photographic plates hang drying above the fixing trays. You pack two fresh magnesium flashbulbs into your bellows camera case.\n\n[CAMPUS PREP READY: +2 Magnesium Flashbulbs [V] on departure]" % [plate_cnt, GameState.PLATES_TOTAL],
				"Darkroom Archive · Prep Ready",
				[]
			)
		"campus_door":
			game.travel_campus_room(String(h.get("to", "study")))
		"campus_card_catalog":
			AudioEngine.play_sfx("card_drawer")
			var new_slip := not GameState.has_campus_clue("call_slip")
			GameState.campus_clues["call_slip"] = true
			GameState.add_journal_note(
				"campus_call_slip",
				"log",
				"CALL SLIP · PNAKOTIC FRAGMENTS",
				"Orne Card Catalogue",
				"Drawer 'PA-PT' of the Orne catalogue cross-references 'five-pointed radiates, pre-Cambrian' to a single restricted shelf mark: Pnakotic Fragments, folio, by leave of the Librarian only."
			)
			if new_slip:
				GameState.float_text_requested.emit(float(h["x"]), 2.1, "LEAD: CALL SLIP", Color(0.86, 0.75, 0.54))
			var cat_choices: Array = []
			if not GameState.has_campus_clue("innsmouth_catalog_19"):
				cat_choices.append({"label": "Pull Drawer #19 ('IN-IP' · Innsmouth Harbor Survey)", "action": _on_campus_innsmouth_catalog})
			modals.dialog.open_log(
				"BRASS CARD CATALOGUE",
				"You run a thumb along the brass label-holders and draw out 'PA-PT'. Between typed cards for Palaeontology and Polar Voyages sits one in Dr. Armitage's own hand:\n\n\"Radiates, five-pointed, pre-Cambrian — see PNAKOTIC FRAGMENTS (folio). RESTRICTED. Apply at the Librarian's lectern.\"\n\nYou copy the shelf mark onto a call slip." + ("\n\n[LEAD: take the call slip to Dr. Armitage's lectern]" if not GameState.has_campus_clue("cage_key") else ""),
				"Lead Logged · Caseboard",
				cat_choices
			)
		"campus_armitage_lectern":
			if not GameState.has_campus_clue("call_slip"):
				AudioEngine.play_sfx("latch")
				modals.dialog.open_log(
					"DR. ARMITAGE'S LOCKED LECTERN",
					"A heavy folio lies clasped and chained to the Librarian's lectern beneath a green-shaded lamp. A card in a brass holder reads:\n\n\"Restricted volumes issued against a completed call slip only. — H. Armitage, Librarian\"\n\nThe card catalogue stands by the door to your study.",
					"Locked · Call Slip Needed",
					[{"label": "Speak with Dr. Henry Armitage", "action": _on_consult_faculty.bind("armitage")}]
				)
			else:
				AudioEngine.play_sfx("latch")
				AudioEngine.play_sfx("paper", -6.0)
				var new_key := not GameState.has_campus_clue("cage_key")
				GameState.campus_clues["cage_key"] = true
				GameState.add_journal_note(
					"campus_armitage_key",
					"log",
					"ARMITAGE'S NOTE & CAGE KEY",
					"Librarian's Lectern",
					"Dr. Armitage left the Restricted Stacks key in the lectern drawer against your call slip, with a note: 'Read the folio standing up, and do not read it aloud.'"
				)
				if new_key:
					GameState.float_text_requested.emit(float(h["x"]), 2.1, "LEAD: CAGE KEY", Color(0.86, 0.75, 0.54))
				modals.dialog.open_log(
					"DR. ARMITAGE'S LOCKED LECTERN",
					"You lay the call slip on the slope. In the drawer beneath, where the Librarian leaves such things for colleagues he trusts, is an iron key on a faded ribbon and a note in his small upright hand:\n\n\"Dyer — if this is about Lake's wire, you had better see the folio before you sail. Read it standing up, and do not read it aloud. — H.A.\"" + ("\n\n[LEAD: the Restricted Stacks cage is at the far end of the library]" if not bool(GameState.campus_preps.get("armitage_folio", false)) else ""),
					"Lead Logged · Caseboard",
					[{"label": "Speak with Dr. Henry Armitage", "action": _on_consult_faculty.bind("armitage")}]
				)
		"campus_restricted_cage":
			if not GameState.has_campus_clue("cage_key"):
				AudioEngine.play_sfx("gate_rattle")
				modals.dialog.open_log(
					"RESTRICTED STACKS · LOCKED",
					"The wrought-iron gate does not give. Behind the bars, under a single shaded bulb, you can make out black-letter spines: the Latin Necronomicon of Olaus Wormius, the Pnakotic Fragments, the Book of Eibon.\n\nDr. Armitage keeps the key at his lectern.",
					"Locked · Armitage's Key Needed",
					[]
				)
			else:
				AudioEngine.play_sfx("gate_rattle", -4.0)
				AudioEngine.play_sfx("page_turn")
				var new_arm := not bool(GameState.campus_preps.get("armitage_folio", false))
				GameState.campus_preps["armitage_folio"] = true
				GameState.add_journal_note(
					"campus_orne_folio",
					"log",
					"ARMITAGE'S FOLIO · PNAKOTIC FRAGMENTS",
					"Restricted Stacks",
					"Dr. Henry Armitage's penciled notes in the Pnakotic folio describe star-headed builders, five-pointed masonry and a 'gate of five' that answers to three signs. The Necronomicon beside it he has marked: 'not for this errand.'"
				)
				if new_arm:
					GameState.float_text_requested.emit(float(h["x"]), 2.1, "PREP: +12 INSIGHT", Color(0.61, 0.90, 0.93))
				modals.dialog.open_log(
					"RESTRICTED STACKS · THE PNAKOTIC FOLIO",
					"The key turns with a dry click. You leave the Necronomicon where it lies — Armitage's slip in it says 'not for this errand' — and open the Pnakotic folio to his pencil marks:\n\n\"Star-headed. Five-fold symmetry in body and in building. Their gates answer to three signs, cut where the wall-pictures are oldest.\"\n\nIt is Lake's telegram, written before there were men to send one.\n\n[PREPARATION READY: +12 Insight on departure]",
					"Prep Logged · Field Journal",
					[]
				)
		"campus_peaslee_archive":
			AudioEngine.play_sfx("page_turn")
			var new_pea := not bool(GameState.campus_preps.get("peaslee_glyph", false))
			GameState.campus_preps["peaslee_glyph"] = true
			GameState.add_journal_note(
				"campus_peaslee_archive",
				"log",
				"PEASLEE'S ARCHIVE · THE RUBBINGS",
				"Orne Reading Table",
				"Prof. Nathaniel Peaslee's archive box holds charcoal rubbings of curvilinear glyphs. One sign recurs at the head of every row, and matches the first mark in Lake's wired sketch."
			)
			if new_pea:
				GameState.float_text_requested.emit(float(h["x"]), 2.1, "PREP: FIRST GLYPH KNOWN", Color(0.61, 0.90, 0.93))
			modals.dialog.open_log(
				"READING TABLE · PEASLEE'S ARCHIVE & STUDY TOMES",
				"Under the twin green lamps, Prof. Peaslee's archive box is open beside five curated Miskatonic reference volumes.\n\nOne curved sign heads every row. You lay Lake's wired sketch beside it: the same sign, first of three.\n\n[PREPARATION READY: the first Gate glyph is already known on departure]",
				"Orne Reading Table · " + GameState.get_campus_date_label(),
				[
					{"label": "Study Orne Library Tomes (1 Period · +20 XP & +12 Dept Standing)", "action": _open_library_tome_menu},
				]
			)
		"campus_stacks":
			AudioEngine.play_sfx("page_turn")
			var stack_rng := GameState.make_rng(GameState.seed_code + "|stacks|%d" % int(GameState.campus_clues.get("stacks_browsed", 0)))
			GameState.campus_clues["stacks_browsed"] = int(GameState.campus_clues.get("stacks_browsed", 0)) + 1
			var shelf_finds: Array[String] = [
				"Shackleton's 'South', its margins full of your own undergraduate pencil: 'the cold is the least of it.'",
				"A bound run of the Miskatonic Geological Bulletin. Lake's 1929 paper on Comanchian fossils falls open at a plate of triangular striations.",
				"Poe's 'Narrative of Arthur Gordon Pym', library copy, much thumbed at the last chapter and its white birds.",
				"The Pabodie drill prospectus, with a subscription list of half the faculty and one anonymous Boston donor.",
				"A folio atlas of the Antarctic, the interior left honestly white. Somebody has drawn a mountain range in ink, then tried to scrape it off.",
			]
			modals.dialog.open_log(
				"OPEN STACKS · HISTORY & GEOLOGY",
				"The iron mezzanine ticks overhead as the building settles. You pull a volume at random:\n\n" + shelf_finds[stack_rng.randi_range(0, shelf_finds.size() - 1)],
				"Orne Memorial Library",
				[]
			)
		"campus_dispatches":
			AudioEngine.play_sfx("paper")
			_open_campus_dispatches()
		"campus_lounge_hearth":
			AudioEngine.play_sfx("fire_pop")
			modals.dialog.open_log(
				"FACULTY LOUNGE · STONE HEARTH",
				"You hold your hands to the fire. Above the mantel the university arms catch the light, and along the shelf stand the rowing cup, a carriage clock ten minutes slow, and a photograph of the 1929 Pabodie drill trials on the athletic field.\n\nProf. Wilmarth and Prof. Pabodie linger near the armchairs with coffee.",
				"A Moment's Warmth · " + GameState.get_campus_date_label(),
				[
					{"label": "Converse with Prof. Albert N. Wilmarth (Folklore)", "action": _on_consult_faculty.bind("wilmarth")},
					{"label": "Converse with Prof. Frank H. Pabodie (Engineering)", "action": _on_consult_faculty.bind("pabodie")},
					{"label": "Assign Expedition Field Companion (Armitage / Pabodie / Wilmarth)", "action": _open_companion_menu},
					{"label": "Rest by the Hearth (+1 Period)", "action": func(): _pass_campus_time(1)},
					{"label": "Retire Until Next Morning (Wait for Mail)", "action": func(): _pass_campus_time(3 - GameState.campus_period)},
					{"label": "Step Back", "subtle": true, "action": modals.dialog.close_log},
				]
			)
		"campus_chess_nook":
			AudioEngine.play_sfx("paper")
			GameState.campus_clues["advertiser_read"] = true
			var adv := CampusFaculty.get_advertiser_headline(GameState.campus_day)
			GameState.add_journal_note(
				"campus_advertiser",
				"log",
				"ARKHAM ADVERTISER · " + String(adv["date"]),
				"Faculty Lounge",
				String(adv["headline"]) + " " + String(adv["sub"])
			)
			modals.dialog.open_log(
				"CHESS TABLE · THE ARKHAM ADVERTISER (%s)" % String(adv["date"]),
				"A game stands abandoned mid-attack; white's king is three moves from trouble and nobody has had the heart to finish it. The Advertiser on its stand is folded to today's shipping column:\n\n\"%s\"\n\nLower down, in small type: \"%s\"" % [String(adv["headline"]), String(adv["sub"])],
				"Arkham Advertiser · " + String(adv["date"]),
				[]
			)
		"campus_tea_sideboard":
			AudioEngine.play_sfx("tea_clink")
			GameState.campus_clues["tea_taken"] = true
			modals.dialog.open_log(
				"SIDEBOARD · TEA & COFFEE",
				"The urn is hot and the shortbread is the steward's own. You pour a cup of the strong black tea the department runs on and stand a moment with it, listening to the rain.\n\nThere will be no china where you are going.",
				"Faculty Lounge",
				[]
			)
		"campus_gramophone":
			GameState.campus_gramophone_on = not GameState.campus_gramophone_on
			AudioEngine.play_sfx("latch", -4.0)
			AudioEngine.set_gramophone(GameState.campus_gramophone_on)
			GameState.float_text_requested.emit(float(h["x"]), 2.3, "GRAMOPHONE PLAYING" if GameState.campus_gramophone_on else "GRAMOPHONE STOPPED", Color(0.86, 0.75, 0.54))
			GameState.state_changed.emit()
		"campus_portraits":
			AudioEngine.play_sfx("paper", -8.0)
			GameState.campus_clues["portraits_seen"] = true
			modals.dialog.open_log(
				"FACULTY PORTRAITS",
				"Three gilt frames hang in the lamplight: old Dean Halsey, who stayed through the typhoid year; Dr. Armitage, painted before Dunwich and looking a good deal younger; and Prof. Lake of Biology, presented by the Class of 1926.\n\nThe brass plate under Lake's portrait has been polished more recently than the others.",
				"Faculty Lounge",
				[]
			)
		"campus_gate":
			AudioEngine.play_sfx("brass")
			_open_autumn_casebook("MISKATONIC CAMPUS GATE · DEPARTURE", "Autumn rain sheen covers the cobblestones beyond the wrought-iron arch. Pier 4 and the S.S. Arkham lie just ahead, while Special Collections hums behind you.")
		"campus_wharf_arkham":
			AudioEngine.play_sfx("glacier", -10.0)
			_open_autumn_casebook(
				"PIER 4 · S.S. ARKHAM GANGPLANK",
				"The harbor master's cyan lantern swings in the river fog as deckhands lash wooden supply crates to the foredeck of the S.S. Arkham. Steam hisses from the auxiliary winch—ready to cast off on your word."
			)
		"witch_fold":
			var tx: float = float(h.get("target_x", GameState.player_x))
			var ty: float = float(h.get("target_y", 0.0))
			GameState.player_x = clampf(tx, 1.5, GameState.world_len - 1.5)
			GameState.player_y = ty
			GameState.player_vx = 0.0
			GameState.player_vy = 0.0
			GameState.player_grounded = true
			GameState.active_platform_id = ""
			GameState.sanity = maxf(1.0, GameState.sanity - 2.0)
			AudioEngine.play_sfx("dial_lock")
			actors.spawn_debris(tx, ty + 0.5, Color(0.74, 0.46, 0.96), 6)
			GameState.float_text_requested.emit(tx, ty + 1.4, "37° SPACE FOLD!" if ty > 1.0 else "143° SPACE FOLD!", Color(0.74, 0.46, 0.96))
			hud.refresh()
		"innsmouth_door":
			var did := String(h.get("door_id", "gilman_204"))
			if game.innsmouth.bolt_door(did):
				AudioEngine.play_sfx("latch")
				GameState.bulkheads_sealed += 1
				var hold_txt := "DOOR BOLTED! (6s HOLD)"
				if GameState.passes_skill_check("mechanics", 2):
					game.innsmouth.doors[did]["hold_timer"] = float(game.innsmouth.doors[did].get("hold_timer", 6.0)) + 3.0
					GameState.skill_checks_passed += 1
					GameState.award_research_xp(GameState.ScholarRPGScript.XP_SKILL_CHECK)
					hold_txt = "DOOR BRACED! [MECH 2: 9s HOLD]"
				GameState.float_text_requested.emit(float(h["x"]), 2.2, hold_txt, Color(0.95, 0.78, 0.44))
				GameState.toast_requested.emit("Gilman House door bolted — climb to the upper transom!", 2.8)
			else:
				GameState.toast_requested.emit("The timber bolt is already drawn or splintered.", 2.0)
		"innsmouth_zadok":
			var z_choices: Array = [
				{"label": "Listen to Old Zadok's Warning (+6 Insight)", "action": _on_zadok_listen.bind(float(h["x"]))},
			]
			if not GameState.dialogue_checks_done.has("zadok_composure") and GameState.passes_skill_check("composure", 2):
				z_choices.push_front({"label": "[COMPOSURE 2] Steady Zadok — Chart Reef Smuggler Caches (+25 XP · +15 Folklore Rep)", "action": _on_zadok_composure_check.bind(float(h["x"]))})
			if not GameState.dialogue_checks_done.has("zadok_occult") and GameState.passes_skill_check("occultism", 3):
				z_choices.push_front({"label": "[OCCULTISM 3] Cross-Index Obed Marsh's Oath (+35 XP · +15 Orne Rep · +10 Insight)", "action": _on_zadok_occult_check.bind(float(h["x"]))})
			if GameState.flasks > 0 and not GameState.crates_looted.has("zadok_flask"):
				z_choices.push_front({"label": "Share a Kerosene/Warming Flask (+15 Insight · +1 Thermite Flare · +10 Folklore Rep)", "action": _on_zadok_flask.bind(float(h["x"]))})
			var z_key := "ng_plus_1932" if GameState.return_expedition_ngplus else GameState.scholar_background
			var z_react := String(GameState.ScholarRPGScript.ZADOK_SPEC_LINES.get(z_key, ""))
			var z_body := "Huddled behind the tarred pilings, ninety-six-year-old Zadok Allen grips your sleeve with trembling fingers:\n\n\"%s\"\n\n\"Git out o' Innsmouth afore the high water takes the sea-wall, stranger! They're swimmin' in from Devil's Reef tonight—an' if ye signal the cutter, don't look down into the black swell!\"" % z_react if z_react != "" else "Huddled behind the tarred pilings, ninety-six-year-old Zadok Allen grips your sleeve with trembling fingers:\n\n\"Git out o' Innsmouth afore the high water takes the sea-wall, stranger! They're swimmin' in from Devil's Reef tonight—an' if ye signal the cutter, don't look down into the black swell!\""
			GameState.ch5_zadok_heard = true
			modals.dialog.open_log(
				"OLD ZADOK ALLEN · ESOTERIC ORDER WHARF",
				z_body,
				"Innsmouth Wharf Encounter",
				z_choices
			)
		"innsmouth_extract":
			if not GameState.ch5_zadok_heard:
				GameState.toast_requested.emit("Speak with Old Zadok Allen by the wharf pilings first.", 2.8)
				return
			if not GameState.all_beacons_lit():
				GameState.toast_requested.emit("Light the Harbor Channel Lamp before signaling the cutter.", 2.8)
				return
			if not GameState.ch5_tide_surge_survived:
				GameState.toast_requested.emit("Outlast one spring tide surge on high ground — then the cutter comes.", 3.0)
				return
			AudioEngine.play_sfx("beacon")
			modals.dialog.open_log(
				"DEVIL'S REEF SEA-WALL · THE CHOICE AT HIGH WATER",
				"The Newburyport Coast Guard searchlight sweeps the salt fog offshore, while below the dripping basalt steps a phosphorescent choir rises from the black swell of Y'ha-nthlei.",
				"Chapter V Climax",
				[
					{"label": "Signal the Coast Guard Cutter (Escape from Devil's Reef)", "action": _on_trigger_ch_ending.bind("innsmouth_escape", "ESCAPE FROM DEVIL'S REEF", "Your brass signal lamp cuts through the salt fog over Devil's Reef. The Newburyport Coast Guard launch pulls you aboard as the October spring tide swallows the rotting wharves of Innsmouth — %d%% Insight." % roundi(GameState.insight))},
					{"label": "Descend the Sea-Steps Toward Y'ha-nthlei (The Esoteric Bargain)", "danger": true, "action": _on_trigger_ch_ending.bind("innsmouth_bargain", "THE ESOTERIC BARGAIN", "You lower the brass lamp and step down into the warm green swell beneath Devil's Reef, trading Arkham's autumn rain for the cyclopean spires of Y'ha-nthlei — %d%% Insight." % roundi(GameState.insight))},
				]
			)
		"dunwich_powder":
			if not GameState.crates_looted.has(h["id"]):
				GameState.crates_looted[h["id"]] = true
				GameState.thermite_flares = mini(4, GameState.thermite_flares + 2)
				GameState.flashbulbs = mini(GameState.max_flashbulbs(), GameState.flashbulbs + 2)
				AudioEngine.play_sfx("pickup")
				GameState.float_text_requested.emit(float(h["x"]), 2.2, "+2 IBN-GHAZI SALT FLARES · +2 FLASHBULBS", Color(0.68, 0.95, 1.0))
			else:
				GameState.toast_requested.emit("Armitage's reagent case is empty.", 2.0)
		"dunwich_dust":
			scatter_dunwich_powder_at_player()
		"dunwich_altar":
			var inc := game.dunwich.advance_incantation(GameState.player_x, float(h["x"]), GameState.insight, true)
			if bool(inc.get("ok", false)):
				AudioEngine.play_sfx("beacon")
				var stg := int(inc["stage"])
				GameState.ch6_verses_done = stg
				GameState.ch6_horror_visible = game.dunwich.is_entity_visible()
				GameState.ch6_horror_x = game.dunwich.entity_x
				var altar_txt := "COUNTER-INCANTATION %d / 3!" % stg
				if not GameState.dialogue_checks_done.has("dunwich_altar_occ3") and GameState.passes_skill_check("occultism", 3):
					GameState.dialogue_checks_done["dunwich_altar_occ3"] = true
					GameState.sanity = minf(100.0, GameState.sanity + 12.0)
					GameState.skill_checks_passed += 1
					GameState.award_research_xp(GameState.ScholarRPGScript.XP_SKILL_CHECK, "Sentinel Hill Verse [OCC 3]")
					altar_txt += " [OCC 3: +12 SAN]"
				GameState.float_text_requested.emit(float(h["x"]), 2.5, altar_txt, Color(0.84, 0.68, 1.0))
				if stg < 3:
					GameState.toast_requested.emit("The Horror fled down the hillside — go track and dust it again!", 3.2)
				if bool(inc.get("banished", false)):
					modals.dialog.open_log(
						"SENTINEL HILL ALTAR · THE THIRD VERSE",
						"The dusted silhouette of the Dunwich Horror reels backward in violet lightning as the stone altar cracks open, revealing Wilbur Whateley's scorched grimoire beneath.",
						"Chapter VI Climax",
						[
							{"label": "Complete Armitage's Banishing Verse (Banished from Sentinel Hill)", "action": _on_trigger_ch_ending.bind("dunwich_banished", "BANISHED FROM SENTINEL HILL", "Lightning splits the autumn clouds over Sentinel Hill as Dr. Armitage's third Latin verse unbinds the horror from the hilltop altar. The whippoorwills fall silent across Dunwich Valley — %d%% Insight." % roundi(GameState.insight))},
							{"label": "Seize the Whateley Grimoire Instead (The Whateley Legacy)", "danger": true, "action": _on_trigger_ch_ending.bind("dunwich_legacy", "THE WHATELEY LEGACY", "You snatch the scorched pages from the splintered altar as the hilltop storm collapses inward—carrying forbidden Dunwich formulas back to your locked desk in Arkham — %d%% Insight." % roundi(GameState.insight))},
						]
					)
			elif String(inc.get("reason", "")) == "cooldown":
				GameState.float_text_requested.emit(float(h["x"]), 2.3, "HOLDING VERSE (%.1fs)..." % float(inc.get("remaining", 1.0)), Color(0.84, 0.72, 1.0))
			else:
				GameState.toast_requested.emit("Track down the Horror and dust it with Powder of Ibn-Ghazi first!", 2.8)
		"hyperborea_seal":
			if not GameState.ch7_leaf_read:
				GameState.toast_requested.emit("Read Eibon's Commoriom leaf before approaching the arch.", 2.8)
				return
			if not GameState.all_beacons_lit():
				GameState.toast_requested.emit("Kindle the Hyperborean ward-brazier first.", 2.8)
				return
			if not GameState.ch7_name_learned:
				GameState.toast_requested.emit("Learn the name from the obsidian rubbing first.", 2.8)
				return
			if GameState.ch7_arch_hold_timer < 25.0:
				var left := ceili(25.0 - GameState.ch7_arch_hold_timer)
				if not GameState.ch7_flare_lit_at_arch:
					if GameState.flares <= 0 and GameState.thermite_flares <= 0:
						GameState.toast_requested.emit("Out of flares — draw fresh flares at the ward-brazier or camp stove.", 3.2)
					else:
						GameState.toast_requested.emit("Light a flare [%s] beside Eibon's arch and hold (%ds left)." % [GameState.key_label("flare"), left], 3.0)
				else:
					GameState.toast_requested.emit("Hold beside the lit flare at Eibon's arch — %ds remaining." % left, 2.4)
				return
			AudioEngine.play_sfx("beacon")
			modals.dialog.open_log(
				"MOUNT VOORMITHADRETH · EIBON'S THRESHOLD",
				"Beyond the shimmering Saturnian ice-arch, an ancient warmth breathes up from the obsidian gulf below Commoriom.",
				"Chapter VII Climax · C. A. Smith",
				[
					{"label": "Seal Eibon's Polar Threshold (Threshold of Commoriom)", "action": _on_trigger_ch_ending.bind("hyperborea_threshold", "THRESHOLD OF COMMORIOM", "Invoking Clark Ashton Smith's marginal seal from the Book of Eibon, you close the Saturnian ice-threshold beneath Mount Voormithadreth. Elder Hyperborea sleeps undisturbed — %d%% Insight." % roundi(GameState.insight))},
					{"label": "Commune with the Sleeper Below (Acolyte of Voormithadreth)", "danger": true, "action": _on_trigger_ch_ending.bind("hyperborea_sleeper", "ACOLYTE OF VOORMITHADRETH", "You step across Eibon's threshold into the black warmth of elder Hyperborea, trading 1931 Arkham for the timeless dream beneath Mount Voormithadreth — %d%% Insight." % roundi(GameState.insight))},
				]
			)
		"black_stone_altar":
			if GameState.ch8_stone_strikes < 3:
				var after_midnight := GameState.stregoicavar_midnight_timer <= 0.0
				if not after_midnight and absf(GameState.stregoicavar_shadow_x - GameState.gate_x) <= 4.5:
					GameState.toast_requested.emit("The monolith's shadow shields the seam — wait for it to pass!", 2.4)
					return
				if not GameState.ch8_shadow_passed_since_strike:
					if after_midnight:
						GameState.toast_requested.emit("Steady your pick — striking again in %.1fs." % maxf(0.1, GameState.ch8_post_midnight_cd), 2.0)
					else:
						GameState.toast_requested.emit("Wait for the shadow's next pass before striking again.", 2.4)
					return
				GameState.ch8_stone_strikes += 1
				GameState.ch8_shadow_passed_since_strike = false
				if after_midnight:
					GameState.ch8_post_midnight_cd = 2.2
				AudioEngine.play_sfx("hit" if GameState.ch8_stone_strikes < 3 else "explosion")
				GameState.shake = maxf(GameState.shake, 0.45 if GameState.ch8_stone_strikes < 3 else 0.78)
				GameState.float_text_requested.emit(float(h["x"]), 2.6, "SEAM STRIKE %d / 3!" % GameState.ch8_stone_strikes, Color(1.0, 0.78, 0.36))
				if GameState.ch8_stone_strikes < 3:
					if after_midnight:
						GameState.toast_requested.emit("Strike %d of 3 landed in the midnight dark — strike again as the seam trembles!" % GameState.ch8_stone_strikes, 2.8)
					else:
						GameState.toast_requested.emit("Strike %d of 3 landed — wait for the shadow to sweep past again." % GameState.ch8_stone_strikes, 2.8)
					return
			AudioEngine.play_sfx("explosion")
			var mid_txt := "Midnight has fallen over Stregoicavar" if GameState.stregoicavar_midnight_timer <= 0.0 else "%ds remaining before midnight" % ceili(GameState.stregoicavar_midnight_timer)
			modals.dialog.open_log(
				"THE BLACK STONE OF STREGOICAVAR · MIDNIGHT",
				"The octagonal monolith hums beneath the midsummer stars (%s). Your iron pick rests directly over von Junzt's northern fracture seam." % mid_txt,
				"Chapter VIII Climax · R. E. Howard",
				[
					{"label": "Shatter the Black Stone Seam (Shatterer of the Black Stone)", "action": _on_trigger_ch_ending.bind("black_stone_shattered", "SHATTERER OF THE BLACK STONE", "Guided by Friedrich von Junzt's Unausprechlichen Kulten and Robert E. Howard's Cross Plains notes, you split the octagonal Black Stone of Stregoicavar under the midsummer stars — %d%% Insight." % roundi(GameState.insight))},
					{"label": "Gaze Into the Midnight Monolith (Vision of Stregoicavar)", "danger": true, "action": _on_trigger_ch_ending.bind("black_stone_vision", "VISION OF STREGOICAVAR", "As the midnight bell tolls, you lay down the iron pick and witness the flame-lit elder rites carved into Stregoicavar's memory—returning to Miskatonic with impossible drawings — %d%% Insight." % roundi(GameState.insight))},
				]
			)
		"stove":
			GameState.heat = 100.0
			GameState.battery = minf(100.0, GameState.battery + 40.0)
			if GameState.chapter == 7 and GameState.flares <= 0 and GameState.thermite_flares <= 0:
				GameState.flares = 2
				GameState.toast_requested.emit("You draw 2 spare pitch-flares from the Hyperborean stove.", 2.8)
			game.save_checkpoint(String(h.get("label", "Camp Stove")))
			AudioEngine.play_sfx("flask")
			AudioEngine.play_sfx("kettle_simmer", -5.5)
			GameState.pulse_haptics(0.12, 0.08, 0.08)
			GameState.float_text_requested.emit(GameState.player_x, 2.3, "+HEAT · +BAT · SAVED", Color(0.72, 0.52, 0.24))
			if GameState.callout_cd <= 0.0:
				GameState.callout_cd = 4.0
				GameState.field_thought.emit("Cast-iron belly still radiating heat—brass kettle singing against the polar chill.", 2.6)
			GameState.note_tutorial_warmth_sanity()
			hud.refresh()
			_open_workbench_modal("LAKE'S CAMP · STOVE & WORKBENCH", true)
		"workbench":
			# Each field workbench's blowtorch warms Dyer once; the camp stove is the only unlimited heat.
			if not GameState.crates_looted.has(hid):
				GameState.crates_looted[hid] = true
				GameState.heat = minf(100.0, GameState.heat + 18.0)
				GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "+18 HEAT", Color(0.72, 0.52, 0.24))
			game.save_checkpoint(String(h.get("label", "Field Workbench")))
			AudioEngine.play_sfx("brass")
			hud.refresh()
			_open_workbench_modal(String(h.get("label", "FIELD WORKBENCH")).to_upper(), false)
		"flask":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.flasks += 1
			AudioEngine.play_sfx("flask")
			GameState.float_text_requested.emit(float(h["x"]), 2.0, "+1 KEROSENE FLASK [Q]", Color(0.95, 0.72, 0.36))
			world_builder.refresh_prop_visuals()
			hud.refresh()
		"charge":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.charges += 1
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), 2.0, "+1 BLASTING CHARGE [C]", Color(1.0, 0.54, 0.45))
			world_builder.refresh_prop_visuals()
			hud.refresh()
		"upper_flare":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.flares = mini(5, GameState.flares + 2)
			GameState.insight = minf(100.0, GameState.insight + 6.0)
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.2)) + 1.25, "+2 FLARES · +6 INS", Color(0.95, 0.41, 0.33))
			world_builder.refresh_prop_visuals()
			hud.refresh()
		"upper_charge":
			if GameState.crates_looted.has(hid):
				return
			GameState.crates_looted[hid] = true
			GameState.charges += 1
			GameState.flares = mini(5, GameState.flares + 1)
			GameState.battery = minf(100.0, GameState.battery + 25.0)
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.3)) + 1.25, "+1 CHARGE [C] · +1 FLARE", Color(1.0, 0.60, 0.41))
			world_builder.refresh_prop_visuals()
			hud.refresh()
		"elder_tablet":
			if hid == "hyp_eibon_leaf":
				GameState.ch7_leaf_read = true
			elif hid == "hyp_obsidian_rubbing":
				GameState.ch7_name_learned = true
			var t_title: String = String(h.get("title", "STAR-ETCHED BASALT TABLET"))
			var t_text: String = String(h.get("text", "Incised star-diagrams record elevated five-sided galleries above the shoggoth hauling-pits."))
			if GameState.chapter in [5, 6, 7, 8]:
				var note_idx := clampi(int(float(h.get("x", 0.0)) / maxf(1.0, GameState.world_len) * 3.0), 0, 2)
				var cw_note := GameState.get_catwalk_field_note(GameState.chapter, note_idx)
				if not cw_note.is_empty():
					t_title = String(cw_note["title"]).to_upper()
					t_text = String(cw_note["body"])
			if GameState.crates_looted.has(hid):
				modals.dialog.open_log(t_title, t_text, "Transcribed", [])
				return
			GameState.crates_looted[hid] = true
			GameState.insight = minf(100.0, GameState.insight + 20.0)
			GameState.flares = mini(5, GameState.flares + 1)
			AudioEngine.play_sfx("elder")
			GameState.add_journal_note(hid, "mural", t_title, "+20 Insight", t_text)
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 2.3)) + 1.35, "+20 INSIGHT · +1 FLARE", Color(0.61, 0.90, 0.93))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.dialog.open_log(t_title, "%s\n\n(+20 Insight · +1 Crimson Flare)" % t_text, "Upper Gallery Lore", [])
		"crate":
			if GameState.crates_looted.has(hid):
				modals.dialog.open_log(String(h["label"]), "Already emptied.", "", [])
				return
			GameState.crates_looted[hid] = true
			GameState.flares = mini(5, GameState.flares + 1)
			GameState.battery = minf(100.0, GameState.battery + 30.0)
			var bonus := "+1 FLARE"
			if hid == "crate_ridge":
				GameState.flasks += 1
				bonus = "+1 FLARE · +1 FLASK [Q]"
			elif hid == "crate_anom" or hid == "crate_sea":
				GameState.charges += 1
				bonus = "+1 FLARE · +1 CHARGE [C]"
			if GameState.passes_skill_check("mechanics", 3):
				GameState.flashbulbs = maxi(GameState.flashbulbs, mini(GameState.max_flashbulbs(), GameState.flashbulbs + 1))
				GameState.skill_checks_passed += 1
				GameState.award_research_xp(GameState.ScholarRPGScript.XP_SKILL_CHECK)
				bonus += " · [MECH 3] +1 FLASH"
			AudioEngine.play_sfx("brass")
			GameState.float_text_requested.emit(float(h["x"]), 2.1, bonus, Color(0.95, 0.41, 0.33))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			if hid == "crate_sea":
				modals.dialog.open_log("MISKATONIC DROP KIT", "Waterproof tin sealed against the warm subterranean spray—dry crimson flares and an intact blasting charge.", bonus, [])
			elif GameState.logs_read < GameState.seeded_logs.size():
				var idx := GameState.logs_read
				GameState.logs_read += 1
				var entry: Dictionary = GameState.seeded_logs[idx]
				var deck := String(entry["deck"])
				var note := String(entry["text"])
				var author := deck.capitalize()
				var deck_insight := float(ExpeditionLogs.DECK_INSIGHT.get(deck, 0.0))
				var tag := bonus
				if deck_insight > 0.0:
					GameState.insight = minf(100.0, GameState.insight + deck_insight)
					tag = "%s · +%d INSIGHT" % [bonus, roundi(deck_insight)]
					hud.refresh()
				GameState.add_journal_note("exp_log_%d" % idx, "note", "RECOVERED %s LOG (%d)" % [author.to_upper(), idx + 1], author, note)
				modals.dialog.open_log("RECOVERED EXPEDITION LOG · %s" % author.to_upper(), note, tag, [])
		"sled":
			if GameState.has_pickaxe:
				modals.dialog.open_log("WRECKED SLED", "Splintered ash runners half-buried in hard snow.", "", [])
				return
			GameState.has_pickaxe = true
			GameState.charges += 1
			if GameState.equipped_curio in ["pabodie_drill", "black_stone_shard"] or GameState.secondary_curio in ["pabodie_drill", "black_stone_shard"] or GameState.get_gear_tier("ice_pick_temper") >= 2:
				GameState.pick_tempered = true
			AudioEngine.play_sfx("hit")
			GameState.float_text_requested.emit(float(h["x"]), 2.2, "TEMPERED ICE PICK · +1 CHARGE" if GameState.pick_tempered else "ICE PICK · +1 CHARGE", Color(0.87, 0.89, 0.87))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.dialog.open_log("WRECKED SLED · ICE PICK & DYNAMITE", "Recovered Lake's tempered steel ice pick and a bundled blasting charge.\n\nPress [X] to swing the pick. Jump [W] near elevated ledges to hook and mantle upward. Press [V] to fire your 1931 Flash Camera, or hold [F] / [C] to aim throws.", "Tempered Pick + Mantle + Charge" if GameState.pick_tempered else "Ice Pick + Mantle + Charge", [])
		"specimen":
			if GameState.has_specimen_notes:
				modals.dialog.open_log("ELDER SPECIMEN", "Already cataloged in your Field Journal.", "", [])
				return
			modals.dialog.open_log("THAWED ELDER SPECIMEN", "Six-foot radial organism with five ridged wings. Studying its nerves reveals the gate's locking symmetry.", "", [
				{"label": "Catalog Anatomy (+25 Insight, -8 San)", "danger": true, "action": _on_catalog_specimen.bind(float(h["x"]))},
				{"label": "Leave it covered", "subtle": true, "action": modals.dialog.close_log},
			])
		"mural":
			var m_idx: int = int(h["mural_idx"])
			var romans := ["I", "II", "III"]
			var rom: String = romans[m_idx] if m_idx < 3 else "I"
			var lore: Dictionary = h["lore"]
			var glyph: String = String(h["glyph"])
			if GameState.murals_decoded.has(hid):
				if hid == GameState.shifted_mural_id and not GameState.shifted_mural_redecoded:
					GameState.shifted_mural_redecoded = true
					GameState.insight = minf(100.0, GameState.insight + 10.0)
					if GameState.armitage_ward_timer <= 0.0:
						GameState.sanity = maxf(12.0, GameState.sanity - 5.0)
					GameState.seams_revealed = true
					var shift_note := "Second-hand rubbing taken after the stone moved unwatched. The star-lock glyph (%s) holds firm, yet the border frieze now depicts an extra hairline seam running behind the basalt gallery—caches marked." % glyph
					GameState.add_journal_note("mural_shift_" + hid, "mural", "%s · SECOND RUBBING" % String(h["label"]).to_upper(), "Shifted Relief (Insight 60+)", shift_note)
					AudioEngine.play_sfx("paper", -3.0, 0.92)
					GameState.float_text_requested.emit(float(h["x"]), 2.3, "SHIFTED RELIEF · +10 INS · CACHES MARKED", Color(0.80, 0.64, 1.0))
					world_builder.refresh_prop_visuals()
					hud.refresh()
					modals.dialog.open_log(String(h["label"]) + " · ALTERED RELIEF", "%s\n\n[SECOND-HAND RUBBING · SEAL %s UNCHANGED: %s]" % [shift_note, rom, glyph], "+10 Insight · Hidden Seams Marked", [])
					return
				modals.dialog.open_log(String(h["label"]), "%s\n\n[DECODED · SEAL %s: %s]" % [lore["text"], rom, glyph], "", [])
				return
			if not GameState.has_pickaxe:
				modals.dialog.open_log(String(h["label"]), "Frozen behind thick frost. Recover the Ice Pick from the wrecked sled first.", "", [])
				return
			modals.rubbing.open_mural_rubbing(h, _complete_mural_decode.bind(h))
		"gate":
			if GameState.escape_active:
				return
			var murals_n := GameState.murals_decoded.size()
			if murals_n < 2 and not (GameState.has_specimen_notes and murals_n >= 1):
				modals.dialog.open_log("FIVE-POINTED GATE", "Decode at least 2 murals (or catalog the Elder Specimen + 1 mural) to understand the star lock.", "", [])
				return
			if not GameState.gate_unlocked:
				_open_star_lock_dial()
			else:
				_open_gate_decision()
		"zann_pipe", "gilman_sextant", "yith_scroll", "u29_hydrophone", "geology_assay":
			if GameState.puzzle_locks.has(hid):
				modals.dialog.open_log(String(h.get("label", "SOLVED APPARATUS")).to_upper(), "Already solved and recorded in your Field Journal.", "Completed", [])
				return
			modals.puzzle.open_puzzle(kind, hid, _on_puzzle_solved.bind(kind, h))
		"beacon":
			var b_idx: int = int(h["beacon_idx"])
			if b_idx < 0 or b_idx >= GameState.beacons.size():
				return
			if bool(GameState.beacons[b_idx]["lit"]):
				if GameState.all_beacons_lit() and GameState.chapter in [2, 4]:
					_open_beacon_decision()
				elif GameState.chapter == 7 and GameState.flares <= 0 and GameState.thermite_flares <= 0:
					GameState.flares = mini(5, GameState.flares + 2)
					AudioEngine.play_sfx("pickup")
					GameState.float_text_requested.emit(float(h["x"]), 2.4, "+2 FLARES (WARD-BRAZIER)", Color(0.95, 0.72, 0.36))
					GameState.toast_requested.emit("You draw 2 pitch-flares from the burning Hyperborean ward-brazier.", 3.0)
					hud.refresh()
				return
			GameState.beacons[b_idx]["lit"] = true
			GameState.hit_stop = 0.04
			GameState.insight = minf(100.0, GameState.insight + 15.0)
			GameState.sanity = minf(100.0, GameState.sanity + 10.0)
			if GameState.chapter == 7 and GameState.passes_skill_check("fieldcraft", 2):
				GameState.heat = minf(100.0, GameState.heat + 25.0)
				GameState.battery = minf(100.0, GameState.battery + 15.0)
				GameState.skill_checks_passed += 1
				GameState.award_research_xp(GameState.ScholarRPGScript.XP_SKILL_CHECK, "Hyperborean Brazier [FC 2]")
			elif GameState.chapter == 8 and GameState.passes_skill_check("composure", 3):
				GameState.sanity = minf(100.0, GameState.sanity + 20.0)
				GameState.stregoicavar_midnight_timer += 8.0
				GameState.skill_checks_passed += 1
				GameState.award_research_xp(GameState.ScholarRPGScript.XP_SKILL_CHECK, "Watch-Fire Vigil [COMP 3]")
			GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 3.8)
			AudioEngine.play_sfx("beacon")
			world_builder.refresh_prop_visuals()
			var total_b := maxi(1, GameState.beacons.size())
			var lit_count := 0
			for b in GameState.beacons:
				if b["lit"]:
					lit_count += 1
			var beacon_toast := "BEACON %d/%d LIT" % [lit_count, total_b]
			if GameState.chapter == 5:
				beacon_toast = "HARBOR LAMP LIT (%d/%d)" % [lit_count, total_b]
			elif GameState.chapter == 7:
				beacon_toast = "WARD-BRAZIER LIT (%d/%d)" % [lit_count, total_b]
			elif GameState.chapter == 8:
				beacon_toast = "WATCH-FIRE LIT (%d/%d)" % [lit_count, total_b]
			GameState.float_text_requested.emit(float(h["x"]), 3.0, beacon_toast, Color(0.61, 0.90, 0.93))
			if lit_count >= total_b:
				if GameState.chapter in [2, 4]:
					_open_beacon_decision()
				elif GameState.chapter == 5:
					GameState.field_thought.emit("Channel lamp lit—press east to Devil's Reef sea-wall!", 2.8)
				elif GameState.chapter == 7:
					GameState.field_thought.emit("Hyperborean ward-brazier blazing—continue to the Threshold of Commoriom!", 2.8)
				elif GameState.chapter == 8:
					GameState.field_thought.emit("Watch-Fire kindled—warmth holds back the Carpathian dark as midnight approaches.", 2.8)
			else:
				GameState.shoggoth_flash = 2.6
				AudioEngine.play_tekeli_li("swarm", 0.9, GameState.shoggoth_x - GameState.player_x)
				var rem := total_b - lit_count
				GameState.field_thought.emit("%d beacon%s left—the Shoggoth is surging faster!" % [rem, "" if rem == 1 else "s"], 2.8)
			hud.refresh()
		"pylon":
			var p_idx: int = int(h.get("pylon_idx", -1))
			if p_idx < 0 or p_idx >= GameState.survey_pylons.size() or bool(GameState.survey_pylons[p_idx]["attuned"]):
				return
			GameState.survey_pylons[p_idx]["attuned"] = true
			GameState.hit_stop = 0.04
			GameState.insight = minf(100.0, GameState.insight + 10.0)
			GameState.sanity = minf(100.0, GameState.sanity + 10.0)
			GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 3.6)
			GameState.shoggoth_lash_windup = 0.0
			GameState.shoggoth_lash_active = 0.0
			GameState.mirage_flash = 1.0
			AudioEngine.play_sfx("beacon")
			AudioEngine.play_sfx("mirage_thunder", -6.0)
			world_builder.refresh_prop_visuals()
			var att_count := 0
			for p in GameState.survey_pylons:
				if bool(p["attuned"]):
					att_count += 1
			GameState.float_text_requested.emit(float(h["x"]), float(h.get("y", 0.0)) + 2.8, "ASTRAL PYLON %d/3" % att_count, Color(0.78, 0.56, 1.0))
			if att_count >= 3:
				_on_beacon_ending_insight()
			else:
				GameState.shoggoth_flash = 2.6
				var rem_p := 3 - att_count
				GameState.field_thought.emit("%d Astral Pylon%s remaining along the shattered sky-bridges!" % [rem_p, "" if rem_p == 1 else "s"], 2.8)
			hud.refresh()
		"bulkhead_lever":
			var bh_idx: int = int(h.get("bulkhead_idx", -1))
			if bh_idx < 0 or bh_idx >= GameState.bulkheads.size():
				return
			var bh: Dictionary = GameState.bulkheads[bh_idx]
			if bool(bh["closed"]) or bool(bh["broken"]):
				return
			bh["closed"] = true
			bh["timer"] = 11.0
			bh["hp"] = 3.0
			GameState.bulkheads_sealed += 1
			AudioEngine.play_sfx("lever_clank", -2.5)
			AudioEngine.play_sfx("stone")
			GameState.trigger_hit_stop(0.030)
			GameState.pulse_haptics(0.35, 0.65, 0.16)
			GameState.shake = maxf(GameState.shake, 0.42)
			GameState.emit_echo(float(bh["x"]), 10.0, 6.5)
			actors.spawn_debris(float(bh["x"]), 0.6, Color(0.14, 0.17, 0.20), 8)
			GameState.float_text_requested.emit(float(bh["x"]), 2.6, "BULKHEAD SEALED (11S)", Color(0.95, 0.72, 0.36))
			if GameState.callout_cd <= 0.0:
				GameState.callout_cd = 4.5
				GameState.field_thought.emit("That basalt slab won't hold it forever—keep moving!", 2.6)
			world_builder.refresh_prop_visuals()
			hud.refresh()


func _complete_mural_decode(h: Dictionary) -> void:
	var hid: String = String(h["id"])
	if GameState.murals_decoded.has(hid):
		return
	var m_idx: int = int(h["mural_idx"])
	var romans := ["I", "II", "III"]
	var rom: String = romans[m_idx] if m_idx < 3 else "I"
	var lore: Dictionary = h["lore"]
	var glyph: String = String(h["glyph"])
	GameState.murals_decoded[hid] = true
	GameState.known_glyphs[m_idx] = glyph
	var occ_rank := GameState.get_skill_rank("occultism")
	var occ_ins_mul := GameState.ScholarRPGScript.occultism_insight_mul(occ_rank)
	GameState.insight = minf(100.0, GameState.insight + 28.0 * occ_ins_mul)
	var shock := 10.0 * GameState.ScholarRPGScript.occultism_shock_mul(occ_rank)
	var check_tag := ""
	if GameState.passes_skill_check("occultism", 3):
		shock = 0.0
		GameState.skill_checks_passed += 1
		GameState.award_research_xp(GameState.ScholarRPGScript.XP_MURAL_DECODE + GameState.ScholarRPGScript.XP_SKILL_CHECK, "Mural Decoded [OCC 3]")
		check_tag = " · [OCCULTISM 3: ZERO SHOCK]"
	else:
		GameState.award_research_xp(GameState.ScholarRPGScript.XP_MURAL_DECODE, "Mural Decoded")
	GameState.sanity = maxf(0.0, GameState.sanity - shock)
	AudioEngine.play_sfx("hit")
	GameState.emit_echo(float(h["x"]), 18.0, 8.0)
	GameState.shake = 0.4
	GameState.float_text_requested.emit(float(h["x"]), 2.6, "SEAL %s: %s%s" % [rom, glyph, check_tag], Color(0.61, 0.90, 0.93))
	GameState.add_journal_note(hid, "mural", String(h["label"]), "Seal %s: %s" % [rom, glyph], String(lore["text"]))
	GameState.save_run("Mural %s (%s)" % [rom, glyph])
	world_builder.refresh_prop_visuals()
	hud.refresh()
	modals.dialog.open_log(String(h["label"]), "%s\n\nCarved beneath the relief is Star Seal %s: [ %s ]" % [lore["text"], rom, glyph], "Mural %d/3 · Seal %s: %s · Saved%s" % [GameState.murals_decoded.size(), rom, glyph, check_tag], [])


func _on_catalog_specimen(wx: float) -> void:
	var occ_rank := GameState.get_skill_rank("occultism")
	var ins_gain := 25.0 * GameState.ScholarRPGScript.occultism_insight_mul(occ_rank)
	var shock := 8.0 * GameState.ScholarRPGScript.occultism_shock_mul(occ_rank)
	GameState.has_specimen_notes = true
	GameState.insight = minf(100.0, GameState.insight + ins_gain)
	GameState.sanity = maxf(0.0, GameState.sanity - shock)
	GameState.award_research_xp(GameState.ScholarRPGScript.XP_MURAL_DECODE, "Specimen Cataloged")
	AudioEngine.play_sfx("elder")
	GameState.add_journal_note("specimen_notes", "mural", "ELDER THING ANATOMY", "+%d Insight" % roundi(ins_gain), "Five-fold radial symmetry—tough leathery barrel torso, prismatic cilia, and star-headed sensory stalks. Its nervous geometry mirrors the five-pointed gate.")
	world_builder.refresh_prop_visuals()
	hud.refresh()
	modals.dialog.close_log()
	GameState.float_text_requested.emit(wx, 2.2, "+%d INS · +%d XP" % [roundi(ins_gain), GameState.ScholarRPGScript.XP_MURAL_DECODE], Color(0.87, 0.89, 0.87))


func _open_beacon_decision() -> void:
	# All three beacons/wards lit. If this choice is dismissed with Esc, using any
	# beacon or ward again brings it back.
	if GameState.chapter == 4:
		modals.dialog.open_log("MISKATONIC UNIVERSITY · ALL CAMPUS WARDS ENGAGED", "Orne Memorial Library, the Physics Wing, and the Six-Thousand-Step Catacomb Conduit lock in blazing cyan harmony, driving the surging protoplasm back down the abyssal well beneath Arkham.", "Chapter IV Finale", [
			{"label": "Seal the Six-Thousand-Step Well (Guardians of Miskatonic)", "action": _on_miskatonic_guardian_ending},
		])
		return
	if GameState.insight >= 95.0:
		modals.dialog.open_log("ABYSSAL PIER · ALL BEACONS LIT", "Cyan fire drives the Shoggoth beneath the black tide. With full expedition insight, an ancient western stair rises above the cavern toward the Violet Rim.", "Chapter III Unlocked", [
			{"label": "Hold the Beacons & Stand Watch (Light on the Abyss)", "action": _on_beacon_ending_watch},
			{"label": "Ascend the Western Stair to the Violet Rim (Chapter III)", "danger": true, "action": _on_ascend_violet_rim},
		])
	else:
		var need := maxi(1, ceili(95.0 - GameState.insight))
		modals.dialog.open_log(
			"ABYSSAL PIER · ALL BEACONS LIT",
			"Cyan fire drives the Shoggoth beneath the black tide. You can hold the beacons now to end the watch, or keep exploring the Sunless Sea—at 95%% Insight (currently %d%%, %d%% more needed) an ancient western stair rises toward Chapter III: The Violet Rim." % [roundi(GameState.insight), need],
			"Insight %d%% / 95%% for Chapter III" % roundi(GameState.insight),
			[
				{"label": "Hold the Beacons & Stand Watch (Light on the Abyss)", "action": _on_beacon_ending_watch},
				{"label": "Keep Exploring for 95% Insight (Unlock Chapter III)", "subtle": true, "action": modals.dialog.close_log},
			]
		)


func _open_autumn_casebook(title: String, body: String) -> void:
	var full_body := body + "\n\n" + GameState.get_campus_prep_summary()
	var inns := GameState.get_innsmouth_dossier_status()
	var inns_lbl := "Board Newburyport–Innsmouth Motor Coach (Ch. V · DOSSIER VERIFIED)" if bool(inns["unlocked"]) else "Board Newburyport–Innsmouth Motor Coach (Ch. V · Coastal Lead)"
	modals.dialog.open_log(
		title,
		full_body,
		"Autumn Term · " + GameState.get_campus_date_label(),
		[
			{"label": "Board S.S. Arkham — Antarctic Relief Expedition (Ch. I)", "action": _on_depart_antarctica},
			{"label": "Investigate the Humming Crate — Arkham Blackout (Ch. IV)", "danger": true, "action": _on_depart_arkham_blackout},
			{"label": inns_lbl, "action": _on_depart_innsmouth},
			{"label": "Drive North to Dunwich Valley — Sentinel Hill (Ch. VI)", "action": _on_depart_dunwich},
			{"label": "Glacial Threshold of Commoriom — Book of Eibon (Ch. VII · C. A. Smith)", "action": _on_depart_hyperborea},
			{"label": "The Black Stone of Stregoicavar — Nameless Cults (Ch. VIII · R. E. Howard)", "action": _on_depart_stregoicavar},
			{"label": "Keep Exploring Miskatonic Campus", "subtle": true, "action": modals.dialog.close_log},
		]
	)


func _on_depart_innsmouth() -> void:
	modals.dialog.close_log()
	game.launch_innsmouth_expedition()


func _on_depart_dunwich() -> void:
	modals.dialog.close_log()
	game.launch_dunwich_expedition()


func _on_depart_hyperborea() -> void:
	modals.dialog.close_log()
	game.launch_hyperborea_expedition()


func _on_depart_stregoicavar() -> void:
	modals.dialog.close_log()
	game.launch_stregoicavar_expedition()


func _on_zadok_listen(wx: float) -> void:
	modals.dialog.close_log()
	if not GameState.crates_looted.has("zadok_heard"):
		GameState.crates_looted["zadok_heard"] = true
		GameState.insight = minf(100.0, GameState.insight + 6.0)
		GameState.add_journal_note("zadok_allen", "log", "OLD ZADOK ALLEN · MARSH WHARF", "Innsmouth", "Zadok whispered of Obed Marsh's pact off Devil's Reef and the sunken city of Y'ha-nthlei beneath the black tide.")
		GameState.float_text_requested.emit(wx, 2.2, "+6 INSIGHT · ZADOK'S TALE", Color(0.61, 0.90, 0.93))


func _on_zadok_flask(wx: float) -> void:
	modals.dialog.close_log()
	GameState.crates_looted["zadok_flask"] = true
	GameState.flasks = maxi(0, GameState.flasks - 1)
	GameState.thermite_flares = mini(4, GameState.thermite_flares + 1)
	GameState.insight = minf(100.0, GameState.insight + 15.0)
	GameState.add_dept_reputation("folklore_dept", 10)
	GameState.add_journal_note("zadok_allen_chart", "log", "ZADOK'S RUM-STAINED REEF CHART", "+15 Insight", "Grateful for the warmth, Zadok pressed a waterproof signal flare and a hand-drawn chart of the Devil's Reef sea-wall into your coat.")
	GameState.float_text_requested.emit(wx, 2.2, "+15 INSIGHT · +1 THERMITE FLARE", Color(0.95, 0.78, 0.44))
	hud.refresh()


func _on_zadok_composure_check(wx: float) -> void:
	modals.dialog.close_log()
	if GameState.dialogue_checks_done.has("zadok_composure"):
		return
	GameState.dialogue_checks_done["zadok_composure"] = true
	GameState.skill_checks_passed += 1
	GameState.upper_caches_marked = true
	GameState.award_research_xp(25, "Zadok Reef Testimony [COMPOSURE 2]")
	GameState.add_dept_reputation("folklore_dept", 15)
	GameState.add_journal_note("zadok_smuggler_routes", "log", "ZADOK'S REEF SMUGGLER NOTES", "Composure 2", "Keeping a calm voice, you coaxed the locations of the elevated Marsh Wharf catwalk caches from Old Zadok Allen.")
	GameState.float_text_requested.emit(wx, 2.2, "[COMPOSURE 2] CACHES MARKED · +25 XP", Color(0.70, 0.92, 0.78))
	hud.refresh()


func _on_zadok_occult_check(wx: float) -> void:
	modals.dialog.close_log()
	if GameState.dialogue_checks_done.has("zadok_occult"):
		return
	GameState.dialogue_checks_done["zadok_occult"] = true
	GameState.skill_checks_passed += 1
	GameState.insight = minf(100.0, GameState.insight + 10.0)
	GameState.award_research_xp(35, "Obed Marsh Oath [OCCULTISM 3]")
	GameState.add_dept_reputation("orne_library", 15)
	GameState.add_journal_note("zadok_marsh_oath", "mural", "THE THREE OATHS OF DAGON", "Occultism 3", "Cross-referencing Zadok's slurred liturgy with Orne Library's locked folios confirms the Esoteric Order's pact beneath Devil's Reef.")
	GameState.float_text_requested.emit(wx, 2.2, "[OCCULTISM 3] +35 XP · +10 INSIGHT", Color(0.84, 0.68, 1.0))
	hud.refresh()


func _on_trigger_ch_ending(kind: String, title: String, body: String) -> void:
	modals.dialog.close_log()
	GameState.trigger_ending(kind, title, body)


func _open_study_desk() -> void:
	var ready := GameState.get_ready_letters()
	var pending := GameState.get_pending_letters()
	var spec_n := GameState.campus_specs.size()
	var mail_line := "Your brass mail tray is quiet."
	if not ready.is_empty():
		mail_line = "MAIL WAITING (%d): Sealed replies rest in your brass tray!" % ready.size()
	elif not pending.is_empty():
		mail_line = "IN TRANSIT (%d): Outgoing inquiries are on the road; pass time by the hearth or desk to await replies." % pending.size()
	var body := "Your oak desk is stacked with Miskatonic stationery, a wax seal, and your Autumn Term casebook.\n\n%s\n\n%s" % [mail_line, GameState.get_campus_prep_summary()]
	var corr_lbl := "✉ Write Letters & Check Mail (%d READY)" % ready.size() if not ready.is_empty() else "✉ Write Letters & Request Records (%d in transit)" % pending.size()
	var outfit_name := String(GameState.OUTFIT_CATALOG.get(GameState.equipped_outfit, {}).get("name", "Season Default"))
	var desk_choices: Array = [
		{"label": corr_lbl, "action": _open_correspondence_tray},
		{"label": "★ Pack Field Kit Specializations (%d / 2 selected)" % spec_n, "action": _open_field_specializations},
		{"label": "Professor's Wardrobe — Attire: %s" % outfit_name, "action": _open_professor_wardrobe},
		{"label": "Pass Time — Advance to Next Period", "action": func(): _pass_campus_time(1)},
		{"label": "Departures & Expedition Casebook", "action": func(): _open_autumn_casebook("HISTORY OFFICE · EXPEDITION DEPARTURES", "Choose a lead to pursue, or keep preparing on Miskatonic Campus.")},
	]
	if GameState.is_grand_epilogue_unlocked():
		desk_choices.append({"label": "✦ Grand Archival Epilogue — The Unspoken Syllabus", "action": _on_trigger_grand_epilogue})
	desk_choices.append({"label": "Leave Desk", "subtle": true, "action": modals.dialog.close_log})
	modals.dialog.open_log(
		"HISTORY OFFICE · STUDY OAK DESK",
		body,
		GameState.get_campus_date_label(),
		desk_choices
	)


func _open_professor_wardrobe() -> void:
	var w_choices: Array = []
	for oid in ["auto", "tweed_professor", "antarctic_parka", "innsmouth_oilskin", "carpathian_cloak"]:
		var meta: Dictionary = GameState.OUTFIT_CATALOG[oid]
		var tag := " [WORN]" if GameState.equipped_outfit == oid else ""
		w_choices.append({
			"label": "%s%s — %s" % [meta["name"], tag, meta["desc"]],
			"action": _on_equip_outfit.bind(oid),
		})
	w_choices.append({"label": "Back to Study Desk", "subtle": true, "action": _open_study_desk})
	modals.dialog.open_log(
		"NORTHWING STUDY · 1931 WARDROBE",
		"Choose your 1931 academic or expedition attire. Your coat carries across both Miskatonic Campus and field expeditions.",
		"Professor's Wardrobe",
		w_choices
	)


func _on_equip_outfit(outfit_id: String) -> void:
	GameState.equipped_outfit = outfit_id
	AudioEngine.play_sfx("pickup")
	actors.sync_player_costume()
	GameState.toast_requested.emit("WARDROBE: %s" % String(GameState.OUTFIT_CATALOG.get(outfit_id, {}).get("name", outfit_id)), 2.6)
	_open_professor_wardrobe()


func _on_trigger_grand_epilogue() -> void:
	modals.dialog.close_log()
	GameState.trigger_ending(
		"dean_of_northwing",
		"DEAN OF THE NORTHWING · THE UNSPOKEN SYLLABUS",
		"Autumn rain taps softly against the Northwing leaded glass as you close the brass clasps on the Miskatonic Expedition Atlas. From Lake's Camp and Devil's Reef to Sentinel Hill, Hyperborean Commoriom, and the Black Stone of Stregoicavar, the Unspoken Syllabus is sealed in the Orne Library vault—ready for the next scholar brave enough to read between the lines."
	)


func _open_correspondence_tray() -> void:
	var ready := GameState.get_ready_letters()
	var choices: Array = []
	for lid in ready:
		var info: Dictionary = CampusCorrespondence.LETTERS[lid]
		var captured_id: String = lid
		choices.append({
			"label": "OPEN REPLY · %s" % String(info["short"]),
			"action": func(): _read_letter_reply(captured_id),
		})
	for lid in CampusCorrespondence.LETTER_ORDER:
		if not GameState.letters_sent.has(lid):
			var info: Dictionary = CampusCorrespondence.LETTERS[lid]
			var captured_id: String = lid
			var d_str := "1 day" if int(info["transit_days"]) == 1 else "%d days" % int(info["transit_days"])
			choices.append({
				"label": "Write · %s (%s)" % [String(info["short"]), d_str],
				"action": func(): _post_campus_letter(captured_id),
			})
	choices.append({"label": "Back to Study Desk", "subtle": true, "action": _open_study_desk})

	var lines: Array[String] = []
	if not ready.is_empty():
		lines.append("ARRIVED REPLIES (%d): Open below to file records and claim preparations." % ready.size())
	var pending := GameState.get_pending_letters()
	if not pending.is_empty():
		var p_names: Array[String] = []
		for pid in pending:
			var arr := CampusCorrespondence.START_OCT_DAY + int(GameState.letters_sent[pid])
			p_names.append("%s (Oct %d)" % [String(CampusCorrespondence.LETTERS[pid]["short"]), arr])
		lines.append("IN TRANSIT: " + " · ".join(p_names))
	if lines.is_empty():
		lines.append("Draft formal Miskatonic University inquiries requesting restricted folios, town surveys, and colleague transcripts. Posting a letter advances the day by one period.")
	modals.dialog.open_log(
		"STUDY CORRESPONDENCE & RECORD REQUESTS",
		"\n\n".join(lines),
		GameState.get_campus_date_label(),
		choices
	)


func _post_campus_letter(letter_id: String) -> void:
	if not GameState.send_campus_letter(letter_id):
		return
	var info: Dictionary = CampusCorrespondence.LETTERS[letter_id]
	var arr_day := CampusCorrespondence.START_OCT_DAY + int(GameState.letters_sent[letter_id])
	AudioEngine.play_sfx("paper")
	GameState.save_run("History Office Desk")
	GameState.toast_requested.emit("Letter posted to %s · Expected Oct %d" % [String(info["recipient"]), arr_day], 3.4)
	modals.dialog.open_log(
		"LETTER POSTED · %s" % String(info["short"]).to_upper(),
		"You seal the Miskatonic letterhead in red wax and place it in the outgoing Northwing post:\n\n%s\n\nExpected reply: October %d, 1931." % [String(info["request_blurb"]), arr_day],
		GameState.get_campus_date_label(),
		[
			{"label": "Back to Correspondence Tray", "action": _open_correspondence_tray},
			{"label": "Return to Study", "subtle": true, "action": modals.dialog.close_log},
		]
	)


func _read_letter_reply(letter_id: String) -> void:
	var info: Dictionary = CampusCorrespondence.LETTERS[letter_id]
	var fresh := GameState.claim_campus_letter(letter_id)
	AudioEngine.play_sfx("paper")
	if fresh:
		GameState.save_run("History Office Desk")
		GameState.float_text_requested.emit(GameState.player_x, 2.2, "RECORD FILED · " + String(info["boon_label"]).to_upper(), Color(0.61, 0.90, 0.93))
	modals.dialog.open_log(
		String(info["reply_title"]),
		String(info["reply_body"]),
		String(info["reply_tag"]) + " · " + GameState.get_campus_date_label(),
		[
			{"label": "Back to Correspondence Tray", "action": _open_correspondence_tray},
			{"label": "Return to Study", "subtle": true, "action": modals.dialog.close_log},
		]
	)


func _open_field_specializations() -> void:
	var lines: Array[String] = ["Choose up to 2 Field Kit Specializations to pack before departing Miskatonic University:"]
	var choices: Array = []
	for sid in CampusCorrespondence.SPEC_ORDER:
		var s: Dictionary = CampusCorrespondence.SPECIALIZATIONS[sid]
		var on := bool(GameState.campus_specs.get(sid, false))
		lines.append("%s %s — %s" % ["[PACKED]" if on else "[      ]", String(s["name"]), String(s["desc"])])
		var captured_sid: String = sid
		choices.append({
			"label": ("%s %s" % ["✓ Unpack" if on else "+ Pack", String(s["name"])]),
			"action": func(): _toggle_spec_choice(captured_sid),
		})
	choices.append({"label": "Back to Study Desk", "subtle": true, "action": _open_study_desk})
	modals.dialog.open_log(
		"FIELD KIT SPECIALIZATIONS (%d / 2)" % GameState.campus_specs.size(),
		"\n\n".join(lines),
		GameState.get_campus_date_label(),
		choices
	)


func _toggle_spec_choice(spec_id: String) -> void:
	var ok := GameState.toggle_campus_spec(spec_id)
	if ok:
		AudioEngine.play_sfx("latch", -4.0)
		GameState.save_run("History Office Desk")
	else:
		AudioEngine.play_sfx("brass", -8.0)
		GameState.toast_requested.emit("Field kit full (2/2) — unpack one specialization first.", 2.6)
	_open_field_specializations()


func _pass_campus_time(periods: int) -> void:
	var arrived := GameState.advance_campus_time(periods)
	AudioEngine.play_sfx("paper", -6.0)
	GameState.save_run("Miskatonic Campus")
	var msg := "Time passes — %s." % GameState.get_campus_date_label()
	if not arrived.is_empty():
		var names: Array[String] = []
		for lid in arrived:
			names.append(String(CampusCorrespondence.LETTERS[lid]["short"]))
		msg += "\n\nNEW MAIL DELIVERED TO YOUR STUDY DESK:\n• " + "\n• ".join(names)
		GameState.toast_requested.emit("New mail arrived at your Study Desk! (%d)" % arrived.size(), 3.6)
	else:
		var pending := GameState.get_pending_letters()
		if not pending.is_empty():
			msg += "\n\n%d outgoing inquiry still in transit." % pending.size()
		else:
			msg += "\n\nRain steadies against the Northwing glass."
	modals.dialog.open_log(
		"AUTUMN TERM · " + GameState.get_campus_date_label(),
		msg,
		"Miskatonic Campus",
		[
			{"label": "Check Correspondence at Study Desk", "action": _open_correspondence_tray} if (GameState.campus_room == "study" and not GameState.get_ready_letters().is_empty()) else {"label": "Continue", "action": modals.dialog.close_log},
		]
	)


func _open_study_shortwave() -> void:
	var stations := CampusCorrespondence.get_study_broadcasts(GameState.campus_day)
	var body_lines: Array[String] = ["The cathedral vacuum-tube dial glows warm amber in the Study:"]
	for st in stations:
		body_lines.append("[%s · %s]\n%s" % [String(st["freq"]), String(st["station"]), String(st["body"])])
	AudioEngine.play_sfx("radio_tune", -6.0)
	modals.dialog.open_log(
		"STUDY CATHEDRAL SHORTWAVE · 1931 BANDS",
		"\n\n".join(body_lines),
		GameState.get_campus_date_label(),
		[
			{"label": "Close Receiver", "subtle": true, "action": modals.dialog.close_log},
		]
	)


func _on_depart_antarctica() -> void:
	modals.dialog.close_log()
	game.launch_antarctic_expedition()


func _on_depart_arkham_blackout() -> void:
	modals.dialog.close_log()
	game.start_miskatonic_university()


## The three colleagues' papers on the Faculty Lounge coffee table, read one at a time.
const CAMPUS_DISPATCHES: Array[Dictionary] = [
	{
		"prep": "pabodie_blueprints", "label": "Unroll Pabodie's Drill Blueprints", "float": "PREP: +1 BLASTING CHARGE",
		"title": "PABODIE'S DRILL BLUEPRINTS", "tag": "Engineering Dept.",
		"body": "Frank Pabodie's blue-line drawings of the sectional ice drill, with a pencilled table of dynamite charges for 'obstinate strata'. Clipped to the corner is a requisition he has already signed: one spare blasting charge, to your account.",
	},
	{
		"prep": "wilmarth_notes", "label": "Read Wilmarth's Vermont Notes", "float": "PREP: CACHES MARKED",
		"title": "WILMARTH'S VERMONT NOTES", "tag": "English Dept.",
		"body": "Prof. Albert Wilmarth's close-written notes from Brattleboro: 'They cache what they value high and out of the wind. Look up, Dyer — to ledges and upper galleries. And listen to the shortwave; not every voice on it will be ours.'",
	},
	{
		"prep": "arkham_charter", "label": "Sign the S.S. Arkham Charter", "float": "PREP: +1 THERMITE FLARE",
		"title": "S.S. ARKHAM CHARTER", "tag": "Bursar's Office",
		"body": "The charter-party for the brig Arkham, Capt. J. B. Douglas, awaiting your signature. The ship's stores list is attached; the chandler has thrown in a long-burn thermite flare 'with the compliments of the house'.",
	},
]


func _open_campus_dispatches() -> void:
	var choices: Array = []
	var unread := 0
	for d in CAMPUS_DISPATCHES:
		if not bool(GameState.campus_preps.get(String(d["prep"]), false)):
			unread += 1
			choices.append({"label": String(d["label"]), "action": _on_read_campus_dispatch.bind(String(d["prep"]))})
	if not GameState.has_campus_clue("innsmouth_reef_clipping"):
		choices.append({"label": "Inspect Devil's Reef Coast Guard Clipping (Innsmouth)", "action": _on_campus_innsmouth_clipping})
	var tri := GameState.get_triumvirate_status()
	choices.append({"label": "Browse Weird Tales Pulp Stack (Lovecraft · Smith · Howard · %d/7)" % int(tri["count"]), "action": _open_weird_tales_stack})
	choices.append({"label": "Leave the Papers", "subtle": true, "action": modals.dialog.close_log})
	var body := "Three colleagues have left papers for you on the low table by the Chesterfield, weighted with the lounge ashtray: a roll of engineering blue-lines, a packet of close-written notes, and a legal document with a ship's seal."
	if unread == 0:
		body = "You have been through all three: Pabodie's blueprints, Wilmarth's notes and the Arkham charter. They are squared away in your case.\n\n" + GameState.get_campus_prep_summary()
	modals.dialog.open_log("CHESTERFIELD · COLLEAGUES' DISPATCHES", body, "Faculty Lounge · %d Unread" % unread, choices)


func _open_weird_tales_stack() -> void:
	var tri := GameState.get_triumvirate_status()
	var choices: Array = []
	for tid in WeirdTalesArchive.ENTRY_ORDER:
		var e: Dictionary = WeirdTalesArchive.ENTRIES[tid]
		var mark := "[FILED] " if bool(GameState.weird_tales_read.get(tid, false)) else ""
		choices.append({
			"label": "%s%s — \"%s\" (%s)" % [mark, String(e["author_name"]), String(e["title"]), String(e["boon_label"])],
			"action": _on_read_weird_tale.bind(tid),
		})
	choices.append({"label": "Back to Faculty Lounge Table", "subtle": true, "action": _open_campus_dispatches})
	var status_line := "TRIUMVIRATE COMPLETE: Cross-citations from Lovecraft, Smith & Howard grant +10 Insight, +1 Thermite Flare, +1 Flask & +1 Charge on departure!" if bool(tri["complete"]) else "Cross-reference at least one story from each of the three writers (Lovecraft, Clark Ashton Smith, Robert E. Howard) to unlock the Triumvirate Deduction Bonus."
	var body := "A dog-eared stack of 1927-1931 Weird Tales and Amazing Stories rests beside the chessboard. Oddly, three contributors—in Providence, Auburn, and Cross Plains—keep citing the exact restricted books locked in Orne Memorial Library.\n\n" + status_line
	modals.dialog.open_log("WEIRD TALES · LOVECRAFT, SMITH & HOWARD", body, "Primary Source Archive · %d/7 Filed" % int(tri["count"]), choices)


func _on_read_weird_tale(tid: String) -> void:
	if not WeirdTalesArchive.ENTRIES.has(tid):
		return
	AudioEngine.play_sfx("page_turn")
	var first_time := GameState.read_weird_tale(tid)
	var e: Dictionary = WeirdTalesArchive.ENTRIES[tid]
	if first_time:
		GameState.float_text_requested.emit(GameState.player_x, 2.1, "CROSS-CITED: " + String(e["author_name"]).to_upper(), Color(0.86, 0.75, 0.54))
	var body := "%s · %s\nCross-Reference: %s\n\n%s\n\n%s\n\nExpedition Boon: %s\nPublic-Domain Archive: %s" % [
		String(e["author_name"]),
		String(e["publication"]),
		String(e["tome"]),
		String(e["excerpt"]),
		String(e["margin_note"]),
		String(e["boon_label"]),
		String(e["url"]),
	]
	var choices: Array = [
		{"label": "Open Full Public-Domain Text in Browser", "action": _on_open_weird_tale_url.bind(String(e["url"]))},
		{"label": "Back to Weird Tales Stack", "subtle": true, "action": _open_weird_tales_stack},
	]
	modals.dialog.open_log("WEIRD TALES · " + String(e["title"]).to_upper(), body, "Primary Source Tear-Sheet", choices)


func _on_open_weird_tale_url(url: String) -> void:
	OS.shell_open(url)
	GameState.toast_requested.emit("Opened public-domain source in your browser.", 2.4)


func _on_consult_faculty(colleague_id: String) -> void:
	var dlg := GameState.consult_faculty(colleague_id)
	if dlg.is_empty():
		return
	if bool(dlg.get("first_time", false)):
		GameState.float_text_requested.emit(GameState.player_x, 2.1, "COUNSEL: " + colleague_id.to_upper(), Color(0.86, 0.75, 0.54))
	var choices: Array = []
	# Surface ready Faculty Commissions for this patron
	var rpg = GameState.ScholarRPGScript
	for cid in rpg.FACULTY_COMMISSIONS.keys():
		var comm: Dictionary = rpg.FACULTY_COMMISSIONS[cid]
		if String(comm.get("patron", "")) == colleague_id and GameState.is_commission_ready(cid):
			var cap_cid: String = String(cid)
			choices.append({
				"label": "[COMMISSION] Deliver '%s' (+%d XP)" % [String(comm["title"]), int(comm["xp_reward"])],
				"action": func():
					var res := GameState.complete_commission(cap_cid)
					if not res.is_empty():
						AudioEngine.play_sfx("brass")
						modals.dialog.open_log(String(dlg["name"]) + " · COMMISSION COMPLETE", String(res["completion_reply"]), "+%d Research XP" % int(res["xp_reward"]), [])
			})
	# Surface skill-gated faculty dialogue branches
	for chk in GameState.get_npc_skill_checks(colleague_id):
		var cid_s := String(chk["id"])
		var sk := String(chk["skill"])
		var req := int(chk["min_rank"])
		var passed := GameState.passes_skill_check(sk, req)
		var already := GameState.dialogue_checks_done.has(cid_s)
		var lbl := String(chk["choice_label"])
		if already:
			lbl += " [DISCUSSED]"
		elif not passed:
			lbl = "[LOCKED · %s %d] %s" % [sk.to_upper(), req, String(chk["choice_label"]).get_slice("] ", 1)]
		var cap_id := cid_s
		var cap_name := String(dlg["name"])
		choices.append({
			"label": lbl,
			"action": func():
				var res := GameState.trigger_skill_dialogue_check(cap_id)
				if bool(res.get("ok", false)):
					AudioEngine.play_sfx("page_turn")
					var tag_s := "+%d Research XP" % int(res["xp_bonus"]) if bool(res.get("first_time", false)) else "Scholarly Discourse"
					modals.dialog.open_log(cap_name, String(res["response"]), tag_s, [])
				else:
					GameState.toast_requested.emit("Requires %s Rank %d — raise skills in Journal [TAB] -> Scholar." % [sk.to_upper(), req], 3.0)
		})
	modals.dialog.open_log(String(dlg["name"]), String(dlg["body"]), String(dlg["tag"]), choices)


func _open_scholar_sheet() -> void:
	modals.dialog.close_log()
	modals.journal.toggle_journal(true)
	modals.journal.select_journal_tab(5)


func _open_gear_upgrade_menu() -> void:
	var rpg = GameState.ScholarRPGScript
	var choices: Array = []
	for gk in rpg.GEAR_UPGRADES.keys():
		var ginfo: Dictionary = rpg.GEAR_UPGRADES[gk]
		var tier := GameState.get_gear_tier(gk)
		var cost: int = rpg.gear_upgrade_cost(tier)
		var cap_gk: String = String(gk)
		if cost < 0:
			choices.append({"label": "%s [TIER III MAX]" % String(ginfo["name"]), "subtle": true, "action": _open_gear_upgrade_menu})
		else:
			choices.append({
				"label": "Upgrade %s (Tier %d -> %d · %d XP)" % [String(ginfo["name"]), tier, tier + 1, cost],
				"action": func():
					if GameState.upgrade_gear_tier(cap_gk):
						AudioEngine.play_sfx("workbench_craft")
					else:
						GameState.toast_requested.emit("Need %d Research XP (have %d XP)." % [cost, GameState.research_xp], 2.4)
					_open_gear_upgrade_menu()
			})
	choices.append({"label": "Step Back", "subtle": true, "action": modals.dialog.close_log})
	modals.dialog.open_log(
		"NORTHWING STUDY · FIELD GEAR WORKBENCH",
		"Spend Research XP (%d XP available) to upgrade your 1931 expedition instruments from Tier I to Tier III." % GameState.research_xp,
		"Research XP: %d" % GameState.research_xp,
		choices
	)


func _open_library_tome_menu() -> void:
	var rpg = GameState.ScholarRPGScript
	var choices: Array = []
	for tid in rpg.LIBRARY_TOMES.keys():
		var tome: Dictionary = rpg.LIBRARY_TOMES[tid]
		var studied := GameState.tomes_studied.has(tid)
		var cap_tid: String = String(tid)
		if studied:
			choices.append({"label": "[STUDIED] %s" % String(tome["title"]), "subtle": true, "action": _open_library_tome_menu})
		else:
			choices.append({
				"label": "Study: %s (+%d XP, +%d Rep · 1 Period)" % [String(tome["title"]), int(tome["xp_gain"]), int(tome["rep_gain"])],
				"action": func():
					var res := GameState.study_library_tome(cap_tid)
					if bool(res.get("ok", false)):
						AudioEngine.play_sfx("page_turn")
						modals.dialog.open_log(String(tome["title"]), String(tome["note"]), GameState.get_campus_date_label(), [
							{"label": "Return to Reading Table", "action": _open_library_tome_menu},
						])
			})
	choices.append({"label": "Step Back", "subtle": true, "action": modals.dialog.close_log})
	modals.dialog.open_log(
		"ORNE MEMORIAL LIBRARY · STUDY TOMES",
		"Each volume takes 1 Campus Period to study, advancing your incoming correspondence while granting +20 Research XP and +12 Department Standing.",
		GameState.get_campus_date_label(),
		choices
	)


func _open_companion_menu() -> void:
	var rpg = GameState.ScholarRPGScript
	var choices: Array = []
	for cid in rpg.COMPANIONS.keys():
		var c: Dictionary = rpg.COMPANIONS[cid]
		var active := GameState.equipped_companion == String(cid)
		var cap_cid: String = String(cid)
		choices.append({
			"label": "%s%s (%s) — %s" % ["[ACTIVE] " if active else "", String(c["name"]), String(c["role"]), String(c["passive"])],
			"action": func():
				AudioEngine.play_sfx("brass")
				GameState.set_equipped_companion(cap_cid)
				_open_companion_menu()
		})
	choices.append({
		"label": "%sSolo Fieldwork (No Companion)" % ("[ACTIVE] " if GameState.equipped_companion == "none" else ""),
		"subtle": true,
		"action": func():
			GameState.set_equipped_companion("none")
			_open_companion_menu()
	})
	choices.append({"label": "Done", "subtle": true, "action": modals.dialog.close_log})
	var cur_name := "Solo Fieldwork" if GameState.equipped_companion == "none" else String(rpg.COMPANIONS[GameState.equipped_companion]["name"])
	modals.dialog.open_log(
		"MISKATONIC FIELD COMPANION SUPPORT",
		"Assign one faculty colleague to support your next expedition with passive bonuses and a once-per-run emergency rescue.\n\nCurrent Assignment: %s" % cur_name,
		"Expedition Support",
		choices
	)


func _on_campus_innsmouth_catalog() -> void:
	AudioEngine.play_sfx("card_drawer")
	GameState.campus_clues["innsmouth_catalog_19"] = true
	var body := "Drawer #19 ('IN-IP') holds a salt-stained 1846 U.S. Coast Survey index card cross-referenced to the Marsh Refining Co. and Gilman House, Innsmouth, Mass. A pencilled margin note reads: 'Spring-tide depth anomaly off Devil's Reef — verify against Newburyport Coast Guard logs.'"
	GameState.add_journal_note("campus_innsmouth_catalog", "log", "DRAWER #19 · INNSMOUTH HARBOR SURVEY", "Coastal Lead", body)
	GameState.float_text_requested.emit(GameState.player_x, 2.1, "LEAD: INNSMOUTH DRAWER #19", Color(0.61, 0.90, 0.93))
	GameState.state_changed.emit()
	modals.dialog.open_log("ORNE CATALOGUE · DRAWER #19", body, "Innsmouth Dossier Updated", [])


func _on_campus_innsmouth_clipping() -> void:
	AudioEngine.play_sfx("paper")
	GameState.campus_clues["innsmouth_reef_clipping"] = true
	var body := "Tucked beneath the Arkham Advertiser sits a torn Newburyport Coast Guard notice: 'Mariners advised to keep two miles seaward of Devil's Reef during October spring tides. Uncharted nocturnal motor-coach departures from Innsmouth Town Square continue despite rail closure.'"
	GameState.add_journal_note("campus_innsmouth_clipping", "log", "DEVIL'S REEF COAST GUARD NOTICE", "Coastal Lead", body)
	GameState.float_text_requested.emit(GameState.player_x, 2.1, "LEAD: DEVIL'S REEF CLIPPING", Color(0.61, 0.90, 0.93))
	GameState.state_changed.emit()
	modals.dialog.open_log("DEVIL'S REEF · COAST GUARD CLIPPING", body, "Innsmouth Dossier Updated", [])


func _on_read_campus_dispatch(prep: String) -> void:
	for d in CAMPUS_DISPATCHES:
		if String(d["prep"]) != prep:
			continue
		AudioEngine.play_sfx("paper")
		GameState.campus_preps[prep] = true
		GameState.add_journal_note("campus_dispatch_" + prep, "log", String(d["title"]), String(d["tag"]), String(d["body"]))
		GameState.float_text_requested.emit(GameState.player_x, 2.1, String(d["float"]), Color(0.86, 0.75, 0.54))
		GameState.state_changed.emit()
	_open_campus_dispatches()


func _on_miskatonic_guardian_ending() -> void:
	modals.dialog.close_log()
	GameState.trigger_ending("miskatonic_guardian", "GUARDIANS OF MISKATONIC", "Across Orne Memorial Library, the Physics Wing, and the ancient Six-Thousand-Step Catacombs, three Elder-Miskatonic wards hold back the polar breach. With Armitage and Wilmarth at your side in rain-lashed Arkham, Miskatonic University stands unbroken — %d severed, %d%% Insight." % [GameState.kills, roundi(GameState.insight)])


func _on_beacon_ending_watch() -> void:
	modals.dialog.close_log()
	GameState.trigger_ending("sea_true", "LIGHT ON THE ABYSS", "All three ancient Elder Beacons flare across the subterranean sea, burning back the surging Shoggoth beneath a canopy of cyan light — %d severed, %d%% Insight." % [GameState.kills, roundi(GameState.insight)])


func _on_ascend_violet_rim() -> void:
	modals.dialog.close_log()
	GameState.enter_violet_rim()


func _on_beacon_ending_insight() -> void:
	modals.dialog.close_log()
	GameState.trigger_ending("insight", "BEYOND THE MOUNTAINS", "From the shattered Violet Summit, all three Astral Survey Pylons lock onto the forbidden western horizon. Through forks of violet lightning towers a cyclopean range older and blacker than Earth itself — %d severed, %d%% Insight." % [GameState.kills, roundi(GameState.insight)])


func _on_gate_seal() -> void:
	modals.dialog.close_log()
	GameState.start_climax("seal")


func _on_gate_open() -> void:
	modals.dialog.close_log()
	GameState.start_climax("open")


func _open_gate_decision() -> void:
	modals.dialog.open_log("FIVE-POINTED GATE", "The basalt star-wheels grind into alignment. Piping surges up from the abyss behind you:", "Final Decision", [
		{"label": "Seal the Gate & Flee to Camp (Escape Chase)", "action": _on_gate_seal},
		{"label": "Unseal the Gate & Descend (Chapter II)", "danger": true, "action": _on_gate_open},
		{"label": "Step Back", "subtle": true, "action": modals.dialog.close_log},
	])


func _on_star_lock_aligned() -> void:
	GameState.gate_unlocked = true
	GameState.float_text_requested.emit(GameState.gate_x, 2.8, "SEAL ALIGNED", Color(0.61, 0.90, 0.93))
	_open_gate_decision()


func _on_star_lock_force() -> void:
	GameState.emit_echo(GameState.gate_x, 25.0, 10.5)
	GameState.gate_unlocked = true
	_open_gate_decision()


func _open_star_lock_dial() -> void:
	modals.star_lock.open_star_lock(_on_star_lock_aligned, _on_star_lock_force)


# What each apparatus puzzle gives when solved (once per run)
func _on_puzzle_solved(kind: String, h: Dictionary) -> void:
	var hid := String(h["id"])
	GameState.puzzle_locks[hid] = true
	var hx := float(h["x"])
	var hy := float(h.get("y", 0.0))
	match kind:
		"zann_pipe":
			GameState.elder_pacified = true
			GameState.insight = minf(100.0, GameState.insight + 18.0)
			GameState.sanity = minf(100.0, GameState.sanity + 12.0)
			GameState.echo = maxf(0.0, GameState.echo - 20.0)
			GameState.add_journal_note(hid, "mural", "FIVE-REED HARMONIC RECONCILIATION", "+18 Insight", "Sounding the five-fold counter-chord flattened the void dissonance. Awakened Elder Things now recognize you as a fellow mind of science and no longer attack.")
			GameState.float_text_requested.emit(hx, hy + 2.0, "ELDER HARMONIZED! +18 INS", Color(0.61, 0.90, 0.93))
			modals.dialog.open_log("FIVE-REED COUNTER-CHORD · ELDER RECONCILIATION", "Pure five-fold brass overtones echo down the vault. Somewhere ahead, radial stalks lower in unmistakable scientific recognition—men of another age!", "+18 Insight · +12 Sanity · -20 Echo · Elder Things Pacified", [])
		"gilman_sextant":
			GameState.seams_revealed = true
			GameState.insight = minf(100.0, GameState.insight + 18.0)
			GameState.add_journal_note(hid, "mural", "NON-EUCLIDEAN 225° SEXTANT LOCK", "+18 Insight", "Walter Gilman's hyperbolic prism sight picked out every false wall in the masonry. Hidden caches are now marked on your Surveyor Strip.")
			GameState.float_text_requested.emit(hx, hy + 2.0, "225° SPACE FOLDED! +18 INS", Color(0.74, 0.46, 0.96))
			modals.dialog.open_log("GILMAN'S SEXTANT · 225° HYPERBOLIC ALIGNMENT", "As the horizon mirror and violet Elder prism lock onto 225°, the angles of the masonry stop lying. Every false wall with a cache behind it stands out, and you mark each on your Surveyor Strip.", "+18 Insight · Hidden Caches Marked", [])
		"yith_scroll":
			GameState.insight = minf(100.0, GameState.insight + 22.0)
			var revealed_g := ""
			for i in range(3):
				if String(GameState.known_glyphs[i]) == "" and i < GameState.gate_code.size():
					GameState.known_glyphs[i] = String(GameState.gate_code[i])
					revealed_g = " Seal %s is [ %s ]." % [["I", "II", "III"][i], GameState.gate_code[i]]
					break
			GameState.add_journal_note(hid, "mural", "YITHIAN CURVILINEAR SCROLL (1935)", "+22 Insight", "Beneath the pre-Cambrian wave-script lies a cursive English plate in your own 1935 handwriting addressed to Prof. Nathaniel Wingate Peaslee.%s" % revealed_g)
			GameState.float_text_requested.emit(hx, hy + 2.0, "1935 SCROLL DECODED! +22 INS", Color(0.61, 0.90, 0.93))
			modals.dialog.open_log("YITHIAN CUSTODIAL SCROLL-CASE · YOUR 1935 HANDWRITING", "The three pre-Cambrian wave strips click into phase, exposing an English brass plate engraved in your own handwriting four years in the future:\n\n\"WILLIAM DYER — GREAT SANDY DESERT, JULY 1935.\"%s" % revealed_g, "+22 Insight", [])
		"u29_hydrophone":
			GameState.insight = minf(100.0, GameState.insight + 16.0)
			GameState.sonar_ping_timer = 11.0
			# Charges a beacon, but never the last one: lighting that is the player's choice to make.
			var unlit: Array = []
			for b in GameState.beacons:
				if not bool(b["lit"]):
					unlit.append(b)
			var pre_lit := unlit.size() >= 2
			if pre_lit:
				unlit[0]["lit"] = true
			else:
				GameState.charges += 1
			GameState.add_journal_note(hid, "note", "U-29 HYDROPHONE BEARING LOCK", "+16 Insight", "A 1917 Kaiserliche Marine Morse ping triangulated the abyssal conduit%s." % (" and inductively charged an Elder Beacon" if pre_lit else ""))
			GameState.float_text_requested.emit(hx, hy + 2.0, "HYDROPHONE LOCKED! +16 INS", Color(0.61, 0.90, 0.93))
			modals.dialog.open_log("U-29 BRASS HYDROPHONE · RESONANCE LOCKED", "Dual acoustic ear-tubes peak in unison as your Morse ping echoes back from the seafloor conduit.\n\n(+16 Insight · 11s Deep Sonar Lock · %s)" % ("1 Elder Beacon Remotely Charged!" if pre_lit else "+1 Blasting Charge [C]"), "1917 Naval Array", [])
		"geology_assay":
			GameState.assay_shield = true
			GameState.insight = minf(100.0, GameState.insight + 16.0)
			GameState.battery = minf(100.0, GameState.battery + 30.0)
			GameState.add_journal_note(hid, "note", "1931 MINERALOGY ASSAY", "+16 Insight", "Specific-gravity and acid-streak classification isolated a non-terrestrial metal. Flakes of it sewn into your field coat blunt whatever strikes you (-20% damage taken).")
			GameState.float_text_requested.emit(hx, hy + 2.0, "ASSAY COMPLETE! -20% DAMAGE", Color(0.86, 0.75, 0.54))
			modals.dialog.open_log("DEPT. OF GEOLOGY · MINERALOGY ASSAY VERIFIED", "Your specific-gravity balance and acid-streak test isolate a non-terrestrial alloy.\n\n(+16 Insight · +30% Battery · -20% Damage Taken)", "Assay Verified", [])
	GameState.award_research_xp(GameState.ScholarRPGScript.XP_PUZZLE_SOLVE, "Apparatus Solved")
	world_builder.refresh_prop_visuals()
	hud.refresh()


func _open_museum_curio_cabinet() -> void:
	var arch := GameState.load_archive()
	var unlocked: Array = arch.get("curios", ["none"])
	var choices: Array = []
	for ck in MiskatonicCurios.ORDER:
		if unlocked.has(ck):
			var meta: Dictionary = MiskatonicCurios.CATALOG[ck]
			var tag := " [PRIMARY]" if GameState.equipped_curio == ck else (" [SECONDARY]" if GameState.secondary_curio == ck else "")
			choices.append({
				"label": "%s%s — %s" % [meta["name"], tag, meta["desc"]],
				"action": _on_equip_museum_curio.bind(ck),
			})
	choices.append({"label": "Configure Secondary Curio Slot (Current: %s)" % String(MiskatonicCurios.CATALOG.get(GameState.secondary_curio, {}).get("short", "None")), "action": _open_secondary_curio_slot})
	choices.append({"label": "Close Cabinet", "subtle": true, "action": modals.dialog.close_log})
	var syn := MiskatonicCurios.get_synergy(GameState.equipped_curio, GameState.secondary_curio)
	var syn_line := ("\n\nACTIVE SYNERGY: %s (%s)" % [String(syn["name"]), String(syn["desc"])]) if not syn.is_empty() else "\n\nPair two unlocked Curios across Primary & Secondary slots to activate named Synergies."
	modals.dialog.open_log(
		"MISKATONIC MUSEUM · SPECIAL COLLECTIONS CABINET",
		"Mahogany-and-brass exhibition case curating recovered artifacts (%d / %d unlocked). Select a Primary Curio or configure your Secondary Slot:%s" % [unlocked.size(), MiskatonicCurios.ORDER.size(), syn_line],
		"Persistent Archive · Dual-Slot Vitrine",
		choices
	)


func _open_secondary_curio_slot() -> void:
	var arch := GameState.load_archive()
	var unlocked: Array = arch.get("curios", ["none"])
	var choices: Array = []
	for ck in MiskatonicCurios.ORDER:
		if unlocked.has(ck) and (ck == "none" or ck != GameState.equipped_curio):
			var meta: Dictionary = MiskatonicCurios.CATALOG[ck]
			var tag := " [SECONDARY]" if GameState.secondary_curio == ck else ""
			choices.append({
				"label": "%s%s — %s" % [meta["name"], tag, meta["desc"]],
				"action": _on_equip_secondary_curio.bind(ck),
			})
	choices.append({"label": "Back to Primary Slot", "subtle": true, "action": _open_museum_curio_cabinet})
	modals.dialog.open_log(
		"CURIO VITRINE · SECONDARY SLOT",
		"Choose a second unlocked artifact to pair with %s:" % String(MiskatonicCurios.CATALOG.get(GameState.equipped_curio, {}).get("name", "Standard Kit")),
		"Dual-Curio Synergy",
		choices
	)


func _on_equip_museum_curio(curio_key: String) -> void:
	GameState.equipped_curio = curio_key
	if GameState.secondary_curio == curio_key and curio_key != "none":
		GameState.secondary_curio = "none"
	GameState.save_settings()
	GameState.apply_equipped_curio()
	modals.dialog.close_log()
	var short_name := String(MiskatonicCurios.CATALOG.get(curio_key, {}).get("short", curio_key)).to_upper()
	AudioEngine.play_sfx("brass")
	GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, "EQUIPPED: %s" % short_name, Color(0.61, 0.90, 0.93))
	hud.refresh()


func _on_equip_secondary_curio(curio_key: String) -> void:
	GameState.secondary_curio = curio_key
	GameState.save_settings()
	GameState.apply_equipped_curio()
	modals.dialog.close_log()
	var short_name := String(MiskatonicCurios.CATALOG.get(curio_key, {}).get("short", curio_key)).to_upper()
	AudioEngine.play_sfx("brass")
	var syn := MiskatonicCurios.get_synergy(GameState.equipped_curio, GameState.secondary_curio)
	var msg := "SYNERGY: " + String(syn["name"]) if not syn.is_empty() else "SECONDARY: %s" % short_name
	GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, msg, Color(0.95, 0.78, 0.44))
	hud.refresh()

