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


func _open_workbench_modal(title: String, is_stove: bool) -> void:
	var pick_status := "TEMPERED (2x breach & wider mantle)" if GameState.pick_tempered else ("Ready to temper" if GameState.has_pickaxe else "Not yet recovered")
	var intro := "Warm kerosene heat restores core temperature and tops up your headlamp battery. Checkpoint saved.\n\n" if is_stove else "A 1931 Miskatonic field vice, brass blowtorch, and reagent tin allow on-site expedition tinkering.\n\n"
	var inv := "Stock: %d Flares · %d Thermite · %d Flasks · %d Charges · %d Flashbulbs · %d%% Battery\nIce Pick: %s" % [
		GameState.flares,
		GameState.thermite_flares,
		GameState.flasks,
		GameState.charges,
		GameState.flashbulbs,
		roundi(GameState.battery),
		pick_status,
	]
	var choices: Array = []
	if GameState.flares >= 1 and GameState.flasks >= 1 and GameState.thermite_flares < 4:
		choices.append({
			"label": "Bind Cyan-White Thermite Flare (1 Flare + 1 Flask -> +1 Long-Burn Warming Flare)",
			"action": _on_workbench_craft.bind("thermite", title, is_stove),
		})
	if GameState.battery >= 20.0 and GameState.flashbulbs < 8:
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


func interact(h: Dictionary) -> void:
	if h.is_empty() or GameState.is_menu_paused() or GameState.ended:
		return
	var hid: String = h["id"]
	var kind: String = h.get("kind", "")

	match kind:
		"museum_cabinet":
			_open_museum_curio_cabinet()
		"casebook_desk":
			GameState.save_run("History Office Desk")
			AudioEngine.play_sfx("paper")
			GameState.float_text_requested.emit(float(h["x"]), 2.1, "CASEBOOK SAVED", Color(0.86, 0.75, 0.54))
			_open_autumn_casebook("HISTORY OFFICE · AUTUMN TERM CASEBOOK", "Your oak desk is stacked with Arkham correspondence, a fresh wireless relay from Ross Island, and a Special Collections accession slip stamped URGENT.\n\nChoose a lead to pursue, or keep walking Miskatonic Campus.")
		"lead_antarctica":
			AudioEngine.play_sfx("paper")
			modals.dialog.open_log(
				"PROF. LAKE'S ANTARCTIC TELEGRAM",
				"\"FOUND FOURTEEN BARREL-SHAPED SPECIMENS IN SUB-GLACIAL LIMESTONE — FIVE-POINTED SYMMETRY — SURGICAL DISSECTION IN PROGRESS — WIND RISING — SEND RELIEF PARTY AT ONCE. — LAKE\"\n\nThe wireless fell silent four hours ago. The university's brig S.S. Arkham is steaming at the wharf.",
				"Antarctic Relief Lead",
				[
					{"label": "Board S.S. Arkham for Ross Island (Begin Antarctica Expedition)", "action": _on_depart_antarctica},
					{"label": "Return to Campus", "subtle": true, "action": modals.dialog.close_log},
				]
			)
		"lead_arkham_blackout":
			AudioEngine.play_sfx("brass")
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
				"Field Provisions Packed",
				[]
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
				String(lead["tag"]) + " · Prep Ready",
				[]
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
		"stove":
			GameState.heat = 100.0
			GameState.battery = minf(100.0, GameState.battery + 40.0)
			GameState.save_run("Lake's Camp Stove")
			AudioEngine.play_sfx("flask")
			GameState.float_text_requested.emit(GameState.player_x, 2.3, "+HEAT · +BAT · SAVED", Color(0.72, 0.52, 0.24))
			hud.refresh()
			_open_workbench_modal("LAKE'S CAMP · STOVE & WORKBENCH", true)
		"workbench":
			# Each field workbench's blowtorch warms Dyer once; the camp stove is the only unlimited heat.
			if not GameState.crates_looted.has(hid):
				GameState.crates_looted[hid] = true
				GameState.heat = minf(100.0, GameState.heat + 18.0)
				GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.3, "+18 HEAT", Color(0.72, 0.52, 0.24))
			GameState.save_run(String(h.get("label", "Field Workbench")))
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
			var t_title: String = String(h.get("title", "STAR-ETCHED BASALT TABLET"))
			var t_text: String = String(h.get("text", "Incised star-diagrams record elevated five-sided galleries above the shoggoth hauling-pits."))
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
			AudioEngine.play_sfx("hit")
			GameState.float_text_requested.emit(float(h["x"]), 2.2, "ICE PICK · +1 CHARGE", Color(0.87, 0.89, 0.87))
			world_builder.refresh_prop_visuals()
			hud.refresh()
			modals.dialog.open_log("WRECKED SLED · ICE PICK & DYNAMITE", "Recovered Lake's tempered steel ice pick and a bundled blasting charge.\n\nPress [X] to swing the pick. Jump [W] near elevated ledges to hook and mantle upward. Press [V] to fire your 1931 Flash Camera, or hold [F] / [C] to aim throws.", "Ice Pick + Mantle + Charge", [])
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
				if GameState.all_beacons_lit():
					_open_beacon_decision()
				return
			GameState.beacons[b_idx]["lit"] = true
			GameState.hit_stop = 0.04
			GameState.insight = minf(100.0, GameState.insight + 15.0)
			GameState.sanity = minf(100.0, GameState.sanity + 10.0)
			GameState.shoggoth_stun = maxf(GameState.shoggoth_stun, 3.8)
			AudioEngine.play_sfx("beacon")
			world_builder.refresh_prop_visuals()
			var lit_count := 0
			for b in GameState.beacons:
				if b["lit"]:
					lit_count += 1
			GameState.float_text_requested.emit(float(h["x"]), 3.0, "BEACON %d/3 LIT" % lit_count, Color(0.61, 0.90, 0.93))
			if lit_count >= 3:
				_open_beacon_decision()
			else:
				GameState.shoggoth_flash = 2.6
				AudioEngine.play_tekeli_li("swarm", 0.9, GameState.shoggoth_x - GameState.player_x)
				var rem := 3 - lit_count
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
			AudioEngine.play_sfx("stone")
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
	GameState.insight = minf(100.0, GameState.insight + 28.0)
	GameState.sanity = maxf(0.0, GameState.sanity - 10.0)
	AudioEngine.play_sfx("hit")
	GameState.emit_echo(float(h["x"]), 18.0, 8.0)
	GameState.shake = 0.4
	GameState.float_text_requested.emit(float(h["x"]), 2.6, "SEAL %s: %s" % [rom, glyph], Color(0.61, 0.90, 0.93))
	GameState.add_journal_note(hid, "mural", String(h["label"]), "Seal %s: %s" % [rom, glyph], String(lore["text"]))
	GameState.save_run("Mural %s (%s)" % [rom, glyph])
	world_builder.refresh_prop_visuals()
	hud.refresh()
	modals.dialog.open_log(String(h["label"]), "%s\n\nCarved beneath the relief is Star Seal %s: [ %s ]" % [lore["text"], rom, glyph], "Mural %d/3 · Seal %s: %s · Saved" % [GameState.murals_decoded.size(), rom, glyph], [])


func _on_catalog_specimen(wx: float) -> void:
	GameState.has_specimen_notes = true
	GameState.insight = minf(100.0, GameState.insight + 25.0)
	GameState.sanity = maxf(0.0, GameState.sanity - 8.0)
	AudioEngine.play_sfx("elder")
	GameState.add_journal_note("specimen_notes", "mural", "ELDER THING ANATOMY", "+25 Insight", "Five-fold radial symmetry—tough leathery barrel torso, prismatic cilia, and star-headed sensory stalks. Its nervous geometry mirrors the five-pointed gate.")
	world_builder.refresh_prop_visuals()
	hud.refresh()
	modals.dialog.close_log()
	GameState.float_text_requested.emit(wx, 2.2, "+25 INS", Color(0.87, 0.89, 0.87))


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
		_on_beacon_ending_watch()


func _open_autumn_casebook(title: String, body: String) -> void:
	var full_body := body + "\n\n" + GameState.get_campus_prep_summary()
	modals.dialog.open_log(
		title,
		full_body,
		"Autumn Term · October 1931",
		[
			{"label": "Board S.S. Arkham — Antarctic Relief Expedition (Ch. I)", "action": _on_depart_antarctica},
			{"label": "Investigate the Humming Crate — Arkham Blackout (Ch. IV)", "danger": true, "action": _on_depart_arkham_blackout},
			{"label": "Keep Exploring Miskatonic Campus", "subtle": true, "action": modals.dialog.close_log},
		]
	)


func _on_depart_antarctica() -> void:
	modals.dialog.close_log()
	game.launch_antarctic_expedition()


func _on_depart_arkham_blackout() -> void:
	modals.dialog.close_log()
	game.start_miskatonic_university()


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
	world_builder.refresh_prop_visuals()
	hud.refresh()


func _open_museum_curio_cabinet() -> void:
	var arch := GameState.load_archive()
	var unlocked: Array = arch.get("curios", ["none"])
	var choices: Array = []
	for ck in MiskatonicCurios.ORDER:
		if unlocked.has(ck):
			var meta: Dictionary = MiskatonicCurios.CATALOG[ck]
			var tag := " [EQUIPPED]" if GameState.equipped_curio == ck else ""
			choices.append({
				"label": "%s%s — %s" % [meta["name"], tag, meta["desc"]],
				"action": _on_equip_museum_curio.bind(ck),
			})
	choices.append({"label": "Close Cabinet", "subtle": true, "action": modals.dialog.close_log})
	modals.dialog.open_log(
		"MISKATONIC MUSEUM · SPECIAL COLLECTIONS CABINET",
		"Mahogany-and-brass exhibition case curating recovered artifacts (%d / %d unlocked). Select an unlocked Curio to equip its field kit immediately:" % [unlocked.size(), MiskatonicCurios.ORDER.size()],
		"Persistent Archive",
		choices
	)


func _on_equip_museum_curio(curio_key: String) -> void:
	GameState.equipped_curio = curio_key
	GameState.save_settings()
	GameState.apply_equipped_curio()
	modals.dialog.close_log()
	var short_name := String(MiskatonicCurios.CATALOG.get(curio_key, {}).get("short", curio_key)).to_upper()
	AudioEngine.play_sfx("brass")
	GameState.float_text_requested.emit(GameState.player_x, GameState.player_y + 2.2, "EQUIPPED: %s" % short_name, Color(0.61, 0.90, 0.93))
	hud.refresh()

